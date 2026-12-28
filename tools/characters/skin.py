"""The pictures of a character: its paint, its fine relief and what it is made of, taken straight from the sculpture.

The mesh in the game is lean. For every point of its pictures we go back to the clay (the distance field) and ask there: which paint,
which way does the surface face with all its folds, seams and stitches, how deep does it lie. Three pictures per character:
  NAME_paint.png   the paint masks, crisp: red, green, blue as in clay.py
  NAME_normal.png  which way it leans (OpenGL way, Y up)
  NAME_orm.png     red = soft shade, green = roughness, blue = 0 skin or rubber, half = cloth, full = metal
Used by aliens.py; places on the pictures come from Blender (unfold.py).
"""
import os, subprocess, tempfile
import numpy as np
from numba import njit
from PIL import Image
from charts import charts
from scipy.ndimage import distance_transform_edt, gaussian_filter

BLENDER = os.environ.get("BLENDER", r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe")
HERE = os.path.dirname(os.path.abspath(__file__))
KIND = {"skin": 0.0, "rubber": 0.0, "leather": 0.0, "wood": 0.0, "cloth": 0.5, "metal": 1.0}


# ---- grain ----------------------------------------------------------------------------------

@njit(cache=True, fastmath=True)
def _value(p, out):
    for i in range(len(p)):
        x, y, z = p[i, 0], p[i, 1], p[i, 2]
        ix, iy, iz = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
        fx, fy, fz = x - ix, y - iy, z - iz
        fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy); fz = fz * fz * (3 - 2 * fz)
        t = 0.0
        for a in range(2):
            for b in range(2):
                for c in range(2):
                    h = ((ix + a) * 374761393 + (iy + b) * 668265263 + (iz + c) * 1440662683) & 0xffffffff
                    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
                    t += (h ^ (h >> 16)) % 65536 / 65535.0 * (fx if a else 1 - fx) * (fy if b else 1 - fy) * (fz if c else 1 - fz)
        out[i] = t * 2 - 1


@njit(cache=True, fastmath=True)
def _cells(p, out):
    """How far to the nearest of points strewn about: pores, dimples, hammer marks."""
    for i in range(len(p)):
        x, y, z = p[i, 0], p[i, 1], p[i, 2]
        ix, iy, iz = int(np.floor(x)), int(np.floor(y)), int(np.floor(z)); best = 9.0
        for a in range(-1, 2):
            for b in range(-1, 2):
                for c in range(-1, 2):
                    h = ((ix + a) * 374761393 + (iy + b) * 668265263 + (iz + c) * 1440662683) & 0xffffffff
                    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
                    dx, dy, dz = ix + a + (h & 1023) / 1023.0 - x, iy + b + ((h >> 10) & 1023) / 1023.0 - y, iz + c + ((h >> 20) & 1023) / 1023.0 - z
                    best = min(best, dx * dx + dy * dy + dz * dz)
        out[i] = np.sqrt(best)


def _run(fn, p, size):
    q = (np.asarray(p, np.float64) / size + 50.0).reshape(-1, 3); out = np.empty(len(q)); fn(q, out)
    return out.reshape(np.shape(p)[:-1]).astype(np.float32)


def noise(p, size): return _run(_value, p, size)
def cells(p, size): return _run(_cells, p, size)


def bump(d, wide):
    """1 on the line where d = 0, soft to both sides."""
    return np.exp(-(d / wide) ** 2)


def step(d, soft):
    """1 inside (d below 0), 0 outside."""
    t = np.clip(.5 - d / soft, 0, 1); return t * t * (3 - 2 * t)


GRAIN = {
    "skin": lambda p: .0011 * noise(p, .030) + .0024 * noise(p, .11) - .0011 * np.clip(1 - cells(p, .030) * 2.4, 0, 1),
    "rubber": lambda p: .0005 * noise(p, .012),
    "leather": lambda p: .0016 * noise(p, .055) - .0015 * np.clip(1 - np.abs(noise(p, .019)) * 5, 0, 1),
    "wood": lambda p: .0018 * noise(p * np.array([1, .10, 1], np.float32), .012),
    "cloth": lambda p: .0060 * noise(p, .10) + .0022 * noise(p, .034) + .0010 * noise(p, .0125),  # felt: a weave would be finer than a point of the picture
    "metal": lambda p: .0028 * np.minimum(cells(p, .060), .8) + .0006 * noise(p, .02),
}


# ---- one picture ----------------------------------------------------------------------------

@njit(cache=True)
def _raster(uv, f, size, face, bary):
    """Which triangle lies on each point of the picture, and where on it."""
    for t in range(len(f)):
        a, b, c = uv[f[t, 0]] * size, uv[f[t, 1]] * size, uv[f[t, 2]] * size
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9: continue
        x0, x1 = max(int(min(a[0], b[0], c[0]) - 1), 0), min(int(max(a[0], b[0], c[0]) + 2), size)
        y0, y1 = max(int(min(a[1], b[1], c[1]) - 1), 0), min(int(max(a[1], b[1], c[1]) + 2), size)
        for y in range(y0, y1):
            for x in range(x0, x1):
                px, py = x + .5, y + .5
                w0 = ((b[0] - px) * (c[1] - py) - (b[1] - py) * (c[0] - px)) / area
                w1 = ((c[0] - px) * (a[1] - py) - (c[1] - py) * (a[0] - px)) / area
                w2 = 1 - w0 - w1
                if w0 > -1e-4 and w1 > -1e-4 and w2 > -1e-4:
                    face[y, x] = t; bary[y, x, 0] = w0; bary[y, x, 1] = w1; bary[y, x, 2] = w2


def unfold(meshes):
    """[(places, triangles)] -> for each: the place on the picture of every corner."""
    with tempfile.TemporaryDirectory() as d:
        for i, (v, f) in enumerate(meshes): np.savez(os.path.join(d, f"{i}.npz"), v=v, f=f, own=charts(v, f))
        said = subprocess.run([BLENDER, "--background", "--factory-startup", "--python-exit-code", "1", "--python", os.path.join(HERE, "unfold.py"), "--", d, str(len(meshes))], capture_output=True, text=True)
        if said.returncode: raise RuntimeError(said.stdout[-1500:] + said.stderr[-1500:])
        print("\n".join(line for line in said.stdout.splitlines() if line.startswith("UNFOLD")))
        return [np.load(os.path.join(d, f"{i}_uv.npy")) for i in range(len(meshes))]


def report(name, uv, size=1024):
    """How much of the picture is used, and whether anything lies on top of something else."""
    hits = np.zeros((size, size), np.int32); _count(np.asarray(uv, np.float64) * size, hits)
    print(f"{name}: {(hits > 0).mean():.0%} of the picture used, {(hits > 1).mean():.2%} doubled")


@njit(cache=True)
def _count(uv, hits):
    size = len(hits)
    for t in range(len(uv)):
        a, b, c = uv[t]; area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9: continue
        for y in range(max(int(min(a[1], b[1], c[1])), 0), min(int(max(a[1], b[1], c[1])) + 1, size)):
            for x in range(max(int(min(a[0], b[0], c[0])), 0), min(int(max(a[0], b[0], c[0])) + 1, size)):
                px, py = x + .5, y + .5
                w0 = ((b[0] - px) * (c[1] - py) - (b[1] - py) * (c[0] - px)) / area; w1 = ((c[0] - px) * (a[1] - py) - (c[1] - py) * (a[0] - px)) / area
                if w0 > .001 and w1 > .001 and 1 - w0 - w1 > .001: hits[y, x] += 1


def split(v, f, corner):
    """A point gets one copy for every place it has on the picture. Gives back: which old point each new one was, the triangles, the places."""
    key = np.concatenate([f.reshape(-1, 1).astype(np.int64), np.round(corner.reshape(-1, 2) * 65536).astype(np.int64)], 1)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return f.reshape(-1)[first], back.reshape(-1, 3).astype(np.uint32), corner.reshape(-1, 2)[first]


def tangents(v, n, uv, f):
    """Which way the picture's right side lies on the surface (glTF: xyz and which way is up)."""
    e1, e2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]
    u1, u2 = uv[f[:, 1]] - uv[f[:, 0]], uv[f[:, 2]] - uv[f[:, 0]]
    r = u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0]; s = np.sign(r)[:, None]
    t = (e1 * u2[:, 1:2] - e2 * u1[:, 1:2]) * s; b = -(e2 * u1[:, :1] - e1 * u2[:, :1]) * s  # pictures count down, so up is minus
    T, B = np.zeros_like(v), np.zeros_like(v)
    for k in range(3): np.add.at(T, f[:, k], t); np.add.at(B, f[:, k], b)
    T = T - n * (T * n).sum(1, keepdims=True); T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-12)
    w = np.where((np.cross(n, T) * B).sum(1) < 0, -1.0, 1.0)
    return np.concatenate([T, w[:, None]], 1).astype(np.float32)


def paint(c, v, n, f, uv, tan, size=1024, small=512):
    face = np.full((size, size), -1, np.int32); bary = np.zeros((size, size, 3), np.float32)
    _raster(uv.astype(np.float64), f, size, face, bary)
    on = face >= 0; t, w = f[face[on]], bary[on][..., None]
    mix = lambda a: (a[t] * w).sum(1)
    p, N, T = mix(v), mix(n), mix(tan[:, :3]); sign = tan[t[:, 0], 3:4]
    N /= np.linalg.norm(N, axis=1, keepdims=True); T -= N * (T * N).sum(1, keepdims=True); T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9); B = np.cross(N, T) * sign
    p = p.astype(np.float32)
    grad = lambda fn, q, e: np.stack([fn(q + e * a) - fn(q - e * a) for a in np.eye(3, dtype=np.float32)], -1) / (2 * e)
    unit = lambda g: g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
    for _ in range(2):  # back onto the clay
        g = unit(grad(c.field, p, .004)); p = (p - g * np.clip(c.field(p), -.01, .01)[:, None]).astype(np.float32)
    smooth = unit(grad(c.field, p, .003))
    dot = float(np.sqrt(np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1).sum() / 2 / max(on.sum(), 1)))  # metres

    def edge(d, soft):
        """How deep inside a shape, in widths of its border, measured along the surface: a border is as crisp where the shape only grazes it."""
        if soft > .02: return d / soft
        a = np.full((size + 2, size + 2), np.nan, np.float32); a[1:-1, 1:-1][on] = d; here = a[1:-1, 1:-1]
        lean = [np.nan_to_num(np.fmax(np.abs(a[one] - here), np.abs(a[two] - here)), nan=dot) for one, two in (((slice(2, None), slice(1, -1)), (slice(0, -2), slice(1, -1))), ((slice(1, -1), slice(2, None)), (slice(1, -1), slice(0, -2))))]
        steep = gaussian_filter(np.where(on, np.hypot(*lean) / dot, 0), 1.5) / np.maximum(gaussian_filter(on.astype(np.float32), 1.5), 1e-3)
        return d / (np.clip(steep[on], .10, 1.2) * min(soft, .0065))
    mask = c.shade(p, smooth, edge)
    rough, kind, grain = stuff(c, p, mask)

    def high(q):
        h = np.zeros(len(q), np.float32)
        for r in c.reliefs: h = h + r(q)
        for name, how in GRAIN.items():
            if (grain[name] > .01).any(): h = h + how(q) * grain[name]
        return h
    lean_ = grad(high, p, .0013); lean_ -= smooth * (lean_ * smooth).sum(1, keepdims=True)
    fine = unit(smooth - np.clip(lean_, -1.6, 1.6))
    # deeper than its surroundings = darker
    here = high(p); round_ = 0
    for a, b in ((T, B), (-T, B), (T, -B), (-T, -B)): round_ = round_ + high((p + (a + b) * .0060).astype(np.float32)) / 4
    deep = np.clip((round_ - here) / .0045, 0, 1)
    shade = np.clip(mask[:, 3] * (1 - .62 * deep), 0, 1)
    tn = np.stack([(fine * T).sum(1), (fine * B).sum(1), np.maximum((fine * N).sum(1), .15)], 1); tn /= np.linalg.norm(tn, axis=1, keepdims=True)
    near = distance_transform_edt(~on, return_distances=False, return_indices=True)

    def picture(values, big):
        a = np.zeros((size, size, 3), np.float32); a[on] = values; a = a[near[0], near[1]]
        im = Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
        return im if big == size else im.resize((big, big), Image.BOX)
    return {"paint": picture(mask[:, :3], small * 2 if small * 2 <= size else small), "normal": picture(tn * .5 + .5, size), "orm": picture(np.stack([shade, rough, kind], 1), small)}


def stuff(c, p, mask):
    """Rough or shiny, and which grain, from the paint and the places the character names itself."""
    r, g, b = mask[:, 0], mask[:, 1], mask[:, 2]
    share = {-1: (1 - r) * (1 - g) * (1 - b), 0: r * (1 - g) * (1 - b), 1: g * (1 - r) * (1 - b), 2: b * (1 - r) * (1 - g), 3: r * g * (1 - b), 4: r * b * (1 - g), 5: g * b * (1 - r)}
    usual = {-1: (.40, "skin"), 0: (.52, "skin"), 1: (.46, "skin"), 2: (.16, "rubber"), 3: (.6, "skin"), 4: (.6, "skin"), 5: (.6, "skin")}
    total = sum(share.values()) + 1e-6; rough = 0; grain = {k: np.zeros(len(p), np.float32) for k in GRAIN}
    for k, s in share.items():
        ro, what = c.kinds.get(k, usual[k]); rough = rough + s / total * ro; grain[what] += s / total
    for shape, ro, what in c.stuffs:
        m = step(shape(p), .008); 
        if ro is not None: rough = rough * (1 - m) + ro * m
        if what:
            for k in grain: grain[k] = grain[k] * (1 - m) + (m if k == what else 0)
    kind = sum(grain[k] * KIND[k] for k in grain)
    # handled in some places more than in others
    return np.clip(rough + .10 * noise(p, .16) + .05 * noise(p, .045), .05, 1), kind, grain


def write(c, mesh, corner, out):
    v, n, col, f = mesh
    old, tri, uv = split(v, f, corner)
    v, n, col = v[old], n[old], col[old]
    tan = tangents(v, n, uv, tri)
    c.write(os.path.join(out, c.name + ".glb"), v, n, col, tri, uv, tan)
    for what, im in paint(c, v, n, tri, uv, tan).items():
        im.save(os.path.join(out, f"{c.name}_{what}.png"), optimize=True)
