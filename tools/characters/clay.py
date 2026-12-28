"""Code sculpting: blend soft shapes like clay (signed distance fields), then turn the
result into a smooth mesh and save it as glTF. Needs numpy and scikit-image.

Vertex colour channels are paint masks, not colours (the skin shader tints them):
  R = belly / light areas, G = accent (spots, tips), B = mouth inside, A = baked contact shadow.
  Two of them together are the costume colours of the medieval four: R+G = kit 0, R+B = kit 1, G+B = kit 2 (AlienRig.KITS).
Characters face +Z, feet at y = 0, left hand at +X.

Bones: every bone rests unrotated, so turning one turns it round the character's own axes.
A vertex follows the bones whose shapes it is closest to, which gives soft bends for free.
"""
import base64, json, math, struct
import numpy as np
from skimage import measure
from lean import lean

V = lambda *a: np.array(a, dtype=np.float32)


def rot(yaw=0.0, pitch=0.0, roll=0.0):
    """Rotation matrix from degrees: yaw round Y, pitch round X, roll round Z."""
    y, x, z = (math.radians(a) for a in (yaw, pitch, roll))
    ry = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    rx = np.array([[1, 0, 0], [0, math.cos(x), -math.sin(x)], [0, math.sin(x), math.cos(x)]])
    rz = np.array([[math.cos(z), -math.sin(z), 0], [math.sin(z), math.cos(z), 0], [0, 0, 1]])
    return (ry @ rx @ rz).astype(np.float32)


def ellipsoid(center, radii, r=None):
    c, rad = V(*center), V(*radii)

    def f(p):
        q = p - c
        if r is not None:
            q = q @ r
        k0 = np.linalg.norm(q / rad, axis=-1)
        k1 = np.linalg.norm(q / (rad * rad), axis=-1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
    return f


def limb(a, b, ra, rb):
    a, b = V(*a), V(*b)
    ba = b - a

    def f(p):
        pa = p - a
        h = np.clip((pa @ ba) / float(ba @ ba), 0, 1)
        return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - (ra + (rb - ra) * h)
    return f


def curve(points, radii, steps=14):
    """A tube along a smooth curve through control points (Catmull-Rom)."""
    pts = [V(*p) for p in points]
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    out, rr = [], []
    n = len(pts) - 1
    for s in range(n):
        p0, p1, p2, p3 = ext[s:s + 4]
        for i in range(steps):
            t = i / steps
            out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
            rr.append(radii[s] + (radii[s + 1] - radii[s]) * t)
    out.append(pts[-1]); rr.append(radii[-1])
    segs = [limb(out[i], out[i + 1], rr[i], rr[i + 1]) for i in range(len(out) - 1)]

    def f(p):
        d = segs[0](p)
        for s in segs[1:]:
            d = np.minimum(d, s(p))
        return d
    return f


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def mend(f):
    """Closes the small holes that thinning can leave where two folds of a surface touch."""
    f = f.astype(np.int64); f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 2] != f[:, 0])]
    have = {}
    for a, b, c in f:
        for e in ((a, b), (b, c), (c, a)): have[e] = have.get(e, 0) + 1
    ways = {}
    for (a, b), many in have.items():
        for _ in range(many - have.get((b, a), 0)): ways.setdefault(b, []).append(a)  # a new triangle has to go along it the other way
    extra = []
    while ways:
        at = next(iter(ways)); loop = [at]
        while at in ways:
            to = ways[at].pop()
            if not ways[at]: del ways[at]
            if to in loop:  # a ring is closed
                ring = loop[loop.index(to):]; loop = loop[:loop.index(to) + 1]
                extra += [(ring[0], ring[i], ring[i + 1]) for i in range(1, len(ring) - 1)]
            else: loop.append(to)
            at = to
    return np.concatenate([f, np.array(extra, np.int64).reshape(-1, 3)]) if extra else f


class Clay:
    def __init__(self, name):
        self.name, self.ops, self.paints, self.markers = name, [], [], []
        self.bones, self.skins, self.split, self.mouth, self.stiff = [], [], None, None, None
        self.reliefs, self.stuffs, self.kinds, self.thumbs = [], [], {}, []  # only for the pictures: see skin.py

    def add(self, shape, blend=0.06, bone=None):
        self.ops.append(("add", shape, blend))
        if bone:
            self.skin(bone, shape)
        return self

    def bone(self, name, parent, at):
        self.bones.append((name, parent, tuple(float(a) for a in at))); return self

    def skin(self, bone, shape):
        """This shape's surface follows `bone`."""
        self.skins.append((bone, shape)); return self

    def both(self, make, blend=0.06):
        """Add a shape and its mirror. `make(side)` gets +1 for +X, -1 for -X."""
        for s in (1, -1):
            self.add(make(s), blend)
        return self

    def cut(self, shape, blend=0.03):
        self.ops.append(("cut", shape, blend)); return self

    def paint(self, channel, shape, soft=0.02):
        """Paint a mask where `shape` covers the surface. channel: 0 belly, 1 accent, 2 mouth, 3 to 5 the kit colours, -1 back to the main colour."""
        self.paints.append((channel, shape, soft)); return self

    def mark(self, name, pos, scale=1.0, yaw=0.0, pitch=0.0, bone=None):
        self.markers.append((name, pos, scale, yaw, pitch, bone)); return self

    def relief(self, how):
        """Fine detail that only the baked picture knows: `how(p)` = how far it stands out there, in metres."""
        self.reliefs.append(how); return self

    def stuff(self, shape, rough, kind=None):
        """What it is made of where `shape` covers it, on top of what its paint says. kind: skin, cloth, leather, metal, rubber."""
        self.stuffs.append((shape, rough, kind)); return self

    def weights(self, v, soft=0.045):
        """Vertex x bone weights. The body is shared between hips and head by height (`split`),
        and `mouth` = (shape, reach) pulls the lips with the mouth bone."""
        names = [b[0] for b in self.bones]
        w = np.zeros((len(v), len(names)), np.float32)
        for bone, shape in self.skins:
            i = names.index(bone)
            w[:, i] = np.maximum(w[:, i], np.exp(-np.maximum(shape(v), 0) / soft))
        w[w < 0.03] = 0
        lo, hi = self.split
        t = np.clip((v[:, 1] - lo) / (hi - lo), 0, 1); t = t * t * (3 - 2 * t)
        body = w[:, names.index("hips")].copy()
        w[:, names.index("hips")] = body * (1 - t)
        w[:, names.index("head")] = np.maximum(w[:, names.index("head")], body * t)
        w /= np.maximum(w.sum(1, keepdims=True), 1e-6)
        shape, reach = self.mouth
        m = 1 - np.clip(shape(v) / reach, 0, 1); m = m * m * (3 - 2 * m)
        if self.stiff:
            m = m * np.clip(self.stiff(v) / 0.02, 0, 1)
        w *= (1 - m)[:, None]
        w[:, names.index("mouth")] = m
        order = np.argsort(-w, axis=1)[:, :4]
        top = np.take_along_axis(w, order, 1)
        return order.astype(np.uint8), (top / top.sum(1, keepdims=True)).astype(np.float32)

    def field(self, p):
        d = None
        for kind, shape, k in self.ops:
            e = shape(p)
            if d is None:
                d = e
            elif kind == "add":
                d = smin(d, e, k)
            else:
                d = smax(d, -e, k)
        return d

    def mesh(self, lo, hi, step):
        axes = [np.arange(lo[i], hi[i] + step, step, dtype=np.float32) for i in range(3)]
        vol = np.empty([len(a) for a in axes], dtype=np.float32)
        for i, x in enumerate(axes[0]):  # slice by slice keeps memory small
            g = np.stack(np.meshgrid([x], axes[1], axes[2], indexing="ij"), -1)[0]
            vol[i] = self.field(g)
        v, f, _, _ = measure.marching_cubes(vol, 0.0, spacing=(step,) * 3)
        v = (v + np.array(lo)).astype(np.float32)
        v, n = self.settle(v, step)
        # glTF wants counter-clockwise faces seen from outside.
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        flip = (fn * n[f[:, 0]]).sum(-1) < 0
        f[flip] = f[flip][:, ::-1]
        if self.near > 0:  # the grid of cubes gives far too many triangles: keep the ones that show
            v, _, f = lean(v, self.traits(v, n), f, self.near, self.tint)
            f = mend(f)
            v, n = self.settle(v, step)
        return v, n.astype(np.float32), self.shade(v, n), f.astype(np.uint32)

    near = 0.0016  # how far the surface may move when triangles go, in metres
    tint = 0.03    # how far a full change of colour counts as, in metres

    def settle(self, v, step):
        """Puts points exactly on the surface, and says which way it faces there."""
        e = step * 0.8
        for _ in range(2):
            grad = np.stack([self.field(v + e * a) - self.field(v - e * a) for a in np.eye(3, dtype=np.float32)], -1)
            n = grad / np.maximum(np.linalg.norm(grad, axis=-1, keepdims=True), 1e-9)
            v = v - n * self.field(v)[:, None]
        return v.astype(np.float32), n

    def traits(self, v, n):
        """What must not change when triangles go: the paint, and how it bends."""
        joints, weights = self.weights(v)
        bend = np.zeros((len(v), len(self.bones)), np.float32)
        for k in range(joints.shape[1]):
            np.add.at(bend, (np.arange(len(v)), joints[:, k]), weights[:, k])
        paint = self.shade(v, n); paint[:, 3] *= 0.5
        return np.concatenate([paint, bend * 0.6], 1)

    def shade(self, v, n, edge=None):
        col = np.zeros((len(v), 4), np.float32)
        for ch, shape, soft in self.paints:
            d = shape(v); m = np.clip(0.5 - (d / soft if edge is None else edge(d, soft)), 0, 1)
            m = m * m * (3 - 2 * m)
            for other in range(3):
                on = other in {-1: (), 3: (0, 1), 4: (0, 2), 5: (1, 2)}.get(ch, (ch,))
                col[:, other] = np.maximum(col[:, other], m) if on else col[:, other] * (1 - m)
        occ = 0
        for dist, w in ((0.05, 0.4), (0.12, 0.35), (0.25, 0.25)):
            occ = occ + w * np.clip(self.field(v + n * dist) / dist, 0, 1)
        col[:, 3] = occ
        return col

    def save(self, path, lo=(-1.1, -0.05, -0.9), hi=(1.1, 2.1, 0.9), step=0.0175):
        v, n, c, f = self.mesh(lo, hi, step)
        self.write(path, v, n, c, f)

    def write(self, path, v, n, c, f, uv=None, tangents=None):
        joints, weights = self.weights(v)
        names = [bn[0] for bn in self.bones]
        world = {bn[0]: np.array(bn[2]) for bn in self.bones}
        bind = np.tile(np.eye(4, dtype=np.float32), (len(names), 1, 1))
        for i, bn in enumerate(names):
            bind[i, 3, :3] = -world[bn]  # column-major storage
        blobs = [f.reshape(-1).tobytes(), v.tobytes(), n.tobytes(), c.tobytes(), joints.tobytes(), weights.tobytes(), bind.tobytes()]
        if uv is not None:
            blobs += [uv.astype(np.float32).tobytes(), tangents.astype(np.float32).tobytes()]
        views, off = [], 0
        for i, b in enumerate(blobs):
            view = {"buffer": 0, "byteOffset": off, "byteLength": len(b)}
            if i != 6:
                view["target"] = 34963 if i == 0 else 34962
            views.append(view)
            off += len(b)
        first = 2  # node 0 = whole character, 1 = mesh, then bones, then markers
        nodes = [{"name": self.name, "children": [1]}, {"name": "body", "mesh": 0, "skin": 0}]
        for bn, parent, at in self.bones:
            local = world[bn] - (world[parent] if parent else 0)
            nodes.append({"name": bn, "translation": [float(x) for x in local]})
            owner = nodes[first + names.index(parent)] if parent else nodes[0]
            owner.setdefault("children", []).append(len(nodes) - 1)
        for name, pos, scale, yaw, pitch, bone in self.markers:
            y, x = math.radians(yaw) / 2, math.radians(pitch) / 2
            q = [math.cos(y) * math.sin(x), math.sin(y) * math.cos(x), -math.sin(y) * math.sin(x), math.cos(y) * math.cos(x)]
            sc = list(scale) if hasattr(scale, "__len__") else [scale] * 3
            local = np.array(pos, dtype=float) - world[bone]
            nodes.append({"name": name, "translation": [float(a) for a in local], "rotation": q, "scale": [float(a) for a in sc]})
            nodes[first + names.index(bone)].setdefault("children", []).append(len(nodes) - 1)
        acc = lambda view, ct, count, kind, **kw: {"bufferView": view, "componentType": ct, "count": count, "type": kind, **kw}
        gltf = {
            "asset": {"version": "2.0", "generator": "tools/characters/clay.py"},
            "scene": 0, "scenes": [{"nodes": [0]}], "nodes": nodes,
            "skins": [{"joints": list(range(first, first + len(names))), "inverseBindMatrices": 6, "skeleton": first}],
            "meshes": [{"name": self.name, "primitives": [{"attributes": {"POSITION": 1, "NORMAL": 2, "COLOR_0": 3, "JOINTS_0": 4, "WEIGHTS_0": 5}, "indices": 0, "material": 0}]}],
            "materials": [{"name": "skin"}],
            "accessors": [
                acc(0, 5125, int(f.size), "SCALAR"),
                acc(1, 5126, len(v), "VEC3", min=v.min(0).tolist(), max=v.max(0).tolist()),
                acc(2, 5126, len(v), "VEC3"), acc(3, 5126, len(v), "VEC4"),
                acc(4, 5121, len(v), "VEC4"), acc(5, 5126, len(v), "VEC4"),
                acc(6, 5126, len(names), "MAT4")],
            "bufferViews": views, "buffers": [{"byteLength": off}]}
        if uv is not None:
            gltf["accessors"] += [acc(7, 5126, len(v), "VEC2"), acc(8, 5126, len(v), "VEC4")]
            gltf["meshes"][0]["primitives"][0]["attributes"].update(TEXCOORD_0=7, TANGENT=8)
        js = json.dumps(gltf).encode(); js += b" " * (-len(js) % 4)
        data = b"".join(blobs)
        with open(path, "wb") as fh:  # binary glTF
            fh.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(data)))
            fh.write(struct.pack("<II", len(js), 0x4E4F534A) + js)
            fh.write(struct.pack("<II", len(data), 0x004E4942) + data)
        print(f"{self.name}: {len(v)} vertices, {len(f)} triangles -> {path}")
