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

    # A painter's trick that costs nothing in the game: every outer edge a little lighter, as if the light catches it.
    EDGE_LIGHT = 0.34

    def traits(self, v, n):
        color = self.shade(v, n)
        color[:, :3] = np.sqrt(np.maximum(color[:, :3], 0))  # as the eye sees it: a change in the dark counts as much
        color[:, 3] *= 0.4
        return color

    def bake(self):
        v, n, c, f = self.mesh(self.lo, self.hi, self.step)
        write_glb(os.path.join(OUT, self.name + ".glb"), self.name, v, n, c, f)

    def shade(self, v, n):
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
        deep = max(reach * 0.016, self.step * 1.5)
        edge = np.clip((1.0 + self.field(v - n * deep) / deep) * 2.6 - 0.12, 0, 1)[:, None]  # inside a corner you are closer to the outside
        rgb = rgb + (np.minimum(rgb * 1.5 + 0.05, 1.0) - rgb) * edge * self.EDGE_LIGHT * np.clip(occ, 0.3, 1)[:, None] ** 2
        return np.concatenate([rgb, occ[:, None]], -1).astype(np.float32)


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
    """A neon sign: a star of light in a dark frame."""
    t = Toy("star_light", (-1.3, -.05, -.4), (1.3, 2.45, .4), .024)
    t.put(star((0, 1.2, -.12), 1.2, .10, .08, inner=.6), INK)
    for z in (.06, -.30):  # light on both sides: in Paper Pilots you fly up to its back
        t.put(lambda p, z=z: np.hypot(star((0, 1.2, 0), .95, 9., .05, inner=.6)(p), p[..., 2] - z) - .07, "ffd97a", .005)
        t.put(lambda p, z=z: np.hypot(star((0, 1.2, 0), .55, 9., .05, inner=.6)(p), p[..., 2] - z) - .06, "ff8fb0", .005)
    return t


def puffed(center, half, turn=None):
    """A filled pillow: thick in the middle, drawn thin along the seam, with four pointed corners."""
    c, h = V(*center), V(*half)

    def f(p):
        q = p - c
        if turn is not None:
            q = q @ turn
        x, z = np.abs(q[..., 0]) / h[0], np.abs(q[..., 2]) / h[2]
        pull = .07 * (1 - z ** 2), .07 * (1 - x ** 2)  # the sides are pulled in between the corners
        full = np.clip((1 - np.clip(x + pull[0], 0, 1) ** 2.6) * (1 - np.clip(z + pull[1], 0, 1) ** 2.6), 0, 1) ** .5
        rim = np.maximum((x + pull[0] - 1) * h[0], (z + pull[1] - 1) * h[2])
        return smax(np.abs(q[..., 1]) - (.05 + (h[1] - .05) * full), rim, .06) * .6
    return f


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
    t.put(fold, "46537f", .02)
    t.coat(lambda p: np.abs(p[..., 1] - 1.32) - .10, CORAL, .06)
    for i in range(-5, 6):  # a big check
        t.coat(lambda p, i=i: np.maximum(np.abs(p[..., 0] - i * .95) - .05, 2.0 - p[..., 1]), "5f6fa3", .04)
    for z in (-1.6, -.65, .3, 1.2):
        t.coat(lambda p, z=z: np.maximum(np.abs(p[..., 2] - z) - .05, 2.4 - p[..., 1]), "5f6fa3", .04)
    # The sheet, folded back over the blanket, and two plump pillows leaning on each other.
    t.put(lambda p: smax(fold(p) - .07, np.maximum(-1.55 - p[..., 2], p[..., 2] + .55), .06), WHITE, .03)
    t.put(puffed((-2.0, 3.32, -1.75), (1.75, .46, 1.0), rot(yaw=5, pitch=34)), CREAM, .03)
    t.put(puffed((1.95, 3.32, -1.75), (1.75, .46, 1.0), rot(yaw=-7, pitch=36, roll=4)), CORAL, .03)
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

    t.put(puffed((0, .5, 0), (1.66, .5, 1.16)), WHITE)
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


def trophy():
    """The cup at the end of a board game."""
    t = Toy("trophy", (-1.0, -.05, -.7), (1.0, 2.2, .8), .016)
    t.put(can((0, .14, 0), .52, .15, .07), "5b4478").put(can((0, .36, 0), .36, .10, .05), "7a5be0")
    t.put(can((0, .62, 0), .13, .26, .06, top=.10), YELLOW, .06)
    cup = lambda p: np.linalg.norm((p - V(0, 1.72, 0)) * V(1, .78, 1), axis=-1) - .66
    t.put(lambda p: np.maximum(cup(p) * .85, p[..., 1] - 1.98), YELLOW, .05)
    t.put(ring((0, 1.30, 0), .43, .035), "ffe08a", .02).put(ring((0, .885, 0), .115, .045), "ffe08a", .02)
    t.cut(lambda p: np.maximum((cup(p) + .13) * .85, 1.35 - p[..., 1]), .03)
    t.put(ring((0, 1.96, 0), .60, .075), "ffe08a", .02)
    for side in (-1, 1):
        t.put(curve([(side * .56, 1.80, 0), (side * .98, 1.72, 0), (side * .86, 1.28, 0), (side * .42, 1.16, 0)], [.085, .095, .09, .07]), YELLOW, .05)
    t.put(star((0, 1.60, .66), .25, .09, .025), CREAM, .008)  # stands out in front, or the round cup swallows half of it
    t.coat(box((0, .15, .52), (.26, .075, .06), .02), "ffe08a", .012)  # a plate for the name
    return t


def flags():
    """Two teams: crossed flags in the colours of Teams.COLORS."""
    t = Toy("flags", (-1.25, -.05, -.4), (1.25, 2.3, .4), .021)
    for side, color, z in ((-1, "ff914f", .10), (1, "56b9f7", -.10)):
        foot, tip = V(-side * .55, .08, z), V(side * .62, 2.12, z)
        t.put(curve([tuple(foot), tuple((foot + tip) / 2), tuple(tip)], [.07, .07, .07]), CREAM, .02)
        t.put(ellipsoid(tuple(tip), (.12, .12, .12)), YELLOW, .02)
        turn = rot(roll=-side * 29) if False else None
        mid = foot + (tip - foot) * .76 + V(side * .44, -.17, 0)

        def cloth(p, mid=mid, side=side):
            q = p - mid
            wave = .05 * np.sin(q[..., 0] * 5.0)
            lean = q[..., 1] + side * q[..., 0] * .32
            d = np.stack([np.abs(q[..., 0] + side * lean * .3) - .44, np.abs(lean) - .36, np.abs(q[..., 2] - wave) - .05], -1)
            return (np.minimum(d.max(-1), 0) + np.linalg.norm(np.maximum(d, 0), axis=-1) - .03) * .8
        t.put(cloth, color, .02)
    return t


# ---- Blaster Coaster ---------------------------------------------------------------------------

def coaster_car():
    """The tub of one coaster car, only its shape: the game paints it in the colour of who sits in it. Nose toward +Z."""
    t = Toy("coaster_car", (-.68, -.02, -.86), (.68, 1.12, 1.02), .030)
    t.put(box((0, .40, -.02), (.56, .32, .72), .13), WHITE)
    t.put(ellipsoid((0, .34, .62), (.52, .27, .36)), WHITE, .10)
    t.put(box((0, .74, -.66), (.44, .34, .10), .09), WHITE, .06)
    t.cut(box((0, .78, -.10), (.43, .52, .47), .10), .03)
    for s in (1, -1):
        t.put(box((s * .57, .42, -.30), (.05, .13, .34), .05, rot(pitch=-14)), WHITE, .03)
    return t


def coaster_frame():
    """What every car has in its own colours: wheels, bumper, lamps, the soft bar and the seat."""
    t = Toy("coaster_frame", (-.74, -.22, -.90), (.74, 1.00, 1.10), .030)
    t.near = 0.004  # many at once, or far away
    t.put(box((0, .05, 0), (.42, .06, .66), .05), INK)
    for x in (.50, -.50):
        for z in (.44, -.46):
            t.put(can((x, .02, z), .17, .07, .03, axis=0), INK).put(can((x * 1.14, .02, z), .08, .05, .02, axis=0), GOLD, .01)
    t.put(box((0, .16, .92), (.44, .07, .06), .05), GOLD, .02)
    for s in (1, -1):
        t.put(ellipsoid((s * .27, .44, .92), (.12, .12, .09)), "fff2b8", .01)
        t.put(limb((s * .40, .72, .34), (s * .40, .60, .20), .045, .045), STEEL)
    t.put(limb((-.42, .74, .34), (.42, .74, .34), .065, .065), CORAL, .02)
    t.put(box((0, .24, -.26), (.40, .08, .28), .07), NAVY)
    t.put(star((0, .92, -.545), .15, .035, .02), GOLD, .01)
    return t


def foam_blaster():
    """A toy that shoots foam darts: as thick as a loaf, orange and blue, with a drum of darts on top. Muzzle toward +Z."""
    t = Toy("foam_blaster", (-.36, -.42, -.52), (.36, .46, .86), .022)
    t.near = 0.0025  # many at once, or far away
    t.put(box((0, 0, 0), (.15, .15, .40), .07), ORANGE)
    t.put(can((0, .02, .50), .155, .22, .04, axis=2), "3f8fe6", .01)
    t.put(ring((0, .02, .72), .17, .055, axis=2), YELLOW, .01)
    t.cut(can((0, .02, .78), .10, .14, .02, axis=2), .01)
    t.put(can((0, .22, .02), .20, .15, .05, axis=2), "3f8fe6", .02)
    for a in range(6):
        d = (.115 * math.cos(math.radians(a * 60)), .115 * math.sin(math.radians(a * 60)))
        t.coat(ellipsoid((d[0], .22 + d[1], .18), (.040, .040, .04)), YELLOW, .01)
    t.put(limb((0, -.10, -.22), (0, -.34, -.30), .085, .075), "3f8fe6", .02)
    t.put(limb((0, -.12, .20), (0, -.28, .20), .075, .085), YELLOW, .02)
    for s in (1, -1):
        t.coat(star((s * .15, 0, -.10), .10, .03, .01, axis=0), WHITE, .01)
        t.coat(box((s * .15, .0, .16), (.03, .10, .03), .01), WHITE, .01)
    return t


def foam_dart():
    """Soft foam with a round rubber nose, toward +Z."""
    t = Toy("foam_dart", (-.12, -.12, -.30), (.12, .12, .30), .022)
    t.put(can((0, 0, -.04), .062, .20, .02, axis=2), "ff9d3c").put(ellipsoid((0, 0, .18), (.078, .078, .085)), "3f8fe6", .01)
    return t


def dust_bunny():
    """What lives under every bed: a ball of fluff with ears. 1.1 m with the ears."""
    t = Toy("dust_bunny", (-.72, -.04, -.62), (.72, 1.42, .66), .030)
    t.near = 0.004  # many at once, or far away
    fur, light = "a99cc6", "ddd3ee"
    t.put(ellipsoid((0, .46, 0), (.46, .43, .42)), fur)
    for i in range(16):  # tufts, so it is no ball
        a, y = i * 2.4, .16 + .62 * ((i * .618) % 1.0)
        w = .44 * math.sqrt(max(1 - ((y - .46) / .45) ** 2, .05))
        d = V(math.cos(a), 0, math.sin(a))
        if d[2] < .55 or y > .78:
            t.put(limb((d[0] * w * .8, y, d[2] * w * .8), (d[0] * (w + .14), y + .05, d[2] * (w + .14)), .13, .035), fur, .05)
    for s in (1, -1):
        t.put(curve([(s * .14, .82, -.04), (s * .22, 1.08, -.06), (s * .36, 1.30, -.02)], [.10, .115, .06]), fur, .05)
        t.coat(curve([(s * .16, .92, .05), (s * .23, 1.09, .05), (s * .35, 1.26, .07)], [.045, .06, .03]), "f0a8b8", .02)
        t.put(ellipsoid((s * .165, .56, .37), (.125, .15, .08)), WHITE, .01)
        t.coat(ellipsoid((s * .145, .55, .45), (.06, .085, .06)), INK, .01)
        t.put(ellipsoid((s * .20, .08, .26), (.15, .09, .20)), light, .03)
    t.put(ellipsoid((0, .40, .41), (.055, .04, .04)), "f0788c", .01)
    t.put(box((0, .285, .405), (.055, .055, .03), .015), WHITE, .005)
    return t


def windup_mouse():
    """A tin mouse on wheels with a key in its back, nose toward +Z. 1.3 m long."""
    t = Toy("windup_mouse", (-.52, -.04, -.98), (.52, 1.00, .86), .030)
    t.near = 0.004  # many at once, or far away
    tin = "ff7a5c"
    shell = lambda p: smax(ellipsoid((0, .24, -.02), (.40, .50, .66))(p), .10 - p[..., 1], .03)
    t.put(shell, tin).put(ellipsoid((0, .28, .58), (.19, .18, .22)), tin, .10).put(ellipsoid((0, .30, .78), (.075, .07, .06)), INK, .01)
    t.coat(lambda p: np.abs(p[..., 1] - .17) - .045, CREAM, .01)
    for s in (1, -1):
        t.put(can((s * .27, .72, .16), .20, .035, .03, axis=2, turn=rot(yaw=s * 12)), tin, .02)
        t.coat(can((s * .27, .72, .20), .125, .04, .02, axis=2), "ffd0c4", .01)
        t.put(ellipsoid((s * .15, .46, .56), (.075, .095, .06)), WHITE, .01); t.coat(ellipsoid((s * .14, .46, .62), (.04, .055, .05)), INK, .01)
        for z in (.30, -.34):
            t.put(can((s * .36, .11, z), .14, .05, .03, axis=0), INK).put(can((s * .42, .11, z), .06, .03, .01, axis=0), GOLD, .01)
    t.put(limb((0, .66, -.30), (0, .84, -.36), .045, .045), GOLD)
    for s in (1, -1):
        t.put(ring((s * .11, .88, -.37), .085, .036, axis=2), GOLD, .01)
    t.put(curve([(0, .24, -.60), (.10, .30, -.80), (-.04, .44, -.90)], [.045, .04, .03]), INK, .02)
    return t


def alarm_clock():
    """It rings and yawns at you. 1.5 m tall, face toward +Z."""
    t = Toy("alarm_clock", (-.76, -.04, -.40), (.76, 1.62, .42), .030)
    t.near = 0.004  # many at once, or far away
    t.put(can((0, .74, 0), .60, .24, .07, axis=2), "2fb7a6")
    t.put(can((0, .74, .20), .49, .06, .02, axis=2), "fff6e0", .01)
    for s in (1, -1):
        lean = rot(roll=-s * 28)
        t.put(lambda p, s=s: smax(ellipsoid((s * .34, 1.30, 0), (.25, .22, .25), rot(roll=-s * 28))(p), .30 - ((p - V(s * .34, 1.30, 0)) @ V(s * .47, .88, 0) + .36), .03), GOLD)
        t.put(limb((s * .30, .24, 0), (s * .44, .04, .02), .09, .10), INK, .02)
        t.put(ellipsoid((s * .185, .86, .27), (.115, .13, .05)), WHITE, .005); t.coat(ellipsoid((s * .16, .83, .31), (.055, .07, .05)), INK, .01)
        t.put(box((s * .19, 1.00, .29), (.145, .035, .035), .025, rot(roll=s * -22)), INK, .005)
    t.put(limb((0, 1.30, 0), (0, 1.48, 0), .04, .04), STEEL).put(can((0, 1.50, 0), .07, .13, .03, axis=0), CORAL, .01)
    t.coat(ellipsoid((0, .56, .27), (.17, .10, .08)), "b8405a", .01)
    for a in range(12):
        d = (math.cos(math.radians(a * 30)) * .42, math.sin(math.radians(a * 30)) * .42)
        t.coat(ellipsoid((d[0], .74 + d[1], .27), (.032, .032, .05)), INK, .01)
    return t


def gold_star():
    """The rare one: a golden star with wings."""
    t = Toy("gold_star", (-1.10, -.66, -.26), (1.10, .72, .30), .030)
    t.near = 0.003  # many at once, or far away
    t.put(star((0, 0, 0), .62, .13, .07), "ffc531")
    for s in (1, -1):
        for i, (l, up) in enumerate(((.62, .34), (.56, .12), (.42, -.06))):
            t.put(limb((s * .34, .06 - i * .05, -.06), (s * (.34 + l), up, -.12), .075, .085), WHITE, .02)
        t.put(ellipsoid((s * .13, .08, .13), (.065, .095, .05)), INK, .005)
    t.coat(curve([(-.13, -.10, .14), (0, -.17, .15), (.13, -.10, .14)], [.025, .03, .025]), INK, .008)
    return t


def zed():
    """A sleepy Z, a pillow of a letter."""
    t = Toy("zed", (-.46, -.50, -.20), (.46, .50, .20), .034)
    t.put(limb((-.27, .30, 0), (.27, .30, 0), .125, .125), "8fb4ff").put(limb((.25, .26, 0), (-.25, -.26, 0), .125, .125), "8fb4ff", .03).put(limb((-.27, -.30, 0), (.27, -.30, 0), .125, .125), "8fb4ff", .03)
    return t


def target_board():
    """A bullseye on a spring, 1.9 m. Face toward +Z."""
    t = Toy("target_board", (-.70, -.04, -.44), (.70, 2.02, .46), .030)
    t.near = 0.0035  # many at once, or far away
    t.put(can((0, 1.32, 0), .62, .07, .04, axis=2), "ff5a4f")
    for r, c in ((.46, WHITE), (.31, "ff5a4f"), (.15, GOLD)):
        t.coat(can((0, 1.32, .06), r, .06, .01, axis=2), c, .012)
    for i in range(5):
        t.put(ring((0, .20 + i * .115, 0), .125, .035), STEEL, .01)
    t.put(can((0, .07, 0), .36, .08, .04), NAVY)
    return t


def sock_monster():
    """The one that eats single socks: a giant striped sock in the seat of a robot vacuum cleaner. Looks toward +Z, 4 m tall."""
    t = Toy("sock_monster", (-1.75, -.10, -1.75), (1.75, 4.45, 2.05), .062)
    t.near = 0.008  # many at once, or far away
    wool, stripe = "7b5fe0", "ffd35a"
    t.put(can((0, .34, 0), 1.45, .30, .14), "eef0f6").put(can((0, .16, 0), 1.55, .12, .08), INK).put(can((0, .68, 0), 1.05, .10, .08), "ff914f")
    for s in (1, -1):
        t.put(ellipsoid((s * .55, .42, 1.40), (.16, .16, .10)), "ff5a4f", .01)
    body = curve([(0, .6, -.10), (0, 1.7, -.25), (0, 2.8, -.20), (0, 3.45, .25)], [.92, .74, .78, .86])
    t.put(body, wool, .06)
    t.put(ellipsoid((0, 3.42, .62), (1.02, .62, .92)), wool, .20)   # upper jaw
    t.put(ellipsoid((0, 2.62, .72), (.86, .34, .86)), wool, .14)    # lower jaw
    t.cut(ellipsoid((0, 2.98, 1.05), (.86, .22, .95)), .05)
    t.coat(ellipsoid((0, 2.98, 1.00), (.90, .30, 1.0)), "8a2145", .04)
    t.put(ellipsoid((0, 2.82, 1.10), (.36, .10, .62)), "ff7d96", .03)
    for i in range(-3, 4):  # felt teeth
        z = 1.42 - .045 * i * i
        t.put(limb((i * .24, 3.10, z), (i * .24, 2.95, z), .10, .035), WHITE, .01)
    for y in (1.05, 1.65, 2.25):
        t.coat(lambda p, y=y: np.maximum(np.abs(p[..., 1] - y) - .15, np.hypot(p[..., 0], p[..., 2] + .2) - 1.1), stripe, .04)
    t.put(can((.42, 3.98, .72), .34, .10, .05, axis=2, turn=rot(pitch=-20)), WHITE, .02).put(can((-.44, 3.92, .74), .27, .10, .05, axis=2, turn=rot(pitch=-20)), "8fe0c0", .02)
    t.coat(ellipsoid((.42, 3.98, .88), (.13, .14, .14)), INK, .02); t.coat(ellipsoid((-.44, 3.92, .88), (.10, .11, .14)), INK, .02)
    for s in (1, -1):
        t.put(box((s * .44, 4.26, .74), (.36, .07, .10), .05, rot(roll=s * -20)), INK, .01)
        t.put(curve([(s * .72, 1.75, .0), (s * 1.30, 1.65, .35), (s * 1.35, 2.15, .85)], [.24, .22, .27]), wool, .06)
        t.coat(ellipsoid((s * 1.35, 2.20, .88), (.34, .30, .34)), stripe, .04)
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


def monitor():
    """A wide screen on a foot, 5 m wide, 3.6 m high. The picture is a plane the game puts on it (4.5 x 2.3 at height 2.2, z .16)."""
    t = Toy("monitor", (-2.65, -.05, -1.0), (2.65, 3.75, 1.0), .034)
    t.put(box((0, 2.2, 0), (2.5, 1.38, .13), .10), INK)
    t.cut(box((0, 2.2, .18), (2.30, 1.18, .06), .03), .01)
    t.put(limb((0, 1.5, -.25), (0, .15, -.35), .20, .22), INK, .05).put(can((0, .08, -.1), .85, .08, .06), INK, .05)
    t.coat(box((0, .93, .14), (.35, .03, .05), .02), SKY, .02)
    return t


def pawn():
    t = Toy("pawn", (-.95, -.05, -.95), (.95, 3.0, .95), .026)
    t.put(can((0, .22, 0), .85, .22, .12), CORAL).put(can((0, 1.05, 0), .62, .85, .1, top=.26), CORAL, .10)
    t.put(ring((0, 1.88, 0), .30, .12), CORAL, .05).put(ellipsoid((0, 2.35, 0), (.56, .56, .56)), CORAL, .05)
    return t


# ---- the five buildings in the lobby. A door is 2.4 wide and 2.6 high, in the middle of the front (+Z). ----

def _door(t, z, deep=1.2, wide=1.2, high=2.6):
    t.cut(lambda p: smax(np.minimum(box((0, high / 2 - .6, z), (wide, high / 2, deep), .05)(p), can((0, high - wide, z), wide, deep, .05, axis=2)(p)), -p[..., 1] - .2, .02), .04)


def house_board():
    """The box of a board game, standing up: 9 m wide, 7 m high."""
    t = Toy("house_board", (-4.9, -.05, -1.75), (4.9, 7.9, 2.15), .058)
    t.put(box((0, 3.1, 0), (4.2, 3.1, 1.25), .16), NAVY)
    t.put(box((0, 3.1, -.75), (4.42, 3.3, .75), .16), CORAL, .02)
    tiles = [(-3.35, .75), (-3.45, 1.75), (-3.2, 2.75), (-3.45, 3.75), (-2.9, 4.65), (-1.95, 5.15), (-.95, 5.45), (.1, 5.3), (1.1, 5.5), (2.1, 5.2), (3.0, 4.7), (3.45, 3.8), (3.2, 2.8), (3.45, 1.8), (3.3, .8)]
    for i, (x, y) in enumerate(tiles):
        t.put(box((x, y, 1.24), (.40, .40, .10), .10, rot(roll=14 * math.sin(i * 2.4))), (YELLOW, SKY, CREAM, LIME, CORAL)[i % 5], .01)
    t.put(box((0, 4.02, 1.42), (2.75, .62, .30), .16), INK, .02)
    t.coat(lambda p: np.maximum(np.abs(box((0, 4.02, 1.42), (2.62, .49, .30), .1)(p)) - .05, 1.6 - p[..., 2]), YELLOW, .03)
    t.put(lambda p: np.maximum(np.minimum(box((0, .75, 1.2), (1.45, 1.3, .32), .1)(p), can((0, 1.65, 1.2), 1.45, .32, .1, axis=2)(p)), -p[..., 1]), YELLOW, .02)
    _door(t, 1.2)
    for x, y, a, c in ((-1.9, 6.95, 18, WHITE), (.1, 7.0, -12, CORAL)):
        r = rot(yaw=a, roll=a * .5)
        t.put(box((x, y, -.1), (.62, .62, .62), .18, r), c)
        dot = INK if c == WHITE else WHITE
        for u, v in ((-.3, -.3), (.3, .3), (0, 0), (-.3, .3), (.3, -.3)):
            t.coat(ellipsoid(tuple(V(x, y, -.1) + r @ V(u, v, .62)), (.12, .12, .12)), dot, .02)
        t.coat(ellipsoid(tuple(V(x, y, -.1) + r @ V(0, .62, 0)), (.16, .16, .16)), dot, .02)
    t.put(can((2.3, 6.55, -.1), .55, .2, .1), LIME).put(can((2.3, 7.0, -.1), .42, .5, .1, top=.2), LIME, .06).put(ellipsoid((2.3, 7.5, -.1), (.36, .36, .36)), LIME, .04)
    return t


def house_games():
    """An arcade machine you can walk into: 5.6 m wide, 7 m high. Its picture is a plane of 3.9 x 2.2."""
    t = Toy("house_games", (-3.05, -.05, -1.85), (3.05, 7.2, 2.65), .05)
    for s in (1, -1):
        t.put(box((s * 2.55, 3.5, -.15), (.26, 3.5, 1.6), .14), CORAL)
    t.put(box((0, 3.3, -.55), (2.4, 3.3, 1.15), .1), INK)
    t.put(box((0, 1.4, .3), (2.4, 1.4, 1.0), .1), PLUM)
    t.put(box((0, 3.0, .95), (2.42, .20, 1.05), .12, rot(pitch=10)), NAVY, .02)
    t.put(box((0, 6.35, .35), (2.42, .55, 1.0), .14), INK, .02)
    t.coat(lambda p: np.maximum(np.abs(box((0, 6.35, .35), (2.28, .42, 1.0), .1)(p)) - .05, 1.2 - p[..., 2]), LIME, .03)
    t.put(limb((-1.4, 3.1, 1.2), (-1.45, 3.75, 1.3), .08, .08), STEEL).put(ellipsoid((-1.46, 3.85, 1.32), (.26, .26, .26)), CORAL)
    for x, z, c in ((.25, 1.15, YELLOW), (.85, .95, SKY), (1.45, 1.15, LIME), (.85, 1.45, CORAL)):
        t.put(ellipsoid((x, 3.16 + (1.2 - z) * .16, z), (.22, .13, .22)), c)
    _door(t, 1.1, 1.0)
    t.put(ring((0, 1.4, 1.31), 1.33, .06, 2), INK, .01).cut(box((0, .7, 1.31), (1.6, .72, .3), .01), .01)
    return t


def house_looks():
    """A wardrobe with its doors open and a pile of hat boxes on top: 7 m wide, 7 m high."""
    t = Toy("house_looks", (-3.95, -.05, -1.7), (3.95, 7.7, 2.35), .054)
    t.put(box((0, 3.05, -.2), (2.45, 3.05, 1.25), .14), MINT)
    t.put(box((0, 6.1, -.1), (2.7, .20, 1.45), .12), CREAM).put(box((0, .16, -.1), (2.6, .16, 1.4), .08), CREAM)
    t.cut(box((0, 3.1, .5), (2.12, 2.72, 1.2), .06), .02)
    t.put(can((0, 5.25, .1), .07, 2.2, .03, axis=0), STEEL)
    for x, c, w, h in ((-1.65, CORAL, .40, .80), (-.9, NAVY, .36, .9), (-.15, YELLOW, .38, .72), (.6, PLUM, .36, .86), (1.4, SKY, .42, .76)):
        t.put(box((x, 5.15 - h, .15), (w * .72, h * .92, .24), .14), c, .02).put(limb((x - w * .6, 4.98, .15), (x + w * .6, 4.98, .15), .17, .17), c, .08)
        t.put(limb((x, 5.0, .15), (x, 5.28, .15), .03, .03), STEEL)
    for s in (1, -1):
        r = rot(yaw=s * 32)
        t.put(box((s * 3.05, 3.1, 1.35), (.75, 2.75, .10), .07, r), MINT)
        t.put(box((s * 3.05 - s * .02, 3.15, 1.44), (.56, 2.45, .06), .04, r), "cfeaf5", .01)
        t.put(ellipsoid((s * 3.52, 3.0, 1.22), (.13, .13, .13)), YELLOW)
    t.put(can((-1.35, 6.75, -.1), .85, .48, .08), CORAL).put(can((-1.35, 7.18, -.1), .92, .10, .05), CREAM)
    t.put(can((.75, 6.62, -.1), .72, .36, .08), PLUM).put(can((.75, 6.95, -.1), .79, .09, .05), YELLOW)
    t.put(lambda p: smax(ellipsoid((.75, 7.02, -.1), (.55, .5, .55))(p), 7.02 - p[..., 1], .03), INK).put(box((.75, 7.06, .5), (.36, .035, .30), .03), INK, .04)
    return t


def house_setup():
    """A PC with its lights on: 4.4 m wide, 6 m high. Two fans over the door; the lit rings are the game's."""
    t = Toy("house_setup", (-2.3, -.05, -2.0), (2.3, 6.3, 1.85), .046)
    t.put(box((0, 3.1, -.1), (2.1, 2.95, 1.7), .16), INK)
    t.put(box((0, 3.15, 1.52), (1.86, 2.72, .16), .10), "433f5c", .01)
    for x in (-.95, .95):
        t.cut(can((x, 4.65, 1.75), .78, .22, .04, axis=2), .02)
        for a in range(7):
            r = rot(roll=a * 360 / 7)
            c = V(x, 4.65, 1.58) + r @ V(.40, 0, 0)
            t.put(ellipsoid(tuple(c), (.34, .15, .05), r @ rot(pitch=28)), STEEL, .01)
        t.put(can((x, 4.65, 1.60), .16, .09, .04, axis=2), CREAM, .01)
    t.put(box((0, 3.32, 1.62), (1.62, .30, .16), .10), NAVY, .02)
    _door(t, 1.5, .9)
    for x in (-1.4, 1.4):
        t.put(can((x, .1, -.1), .3, .12, .04), STEEL)
    t.put(can((-1.3, 6.08, .9), .24, .09, .05), CORAL)
    for x in (-.4, .1, .6):
        t.cut(box((x, 6.05, .9), (.16, .10, .07), .02), .01)
    return t


def house_stats():
    """A cup as big as a house, on a plinth with a door: 6 m wide, 8.4 m high."""
    t = Toy("house_stats", (-3.4, -.05, -2.2), (3.4, 8.7, 2.5), .054)
    t.put(box((0, .22, 0), (3.0, .22, 1.95), .10), CREAM)
    t.put(box((0, 2.0, -.05), (2.62, 1.75, 1.62), .10), "5b4478")
    for s in (1, -1):  # corner posts
        t.put(box((s * 2.45, 2.0, 1.45), (.24, 1.75, .24), .07), PLUM, .02)
        t.put(can((s * 2.45, 3.95, 1.45), .20, .16, .05), YELLOW)
        t.put(ellipsoid((s * 2.45, 4.25, 1.45), (.24, .24, .24)), YELLOW, .03)
    t.put(box((0, 3.75, -.05), (2.9, .16, 1.9), .07), CREAM, .01)
    t.put(box((0, 3.32, 1.62), (2.0, .34, .14), .10), INK, .02)
    t.coat(lambda p: np.maximum(np.abs(box((0, 3.32, 1.62), (1.89, .23, .14), .06)(p)) - .035, 1.68 - p[..., 2]), YELLOW, .02)
    # the cup
    t.put(can((0, 4.05, -.1), 1.25, .20, .10), PLUM).put(can((0, 4.62, -.1), .34, .55, .12, top=.24), YELLOW, .16)
    at, r = V(0, 6.75, -.1), 1.62
    cup = lambda p: np.linalg.norm((p - at) * V(1, .80, 1), axis=-1) - r
    t.put(lambda p: np.maximum(cup(p) * .85, p[..., 1] - 7.45), YELLOW, .12)
    t.cut(lambda p: np.maximum((cup(p) + .24) * .85, 6.35 - p[..., 1]), .05)
    t.put(ring((0, 7.42, -.1), 1.50, .16), "ffe08a", .04)
    for s in (-1, 1):
        t.put(curve([(s * 1.42, 7.05, -.1), (s * 2.42, 6.85, -.1), (s * 2.14, 5.78, -.1), (s * 1.04, 5.42, -.1)], [.20, .22, .21, .17]), YELLOW, .10)
    t.put(star((0, 6.25, 1.50), .62, .16, .08), CREAM, .03)
    _door(t, 1.3)
    t.coat(lambda p: np.maximum(np.maximum(np.abs(np.minimum(box((0, .7, 1.55), (1.2, 1.3, .4), .05)(p), can((0, 1.4, 1.55), 1.2, .4, .05, axis=2)(p)) - .12) - .10, 1.45 - p[..., 2]), .3 - p[..., 1]), YELLOW, .02)
    return t


ALL = ["bed", "bunny", "robot", "rocket", "toy_box", "mushroom_lamp", "train", "books", "rings", "ball", "slipper", "duck", "snow_globe",
       "pillow", "flashlight", "star_light", "block_star", "block_moon", "block_dot", "block_plus", "crayon", "pencil", "screwdriver",
       "tape", "gear", "die", "trophy", "flags", "button", "cat_sleep", "cat_awake", "cat_paw", "vacuum", "banana",
       "chair", "guitar", "speaker", "crate", "mug", "plant", "sneaker", "basketball", "skateboard", "gamepad", "lava_lamp", "backpack", "soda",
       "cap", "headphones", "monitor", "pawn", "house_board", "house_games", "house_looks", "house_setup", "house_stats",
       "coaster_car", "coaster_frame", "foam_blaster", "foam_dart", "dust_bunny", "windup_mouse", "alarm_clock", "gold_star", "zed", "target_board", "sock_monster"]


def build(name, coarse=1.0):
    # The pictures on the tiles lie there twenty times, and nobody comes close to a stall: bigger triangles will do.
    coarse = max(coarse, 1.9 if name.startswith("sign_") else 1.45 if name.startswith("shop_") else 1.0)
    t = globals()[name](); t.step *= coarse; t.bake()


# ---- the room of somebody of seventeen (0.10.0) -----------------------------------------------

INK, STEEL, SAND, CORAL, LIME = "2d2a3e", "8d95a8", "e3c49a", "ff6f61", "b6e04a"
NAVY, SKY, MINT, PLUM = "34406f", "5cc3ea", "6fd3b5", "6a4a9c"


def chair():
    """A racing chair for playing games, 3.8 m: the big soft shape at the back of many rooms."""
    t = Toy("chair", (-1.75, -.05, -1.75), (1.75, 3.9, 1.75), .036)
    for a in range(5):
        d = rot(yaw=a * 72) @ V(0, 0, 1)
        t.put(limb((0, .42, 0), (d[0] * 1.3, .30, d[2] * 1.3), .16, .11), INK, .05)
        t.put(ellipsoid((d[0] * 1.35, .16, d[2] * 1.35), (.18, .17, .18)), STEEL)
    t.put(can((0, .85, 0), .15, .42, .04), STEEL)
    t.put(box((0, 1.38, .15), (1.02, .24, 1.02), .2), INK).put(box((0, 1.52, .22), (.62, .18, .86), .16), CORAL, .04)
    for s in (1, -1):
        t.put(ellipsoid((s * .88, 1.56, .2), (.24, .24, .95)), INK, .06)
        t.put(limb((s * 1.15, 1.45, -.15), (s * 1.28, 2.0, -.1), .11, .11), STEEL, .03)
        t.put(box((s * 1.28, 2.1, .1), (.18, .12, .62), .1), INK)
    lean = rot(pitch=-9)
    t.put(box((0, 2.62, -.86), (.84, 1.18, .22), .2, lean), INK, .05)
    for s in (1, -1):
        t.put(ellipsoid((s * .80, 2.45, -.70), (.26, .85, .26), lean), INK, .10)
        t.put(ellipsoid((s * .62, 3.30, -.86), (.30, .40, .24), lean), INK, .12)
        t.coat(box((s * .38, 2.62, -.62), (.075, 1.3, .3), .03, lean), CORAL, .03)
    t.put(ellipsoid((0, 3.18, -.70), (.44, .26, .17), lean), CORAL, .02)
    t.put(ellipsoid((0, 2.02, -.52), (.56, .27, .18), lean), CORAL, .02)
    return t


def guitar():
    """An electric guitar on its stand, 3.9 m."""
    t = Toy("guitar", (-1.35, -.05, -.95), (1.35, 3.95, .75), .03)
    r = rot(pitch=-8)
    on = lambda shape: (lambda p: shape((p - V(0, .35, 0)) @ r))
    body = lambda p: smax(smin(smin(ellipsoid((0, .55, 0), (.92, .62, 1.0))(p), ellipsoid((.05, 1.25, 0), (.70, .52, 1.0))(p), .18),
                               np.minimum(limb((-.5, 1.3, 0), (-.62, 1.78, 0), .22, .12)(p), limb((.52, 1.3, 0), (.62, 1.62, 0), .20, .12)(p)), .16), np.abs(p[..., 2]) - .15, .08)
    t.put(on(body), CORAL)
    t.put(on(lambda p: smax(smin(ellipsoid((.12, .62, .1), (.62, .40, 1.))(p), ellipsoid((.28, 1.1, .1), (.32, .42, 1.))(p), .15), np.abs(p[..., 2] - .155) - .025, .02)), CREAM, .005)
    t.put(on(box((0, 2.1, .16), (.125, 1.12, .07), .04)), "a8693f", .01)
    t.coat(on(box((0, 2.1, .24), (.125, 1.12, .05), .01)), INK, .015)
    for y in (1.35, 1.62, 1.88, 2.13, 2.37, 2.60, 2.82, 3.02):
        t.coat(on(box((0, y, .24), (.14, .016, .06), .005)), STEEL, .012)
    t.put(on(box((.03, 3.35, .12), (.20, .24, .06), .06, rot(roll=-8))), CORAL, .04)
    for k in range(3):
        for s in (1, -1):
            t.put(on(ellipsoid((s * .27 + .03, 3.2 + k * .15, .12), (.07, .045, .045))), CREAM)
    for y in (.72, 1.08):
        t.put(on(box((0, y, .19), (.24, .07, .04), .03)), INK)
    t.put(on(box((0, .42, .19), (.26, .05, .05), .03)), STEEL)
    for x, y in ((.42, .45), (.58, .62)):
        t.put(on(can((x, y, .20), .07, .05, .02, axis=2)), INK)
    for x in (-.06, 0, .06):
        t.put(on(limb((x, .42, .25), (x, 3.2, .235), .011, .011)), WHITE, .002)
    for s in (1, -1):
        t.put(curve([(s * .25, .55, -.25), (s * .55, .25, .0), (s * .75, .06, .42)], [.07, .07, .07]), INK, .03)
        t.put(limb((s * .4, .42, -.12), (s * .4, .40, .38), .07, .07), INK, .03)
    t.put(limb((0, 1.3, -.42), (0, .08, -.80), .07, .07), INK, .03).put(limb((-.3, .5, -.3), (.3, .5, -.3), .07, .07), INK, .03).put(limb((0, .5, -.3), (0, 1.3, -.42), .07, .07), INK, .03)
    return t


def speaker():
    """A box as big as an alien with two cones. Stacks."""
    t = Toy("speaker", (-.85, -.05, -.85), (.85, 1.65, .92), .02)
    t.put(box((0, .8, 0), (.8, .8, .78), .10), INK)
    t.coat(lambda p: np.abs(p[..., 1] - 1.52) - .035, SKY, .02)
    for y, r, color in ((.60, .46, CORAL), (1.24, .20, SKY)):
        t.cut(can((0, y, .82), r, .10, .03, axis=2), .02)
        t.put(ring((0, y, .77), r, .055, 2), STEEL, .01)
        t.put(can((0, y, .72), r * .92, .05, .03, axis=2), PLUM)
        t.put(ellipsoid((0, y, .74), (r * .48, r * .48, .09)), color, .01)
    return t


def crate():
    """A crate of records. Stacks under a speaker, but not on top of anything soft."""
    t = Toy("crate", (-.85, -.05, -.85), (.85, 1.75, .85), .03)
    t.put(box((0, .62, 0), (.8, .62, .8), .08), MINT)
    t.cut(box((0, .78, 0), (.68, .66, .68), .05), .02)
    for axis, side in ((0, 1), (0, -1), (2, 1), (2, -1)):
        for x in (-.36, .36):
            for y in (.36, .74):
                c, h = [x, y, x], [.26, .10, .26]
                c[axis] = side * .78; h[axis] = .2
                t.cut(box(c, h, .06), .015)
        c, h = [0, 1.06, 0], [.30, .07, .30]
        c[axis] = side * .78; h[axis] = .2
        t.cut(box(c, h, .06), .015)
    for i, color in enumerate((CORAL, CREAM, NAVY, YELLOW, SKY, PLUM, ORANGE)):
        z = -.54 + i * .18
        t.put(box((0, .82 + .03 * math.sin(i * 2.1), z), (.60, .72, .075), .02, rot(pitch=-5)), color, .002)
    return t


def mug():
    t = Toy("mug", (-.75, -.05, -.65), (1.05, 1.5, .65), .018)
    t.put(can((0, .68, 0), .58, .68, .08, top=.62), NAVY)
    t.cut(can((0, 1.0, 0), .50, .52, .05), .03)
    t.put(can((0, 1.02, 0), .50, .04, .02), "7a4a34")
    t.put(ring((.66, .72, 0), .30, .085, 2), NAVY, .04)
    t.coat(lambda p: np.maximum(np.abs(p[..., 1] - .68) - .16, .4 - np.linalg.norm(p[..., [0, 2]], axis=-1)), CORAL, .02)
    return t


def plant():
    """A tall green plant in a pot, 2.9 m."""
    t = Toy("plant", (-1.45, -.05, -1.45), (1.45, 3.05, 1.45), .03)
    t.put(can((0, .48, 0), .46, .48, .08, top=.62), CREAM)
    t.coat(lambda p: np.abs(p[..., 1] - .42 - .10 * (np.abs((np.arctan2(p[..., 0], p[..., 2]) * 8 / (2 * math.pi)) % 1 - .5) * 4 - 1)) - .05, CORAL, .02)
    t.put(can((0, .90, 0), .50, .05, .03), "6b4636")
    for a, high, out, size in ((0, 2.35, .55, 1.0), (62, 1.95, .75, .9), (128, 2.5, .35, .95), (190, 1.75, .85, .95), (250, 2.2, .60, .9), (310, 1.5, .85, .8), (95, 1.35, .8, .7)):
        r = rot(yaw=a)
        tip = lambda x, y, z: tuple(r @ V(x, y, z))
        t.put(curve([(0, .85, 0), tip(0, high * .62, out * .35), tip(0, high, out)], [.05, .045, .04]), "4f9a5a", .02)
        leaf = r @ rot(pitch=38)
        c = r @ V(0, high + .05, out + .25 * size)
        t.put(ellipsoid(tuple(c), (.36 * size, .055, .50 * size), leaf), "57b56a", .02)
        t.coat(ellipsoid(tuple(c), (.03, .3, .46 * size), leaf), "8fdc8c", .02)
    return t


def sneaker():
    """A high sneaker, toe toward +Z, 3 m long. Never tied."""
    t = Toy("sneaker", (-.95, -.05, -1.7), (.95, 1.95, 1.75), .026)
    sole = lambda p: smax(smin(ellipsoid((0, .2, .85), (.72, 1.0, .85))(p), ellipsoid((0, .2, -.75), (.60, 1.0, .85))(p), .5), np.abs(p[..., 1] - .17) - .17, .05)
    t.put(sole, WHITE)
    t.coat(lambda p: np.abs(p[..., 1] - .20) - .035, CORAL, .02)
    upper = lambda p: smax(smin(ellipsoid((0, .30, .72), (.66, .62, .86))(p), smin(ellipsoid((0, .45, -.55), (.57, .85, .85))(p), can((0, 1.15, -.72), .50, .62, .12)(p), .25), .35), .30 - p[..., 1], .04)
    t.put(upper, NAVY, .02)
    t.cut(can((0, 1.62, -.72), .38, .55, .08), .05)
    t.coat(ellipsoid((0, .40, 1.22), (.60, .42, .42)), WHITE, .03)
    t.put(limb((0, .98, .30), (0, 1.80, -.22), .22, .24), CREAM, .04)
    for k in range(4):
        y, z = .92 + k * .20, .36 - k * .13
        t.put(limb((-.34, y - .02, z - .04), (.34, y - .02, z - .04), .05, .05), WHITE, .01)
    t.put(curve([(.3, 1.5, -.02), (.62, 1.25, .25), (.72, .75, .3)], [.045, .045, .045]), WHITE, .01)
    for s in (1, -1):
        t.coat(star((s * .52, .98, -.72), .24, .3, .02, axis=0), CORAL, .02)
    return t


def basketball():
    t = Toy("basketball", (-1.25, -.05, -1.25), (1.25, 2.45, 1.25), .026)
    r = rot(pitch=24, roll=18)

    def ball_of(p):
        q = (p - V(0, 1.2, 0)) @ r
        seams = np.minimum(np.minimum(np.abs(q[..., 0]), np.abs(q[..., 1])), np.minimum(np.abs(np.hypot(q[..., 0] - 1.05, q[..., 1] * .9) - .72), np.abs(np.hypot(q[..., 0] + 1.05, q[..., 1] * .9) - .72)))
        return np.linalg.norm(q, axis=-1) - 1.2 + .03 * np.exp(-(seams / .035) ** 2), seams
    t.put(lambda p: ball_of(p)[0], ORANGE)
    t.coat(lambda p: ball_of(p)[1] - .035, INK, .02)
    return t


def skateboard():
    """Lies along X, 3.3 m long."""
    t = Toy("skateboard", (-1.85, -.05, -.55), (1.85, 1.0, .55), .02)

    def deck(p):
        q = p.copy()
        q[..., 1] = p[..., 1] - .52 - .55 * np.clip(np.abs(p[..., 0]) - 1.1, 0, None) ** 1.35
        d = np.hypot(np.clip(np.abs(q[..., 0]) - 1.32, 0, None), q[..., 2]) - .44
        return smax(d, np.abs(q[..., 1]) - .045, .03) * .85
    t.put(deck, SAND)
    t.coat(lambda p: np.where(p[..., 1] > .52 + .55 * np.clip(np.abs(p[..., 0]) - 1.1, 0, None) ** 1.35, -1., 1.) * .03, INK, .02)
    t.coat(star((0, .60, 0), .34, .12, .02, axis=1), LIME, .02)
    for x in (-.95, .95):
        t.put(box((x, .38, 0), (.14, .10, .16), .04), STEEL).put(can((x, .25, 0), .06, .42, .02, axis=2), STEEL, .02)
        for z in (-.36, .36):
            t.put(can((x, .20, z), .20, .11, .06, axis=2), CORAL).put(can((x, .20, z * 1.33), .07, .02, .01, axis=2), WHITE)
    return t


def gamepad():
    """A controller lying on its back, 3 m wide."""
    t = Toy("gamepad", (-1.75, -.05, -1.2), (1.75, 1.15, 1.35), .026)
    t.put(lambda p: smax(ellipsoid((0, .42, -.15), (1.35, .42, .85))(p), ellipsoid((0, .42, -.15), (3, .40, .70))(p), .1), WHITE)
    for s in (1, -1):
        t.put(limb((s * 1.0, .42, -.05), (s * 1.28, .34, .88), .44, .30), WHITE, .14)
        t.put(can((s * .46, .78, .28), .24, .12, .04), INK).put(can((s * .46, .93, .28), .20, .06, .05), PLUM)
        t.put(box((s * .92, .56, -.88), (.36, .15, .12), .08), INK, .02)
    t.put(box((-.95, .84, -.22), (.27, .07, .085), .03), INK).put(box((-.95, .84, -.22), (.085, .07, .27), .03), INK)
    for x, z, color in ((0, .22, MINT), (.22, 0, CORAL), (0, -.22, YELLOW), (-.22, 0, SKY)):
        t.put(ellipsoid((.95 + x, .84, -.22 + z), (.105, .08, .105)), color)
    t.put(box((0, .82, -.32), (.34, .04, .20), .04), INK).coat(box((0, .86, -.32), (.36, .05, .02), .01), SKY, .02)
    return t


def lava_lamp():
    """Glows. 2.8 m."""
    t = Toy("lava_lamp", (-.95, -.05, -.95), (.95, 2.9, .95), .026)
    t.put(can((0, .42, 0), .72, .42, .08, top=.42), INK)
    t.put(can((0, 1.55, 0), .50, .78, .10, top=.33), "ff8f7a")
    for x, y, r in ((.10, 1.12, .30), (-.12, 1.62, .24), (.08, 2.02, .19)):
        t.coat(lambda p, x=x, y=y, r=r: np.hypot(p[..., 0] - x, p[..., 1] - y) - r, "ffe08a", .05)
        t.coat(lambda p, x=x, y=y, r=r: np.hypot(p[..., 2] + x, p[..., 1] - y - .1) - r, "ffe08a", .05)
    t.put(can((0, 2.52, 0), .36, .24, .08, top=.20), INK)
    return t


def backpack():
    """Open at the top, full of things. 3 m, as wide as a chest."""
    t = Toy("backpack", (-1.85, -.05, -1.25), (1.85, 3.2, 1.45), .036)
    t.put(lambda p: smax(ellipsoid((0, 1.15, 0), (1.55, 1.5, 1.05))(p), -p[..., 1] + .02, .15), PLUM)
    t.cut(ellipsoid((0, 2.55, 0), (1.15, .55, .75)), .08)
    t.put(ring((0, 2.10, 0), 1.02, .10, 1, rot(pitch=6)), INK, .05)
    t.put(lambda p: smax(ellipsoid((0, .85, .85), (1.05, .75, .48))(p), -p[..., 1] + .12, .1), "8763c2", .03)
    t.coat(curve([(-.92, 1.05, 1.0), (0, 1.35, 1.35), (.92, 1.05, 1.0)], [.05, .05, .05]), LIME, .03)
    t.put(limb((.55, 1.22, 1.24), (.58, .92, 1.36), .055, .07), LIME)
    for s in (1, -1):
        t.put(lambda p, s=s: ellipsoid((s * 1.42, .75, .1), (.30, .62, .52))(p), "8763c2", .04)
        t.put(curve([(s * .55, 2.2, -.7), (s * .75, 1.6, -1.05), (s * .7, .6, -.85)], [.14, .15, .12]), INK, .05)
    t.put(curve([(-.3, 2.45, -.85), (0, 2.75, -.9), (.3, 2.45, -.85)], [.08, .08, .08]), INK, .04)
    t.put(box((-.55, 2.25, -.05), (.10, .72, .52), .05, rot(roll=10)), CORAL).put(box((-.30, 2.3, .0), (.10, .78, .48), .05, rot(roll=4)), CREAM).put(box((-.05, 2.2, -.05), (.09, .7, .5), .05, rot(roll=-3)), SKY)
    t.put(can((.62, 2.2, .1), .24, .75, .08), MINT).put(can((.62, 2.95, .1), .15, .12, .05), INK)
    return t


def soda():
    """A can, 2.3 m."""
    t = Toy("soda", (-.75, -.05, -.75), (.75, 2.35, .75), .022)
    t.put(can((0, 1.12, 0), .68, 1.05, .16), INK).put(can((0, 2.18, 0), .56, .06, .03), STEEL, .02).put(can((0, .06, 0), .56, .06, .03), STEEL, .02)
    t.cut(can((0, 2.27, 0), .48, .06, .02), .02).put(ellipsoid((0, 2.22, .14), (.13, .03, .20)), STEEL)
    zig = lambda p: np.abs(p[..., 1] - 1.12 - .42 * np.sin(np.arctan2(p[..., 0], p[..., 2]) * 2)) - .17
    t.coat(lambda p: np.maximum(zig(p), .5 - np.hypot(p[..., 0], p[..., 2])), LIME, .02)
    return t


def cap():
    """A bottle cap for the floor, 1.2 m across."""
    t = Toy("cap", (-.65, -.05, -.65), (.65, .4, .65), .014)
    t.put(lambda p: smax(np.hypot(p[..., 0], p[..., 2]) - .54 - .03 * np.cos(np.arctan2(p[..., 0], p[..., 2]) * 18), np.abs(p[..., 1] - .15) - .15, .05) * .8, CORAL)
    t.coat(star((0, .3, 0), .34, .06, .02, axis=1), CREAM, .02)
    return t


def headphones():
    """Big ones, lying down. 2.6 m."""
    t = Toy("headphones", (-1.45, -.05, -1.45), (1.45, .95, 1.35), .024)
    t.put(lambda p: smax(ring((0, .42, .05), 1.12, .13)(p), p[..., 2] - .55, .05), INK)
    t.put(lambda p: smax(ring((0, .42, .05), 1.02, .12)(p), p[..., 2] + .25, .05), SKY, .03)
    for s in (1, -1):
        r = rot(yaw=s * 12)
        t.put(can((s * 1.12, .46, .75), .44, .16, .08, axis=0, turn=r), INK, .03).put(can((s * .93, .46, .72), .40, .13, .10, axis=0, turn=r), PLUM, .02)
        t.put(can((s * 1.29, .46, .79), .26, .04, .02, axis=0, turn=r), SKY)
    return t


# ---- the big board (0.12.0): what you can buy, the emblems on the tiles, and four stalls ----------------

GOLD, LILAC, ROSE, LEAF = "f5b93a", "9a7fe0", "ff7fb5", "5fc46a"


def _die(t, at, half, body, dot, turn, one=None):
    c = V(*at)
    t.put(box(at, (half, half, half), half * .28, turn), body, .004)
    k = half / .5
    faces = {(1, 1): [(0, 0)] if one is None else one, (2, 1): [(-.22, -.22), (.22, .22), (0, 0)], (0, 1): [(-.22, -.22), (.22, .22), (-.22, .22), (.22, -.22)],
             (0, -1): [(-.2, -.2), (.2, .2)]}
    for (axis, side), dots in faces.items():
        for a, b in dots:
            q = [0, 0, 0]; o = [i for i in range(3) if i != axis]
            q[axis] = side * .52 * k; q[o[0]] = a * k; q[o[1]] = b * k
            p = tuple(c + np.array(turn) @ V(*q))
            t.cut(ellipsoid(p, (.10 * k,) * 3), .008); t.coat(ellipsoid(p, (.12 * k,) * 3), dot, .01)


def item_dice2():
    t = Toy("item_dice2", (-.75, -.05, -.45), (.75, 1.0, .45), .015)
    _die(t, (-.32, .34, 0), .29, WHITE, CORAL, rot(yaw=24, roll=-10)); _die(t, (.33, .56, -.05), .29, WHITE, CORAL, rot(yaw=-28, roll=16))
    return t


def item_dice3():
    t = Toy("item_dice3", (-.8, -.05, -.5), (.8, 1.25, .5), .016)
    _die(t, (-.36, .32, .05), .27, "ffd35a", INK, rot(yaw=20, roll=-8)); _die(t, (.36, .34, .05), .27, "ffd35a", INK, rot(yaw=-24, roll=10)); _die(t, (.0, .82, -.05), .27, "ffd35a", INK, rot(yaw=8, roll=-20))
    return t


def item_loaded():
    """A die that shows what you want: midnight blue, golden dots, a crown on top."""
    t = Toy("item_loaded", (-.6, -.05, -.6), (.6, 1.25, .6), .014)
    _die(t, (0, .44, 0), .40, "3f6fd8", GOLD, rot(yaw=-26, roll=6))
    r = rot(yaw=-26, roll=6)
    for i in range(6):
        a = i * math.pi / 3
        t.put(limb((.17 * math.sin(a) - .08, .88, .17 * math.cos(a)), (.24 * math.sin(a) - .10, 1.12, .24 * math.cos(a)), .055, .025), GOLD, .03).put(ellipsoid((.24 * math.sin(a) - .10, 1.14, .24 * math.cos(a)), (.045,) * 3), CORAL, .01)
    t.put(ring((-.08, .89, 0), .18, .065), GOLD, .03)
    return t


def item_plane():
    """A folded paper plane that climbs to the right."""
    t = Toy("item_plane", (-.95, -.05, -.65), (.95, 1.05, .65), .014)
    lean = rot(yaw=28, roll=24)
    c = V(0, .5, 0)

    def sheet(side):
        tip = rot(pitch=side * 14)

        def f(p):
            q = ((p - c) @ lean) @ tip
            wide = np.maximum(q[..., 0] * .46 + q[..., 2] * side * .89 - .37, np.maximum(-q[..., 0] - .78, -q[..., 2] * side - .01))
            return np.maximum(wide, np.abs(q[..., 1]) - .022) * .9
        return f

    def keel(p):
        q = (p - c) @ lean
        return np.maximum(np.maximum(q[..., 0] * .30 - q[..., 1] * .95 - .24, np.maximum(-q[..., 0] - .78, q[..., 1])), np.abs(q[..., 2]) - .028) * .9
    t.put(sheet(1), WHITE, .01).put(sheet(-1), "e4ecff", .01).put(keel, "c9d6f5", .01)
    t.coat(lambda p: np.abs(((p - c) @ lean)[..., 0] + .52) - .05, CORAL, .015)
    return t


def item_swap():
    """Two arrows that chase each other."""
    t = Toy("item_swap", (-.75, -.05, -.3), (.75, 1.35, .3), .014)
    for k, color in ((0, ROSE), (1, "5b9bf0")):
        a = [math.radians(200 + 180 * k - 26 * i) for i in range(6)]
        pts = [(.47 * math.cos(x), .65 + .47 * math.sin(x), 0) for x in a]
        t.put(curve(pts, [.10] * 6), color)
        e, d = pts[-1], V(math.sin(a[-1]), -math.cos(a[-1]), 0)
        p = V(*e)
        t.put(limb(tuple(p - d * .02), tuple(p + d * .30), .23, .03), color, .02)
    return t


def item_hand():
    """A sticky hand on its string: what you throw at things to pull them over."""
    t = Toy("item_hand", (-.65, -.05, -.3), (.75, 1.35, .3), .014)
    c = "7be07a"
    t.put(ellipsoid((0, .74, 0), (.27, .27, .13)), c)
    for a, l, w in ((-38, .44, .085), (-13, .53, .085), (12, .53, .085), (36, .45, .08)):
        x, y = math.sin(math.radians(a)), math.cos(math.radians(a))
        t.put(limb((x * .18, .74 + y * .18, 0), (x * l, .74 + y * l, .02), w, w * 1.15), c, .05)
    t.put(limb((.2, .66, 0), (.46, .74, .04), .09, .10), c, .06)
    t.put(curve([(0, .52, 0), (-.03, .36, 0), (.16, .22, .02), (.30, .10, 0), (.55, .12, 0)], [.10, .055, .045, .045, .05]), c, .06).put(ring((.62, .13, 0), .07, .035, 2), GOLD, .01)
    return t


def item_magnet():
    t = Toy("item_magnet", (-.65, -.05, -.25), (.65, 1.3, .25), .014)
    bow = lambda p: np.hypot(np.where(p[..., 1] < .55, np.hypot(p[..., 0], p[..., 1] - .55), np.abs(p[..., 0])) - .36, p[..., 2]) - .165
    t.put(lambda p: smax(bow(p), p[..., 1] - 1.12, .04), "f0524a")
    t.coat(lambda p: .88 - p[..., 1], "e8edf5", .02)
    return t


def item_coupon():
    """A ticket with a star and a bite out of both sides."""
    t = Toy("item_coupon", (-.85, -.05, -.3), (.85, 1.05, .3), .014)
    r = rot(roll=-14)
    c = V(0, .5, 0)
    t.put(box((0, .5, 0), (.74, .42, .055), .045, r), "ffa53d")
    for s in (1, -1):
        t.cut(can(tuple(c + r @ V(s * .74, 0, 0)), .13, .2, .01, axis=2, turn=r), .01)
    t.coat(box(tuple(c + r @ V(0, 0, .06)), (.60, .30, .03), .02, r), "fff0c9", .012)
    t.put(star(tuple(c + r @ V(-.16, 0, .055)), .24, .035, .015, turn=r), CORAL, .008)
    for y in (.11, 0, -.11):
        t.coat(box(tuple(c + r @ V(.34, y, .06)), (.15, .024, .03), .01, r), "d9822b", .008)
    return t


def item_catnip():
    """A little bag tied with a string, leaves sticking out, a fish on it."""
    t = Toy("item_catnip", (-.6, -.05, -.5), (.6, 1.35, .5), .015)
    t.put(ellipsoid((0, .38, 0), (.43, .40, .34)), "e9d2a8").put(can((0, .80, 0), .16, .10, .05, top=.27), "e9d2a8", .08).put(ring((0, .72, 0), .17, .04), CORAL, .01)
    for a, h, l in ((-34, .30, .15), (30, .32, .15), (-2, .40, .16)):
        x, y = math.sin(math.radians(a)), math.cos(math.radians(a))
        t.put(ellipsoid((x * h * .9, .84 + y * h * .75, 0), (l * .75, .23, .05), rot(roll=-a)), LEAF, .02)
        t.coat(box((x * h * .9, .84 + y * h * .75, .05), (.012, .17, .05), .01, rot(roll=-a)), "3b9a4c", .01)
    t.coat(ellipsoid((-.03, .36, .34), (.20, .105, .12)), LEAF, .012); t.coat(lambda p: np.maximum(np.abs(p[..., 1] - .36) - (p[..., 0] - .10) * .75, np.maximum(p[..., 0] - .28, .1 - p[..., 2])), LEAF, .012)
    t.coat(ellipsoid((-.13, .385, .36), (.025, .025, .1)), INK, .008)
    return t


def item_umbrella():
    t = Toy("item_umbrella", (-.8, -.05, -.8), (.8, 1.4, .8), .017)
    dome = lambda p: smax(smax(ellipsoid((0, .72, 0), (.72, .52, .72))(p), -ellipsoid((0, .68, 0), (.69, .47, .69))(p), .02), .76 - .07 * np.abs(np.cos(np.arctan2(p[..., 0], p[..., 2]) * 4)) - p[..., 1], .02)
    t.put(dome, LILAC)
    t.coat(lambda p: -np.sin(np.arctan2(p[..., 0], p[..., 2]) * 4) * np.hypot(p[..., 0], p[..., 2]) * .25, "f4ecff", .02)
    t.put(can((0, .62, 0), .035, .55, .02), WOOD).put(ellipsoid((0, 1.27, 0), (.05, .08, .05)), GOLD, .02)
    t.put(curve([(0, .16, 0), (.02, .06, 0), (.11, .03, 0), (.18, .10, 0)], [.05, .055, .055, .05]), WOOD, .02)
    return t


def marble():
    """The money of the bedroom: a glass marble with a twist of colour in it."""
    t = Toy("marble", (-.55, -.05, -.55), (.55, 1.05, .55), .016)
    ball = ellipsoid((0, .5, 0), (.5, .5, .5))
    t.put(ball, "7fd4f5")

    def twist(turn, wide):
        def f(p):
            q = (p - V(0, .5, 0)) @ rot(roll=28, pitch=-18)
            a = np.arctan2(q[..., 0], q[..., 2]) - q[..., 1] * 3.0 - turn
            return (np.abs((a + math.pi) % (2 * math.pi) - math.pi) - wide) * .3
        return f
    t.coat(twist(.2, .34), CORAL, .02); t.coat(twist(.95, .24), "ffd84a", .02); t.coat(twist(-.55, .20), WHITE, .02); t.coat(twist(3.2, .5), "4a7fe0", .02)
    return t


def _flat(name):
    return Toy(name, (-.62, -.03, -.62), (.62, .13, .62), .012)


def sign_event():
    """A question mark lying on its back, to be read from the front (+Z)."""
    t = _flat("sign_event")
    pts = [(-.22, .04, -.22), (-.17, .04, -.40), (.02, .04, -.46), (.21, .04, -.36), (.21, .04, -.17), (.04, .04, -.03), (.0, .04, .13)]
    return t.put(lambda p: smax(curve(pts, [.095] * 7)(p), p[..., 1] - .07, .02), WHITE).put(lambda p: smax(ellipsoid((0, .04, .38), (.115, .115, .115))(p), p[..., 1] - .07, .02), WHITE)


def sign_duel():
    """Two wooden swords, crossed."""
    t = _flat("sign_duel")
    for s in (1, -1):
        r = rot(yaw=s * 40)
        at = lambda x, z, y=.035: tuple(r @ V(x, 0, z) + V(0, y, .03))
        t.put(box(at(0, -.14), (.075, .04, .40), .03, r), WHITE).put(box(at(0, .27, .045), (.19, .045, .045), .03, r), "ffe08a", .01).put(box(at(0, .40), (.05, .045, .12), .03, r), "ffe08a", .01)
    return t


def sign_item():
    """A present."""
    t = _flat("sign_item")
    t.put(box((0, .03, .10), (.36, .05, .31), .04), WHITE).put(box((0, .045, -.20), (.42, .05, .09), .03), WHITE, .01)
    t.put(box((0, .05, .05), (.065, .052, .37), .02), ROSE, .006)
    for s in (1, -1):
        t.put(lambda p, s=s: smax(ring((s * .15, .05, -.36), .10, .045, 1, rot(yaw=s * -20))(p), p[..., 1] - .1, .02), ROSE, .02)
    return t


def sign_shop():
    """A shopping bag."""
    t = _flat("sign_shop")
    bag = lambda p: smax(np.abs(p[..., 1] - .03) - .05, np.maximum(np.abs(p[..., 0]) - .30 - .14 * (p[..., 2] + .1), np.abs(p[..., 2] - .12) - .34), .03)
    t.put(bag, WHITE).put(lambda p: smax(ring((0, .04, -.22), .17, .045)(p), p[..., 2] + .16, .02), WHITE, .02)
    t.coat(star((0, .08, .14), .20, .06, .01, axis=1), "ff9d4a", .01)
    return t


def _stall(name, stripe, back, wide=1.62):
    """What all stalls share: crayons for posts, a board with room for a sign, a striped roof with scallops. Front is +Z, the counter is .92 high."""
    t = Toy(name, (-2.15, -.05, -1.15), (2.15, 3.55, 1.35), .030)
    for s, c in ((1, CORAL), (-1, SKY)):
        t.put(can((s * wide, 1.38, -.55), .115, 1.38, .05), c).put(can((s * wide, 2.86, -.55), .10, .13, .02, top=.03), c, .01)
        t.put(can((s * wide, 2.42, -.55), .125, .035, .02), INK).put(can((s * wide, .34, -.55), .125, .035, .02), INK)
    t.put(box((0, 1.70, -.62), (wide - .05, .72, .07), .05), back)
    lean = rot(pitch=24)
    c = V(0, 2.66, -.28)

    def roof(p):
        q = (p - c) @ lean
        edge = .56 + .10 * np.abs(np.cos(q[..., 0] * math.pi / .52))
        return smax(np.maximum(np.abs(q[..., 1]) - .055, np.abs(q[..., 0]) - wide - .23), np.maximum(q[..., 2] - edge, -q[..., 2] - .56), .03) * .9
    t.put(roof, stripe)
    t.coat(lambda p: np.maximum(np.maximum(-np.cos((p[..., 0]) * math.pi / .52) * .16, 2.2 - p[..., 1]), roof(p) - .02), CREAM, .02)
    return t


def shop_toybox():
    """The toy box: painted planks, a star on the front, a ball and a block beside it."""
    t = _stall("shop_toybox", CORAL, "f7c65a")
    t.put(box((0, .43, .35), (1.42, .43, .52), .08), "4f8fe0").put(box((0, .88, .35), (1.52, .07, .62), .05), CREAM, .01)
    for s in (1, -1):
        t.put(box((s * 1.30, .43, .36), (.10, .44, .56), .05), GOLD, .01)
    t.put(star((0, .44, .88), .30, .05, .02), "ffd84a", .01)
    for x in (-.78, .78):
        t.put(star((x, .44, .87), .15, .04, .015), CREAM, .01)
    t.put(ellipsoid((-1.75, .28, .85), (.30, .30, .30)), ROSE); t.coat(lambda p: np.maximum(np.abs(p[..., 1] - .28) - .07, p[..., 0] + 1.4), WHITE, .015)
    return t


def shop_backpack():
    """The backpack: its big pocket is the counter, zips and straps and all."""
    t = _stall("shop_backpack", "34a08c", "ffcf7d")
    t.put(box((0, .46, .22), (1.40, .46, .60), .26), "e8703f").put(box((0, .36, .74), (.92, .30, .16), .14), "f58a52", .02)
    t.put(box((0, .87, .32), (1.34, .08, .58), .07), CREAM, .02)
    t.put(box((0, .60, .90), (.80, .025, .02), .02), INK).put(box((.62, .52, .92), (.045, .11, .03), .025), GOLD)
    for s in (1, -1):
        t.put(curve([(s * 1.36, .80, .55), (s * 1.72, .60, .60), (s * 1.66, .16, .55), (s * 1.34, .10, .45)], [.10, .11, .11, .10]), INK, .03)
        t.put(box((s * 1.69, .36, .60), (.15, .09, .13), .04), GOLD, .01)
    return t


def shop_drawer():
    """A desk drawer, pulled right out, with a ruler for a doorstep and paper clips on the board."""
    t = _stall("shop_drawer", "5b7fe0", "f3ead8")
    t.put(box((0, .50, .10), (1.46, .42, .60), .05), WOOD).put(box((0, .50, .78), (1.56, .46, .09), .05), "dba873", .01)
    t.put(box((0, .90, .22), (1.42, .05, .54), .03), CREAM, .01)
    t.put(limb((-.34, .52, .98), (.34, .52, .98), .06, .06), GOLD).put(ellipsoid((-.36, .52, .92), (.08, .08, .10)), GOLD, .02).put(ellipsoid((.36, .52, .92), (.08, .08, .10)), GOLD, .02)
    t.put(box((0, .035, 1.13), (1.70, .045, .15), .02), "ffd84a")
    for i in range(-13, 14):
        t.coat(box((i * .12, .08, 1.24 - (.0 if i % 2 else .03)), (.012, .03, .05 if i % 2 else .08), .005), INK, .008)
    return t


def shop_night():
    """The nightstand: a lamp on one side, an alarm clock on the other."""
    t = _stall("shop_night", LILAC, "4a3f78")
    t.put(box((0, .46, .30), (1.42, .40, .54), .08), "7a5fc0").put(box((0, .88, .32), (1.54, .07, .62), .06), CREAM, .01)
    for y in (.30, .62):
        t.put(box((0, y, .86), (1.18, .13, .04), .05), "9a82dc", .01).put(ellipsoid((0, y, .93), (.09, .07, .07)), GOLD, .01)
    for s in (1, -1):
        t.put(can((s * 1.20, .06, .55), .11, .08, .03), INK)
    # a crescent moon and stars on the board
    moon = lambda p: np.maximum(np.maximum(np.hypot(p[..., 0] + 1.12, p[..., 1] - 1.98) - .25, .20 - np.hypot(p[..., 0] + 1.00, p[..., 1] - 2.06)), -.7 - p[..., 2])
    t.coat(moon, "ffe08a", .012)
    for x, y, r in ((1.10, 2.10, .15), (.78, 1.20, .10), (-.80, 1.22, .10)):
        t.coat(star((x, y, -.55), r, .08, .01), "ffe08a", .010)
    t.put(can((1.86, .55, .35), .10, .55, .04), GOLD).put(can((1.86, .05, .35), .24, .05, .03), GOLD, .02).put(can((1.86, 1.22, .35), .34, .20, .04, top=.20), "ffe9b0", .01)
    return t


BOARD_TOYS = ["item_dice2", "item_dice3", "item_loaded", "item_plane", "item_swap", "item_hand", "item_magnet", "item_coupon", "item_catnip", "item_umbrella", "marble",
              "sign_event", "sign_duel", "sign_item", "sign_shop", "shop_toybox", "shop_backpack", "shop_drawer", "shop_night"]


if __name__ == "__main__":
    # --coarse: bigger triangles, for things that are only ever small on the screen (tools/icons/make.sh)
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or ALL + BOARD_TOYS
    with ProcessPoolExecutor(8) as pool:
        list(pool.map(build, names, [1.7 if "--coarse" in sys.argv else 1.0] * len(names)))
