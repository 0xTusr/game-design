"""The studio: models with real layers, made in Blender by script, and their pictures baked from a finer copy.

Every part is built twice by the same function: `q` = 1 is the light mesh the game draws, `q` = 4 the fine one. The fine one also carries what
never gets into the game as triangles (stitches, teeth of a zip, veins). Both are pulled apart, so no part prints onto its neighbour, and
colour, bumps (OpenGL way, +Y) and roughness are baked from fine to light through a cage. The soft shade comes last, from the whole thing put together.

Out come NAME.glb and three pictures: NAME_color, NAME_normal, NAME_orm (red = shade, green = roughness, blue = what it is made of:
0 plain, a quarter = leaf (light shines through), half = cloth, full = metal). UV = the place on those pictures, UV2 = metres along the surface, for the weave and the grain that repeat.

Blender counts z up and looks at the front from -y; the exporter turns that into Godot's y up, front to +z. Metres everywhere.
"""
import math, os, sys, time
import bpy, bmesh
import numpy as np
from mathutils import Matrix, Vector, noise as mnoise

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", "..", "game", "assets"))
CORES = 10       # of the 32: this PC is never worked hard
FINE = 4
PLAIN, LEAF, CLOTH, METAL = 0.0, 0.25, 0.5, 1.0


# ---- shapes ------------------------------------------------------------------------------------------------------------

class Mesh:
    """Points, faces and for every corner of a face its place in metres on the surface."""
    def __init__(self, v, f, uv, tag=0):
        self.v = np.asarray(v, float).reshape(-1, 3)
        self.f = f
        self.uv = uv
        self.smart = False

    def move(self, x=0, y=0, z=0):
        self.v = self.v + np.array([x, y, z], float); return self

    def scale(self, x, y=None, z=None):
        y, z = (x if y is None else y), (x if z is None else z)
        self.v = self.v * np.array([x, y, z], float)
        if x * y * z < 0:
            self.f = [f[::-1] for f in self.f]; self.uv = [u[::-1] for u in self.uv]
        return self

    def turn(self, x=0, y=0, z=0):
        m = np.array(Matrix.Rotation(math.radians(z), 3, "Z") @ Matrix.Rotation(math.radians(y), 3, "Y") @ Matrix.Rotation(math.radians(x), 3, "X"))
        self.v = self.v @ m.T; return self

    def bend(self, how):
        """how(points) gives new points."""
        self.v = np.asarray(how(self.v.copy()), float); return self

    def __add__(self, o):
        n = len(self.v)
        m = Mesh(np.concatenate([self.v, o.v]), self.f + [tuple(i + n for i in f) for f in o.f], self.uv + o.uv)
        m.smart = self.smart or o.smart
        return m


def join(meshes):
    out = meshes[0]
    v, f, uv, n = [], [], [], 0
    for m in meshes:
        v.append(m.v); f += [tuple(i + n for i in q) for q in m.f]; uv += m.uv; n += len(m.v)
    j = Mesh(np.concatenate(v), f, uv); j.smart = any(m.smart for m in meshes)
    return j


def sheet(fn, nu, nv, wide=1.0, high=1.0, loop=False):
    """A surface: fn(u, v) with arrays 0..1 gives x, y, z. `loop` closes it in u. Seen from the side where u goes right and v up."""
    us, vs = np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1)
    U, V = np.meshgrid(us, vs, indexing="ij")
    p = np.stack(fn(U, V), -1).astype(float)
    # metres along the surface, measured on the middle lines
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=-1).mean(1))])
    up = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=1), axis=-1).mean(0))])
    cols = nu if loop else nu + 1
    idx = lambda i, j: (i % cols) * (nv + 1) + j
    f, uv = [], []
    for i in range(nu):
        for j in range(nv):
            f.append((idx(i, j), idx(i + 1, j), idx(i + 1, j + 1), idx(i, j + 1)))
            uv.append(((along[i], up[j]), (along[i + 1], up[j]), (along[i + 1], up[j + 1]), (along[i], up[j + 1])))
    return Mesh(p[:cols].reshape(-1, 3), f, uv)


def lathe(profile, sides, turn=360.0, wave=None):
    """Turns a line of (radius, height) round z. `wave(angle, height)` stretches the radius."""
    pr = np.array(profile, float)
    n = len(pr) - 1

    def fn(u, v):
        t = v * n
        i = np.minimum(t.astype(int), n - 1); k = t - i
        r = pr[i, 0] * (1 - k) + pr[i + 1, 0] * k
        z = pr[i, 1] * (1 - k) + pr[i + 1, 1] * k
        a = np.radians(turn) * u - math.pi / 2
        if wave is not None:
            r = r * wave(a, z)
        return r * np.cos(a), r * np.sin(a), z
    m = sheet(fn, sides, n, loop=turn >= 360.0)
    return clean(m)


def smooth_line(points, steps):
    """A soft line (Catmull-Rom) through points."""
    p = [np.array(q, float) for q in points]
    e = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for s in range(len(p) - 1):
        a, b, c, d = e[s:s + 4]
        for i in range(steps):
            t = i / steps
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-1])
    return np.array(out)


def frames(line, up=(0, 0, 1), closed=False):
    """Along a line: which way it goes, and two directions across, without twisting."""
    t = np.gradient(line, axis=0) if not closed else (np.roll(line, -1, 0) - np.roll(line, 1, 0))
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    u = np.array(up, float)
    if abs(t[0] @ u) > 0.95:
        u = np.array([1.0, 0, 0]) if abs(t[0][0]) < 0.9 else np.array([0, 1.0, 0])
    a = np.zeros_like(t); x = np.cross(u, t[0]); x /= np.linalg.norm(x); a[0] = x
    for i in range(1, len(t)):
        x = a[i - 1] - t[i] * (a[i - 1] @ t[i]); a[i] = x / max(np.linalg.norm(x), 1e-9)
    return t, a, np.cross(t, a)


def tube(points, radius, sides=10, steps=6, caps=True, shape=None, closed=False, up=(0, 0, 1), soft=True):
    """A rope, bar or cable. `radius`: one number or one per point. `shape`: list of (across, up) instead of a circle, times the radius."""
    line = smooth_line(list(points) + ([points[0]] if closed else []), steps) if soft and len(points) > 2 else np.array(points, float)
    n = len(line)
    r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(radius)), radius) if hasattr(radius, "__len__") else np.full(n, float(radius))
    if closed:
        line = line[:-1]; r = r[:-1]; n -= 1
    t, a, b = frames(line, up, closed)
    if shape is None:
        shape = [(math.cos(TAU * k / sides), math.sin(TAU * k / sides)) for k in range(sides)]
    s = np.array(shape, float); k = len(s)
    if caps and not closed:  # a round end: two shrinking rings
        for end in (0, 1):
            i = 0 if end == 0 else -1
            way = -t[i] if end == 0 else t[i]
            ring = [(line[i] + way * r[i] * 0.55, r[i] * 0.80), (line[i] + way * r[i] * 0.85, r[i] * 0.42)]
            for q, rr in ring:
                if end == 0:
                    line = np.vstack([q, line]); r = np.concatenate([[rr], r]); t = np.vstack([t[:1], t]); a = np.vstack([a[:1], a]); b = np.vstack([b[:1], b])
                else:
                    line = np.vstack([line, q]); r = np.concatenate([r, [rr]]); t = np.vstack([t, t[-1:]]); a = np.vstack([a, a[-1:]]); b = np.vstack([b, b[-1:]])
        n = len(line)
    v = (line[:, None] + r[:, None, None] * (s[None, :, 0, None] * a[:, None] + s[None, :, 1, None] * b[:, None])).reshape(-1, 3)
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    if closed: along = np.append(along, along[-1] + np.linalg.norm(line[0] - line[-1]))
    girth = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([s, s[:1]]), axis=0), axis=1))]) * float(np.median(r))
    f, uv = [], []
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for q in range(k):
            w = (q + 1) % k
            f.append((i * k + q, i * k + w, j * k + w, j * k + q))
            uv.append(((girth[q], along[i]), (girth[q + 1], along[i]), (girth[q + 1], along[i + 1]), (girth[q], along[i + 1])))
    if caps and not closed:
        for i, way in ((0, -1), (n - 1, 1)):
            ring = tuple(i * k + q for q in range(k))
            f.append(ring[::-1] if way < 0 else ring)
            c = [(s[q, 0] * r[i], s[q, 1] * r[i]) for q in range(k)]
            uv.append(tuple(c[::-1] if way < 0 else c))
    return clean(Mesh(v, f, uv))


TAU = math.tau


def clean(m):
    """Corners that lie on one point (the tip of a cone) become one, and faces without a surface go."""
    key = np.round(m.v * 1e5).astype(np.int64)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    back = back.reshape(-1)
    f, uv = [], []
    for face, c in zip(m.f, m.uv):
        g, cc = [], []
        for i, x in zip(face, c):
            j = int(back[i])
            if j not in g:
                g.append(j); cc.append(x)
        if len(g) > 2:
            f.append(tuple(g)); uv.append(tuple(cc))
    out = Mesh(m.v[first], f, uv); out.smart = m.smart
    return out


def from_bm(bm, smart=True):
    bm.verts.index_update(); bm.verts.ensure_lookup_table()
    v = [tuple(x.co) for x in bm.verts]
    f = [tuple(x.index for x in q.verts) for q in bm.faces]
    uv = []
    for q in bm.faces:  # as if painted on from the side it looks to
        n = q.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        uv.append(tuple({0: (p.co.y, p.co.z), 1: (p.co.x, p.co.z), 2: (p.co.x, p.co.y)}[ax] for p in q.verts))
    m = Mesh(v, f, uv); m.smart = smart
    bm.free()
    return m


def box(size, at=(0, 0, 0), soft=0.02, q=1, cut=1):
    """A block with bevelled edges. Its middle is at `at`."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    if cut > 1:
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cut - 1, use_grid_fill=True)
    edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.link_faces[0].normal.dot(e.link_faces[1].normal) < 0.5]
    bmesh.ops.bevel(bm, geom=edges, offset=min(soft, min(size) * 0.45), segments=2 if q == 1 else 6, profile=0.5, affect="EDGES", clamp_overlap=True)
    return from_bm(bm).move(*at)


def plate(outline, thick, soft=0.02, q=1, holes=(), z=False):
    """A flat shape cut out of a board: outline = list of (x, z), thickness along y, with bevelled rims."""
    bm = bmesh.new()
    rings = [outline] + list(holes)
    edges = []
    for ring in rings:
        vs = [bm.verts.new((p[0], 0, p[1])) for p in ring]
        edges += [bm.edges.new((vs[i], vs[(i + 1) % len(vs)])) for i in range(len(vs))]
    got = bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=edges)
    faces = [g for g in got["geom"] if isinstance(g, bmesh.types.BMFace)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    if faces and faces[0].normal.y > 0:
        bmesh.ops.reverse_faces(bm, faces=faces)
    out = bmesh.ops.extrude_face_region(bm, geom=faces, use_keep_orig=True)
    moved = [g for g in out["geom"] if isinstance(g, bmesh.types.BMVert)]
    for v in moved: v.co.y += 0  # the copy is the front
    front = set(moved)
    for v in bm.verts:
        v.co.y = -thick / 2 if v in front else thick / 2
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.link_faces[0].normal.dot(e.link_faces[1].normal) < 0.35 and abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-6]
    if soft > 0:
        bmesh.ops.bevel(bm, geom=sharp, offset=min(soft, thick * 0.45), segments=2 if q == 1 else 5, profile=0.5, affect="EDGES", clamp_overlap=True)
    return from_bm(bm)


def wrap(profile, wide, deep, q=1, closed=False):
    """A moulding that runs round a box: `profile` = list of (how far out, height), with mitred corners. Negative = inwards (the bead inside a door frame)."""
    pr = [np.array(p, float) for p in profile]
    loops = []
    for out, z in pr:
        w, d = wide / 2 + out, deep / 2 + out
        loops.append([(-w, -d, z), (w, -d, z), (w, d, z), (-w, d, z)])
    v = np.array(loops).reshape(-1, 3); f, uv = [], []
    side = [wide, deep, wide, deep]; up = np.concatenate([[0], np.cumsum([np.linalg.norm(pr[i + 1] - pr[i]) for i in range(len(pr) - 1)])])
    for i in range(len(pr) - 1):
        for k in range(4):
            j = (k + 1) % 4
            f.append((i * 4 + k, i * 4 + j, i * 4 + 4 + j, i * 4 + 4 + k))
            a = side[k] / 2
            uv.append(((up[i], -a), (up[i], a), (up[i + 1], a), (up[i + 1], -a)))
    if closed:
        f.append((3, 2, 1, 0)); uv.append(tuple((x, y) for x, y, _ in (loops[0][3], loops[0][2], loops[0][1], loops[0][0])))
        n = (len(pr) - 1) * 4
        f.append((n, n + 1, n + 2, n + 3)); uv.append(tuple((x, y) for x, y, _ in loops[-1]))
    m = Mesh(v, f, uv); m.smart = True
    return m


def skin(fn, area, thick=.02, nu=8, nv=6, soft=.10, sink=.01, q=1, fine=6, puff=0.0):
    """A patch that lies on a surface `fn(u, v)` (arrays in, x y z out): a flap, a cap, a strap. `area(a, b)`: 0..1 across the patch to (u, v) on the surface.
    Its rim goes down into the surface, so nothing floats. `puff`: how much higher the middle is."""
    n, m_ = (nu, nv) if q == 1 else (nu * fine, nv * fine)
    edge = [-1e-4, 0.0] if q == 1 else [-1e-4, 0.0, soft * .15, soft * .45]
    def knots(k):
        inner = np.linspace(0, 1, k + 1)
        if q == 1: return np.concatenate([[-1.0], inner, [2.0]])
        return np.concatenate([[-1.0], np.unique(np.concatenate([inner, [soft * .12, soft * .4, 1 - soft * .4, 1 - soft * .12]])), [2.0]])
    ka, kb = knots(n), knots(m_)
    A, B = np.meshgrid(ka, kb, indexing="ij"); out = (A < 0) | (A > 1) | (B < 0) | (B > 1)
    a, b = np.clip(A, 0, 1), np.clip(B, 0, 1)
    u, v = area(a.ravel(), b.ravel()); h = 1e-3
    P = lambda uu, vv: np.stack([np.broadcast_to(c, uu.shape) for c in fn(uu, vv)], -1).astype(float)
    p = P(u, v); du = P(u + h, v) - P(u - h, v); dv = P(u, v + h) - P(u, v - h)
    nn = np.cross(du, dv); nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-12)
    d = np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b)).ravel()
    rise = thick * (1 if q == 1 else np.sqrt(np.clip(1 - (1 - np.clip(d / soft, 0, 1)) ** 2, 0, 1)) * .55 + .45) + puff * (16 * a * (1 - a) * b * (1 - b)).ravel()
    p = p + nn * np.where(out.ravel(), -sink, rise)[:, None]
    na, nb = len(ka), len(kb); g = lambda i, j: i * nb + j
    q3 = p.reshape(na, nb, 3)
    lu = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q3, axis=0), axis=2).mean(1))]); lv = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q3, axis=1), axis=2).mean(0))])
    f, uv = [], []
    for i in range(na - 1):
        for j in range(nb - 1):
            f.append((g(i, j), g(i + 1, j), g(i + 1, j + 1), g(i, j + 1)))
            uv.append(((lu[i], lv[j]), (lu[i + 1], lv[j]), (lu[i + 1], lv[j + 1]), (lu[i], lv[j + 1])))
    return clean(Mesh(p, f, uv))


def on(fn, u, v, high=0.0):
    """Points on a surface, `high` metres above it: for seams, laces and zippers."""
    u, v = np.asarray(u, float), np.asarray(v, float); h = 1e-3
    P = lambda uu, vv: np.stack([np.broadcast_to(c, uu.shape) for c in fn(uu, vv)], -1).astype(float)
    nn = np.cross(P(u + h, v) - P(u - h, v), P(u, v + h) - P(u, v - h)); nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-12)
    return P(u, v) + nn * high


def soft_line(points, q, low=1, high=4):
    """A profile that is an angular line on the light mesh and a round one on the fine one."""
    return [(p[0], p[2]) for p in smooth_line([(a, 0, b) for a, b in points], low if q == 1 else high)]


def ball(radius, at=(0, 0, 0), sides=16, q=1):
    r = radius if hasattr(radius, "__len__") else (radius,) * 3
    rows = sides * q // 2
    m = lathe([(math.sin(math.pi * i / rows), -math.cos(math.pi * i / rows)) for i in range(rows + 1)], sides * q)
    return m.scale(*r).move(*at)


def ring(big, small, sides=20, thin=8, q=1):
    """A torus lying in x z, looked at from the front."""
    pts = [(big * math.cos(TAU * i / (sides * q)), 0, big * math.sin(TAU * i / (sides * q))) for i in range(sides * q)]
    return tube(pts, small, thin * (2 if q > 1 else 1), 1, closed=True, soft=False, up=(0, 1, 0))


def rounded(wide, high, radius, steps=4, at=(0, 0)):
    """The outline of a rounded rectangle, for plate()."""
    out = []
    for cx, cy, a in ((wide / 2 - radius, high / 2 - radius, 0), (-wide / 2 + radius, high / 2 - radius, 90), (-wide / 2 + radius, -high / 2 + radius, 180), (wide / 2 - radius, -high / 2 + radius, 270)):
        for i in range(steps + 1):
            t = math.radians(a + 90 * i / steps)
            out.append((at[0] + cx + radius * math.cos(t), at[1] + cy + radius * math.sin(t)))
    return out


def lump(p, size=1.0, seed=0.0):
    """Smooth noise from -1 to 1 for many points at once."""
    p = np.asarray(p, float) / size
    return np.array([mnoise.noise(Vector((x + seed * 17.3, y - seed * 5.1, z + seed * 3.7))) for x, y, z in p.reshape(-1, 3)]).reshape(p.shape[:-1])


def outward(m):
    """Turns a closed shape inside out if it faces the wrong way."""
    tri = [(f[0], f[i], f[i + 1]) for f in m.f for i in range(1, len(f) - 1)]; a, b, c = (m.v[[t[k] for t in tri]] for k in range(3)); mid = m.v.mean(0)
    if (np.cross(b - a, c - a) * (a - mid)).sum() < 0:
        m.f = [tuple(f[::-1]) for f in m.f]; m.uv = [tuple(u[::-1]) for u in m.uv]
    return m


def noise2(u, v, seed=0.0):
    shape = np.shape(u)
    return np.array([mnoise.noise(Vector((float(a) + seed * 13.7, float(b) - seed * 7.9, seed))) for a, b in zip(np.ravel(u), np.ravel(v))]).reshape(shape)


def stitches(line, long=0.05, gap=0.035, radius=0.008, out=None):
    """Thread along a line: many little grains. For the fine mesh only."""
    line = np.asarray(line, float)
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    many = int(way[-1] / (long + gap)); parts = []
    at = lambda d: np.array([np.interp(d, way, line[:, k]) for k in range(3)])
    for i in range(many):
        d = (i + 0.5) * way[-1] / many
        parts.append(tube([at(d - long / 2), at(d + long / 2)], radius, 6, 1))
    return join(parts) if parts else None


# ---- what things are made of -------------------------------------------------------------------------------------------

def rgb(h):
    """#rrggbb to the straight numbers of light."""
    h = h.lstrip("#"); c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]


class Stuff:
    """What the fine mesh is painted with. `bump`: list of (kind, size in metres, height in metres), see _bump."""
    def __init__(self, color, rough=0.6, kind=PLAIN, second=None, blotch=0.3, spread=0.35, edge=0.18, dirt=0.45, near=0.05, bump=(), vary=0.10, paint=None):
        self.__dict__.update(color=color, rough=rough, kind=kind, second=second, blotch=blotch, spread=spread, edge=edge, dirt=dirt, near=near, bump=bump, vary=vary, paint=paint)
        self.mat = None

    def build(self, name):
        if self.mat is not None:
            return self.mat
        m = bpy.data.materials.new(name); m.use_nodes = True
        nt = m.node_tree; nt.nodes.clear(); N = nt.nodes.new; L = nt.links.new

        def math_(op, a, b=0.0, c=None, clamp=False):
            n = N("ShaderNodeMath"); n.operation = op; n.use_clamp = clamp
            for i, x in enumerate((a, b, c)):
                if x is None: continue
                if hasattr(x, "links"): L(x, n.inputs[i])
                else: n.inputs[i].default_value = x
            return n.outputs[0]

        def mix(f, a, b, how="MIX"):
            n = N("ShaderNodeMix"); n.data_type = "RGBA"; n.blend_type = how
            for i, x in ((0, f), (6, a), (7, b)):
                if hasattr(x, "links"): L(x, n.inputs[i])
                else: n.inputs[i].default_value = x if i == 0 else (*x[:3], 1)
            return n.outputs[2]

        geo = N("ShaderNodeNewGeometry").outputs["Position"]
        meter = N("ShaderNodeUVMap"); meter.uv_map = "metres"; meter = meter.outputs[0]

        def noisy(size, detail=2.0, where=None, stretch=None, warp=0.0):
            n = N("ShaderNodeTexNoise"); n.inputs["Scale"].default_value = 1.0 / size; n.inputs["Detail"].default_value = detail
            n.inputs["Distortion"].default_value = warp
            src = where or geo
            if stretch:
                mp = N("ShaderNodeMapping"); mp.inputs["Scale"].default_value = (*stretch, 1.0)[:3]; L(src, mp.inputs[0]); src = mp.outputs[0]
            L(src, n.inputs["Vector"]); return n.outputs[0]

        self.tools = dict(nt=nt, N=N, L=L, math=math_, mix=mix, noisy=noisy, geo=geo, meter=meter)
        base = rgb(self.color); two = rgb(self.second) if self.second else [c * 0.72 for c in base]
        spots = noisy(self.spread, 3.0)
        col = mix(math_("MULTIPLY", math_("SUBTRACT", spots, 0.42, clamp=True), self.blotch * 3.0, clamp=True), base, two)
        if self.paint: col = self.paint(self.tools, col)
        # Light on the edges, as if handled a thousand times; darker and fuller in the creases.
        out = N("ShaderNodeAmbientOcclusion"); out.samples = 8; out.inputs["Distance"].default_value = self.near; out.only_local = True
        inn = N("ShaderNodeAmbientOcclusion"); inn.samples = 8; inn.inside = True; inn.inputs["Distance"].default_value = self.near * 0.6; inn.only_local = True
        crease = math_("SUBTRACT", 1.0, out.outputs["AO"], clamp=True)
        ridge = math_("MULTIPLY", math_("SUBTRACT", 1.0, inn.outputs["AO"], clamp=True), self.edge * 1.8, clamp=True)
        lighter = [min(1.0, c * 0.55 + 0.45) for c in base]
        col = mix(ridge, col, lighter)
        deep = [c ** 1.25 * k for c, k in zip(base, (0.42, 0.30, 0.46))]
        col = mix(math_("MULTIPLY", crease, self.dirt * 1.6, clamp=True), col, deep)
        rough = math_("ADD", self.rough, math_("MULTIPLY", math_("SUBTRACT", noisy(0.12, 3.0), 0.5), self.vary * 2.0), clamp=True)
        rough = math_("ADD", rough, math_("MULTIPLY", crease, 0.12), clamp=True)
        orm = N("ShaderNodeCombineColor")
        L(math_("SUBTRACT", 1.0, math_("MULTIPLY", crease, 0.8)), orm.inputs[0]); L(rough, orm.inputs[1]); orm.inputs[2].default_value = self.kind
        normal = None
        for kind, size, high in self.bump:
            h = _bump(self.tools, kind, size)
            b = N("ShaderNodeBump"); b.inputs["Distance"].default_value = high; b.inputs["Strength"].default_value = 1.0
            L(h, b.inputs["Height"])
            if normal is not None: L(normal, b.inputs["Normal"])
            normal = b.outputs[0]
        skin = N("ShaderNodeBsdfDiffuse")
        if normal is not None: L(normal, skin.inputs["Normal"])
        glow = N("ShaderNodeEmission")
        self.ends = {"color": (col, glow), "orm": (orm.outputs[0], glow), "normal": (None, skin)}
        self.out = N("ShaderNodeOutputMaterial"); self.nt = nt; self.mat = m
        return m

    def show(self, what):
        socket, shader = self.ends[what]
        if socket is not None: self.nt.links.new(socket, shader.inputs[0])
        self.nt.links.new(shader.outputs[0], self.out.inputs[0])


def _bump(t, kind, size):
    m, noisy = t["math"], t["noisy"]
    if kind == "noise": return noisy(size, 3.0)
    if kind == "fine": return noisy(size, 5.0)
    if kind == "wrinkle":  # long soft folds
        return m("ABSOLUTE", m("SUBTRACT", noisy(size, 2.0, t["meter"], (1.0, 0.35), 0.6), 0.5))
    if kind == "grain":    # wood: long lines along v
        return noisy(size, 4.0, t["meter"], (1.0, 0.07), 0.4)
    if kind == "grain_u":
        return noisy(size, 4.0, t["meter"], (0.07, 1.0), 0.4)
    if kind == "brushed":
        return noisy(size, 2.0, t["meter"], (0.04, 1.0))
    if kind == "ribs":     # knitting, corduroy: fine lines side by side along v, each a row of little loops
        sep = t["N"]("ShaderNodeSeparateXYZ"); t["L"](t["meter"], sep.inputs[0])
        row = m("SINE", m("MULTIPLY", sep.outputs[0], TAU / size)); loop = m("SINE", m("MULTIPLY", sep.outputs[1], TAU / size * 1.3))
        return m("ADD", m("MULTIPLY", row, .40), m("MULTIPLY", loop, .14))
    raise ValueError(kind)


# ---- putting it together -----------------------------------------------------------------------------------------------

class Asset:
    def __init__(self, name, folder="studio"):
        self.name, self.folder, self.parts = name, folder, []
        self.floor = False
        self.piece, self.loose = name, []

    def begin(self, piece):
        """From here on the parts belong to a model of their own (a .glb called `piece`). They all share the same three pictures."""
        self.piece = piece; return self

    def bare(self, piece, mesh):
        """A model without a place on the pictures: glass. UV = its own x and z."""
        self.loose.append((piece, mesh))

    def part(self, make, stuff, extra=None, sharp=50.0, seen=1.0):
        """make(q) builds it at quality 1 and at FINE. `extra(q)`: list of (Mesh, Stuff) only on the fine one. `seen`: less than 1 for what hardly shows."""
        self.parts.append(dict(make=make, stuff=stuff, extra=extra, sharp=sharp, seen=seen, piece=self.piece)); return self

    def _object(self, name, m, stuffs, sharp):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(p) for p in m.v], [], m.f)
        for layer in ("place", "metres"):
            uv = me.uv_layers.new(name=layer)
            flat = np.array([c for face in m.uv for c in face], np.float32)
            uv.data.foreach_set("uv", flat.reshape(-1))
        me.validate(clean_customdata=False)
        bm = bmesh.new(); bm.from_mesh(me)
        for f in bm.faces: f.smooth = True
        lim = math.radians(sharp)
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > lim: e.smooth = False
        bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
        for s in stuffs: me.materials.append(s)
        return ob

    def build(self, size=1024, margin=8, samples=12, cage=0.03, reach=0.09, keep=False):
        began = time.time()
        bpy.ops.wm.read_factory_settings(use_empty=True)
        sc = bpy.context.scene
        sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"
        sc.render.threads_mode = "FIXED"; sc.render.threads = CORES
        lows, highs, stuffs, shift, owner = [], [], [], [], []
        pieces = list(dict.fromkeys(p["piece"] for p in self.parts))
        blank = bpy.data.materials.new("light"); blank.use_nodes = True
        wide = 0.0
        for i, p in enumerate(self.parts):
            low = p["make"](1); fine = p["make"](FINE)
            away = np.array([wide - low.v[:, 0].min(), 0.0, 0.0]); wide += float(np.ptp(low.v[:, 0])) + 1.0
            low_ob = self._object(f"low{i}", low.move(*away), [blank], p["sharp"])
            low_ob["seen"] = p["seen"]; low_ob["smart"] = low.smart
            k = pieces.index(p["piece"]); lows.append(low_ob); count = len(low_ob.data.vertices)
            shift += [away + np.array([0, -k * 6.0, 0])] * count; owner += [k] * count  # every model by itself while the shade is made
            for k, (m, s) in enumerate([(fine, p["stuff"])] + [e for e in (p["extra"](FINE) if p["extra"] else []) if e[0] is not None]):
                s.mat = s.mat if s in stuffs else None
                if s not in stuffs: stuffs.append(s)
                highs.append(self._object(f"high{i}_{k}", m.move(*away), [s.build(f"stuff{len(stuffs)}")], max(p["sharp"], 60.0)))
        # where everything lies on the pictures
        for ob in lows:
            self._only([ob])
            bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
            ob.data.uv_layers.active = ob.data.uv_layers["place"]
            if ob["smart"]:
                bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0, correct_aspect=False, scale_to_bounds=False)
            bpy.ops.object.mode_set(mode="OBJECT")
        self._only(lows); bpy.ops.object.join(); low = bpy.context.view_layer.objects.active; low.name = self.name
        mod = low.modifiers.new("tri", "TRIANGULATE"); mod.keep_custom_normals = True
        bpy.ops.object.modifier_apply(modifier="tri")
        low.data.uv_layers.active = low.data.uv_layers["place"]
        bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.select_all(action="SELECT")
        bpy.ops.uv.average_islands_scale()
        bpy.ops.uv.pack_islands(rotate=True, rotate_method="CARDINAL", scale=True, margin_method="FRACTION", margin=margin / size, shape_method="AABB" if len(low.data.polygons) > 30000 else "CONCAVE")
        bpy.ops.object.mode_set(mode="OBJECT")
        self._only(highs); bpy.ops.object.join(); high = bpy.context.view_layer.objects.active
        shots = {}
        for what in ("color", "orm", "normal"):
            for s in stuffs: s.show(what)
            shots[what] = self._bake(low, high, "NORMAL" if what == "normal" else "EMIT", size, samples if what != "normal" else 4, margin, cage, reach)
        bpy.data.objects.remove(high, do_unlink=True)
        co = np.empty(len(low.data.vertices) * 3, np.float32); low.data.vertices.foreach_get("co", co)
        low.data.vertices.foreach_set("co", (co.reshape(-1, 3) - np.array(shift, np.float32)).reshape(-1)); low.data.update()
        if self.floor:
            bpy.ops.mesh.primitive_plane_add(size=30.0, location=(0, 0, 0))
        world = bpy.data.worlds.new("w"); sc.world = world; world.light_settings.distance = 0.9
        shade = self._bake(low, None, "AO", size, 48, margin, 0, 0)
        fine = shots["orm"]; fine[..., 0] = np.clip(fine[..., 0] * (0.12 + 0.88 * shade[..., 0]), 0, 1)
        shots["orm"] = fine
        self._write(low, shots, size, began, pieces, np.array(owner))

    def _only(self, obs):
        for o in bpy.context.scene.objects: o.select_set(False)
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]

    def _bake(self, low, high, kind, size, samples, margin, cage, reach):
        img = bpy.data.images.new("shot", size, size, alpha=False, float_buffer=True, is_data=True)
        nt = low.data.materials[0].node_tree
        for n in [n for n in nt.nodes if n.type == "TEX_IMAGE"]: nt.nodes.remove(n)
        node = nt.nodes.new("ShaderNodeTexImage"); node.image = img; nt.nodes.active = node; node.select = True
        sc = bpy.context.scene; sc.cycles.samples = samples; sc.cycles.use_denoising = False
        self._only([low]); 
        if high: high.select_set(True)
        bpy.context.view_layer.objects.active = low
        how = dict(type=kind, margin=margin, margin_type="EXTEND", use_clear=True)
        if high: how.update(use_selected_to_active=True, cage_extrusion=cage, max_ray_distance=reach)
        if kind == "NORMAL": how.update(normal_space="TANGENT", normal_r="POS_X", normal_g="POS_Y", normal_b="POS_Z")
        bpy.ops.object.bake(**how)
        px = np.empty(size * size * 4, np.float32); img.pixels.foreach_get(px)
        bpy.data.images.remove(img)
        return px.reshape(size, size, 4)

    def _write(self, low, shots, size, began, pieces, owner):
        into = os.path.join(GAME, self.folder); os.makedirs(into, exist_ok=True)
        for what, px in shots.items():
            if what == "color":
                c = np.clip(px[..., :3], 0, 1); px[..., :3] = np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)
            px[..., 3] = 1.0
            save_png(os.path.join(into, f"{self.name}_{what}.png"), px)
        low.data.materials.clear(); low.data.materials.append(bpy.data.materials.new("studio"))
        for k, piece in enumerate(pieces):
            ob = low
            if len(pieces) > 1:
                ob = low.copy(); ob.data = low.data.copy(); ob.name = ob.data.name = piece; bpy.context.scene.collection.objects.link(ob)
                bm = bmesh.new(); bm.from_mesh(ob.data); bm.verts.ensure_lookup_table()
                bmesh.ops.delete(bm, geom=[v for v in bm.verts if owner[v.index] != k], context="VERTS")
                for v in bm.verts: v.co.y -= k * 6.0
                bm.to_mesh(ob.data); bm.free()
            self._export(ob, piece, into)
            print(f"STUDIO {piece}: {len(ob.data.polygons)} triangles, box {[round(x, 2) for x in ob.dimensions]}")
        for piece, m in self.loose:
            ob = self._object(piece, m, [bpy.data.materials.new("glass")], 60.0); self._export(ob, piece, into)
            print(f"STUDIO {piece}: {len(ob.data.polygons)} faces of glass")
        print(f"STUDIO {self.name}: {len(self.parts)} parts, {time.time() - began:.0f} s")

    def _export(self, ob, piece, into):
        self._only([ob])
        bpy.ops.export_scene.gltf(filepath=os.path.join(into, f"{piece}.glb"), export_format="GLB", use_selection=True, export_apply=True, export_tangents=True, export_normals=True,
            export_texcoords=True, export_materials="PLACEHOLDER", export_yup=True, export_animations=False, export_skins=False, export_morph=False)


def save_png(path, px):
    """Straight 8 bit, no colour changes. Blender keeps pictures upside down, which is just how PNG wants them back."""
    import zlib, struct
    a = (np.clip(px[::-1, :, :3], 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, _ = a.shape
    raw = np.concatenate([np.zeros((h, 1), np.uint8), a.reshape(h, -1)], 1)
    sub = raw.copy(); sub[:, 0] = 1
    sub[:, 4:] = raw[:, 4:] - raw[:, 1:-3]
    z = zlib.compress(sub.tobytes(), 9)
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", z) + chunk(b"IEND", b""))
