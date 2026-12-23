"""The toy box: every big prop in the maps, sculpted in code with the same clay as the aliens.

Run: python tools/props/toybox.py [name ...]   then re-import the Godot project.
Colours are painted straight onto the mesh (vertex colours), alpha is a baked soft shadow.
Units are game metres; an alien is about 1.4 m, so a building block is as tall as it is.
"""
import json, math, os, struct, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "characters"))
from clay import Clay, V, curve, ellipsoid, limb, rot, smin, smax  # noqa: E402

OUT = os.path.join(HERE, "..", "..", "game", "assets", "props")

RED, ORANGE, YELLOW, GREEN = "e2574c", "f08a4b", "f4c152", "7cc47f"
TEAL, BLUE, PURPLE, PINK = "4fb3a9", "5b9bd5", "9a7fd1", "ee92ab"
CREAM, WOOD, DARK, WHITE, GREY = "f6e7cf", "c98f5e", "4a3a55", "faf6ee", "a9b0bd"


def lin(hex_color):
    c = np.array([int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).astype(np.float32)


# ---- shapes (all return a distance function) -------------------------------------------

def box(center, half, r=0.06, turn=None):
    c, h = V(*center), V(*half) - r

    def f(p):
        q = p - c
        if turn is not None:
            q = q @ turn
        q = np.abs(q) - h
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
    return f


def can(center, radius, half, r=0.05, axis=1, top=None, turn=None):
    """A rounded cylinder along an axis; `top` gives a different radius at the far end."""
    c = V(*center); others = [i for i in range(3) if i != axis]
    far = radius if top is None else top
    lean = 1.0 / math.sqrt(1.0 + ((far - radius) / (2 * half)) ** 2)

    def f(p):
        q = p - c
        if turn is not None:
            q = q @ turn
        t = np.clip((q[..., axis] + half) / (2 * half), 0, 1)
        dr = (np.linalg.norm(q[..., others], axis=-1) - (radius + (far - radius) * t)) * lean + r
        dy = np.abs(q[..., axis]) - half + r
        return np.minimum(np.maximum(dr, dy), 0) + np.hypot(np.maximum(dr, 0), np.maximum(dy, 0)) - r
    return f


def ring(center, big, small, axis=1, turn=None):
    c = V(*center); others = [i for i in range(3) if i != axis]

    def f(p):
        q = p - c
        if turn is not None:
            q = q @ turn
        return np.hypot(np.linalg.norm(q[..., others], axis=-1) - big, q[..., axis]) - small
    return f


def star(center, size, half, r=0.05, points=5, inner=0.55, turn=None, axis=2):
    c = V(*center); u, w = [(1, 2), (0, 2), (0, 1)][axis]

    def f(p):
        q = p - c
        if turn is not None:
            q = q @ turn
        a = np.arctan2(q[..., u], q[..., w])
        step = 2 * math.pi / points
        a = np.abs((a + step / 2) % step - step / 2)
        l = np.hypot(q[..., u], q[..., w])
        x, y = l * np.cos(a), l * np.sin(a)
        ix, iy = size * inner * math.cos(step / 2), size * inner * math.sin(step / 2)
        nx, ny = iy, size - ix
        n = math.hypot(nx, ny)
        d = ((x - size) * nx + y * ny) / n + r
        dy = np.abs(q[..., axis]) - half + r
        return np.minimum(np.maximum(d, dy), 0) + np.hypot(np.maximum(d, 0), np.maximum(dy, 0)) - r
    return f


class Toy(Clay):
    """Clay whose shapes carry their own colour."""

    def __init__(self, name, lo, hi, step):
        super().__init__(name)
        self.lo, self.hi, self.step, self.dyes, self.coats = lo, hi, step, [], []

    def put(self, shape, color, blend=0.02):
        self.ops.append(("add", shape, blend)); self.dyes.append((shape, lin(color))); return self

    def coat(self, shape, color, soft=0.02):
        """Paint only: colour the surface wherever `shape` covers it."""
        self.coats.append((shape, lin(color), soft)); return self

    def bake(self):
        v, n, c, f = self.mesh(self.lo, self.hi, self.step)
        dist = np.stack([shape(v) for shape, _ in self.dyes], -1)
        w = np.exp(-(dist - dist.min(-1, keepdims=True)) / (self.step * 0.45))
        rgb = (w @ np.stack([color for _, color in self.dyes])) / w.sum(-1, keepdims=True)
        for shape, color, soft in self.coats:
            m = np.clip(0.5 - shape(v) / soft, 0, 1)[:, None]
            rgb = rgb * (1 - m) + color * m
        occ, reach = 0, max(self.hi[1] - self.lo[1], 1.0)
        for share, weight in ((0.03, 0.4), (0.08, 0.35), (0.16, 0.25)):
            d = reach * share
            occ = occ + weight * np.clip(self.field(v + n * d) / d, 0, 1)
        # The floor also blocks light.
        occ *= 0.72 + 0.28 * np.clip((v[:, 1] - self.lo[1]) / (reach * 0.22), 0, 1)
        color = np.concatenate([rgb, occ[:, None]], -1).astype(np.float32)
        write_glb(os.path.join(OUT, self.name + ".glb"), self.name, v, n, color, f)


def write_glb(path, name, v, n, c, f):
    blobs = [f.reshape(-1).tobytes(), v.tobytes(), n.tobytes(), c.tobytes()]
    views, off = [], 0
    for i, b in enumerate(blobs):
        views.append({"buffer": 0, "byteOffset": off, "byteLength": len(b), "target": 34963 if i == 0 else 34962}); off += len(b)
    gltf = {"asset": {"version": "2.0", "generator": "tools/props/toybox.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
            "nodes": [{"name": name, "mesh": 0}], "materials": [{"name": "toy"}],
            "meshes": [{"name": name, "primitives": [{"attributes": {"POSITION": 1, "NORMAL": 2, "COLOR_0": 3}, "indices": 0, "material": 0}]}],
            "accessors": [{"bufferView": 0, "componentType": 5125, "count": int(f.size), "type": "SCALAR"},
                          {"bufferView": 1, "componentType": 5126, "count": len(v), "type": "VEC3", "min": v.min(0).tolist(), "max": v.max(0).tolist()},
                          {"bufferView": 2, "componentType": 5126, "count": len(v), "type": "VEC3"},
                          {"bufferView": 3, "componentType": 5126, "count": len(v), "type": "VEC4"}],
            "bufferViews": views, "buffers": [{"byteLength": off}]}
    js = json.dumps(gltf).encode(); js += b" " * (-len(js) % 4)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + off) + struct.pack("<II", len(js), 0x4E4F534A) + js)
        fh.write(struct.pack("<II", off, 0x004E4942) + b"".join(blobs))
    print(f"{name}: {len(f)} triangles", flush=True)


# ---- the toys --------------------------------------------------------------------------

def _block(name, body, frame, sign):
    t = Toy(name, (-.85, -.05, -.85), (.85, 1.65, .85), .02)
    t.put(box((0, .8, 0), (.8, .8, .8), .13), frame)
    for axis in range(3):
        for side in (1, -1):
            c, h = [0, .8, 0], [.58, .58, .58]
            c[axis] += side * .82; h[axis] = .075
            t.cut(box(c, h, .05), .03)
            t.coat(box(c, [x + .015 for x in h], .05), body, .03)
            m = [0, .8, 0]; m[axis] += side * .75
            t.put(sign(m, axis), frame, .02)
    return t


def block_star(): return _block("block_star", CREAM, RED, lambda m, a: star(m, .46, .07, .04, axis=a))
def block_moon(): return _block("block_moon", CREAM, BLUE, lambda m, a: ring(m, .27, .075, a))
def block_dot(): return _block("block_dot", CREAM, YELLOW, lambda m, a: ellipsoid(m, [.09 if i == a else .34 for i in range(3)]))
def block_plus(): return _block("block_plus", CREAM, TEAL, lambda m, a: star(m, .46, .07, .05, points=4, inner=.42, axis=a))


def bunny():
    """Giant sitting plush with floppy ears, button eyes and a patched tummy. About 3.6 m tall."""
    t = Toy("bunny", (-1.75, -.05, -1.35), (1.75, 3.75, 1.75), .036)
    fur, inner = "cdb7e6", "f3c3cf"
    t.put(ellipsoid((0, 1.0, 0), (1.05, 1.05, .92)), fur)
    t.put(ellipsoid((0, 2.35, .08), (.95, .82, .82)), fur, .16)
    for s in (1, -1):
        t.put(limb((s * .75, .38, .35), (s * .95, .34, 1.15), .40, .36), fur, .12)
        t.put(ellipsoid((s * .97, .42, 1.42), (.36, .42, .20)), fur, .08)
        t.put(limb((s * .88, 1.55, .15), (s * 1.18, .95, .55), .27, .30), fur, .12)
        t.put(curve([(s * .42, 3.0, 0), (s * .72, 3.45, -.05), (s * 1.15, 3.2, .05), (s * 1.38, 2.55, .15)], [.22, .27, .30, .27]), fur, .1)
        t.coat(curve([(s * .50, 3.05, .30), (s * .80, 3.40, .30), (s * 1.18, 3.12, .38), (s * 1.38, 2.6, .46)], [.08, .17, .20, .15]), inner, .05)
        t.coat(ellipsoid((s * .97, .42, 1.62), (.22, .27, .12)), inner, .05)
        t.put(can((s * .36, 2.48, .84), .125, .05, .03, axis=2, turn=rot(yaw=s * 14)), DARK)
        t.coat(ellipsoid((s * .60, 2.15, .75), (.17, .11, .2)), inner, .12)
    t.put(ellipsoid((0, 2.14, .80), (.30, .22, .20)), "efe4f7", .05)
    t.put(ellipsoid((0, 2.27, .98), (.11, .075, .07)), "e07f98")
    t.coat(ellipsoid((0, 1.02, .85), (.62, .66, .35)), "efe4f7", .05)
    t.put(box((.32, 1.22, .885), (.20, .20, .045), .04, rot(roll=14, pitch=-10, yaw=18)), YELLOW)
    t.put(ellipsoid((0, .62, -.98), (.32, .32, .28)), "efe4f7", .05)
    return t


def rocket():
    t = Toy("rocket", (-1.35, -.05, -1.35), (1.35, 3.85, 1.35), .034)
    body = lambda p: np.linalg.norm(p[..., [0, 2]], axis=-1) - .78 * np.sqrt(np.clip(1 - np.abs((p[..., 1] - 1.75) / 2.02) ** 2.2, .0004, 1))
    hull = lambda p: np.maximum(body(p) * .8, .62 - p[..., 1])
    t.put(hull, CREAM)
    t.coat(lambda p: 2.75 - p[..., 1], RED, .03)
    t.coat(lambda p: np.abs(p[..., 1] - 1.02) - .12, BLUE, .03)
    t.put(ring((0, 2.0, .70), .33, .085, 2, rot(pitch=-4)), YELLOW)
    t.put(ellipsoid((0, 2.0, .66), (.29, .29, .10)), "7fd0ea")
    for a in (0, 120, 240):
        r = rot(yaw=a + 60)
        pts = [tuple(r @ V(*p)) for p in ((0, 1.25, .62), (0, .75, 1.0), (0, .12, 1.12))]
        t.put(curve(pts, [.12, .15, .12]), RED, .10)
    t.put(can((0, .46, 0), .34, .2, .06, top=.46), GREY, .02)
    t.put(ellipsoid((0, 3.72, 0), (.10, .10, .10)), YELLOW)
    return t


def crayon():
    """Lies along X, 3.2 m long."""
    t = Toy("crayon", (-1.75, -.05, -.4), (1.75, .75, .4), .018)
    t.put(can((-.25, .33, 0), .32, 1.2, .05, axis=0), ORANGE)
    t.put(can((1.18, .33, 0), .27, .28, .05, axis=0, top=.10), ORANGE, .05)
    t.put(can((-.28, .33, 0), .335, .95, .03, axis=0), CREAM, .008)
    for x in (-1.05, .49):
        t.coat(can((x, .33, 0), .40, .055, .01, axis=0), DARK, .015)
    t.coat(ellipsoid((-.28, .45, .33), (.42, .17, .2)), ORANGE, .02)
    return t


def pencil():
    """Lies along X, 4 m long."""
    t = Toy("pencil", (-2.1, -.05, -.32), (2.1, .6, .32), .018)
    six = lambda p: np.max(np.stack([np.abs(p[..., 1] - .25) * math.cos(a) + np.abs(p[..., 2]) * math.sin(a) for a in (0, math.pi / 3)], -1), -1) - .225
    t.put(lambda p: smax(six(p), np.abs(p[..., 0] + .15) - 1.45, .05), YELLOW)
    t.put(can((1.62, .25, 0), .24, .34, .02, axis=0, top=.05), "edc79a", .02)
    t.coat(lambda p: 1.80 - p[..., 0], DARK, .02)
    t.put(can((-1.66, .25, 0), .245, .10, .02, axis=0), GREY)
    t.put(can((-1.88, .25, 0), .235, .17, .08, axis=0), PINK)
    return t


def ball():
    t = Toy("ball", (-1.25, -.05, -1.25), (1.25, 2.45, 1.25), .028)
    t.put(ellipsoid((0, 1.2, 0), (1.2, 1.2, 1.2)), CREAM)
    r = rot(pitch=25, roll=20)

    def wedge(which):
        def f(p):
            q = (p - V(0, 1.2, 0)) @ r
            a = (np.arctan2(q[..., 0], q[..., 2]) / (2 * math.pi) * 6) % 6
            return (np.abs((a - which - .5 + 3) % 6 - 3) - .5) * np.linalg.norm(q[..., [0, 2]], axis=-1)
        return f
    for i, color in ((0, RED), (2, YELLOW), (4, BLUE)):
        t.coat(wedge(i), color, .03)
    pole = V(0, 1.2, 0) + r @ V(0, 1.2, 0)
    t.coat(ellipsoid(tuple(pole), (.3, .3, .3)), WHITE, .03)
    return t


def rings():
    t = Toy("rings", (-1.25, -.05, -1.25), (1.25, 2.85, 1.25), .028)
    t.put(can((0, .13, 0), 1.05, .13, .08), WOOD).put(can((0, 1.3, 0), .16, 1.25, .1), WOOD, .03)
    y = .5
    for color, big, small in ((PURPLE, .80, .27), (BLUE, .70, .255), (TEAL, .60, .24), (YELLOW, .50, .225), (ORANGE, .41, .21)):
        t.put(ring((0.03 * math.sin(y * 7), y, 0.03 * math.cos(y * 5)), big, small), color, .008); y += small * 1.62
    t.put(ellipsoid((0, 2.55, 0), (.24, .24, .24)), RED)
    return t


def train():
    """Faces +X, 3 m long."""
    t = Toy("train", (-1.75, -.05, -.95), (1.85, 2.35, .95), .03)
    t.put(box((0, .62, 0), (1.55, .16, .62), .08), DARK)
    t.put(can((.45, 1.18, 0), .50, .92, .12, axis=0), TEAL)
    t.put(box((-.88, 1.35, 0), (.55, .72, .60), .10), RED)
    t.cut(box((-.88, 1.62, 0), (.30, .24, .9), .08), .02).cut(box((-.88, 1.62, 0), (.9, .24, .32), .08), .02)
    t.put(box((-.88, 2.10, 0), (.70, .10, .74), .09), YELLOW)
    t.put(can((.98, 1.82, 0), .15, .28, .05, top=.25), YELLOW, .04)
    t.put(ellipsoid((.35, 1.68, 0), (.19, .2, .19)), YELLOW)
    t.put(can((1.42, 1.18, 0), .40, .07, .05, axis=0), CREAM)
    t.put(ellipsoid((1.50, 1.18, 0), (.10, .17, .17)), YELLOW)
    for x in (-1.0, -.05, .9):
        for z in (.66, -.66):
            t.put(can((x, .40, z), .40, .10, .06, axis=2), YELLOW)
            t.put(can((x, .40, z * 1.12), .15, .10, .05, axis=2), RED)
    t.put(box((1.62, .42, 0), (.16, .14, .5), .06), RED)
    return t


def robot():
    """Half-built tin robot, 3.5 m: the hero of the workbench."""
    t = Toy("robot", (-1.9, -.05, -.95), (1.9, 3.75, 1.05), .034)
    t.put(box((0, 1.45, 0), (.85, .78, .58), .16), TEAL)
    t.put(box((0, 2.80, 0), (.68, .48, .50), .16), CREAM).put(can((0, 2.24, 0), .24, .14, .04), GREY)
    t.put(box((0, 2.82, .47), (.52, .30, .06), .10), DARK)
    for s in (1, -1):
        t.put(ellipsoid((s * .24, 2.84, .53), (.13, .13, .05)), "9ff0ff")
        t.put(can((s * .74, 2.80, 0), .17, .09, .05, axis=0), ORANGE)
        t.put(can((s * .42, .50, 0), .20, .32, .06), GREY).put(box((s * .44, .16, .10), (.30, .16, .44), .12), ORANGE)
        t.put(ellipsoid((s * .92, 1.92, 0), (.25, .25, .25)), ORANGE)
    t.put(curve([(.95, 1.9, 0), (1.35, 1.65, .1), (1.45, 1.15, .3)], [.13, .13, .14]), GREY)
    for a in (-.16, .16):
        t.put(limb((1.45 + a, 1.05, .35), (1.45 + a * 1.2, .78, .5), .10, .08), ORANGE, .03)
    t.put(curve([(-.95, 1.9, 0), (-1.35, 2.25, .1), (-1.42, 2.75, .2)], [.13, .13, .14]), GREY)
    for a in (-.16, .16):
        t.put(limb((-1.42 + a, 2.85, .22), (-1.42 + a * 1.3, 3.12, .28), .10, .08), ORANGE, .03)
    t.put(limb((.1, 3.25, 0), (.1, 3.5, 0), .04, .04), GREY).put(ellipsoid((.1, 3.58, 0), (.12, .12, .12)), RED)
    t.put(box((0, 1.52, .56), (.50, .42, .05), .08), CREAM)
    t.put(ring((-.18, 1.62, .61), .15, .045, 2), GREY).put(ellipsoid((.24, 1.72, .60), (.08, .08, .05)), RED)
    t.put(ellipsoid((.24, 1.48, .60), (.08, .08, .05)), YELLOW).put(box((-.02, 1.27, .60), (.34, .045, .03), .03), BLUE)
    return t


def mushroom_lamp():
    """Glowing night lamp, 2.7 m."""
    t = Toy("mushroom_lamp", (-1.45, -.05, -1.45), (1.45, 2.75, 1.45), .032)
    t.put(can((0, .12, 0), .72, .12, .08), WOOD)
    t.put(can((0, .95, 0), .44, .85, .15, top=.32), CREAM, .12)
    cap = lambda p: smax(ellipsoid((0, 1.62, 0), (1.35, 1.02, 1.35))(p), 1.55 - p[..., 1], .16)
    t.put(cap, "ff9f7a", .06)
    for yaw, pitch, r in ((10, 20, .30), (70, 45, .24), (130, 18, .28), (190, 50, .26), (250, 22, .3), (310, 48, .22), (0, 88, .27), (40, 5, .2), (285, 2, .2)):
        d = rot(yaw=yaw) @ V(0, math.sin(math.radians(pitch)), math.cos(math.radians(pitch)))
        t.coat(ellipsoid((d[0] * 1.35, 1.62 + d[1] * 1.02, d[2] * 1.35), (r, r, r)), "fff3da", .03)
    return t


def star_light():
    t = Toy("star_light", (-1.2, -.05, -.4), (1.2, 2.3, .4), .024)
    t.put(star((0, 1.12, 0), 1.18, .24, .2, inner=.6), "ffd97a", .02)
    for s in (1, -1):
        t.put(ellipsoid((s * .25, 1.22, .24), (.075, .10, .04)), DARK)
        t.coat(ellipsoid((s * .44, 1.02, .24), (.12, .08, .08)), PINK, .05)
    t.put(curve([(-.14, 1.0, .245), (0, .93, .25), (.14, 1.0, .245)], [.026, .03, .026]), DARK)
    return t


def bed():
    """End of a giant bed, 9 m wide, blanket hanging down in folds."""
    t = Toy("bed", (-5.1, -.05, -2.6), (5.1, 4.0, 2.6), .062)
    for s in (1, -1):
        t.put(can((s * 4.6, 1.25, 1.9), .27, 1.25, .12), WOOD).put(ellipsoid((s * 4.6, 2.72, 1.9), (.40, .40, .40)), WOOD, .04)
    t.put(box((0, .95, 1.9), (4.6, .42, .14), .1), WOOD).put(box((0, 1.95, 1.9), (4.6, .16, .16), .12), WOOD)

    def fold(p):
        wave = .10 * np.sin(p[..., 0] * 2.3) + .05 * np.sin(p[..., 0] * 5.1 + 1.3)
        drop = np.clip((2.6 - p[..., 1]) / 1.6, 0, 1)
        q = p.copy(); q[..., 2] = q[..., 2] - wave * drop; q[..., 1] = q[..., 1] - .12 * np.sin(p[..., 0] * .9) * np.cos(p[..., 2] * 1.2)
        return box((0, 1.95, -.5), (4.15, .95, 2.05), .5)(q) * .85
    t.put(fold, "7fa8d8", .02)
    t.coat(lambda p: np.abs(p[..., 1] - 1.32) - .14, CREAM, .06)
    for i in range(-4, 5):
        for j in range(3):
            c = (i * 1.02 + (j % 2) * .5, 2.92, -1.9 + j * 1.05)
            t.coat(star(c, .26, .6, .03, axis=1), "f7dc9a", .05)
    t.put(ellipsoid((-1.7, 3.1, -1.7), (1.55, .55, .8), rot(yaw=6, pitch=16)), WHITE, .04)
    t.put(ellipsoid((1.7, 3.1, -1.7), (1.55, .55, .8), rot(yaw=-8, pitch=16)), PINK, .04)
    return t


def books():
    t = Toy("books", (-1.75, -.05, -1.3), (1.75, 1.85, 1.3), .03)
    y = 0.0
    for color, w, d, h, a in ((BLUE, 1.5, 1.1, .27, 4), (RED, 1.35, 1.0, .22, -9), (GREEN, 1.2, .92, .25, 13), (YELLOW, 1.0, .8, .17, -4)):
        r = rot(yaw=a)
        for yy in (y + .04, y + 2 * h - .04):
            t.put(box((0, yy, 0), (w, .045, d), .04, r), color, .005)
        t.put(box(tuple(r @ V(-w + .05, 0, 0) + V(0, y + h, 0)), (.07, h, d), .06, r), color, .01)
        t.put(box((0, y + h, 0), (w - .09, h - .07, d - .08), .02, r), WHITE, .004)
        y += 2 * h
    return t


def toy_box():
    t = Toy("toy_box", (-2.05, -.05, -1.35), (2.05, 3.1, 1.45), .038)
    t.put(box((0, .95, 0), (1.85, .95, 1.1), .12), "e8a86a")
    t.cut(box((0, 1.5, 0), (1.66, 1.2, .92), .08), .03)
    t.put(box((0, 1.86, 0), (1.95, .12, 1.18), .09), RED)
    t.cut(box((0, 1.9, 0), (1.66, .5, .92), .08), .02)
    t.put(star((0, .92, 1.10), .48, .08, .06), YELLOW)
    for s in (1, -1):
        t.put(ellipsoid((s * 1.25, .92, 1.10), (.2, .2, .08)), CREAM)
    t.put(ellipsoid((-.95, 1.95, .1), (.62, .62, .62)), BLUE).put(ellipsoid((.05, 1.75, -.2), (.5, .5, .5)), PINK)
    t.put(box((.95, 2.0, .05), (.42, .42, .42), .1, rot(yaw=30, pitch=20, roll=25)), GREEN)
    t.put(limb((.3, 1.9, .4), (.55, 2.75, .55), .11, .11), YELLOW).put(ellipsoid((.57, 2.82, .56), (.2, .2, .2)), RED)
    return t


def slipper():
    """Fluffy slipper, toe toward +Z, 3 m long."""
    t = Toy("slipper", (-.95, -.05, -1.7), (.95, 1.45, 1.7), .028)
    sole = lambda p: smax(ellipsoid((0, .14, 0), (.82, .6, 1.6))(p), np.abs(p[..., 1] - .13) - .13, .06)
    t.put(sole, "8a6fae")
    upper = lambda p: smax(ellipsoid((0, .22, .35), (.80, .95, 1.22))(p), .22 - p[..., 1], .05)
    t.put(upper, "b79ad8", .03)
    t.cut(ellipsoid((0, .95, -.95), (.62, .95, 1.15)), .08)
    t.put(ring((0, .92, -.02), .52, .17, 1, rot(pitch=28)), CREAM, .08)
    t.put(ellipsoid((0, 1.08, .85), (.28, .26, .28)), CREAM, .05)
    return t


def duck():
    t = Toy("duck", (-1.15, -.05, -1.35), (1.15, 2.55, 1.35), .028)
    t.put(ellipsoid((0, .72, -.05), (1.0, .72, 1.18)), YELLOW).put(ellipsoid((0, 1.78, .38), (.66, .64, .64)), YELLOW, .16)
    t.put(curve([(0, .95, -.95), (0, 1.25, -1.18), (0, 1.5, -1.12)], [.30, .18, .06]), YELLOW, .14)
    for s in (1, -1):
        t.put(ellipsoid((s * .92, .86, -.12), (.17, .36, .62), rot(yaw=s * 6)), "f7b63e", .05)
        t.put(ellipsoid((s * .27, 1.95, .93), (.085, .12, .06)), DARK)
    t.put(ellipsoid((0, 1.70, 1.02), (.30, .10, .26)), ORANGE, .03)
    return t


def snow_globe():
    t = Toy("snow_globe", (-1.3, -.05, -1.3), (1.3, 2.4, 1.3), .028)
    t.put(can((0, .30, 0), 1.18, .30, .1, top=1.0), "7a5aa8").put(ring((0, .62, 0), .98, .10), YELLOW)
    t.put(lambda p: smax(ellipsoid((0, .62, 0), (.92, .30, .92))(p), .55 - p[..., 1], .04), WHITE)
    for x, z, h in ((-.38, -.1, 1.25), (.42, -.25, .95)):
        for i in range(3):
            t.put(can((x, .85 + i * h * .24, z), .36 * h - i * .09, .20 * h, .04, top=.06), GREEN, .02)
    t.put(ellipsoid((.12, .98, .38), (.24, .22, .24)), WHITE).put(ellipsoid((.12, 1.28, .38), (.17, .16, .17)), WHITE)
    t.put(ellipsoid((.12, 1.27, .56), (.035, .035, .10)), ORANGE)
    return t


def pillow():
    t = Toy("pillow", (-1.75, -.05, -1.25), (1.75, 1.1, 1.25), .03)

    def f(p):
        x, z = np.abs(p[..., 0]) / 1.62, np.abs(p[..., 2]) / 1.12
        puff = np.clip((1 - x ** 3.2) * (1 - z ** 3.2), 0, 1) ** .42
        edge = box((0, .5, 0), (1.62, .6, 1.12), .12)(p)
        return smax(np.abs(p[..., 1] - .5) - (.05 + .45 * puff), edge, .06) * .55
    t.put(f, WHITE)
    for i in range(-3, 4):
        t.coat(lambda p, i=i: np.abs(p[..., 0] - i * .5) - .09, "f3b9c6", .03)
    return t


def tape():
    t = Toy("tape", (-1.1, -.05, -1.1), (1.1, .75, 1.1), .02)
    t.put(can((0, .34, 0), 1.02, .33, .05), "8fd0e6").cut(can((0, .34, 0), .62, .6, .02), .02)
    t.put(lambda p: smax(can((0, .34, 0), .68, .34, .03)(p), -can((0, .34, 0), .58, .6, .02)(p), .02), "d9b48a")
    return t


def gear():
    t = Toy("gear", (-1.1, -.05, -1.1), (1.1, .5, 1.1), .02)
    t.put(can((0, .2, 0), .76, .2, .05), GREY)
    for i in range(8):
        r = rot(yaw=i * 45); t.put(box(tuple(r @ V(0, .2, .85)), (.17, .19, .2), .05, r), GREY, .04)
    t.cut(can((0, .2, 0), .28, .6, .02), .03)
    for i in range(4):
        t.cut(can(tuple(rot(yaw=45 + i * 90) @ V(0, .2, .5)), .11, .6, .02), .02)
    return t


def screwdriver():
    t = Toy("screwdriver", (-2.0, -.05, -.42), (2.0, .85, .42), .02)
    t.put(can((-1.1, .38, 0), .36, .78, .16, axis=0), RED)
    for i in range(6):
        a = i * math.pi / 3
        t.cut(limb((-1.6, .38 + .40 * math.sin(a), .40 * math.cos(a)), (-.55, .38 + .40 * math.sin(a), .40 * math.cos(a)), .09, .09), .03)
    t.put(can((-.26, .38, 0), .20, .10, .04, axis=0), YELLOW).put(can((.7, .38, 0), .11, .95, .03, axis=0), GREY)
    t.put(box((1.72, .38, 0), (.22, .17, .05), .03), GREY, .06)
    return t


def flashlight():
    """Lies along +X, glass at the far end."""
    t = Toy("flashlight", (-1.7, -.05, -.65), (1.6, 1.25, .65), .024)
    t.put(can((-.5, .56, 0), .36, 1.05, .08, axis=0), BLUE).put(can((.85, .56, 0), .36, .32, .05, axis=0, top=.56), BLUE, .05)
    t.put(can((1.28, .56, 0), .58, .13, .06, axis=0), YELLOW).cut(can((1.5, .56, 0), .44, .2, .04, axis=0), .02)
    t.put(ellipsoid((1.28, .56, 0), (.10, .43, .43)), "fff6cf").put(ellipsoid((-.2, .93, 0), (.2, .08, .13)), RED)
    for x in (-1.2, -.95):
        t.put(ring((x, .56, 0), .36, .05, 0), DARK)
    return t


def die():
    t = Toy("die", (-.55, -.05, -.55), (.55, 1.05, .55), .014)
    t.put(box((0, .5, 0), (.5, .5, .5), .12), WHITE)
    faces = {(1, 1): [(0, 0)], (2, 1): [(-.2, -.2), (.2, .2)], (0, 1): [(-.22, -.22), (0, 0), (.22, .22)],
             (0, -1): [(-.2, -.2), (.2, .2), (-.2, .2), (.2, -.2)], (2, -1): [(-.2, -.2), (.2, .2), (-.2, .2), (.2, -.2), (0, 0)]}
    for (axis, side), dots in faces.items():
        for a, b in dots:
            c = [0, .5, 0]; o = [i for i in range(3) if i != axis]
            c[axis] += side * .53; c[o[0]] += a; c[o[1]] += b
            t.cut(ellipsoid(c, (.095, .095, .095)), .01); t.coat(ellipsoid(c, (.105, .105, .105)), RED if len(dots) == 1 else DARK, .01)
    return t


def button():
    t = Toy("button", (-.55, -.03, -.55), (.55, .25, .55), .012)
    t.put(can((0, .09, 0), .5, .09, .05), PINK).cut(can((0, .2, 0), .36, .06, .03), .02)
    for a in (45, 135, 225, 315):
        t.cut(can((.13 * math.cos(math.radians(a)), .1, .13 * math.sin(math.radians(a))), .05, .3, .01), .01)
    return t


FUR, STRIPE, BELLY = "f2a65e", "d8803c", "fdebd3"


def _cat_head(t, at, open_eyes, turn=None):
    """Head of the house cat, face toward +Z."""
    x, y, z = at
    p = lambda a, b, c: (x + a, y + b, z + c)
    t.put(ellipsoid(at, (.98, .80, .78)), FUR, .10)
    for s in (1, -1):
        t.put(curve([p(s * .55, .45, -.05), p(s * .72, .86, -.08), p(s * .78, 1.12, -.08)], [.34, .20, .06]), FUR, .10)
        t.coat(curve([p(s * .56, .55, .26), p(s * .72, .86, .10), p(s * .77, 1.02, .02)], [.16, .12, .05]), "f3b3a8", .05)
        t.put(ellipsoid(p(s * .26, -.26, .66), (.32, .25, .22)), BELLY, .06)
        if open_eyes:
            t.put(ellipsoid(p(s * .40, .14, .64), (.22, .25, .12)), "ffe27a", .02)
            t.coat(ellipsoid(p(s * .39, .14, .78), (.075, .19, .10)), DARK, .015)
        else:
            t.coat(curve([p(s * .58, .06, .66), p(s * .42, -.06, .74), p(s * .26, .04, .76)], [.035, .045, .035]), DARK, .015)
        for k in (-.08, .06):  # whiskers would be too thin: two dots each side
            t.coat(ellipsoid(p(s * .34, -.24 + k, .88), (.03, .03, .05)), "c98f5e", .01)
    t.put(ellipsoid(p(0, -.08, .82), (.11, .08, .08)), "e8788c", .02)
    for a in (-.26, 0, .26):
        t.coat(curve([p(a, .52, .52), p(a * .9, .80, .22)], [.06, .08]), STRIPE, .03)


def cat_sleep():
    """The house cat curled up, 4.6 m long, head toward +Z. She is the landmark of the first board."""
    t = Toy("cat_sleep", (-2.5, -.05, -1.75), (2.5, 2.35, 1.95), .04)
    t.put(ellipsoid((.15, .72, -.15), (2.05, 1.12, 1.35)), FUR)
    t.put(ellipsoid((1.25, .70, -.05), (1.0, .98, 1.15)), FUR, .2)
    for a in (-.35, .25, .85, 1.45):
        t.coat(curve([(a, 1.15, -1.25), (a + .05, 1.95, -.35), (a + .02, 1.55, .75)], [.08, .13, .06]), STRIPE, .04)
    t.put(curve([(2.0, .42, -.4), (2.1, .36, .75), (1.2, .33, 1.42), (.1, .32, 1.5)], [.34, .33, .31, .27]), FUR, .06)
    t.coat(ellipsoid((.02, .32, 1.55), (.42, .4, .4)), BELLY, .05)
    for a in (1.95, 1.05):
        t.coat(box((a, .4, 1.1), (.09, .5, .9), .05, rot(yaw=30)), STRIPE, .04)
    _cat_head(t, (-1.35, .86, .72), False)
    t.put(limb((-.6, .24, 1.15), (-1.45, .22, 1.58), .24, .26), FUR, .06)
    t.coat(ellipsoid((-1.6, .2, 1.65), (.34, .32, .3)), BELLY, .05)
    return t


def cat_awake():
    """The same cat sitting up and looking for whoever has the most parts, face toward +Z."""
    t = Toy("cat_awake", (-1.75, -.05, -1.9), (2.15, 4.25, 1.75), .042)
    t.put(ellipsoid((0, .95, -.35), (1.38, 1.02, 1.30)), FUR)
    t.put(limb((0, 1.0, -.1), (0, 2.1, .25), 1.02, .72), FUR, .2)
    t.coat(ellipsoid((0, 1.45, .95), (.55, .85, .5)), BELLY, .08)
    for s in (1, -1):
        t.put(limb((s * .52, 1.35, .55), (s * .55, .24, .95), .34, .27), FUR, .08)
        t.put(ellipsoid((s * .56, .2, 1.12), (.32, .22, .36)), BELLY, .05)
        t.put(ellipsoid((s * 1.12, .34, .55), (.38, .34, .62)), FUR, .1)
    for y in (.7, 1.2, 1.7):
        t.coat(curve([(-1.4, y, -.5), (0, y + .28, -1.75), (1.4, y, -.5)], [.07, .11, .07]), STRIPE, .04)
    t.put(curve([(.7, .4, -1.2), (1.6, .5, -1.1), (1.75, 1.4, -.9), (1.55, 2.35, -.8), (1.75, 2.9, -.75)], [.30, .28, .27, .25, .2]), FUR, .08)
    t.coat(ellipsoid((1.75, 2.95, -.75), (.4, .38, .4)), BELLY, .05)
    _cat_head(t, (0, 2.92, .42), True)
    return t


def cat_paw():
    """Her front leg, standing on its toes: 1.5 m wide and 11 m up, so its end is never on the screen. Comes down on whoever she smells."""
    t = Toy("cat_paw", (-.95, -.05, -1.0), (.95, 11.8, 1.15), .046)
    t.put(limb((0, .8, -.1), (0, 11.0, -.45), .56, .66), FUR)
    t.put(ellipsoid((0, .46, .05), (.78, .48, .82)), BELLY, .10)
    for x, z in ((-.48, .62), (0, .80), (.48, .62)):
        t.put(ellipsoid((x, .30, z), (.27, .28, .30)), BELLY, .04)
    for y in (1.8, 2.7, 3.6, 4.5, 5.4, 6.3, 7.2, 8.1):
        t.coat(ring((0, y, -.1 - .03 * y), .6, .13), STRIPE, .04)
    return t


def vacuum():
    """Robot vacuum cleaner, 1.5 m across: the bus through the house. Faces +Z."""
    t = Toy("vacuum", (-.85, -.03, -.85), (.85, .62, .85), .018)
    t.put(can((0, .20, 0), .76, .17, .08), WHITE)
    t.put(can((0, .13, 0), .80, .07, .05), TEAL)
    t.put(can((0, .39, 0), .30, .05, .04), TEAL)
    t.coat(can((0, .44, 0), .17, .05, .02), YELLOW, .01)
    for s in (1, -1):
        t.put(ellipsoid((s * .24, .40, .52), (.11, .13, .10)), WHITE, .02)
        t.coat(ellipsoid((s * .24, .42, .62), (.055, .07, .06)), DARK, .01)
    return t


def banana():
    """A peel lying open on the floor, 0.9 m."""
    t = Toy("banana", (-.62, -.02, -.62), (.62, .62, .62), .014)
    for a in (20, 110, 200, 290):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        t.put(curve([(0, .34, 0), (c * .24, .22, s * .24), (c * .5, .05, s * .5)], [.10, .10, .05]), YELLOW, .05)
    t.put(limb((0, .32, 0), (.06, .52, 0), .11, .06), YELLOW, .05)
    t.coat(ellipsoid((.07, .56, 0), (.09, .07, .09)), "8a6a3a", .02)
    return t


ALL = ["bed", "bunny", "robot", "rocket", "toy_box", "mushroom_lamp", "train", "books", "rings", "ball", "slipper", "duck", "snow_globe",
       "pillow", "flashlight", "star_light", "block_star", "block_moon", "block_dot", "block_plus", "crayon", "pencil", "screwdriver",
       "tape", "gear", "die", "button", "cat_sleep", "cat_awake", "cat_paw", "vacuum", "banana"]


def build(name):
    globals()[name]().bake()


if __name__ == "__main__":
    with ProcessPoolExecutor(8) as pool:
        list(pool.map(build, sys.argv[1:] or ALL))
