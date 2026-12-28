"""The grain that repeats: woven cloth, foam and wooden boards. Red and green = which way it leans (OpenGL way), blue = how high it lies.
Run: python tools/studio/tiles.py"""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "studio")
rng = np.random.default_rng(7)


def soft(a, s): return gaussian_filter(a, s, mode="wrap")
def norm(a): return (a - a.min()) / (a.max() - a.min())


def leaning(h, strong):
    """Height (0..1) to the two leaning channels. Pictures count y downwards, OpenGL upwards."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strong
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strong
    n = np.stack([-dx, dy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * .5 + .5


def save(name, h, strong):
    n = leaning(h, strong); n[..., 2] = norm(h)
    Image.fromarray((np.clip(n, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), optimize=True)


def weave(size=512, threads=32):
    """Plain weave: every thread goes over one and under the next, and no two are equally thick."""
    y, x = np.mgrid[0:size, 0:size] / size * threads
    ix, iy = np.floor(x).astype(int) % threads, np.floor(y).astype(int) % threads
    tx, ty = rng.uniform(.80, 1.08, threads)[ix], rng.uniform(.80, 1.08, threads)[iy]
    fx, fy = (x % 1 - .5) * 2, (y % 1 - .5) * 2
    over = (ix + iy) % 2 == 0
    up = np.sqrt(np.clip(1 - (fx / tx) ** 2, 0, 1)) * (.62 + .38 * np.cos(fy * np.pi / 2))
    across = np.sqrt(np.clip(1 - (fy / ty) ** 2, 0, 1)) * (.62 + .38 * np.cos(fx * np.pi / 2))
    h = np.where(over, up, across)
    twist = np.where(over, np.sin((fy * 2.2 + fx) * np.pi * 1.5), np.sin((fx * 2.2 + fy) * np.pi * 1.5))
    h = h + .07 * twist + .10 * soft(rng.normal(size=(size, size)), 1.0) * 3
    save("weave", soft(h, .8), 2.6)


def foam(size=512):
    """EVA foam: closed cells like fine orange peel, with a pinhole here and there."""
    a = norm(soft(rng.normal(size=(size, size)), 2.4)); b = norm(soft(rng.normal(size=(size, size)), 6)); c = norm(soft(rng.normal(size=(size, size)), 1.1))
    cells = np.abs(a - .5) * 2
    holes = np.zeros((size, size)); p = rng.integers(0, size, (520, 2)); holes[p[:, 0], p[:, 1]] = 1
    holes = np.clip(soft(holes, 1.7) * 26, 0, 1)
    save("foam", .55 * cells + .25 * b + .20 * c - .55 * holes, 3.2)


def boards(size=1024, rows=6):
    """Six floorboards of 0.66 m on a tile of 4 m: gaps with rounded edges, grain that flows round knots, nail holes, scratches in the wax."""
    y, x = np.mgrid[0:size, 0:size] / size
    row = np.floor(y * rows).astype(int); fy = (y * rows) % 1
    start = rng.uniform(0, 1, rows)[row]
    two = (x + start) % 1; piece = (two > .52).astype(int); fx = np.where(piece == 1, (two - .52) / .48, two / .52); long = np.where(piece == 1, .48, .52) * 4
    ident = row * 2 + piece
    many = rows * 2
    tone = rng.uniform(0, 1, many)[ident]; hue = rng.uniform(-1, 1, many)[ident]; seed = rng.uniform(0, 50, many)[ident]
    mx, my = fx * long, (fy - .5) * 4 / rows          # metres on the board
    # the lines of the tree: far apart in the middle, round every knot
    wobble = norm(soft(rng.normal(size=(size, size)), (5, 60))) - .5
    wobble2 = norm(soft(rng.normal(size=(size, size)), (14, 120))) - .5
    ringy = my * 3.2 + wobble2 * 2.4 + seed + .28 * np.sin(mx * 1.3 + seed)
    knots = np.zeros((size, size))
    for i in range(many):
        for k in range(rng.integers(0, 3)):
            kx, ky, r = rng.uniform(.25, 1.75), rng.uniform(-.16, .16), rng.uniform(.030, .055)
            d = np.sqrt(((mx - kx) * .55) ** 2 + (my - ky) ** 2)
            m = ident == i
            ringy = np.where(m, ringy + 1.9 * np.exp(-(d / (r * 2.6)) ** 2), ringy)
            knots = np.where(m, np.maximum(knots, np.clip(1.25 - d / r, 0, 1)), knots)
    lines = .5 + .5 * np.sin(ringy * 2 * np.pi * 2.1); lines = lines ** 1.7
    pores = norm(soft(rng.normal(size=(size, size)), (.7, 14))); pores = np.clip((pores - .55) * 4, 0, 1)
    fine = norm(soft(rng.normal(size=(size, size)), (1.2, 26)))
    ex = np.minimum(fx, 1 - fx) * long; ey = (.5 - np.abs(fy - .5)) * 4 / rows
    d = np.minimum(ex, ey)
    gap = 1 - np.clip(d / .012, 0, 1); round_ = 1 - np.clip(d / .045, 0, 1)
    nails = np.zeros((size, size))
    for sx in (.07,):
        for sy in (-.19, .19):
            q = np.sqrt(np.minimum((mx - sx) ** 2, (long - mx - sx) ** 2) + (my - sy) ** 2)
            nails = np.maximum(nails, np.clip(1.4 - q / .013, 0, 1))
    worn = norm(soft(rng.normal(size=(size, size)), 50))
    scratch = np.zeros((size, size))
    for _ in range(46):
        n = 160; a = rng.normal(0, .5); t = np.linspace(0, rng.uniform(.03, .16), n) * size
        px = (rng.integers(0, size) + np.cos(a) * t).astype(int) % size; py = (rng.integers(0, size) + np.sin(a) * t).astype(int) % size
        scratch[py, px] = 1
    scratch = np.clip(soft(scratch, .8) * 2.4, 0, 1)
    h = 1 - .9 * gap - .42 * round_ ** 2 - .10 * lines - .08 * pores - .30 * nails + .12 * knots - .05 * scratch + .05 * wobble
    n = leaning(h, 5.0)
    light, dark, honey = np.array([.86, .60, .42]), np.array([.66, .41, .28]), np.array([.90, .62, .36])
    col = light * (1 - tone[..., None] * .55) + dark * tone[..., None] * .55
    col = col * (1 + .07 * hue[..., None] * np.array([1.0, .2, -1.0]))
    col = col * (1 - .20 * lines[..., None] * np.array([.8, 1, 1.15])) * (1 - .10 * pores[..., None]) * (.95 + .10 * fine[..., None])
    col = col * (1 - knots[..., None] * np.array([.42, .55, .62])) * (1 - .55 * nails[..., None])
    col = col * (1 - .30 * round_[..., None] ** 2) * (1 - .80 * gap[..., None] * np.array([.85, 1, 1]))
    col = col * (.95 + .09 * worn[..., None])
    rough = .50 + .22 * lines + .10 * pores + .16 * worn - .04 * tone + .3 * gap + .12 * scratch
    shade = np.clip(1 - .85 * gap - .35 * round_ ** 2 - .4 * nails, 0, 1)
    put = lambda a, s: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, s), optimize=True)
    put(col, "boards_color.png"); put(n, "boards_normal.png"); put(np.stack([shade, rough, np.zeros_like(rough)], -1), "boards_orm.png")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); weave(); foam(); boards()
