"""The aliens' glasses, sculpted with the same clay as the hats and the toys.

Run: python tools/characters/glasses.py [name ...]   then re-import the Godot project.
One lens per file, for the alien's LEFT eye: the middle of the lens is 0, the eye is 1 big, +X is away from the nose, +Z to the front.
The game turns it round for the other eye (or takes `<name>_r`), and stretches `<name>_bridge` (1 wide) between the two,
so they fit every face: game/scripts/alien_glasses.gd. Where they sit on each alien: game/assets/characters/fit/.
"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "props"))
import toybox  # noqa: E402
from toybox import (Toy, box, ring, star, curve, ellipsoid, limb, rot,  # noqa: E402
                    RED, YELLOW, GREEN, TEAL, BLUE, PURPLE, PINK, CREAM, DARK, WHITE)

toybox.OUT = os.path.join(HERE, "..", "..", "game", "assets", "glasses")
GOLD, INK, SHINE = "eab340", "332b45", "b9b0dc"


def lens(name, low=-1.55):
    return Toy("glasses_" + name, (-1.6, low, -1.9), (1.95, 1.75, .45), .047)


def bridge(name, color, r=.13, bend=.16, tall=1.0):
    t = Toy("glasses_" + name + "_bridge", (-.75, -.45, -.35), (.75, .55, .35), .036)
    bow = curve([(-.55, 0, 0), (0, bend, .04), (.55, 0, 0)], [r, r, r])
    t.put(lambda p: bow(p * np.array([1, 1 / tall, 1], np.float32)), color)
    return t


def flat(outline, half, r=.07):
    """A cookie: an outline (a distance in x and y) with a thickness and a soft edge."""
    def f(p):
        d, dz = outline(p[..., 0], p[..., 1]) + r, np.abs(p[..., 2]) - half + r
        return np.minimum(np.maximum(d, dz), 0) + np.hypot(np.maximum(d, 0), np.maximum(dz, 0)) - r
    return f


def grown(outline, by):
    return lambda x, y: outline(x, y) - by


def rounded(w, h, r):
    def f(x, y):
        a, b = np.abs(x) - w + r, np.abs(y) - h + r
        return np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0) - r
    return f


def arm(t, color, x=1.12, y=.12, r=.10, tall=1.0):
    """Goes back past the head: most heads swallow it, on stalks you see it hook round the eye."""
    a = curve([(x, 0, -.02), (x + .20, 0, -.35), (x + .18, 0, -1.65)], [r, r, r * .9])
    t.put(lambda p: a((p - np.array([0, y, 0], np.float32)) * np.array([1, 1 / tall, 1], np.float32)), color)


def streaks(t, color=SHINE, x=-.12, y=.12, size=1.0):
    for dx, length, r in ((0, .44, .085), (.26, .26, .05)):
        ends = (x + dx - length * .55 * size, y - length * size, x + dx + length * .55 * size, y + length * size)
        t.coat(front(flat(lambda px, py, ends=ends, r=r: _line(px, py, *ends) - r * size, .6, .02)), color, .03)


def _line(px, py, ax, ay, bx, by):
    h = np.clip(((px - ax) * (bx - ax) + (py - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2), 0, 1)
    return np.hypot(px - ax - h * (bx - ax), py - ay - h * (by - ay))


def front(shape):
    """Only the side you look at."""
    return lambda p: np.maximum(shape(p), .02 - p[..., 2])


# ---- one function per part ------------------------------------------------------------------

def round_():
    t = lens("round")
    t.put(ring((0, 0, 0), 1.13, .115, axis=2), GOLD)
    arm(t, GOLD, 1.16, r=.085)
    return t


def round_bridge(): return bridge("round", GOLD, .10)


def shades():
    """Black, square, far too cool."""
    outline = lambda x, y: rounded(1.20, 1.0, .5)(x, y - .02) + .10 * np.maximum(-y - .1, 0)
    t = lens("shades")
    t.put(flat(outline, .17, .09), INK)
    t.coat(front(flat(grown(outline, -.24), .6)), "4a4067", .03)
    streaks(t)
    arm(t, INK, 1.12, y=.45, r=.12, tall=1.5)
    return t


def shades_bridge(): return bridge("shades", INK, .16, .10)


def stars():
    t = lens("stars")
    t.put(star((0, .02, 0), 1.62, .17, .10, inner=.68), YELLOW)
    t.coat(front(star((0, .02, 0), 1.24, .6, .04, inner=.70)), "f5788f", .03)
    streaks(t, "ffd9dd", size=.85)
    arm(t, YELLOW, 1.18, y=.42)
    return t


def stars_bridge(): return bridge("stars", YELLOW, .14)


def hearts():
    def outline(x, y):
        sides = []
        for s in (1, -1):
            h = np.clip(((x - s * .58) * (-s * .58) + (y - .42) * -1.52) / (.58 ** 2 + 1.52 ** 2), 0, 1)
            sides.append(np.hypot(x - s * .58 * (1 - h), y - .42 + 1.52 * h) - (.70 - .58 * h))
        return np.minimum(*sides)
    t = lens("hearts")
    t.put(flat(outline, .17, .09), RED)
    t.coat(front(flat(grown(outline, -.24), .6)), "ffa9b9", .03)
    streaks(t, "ffe6ea", x=-.42, y=.42, size=.6)
    arm(t, RED, 1.10, y=.42)
    return t


def hearts_bridge(): return bridge("hearts", RED, .14)


def _cinema(name, color):
    outline = rounded(1.34, .98, .22)
    t = lens(name)
    t.put(flat(outline, .10, .05), WHITE)
    t.coat(front(flat(rounded(.98, .66, .16), .6)), color, .03)
    streaks(t, WHITE, x=-.25, y=.0, size=.62)
    side = box((1.36, .15, -.85), (.055, .42, .85), .04); t.put(side, WHITE)
    t.coat(box((1.36, .15, -.85), (.2, .09, .75), .04), color, .03)
    return t


def cinema(): return _cinema("cinema", "ef5350")


def cinema_r(): return _cinema("cinema_r", "3f8fe8")


def cinema_bridge():
    t = Toy("glasses_cinema_bridge", (-.75, -.75, -.3), (.75, .95, .3), .04)
    t.put(box((0, .28, 0), (.6, .48, .10), .05), WHITE)
    return t


def goggles():
    """For the bath."""
    t = lens("goggles")
    cup = ring((0, 0, 0), 1.20, .21, axis=2)
    t.put(lambda p: cup(p * np.array([1, 1.06, .8], np.float32)), TEAL)
    t.put(ring((0, 0, .21), 1.20, .13, axis=2), "ff8f3a", .01)
    arm(t, INK, 1.24, y=.0, r=.11, tall=2.9)
    return t


def goggles_bridge(): return bridge("goggles", "ff9d4d", .15, .02)


def cat():
    """Pointed at the corners, with a jewel."""
    oval = lambda x, y: (np.hypot(x / 1.24, y / 1.04) - 1) * 1.06

    def wing(x, y):
        h = np.clip(((x - .55) * 1.15 + (y - .45) * .72) / (1.15 ** 2 + .72 ** 2), 0, 1)
        return np.hypot(x - .55 - 1.15 * h, y - .45 - .72 * h) - (.52 - .44 * h)
    hole = lambda x, y: (np.hypot((x + .03) / .99, (y + .06) / .84) - 1) * .9
    t = lens("cat")
    t.put(flat(lambda x, y: np.maximum(np.minimum(oval(x, y), wing(x, y)), -hole(x, y)), .14, .08), PURPLE)
    t.put(ellipsoid((1.42, .98, .12), (.13, .13, .10)), YELLOW, .01)
    for x, y in ((1.12, .86), (.84, .92)):
        t.put(ellipsoid((x, y, .13), (.075, .075, .06)), CREAM, .01)
    arm(t, PURPLE, 1.14, y=.45, r=.11)
    return t


def cat_bridge(): return bridge("cat", PURPLE, .13)


def monocle():
    """One is enough for a gentleman. On a string of beads."""
    t = lens("monocle", low=-2.75)
    t.put(ring((0, 0, 0), 1.15, .13, axis=2), GOLD)
    path = [(1.18, -.35), (1.36, -.62), (1.46, -.93), (1.48, -1.25), (1.43, -1.57), (1.33, -1.88), (1.19, -2.17), (1.02, -2.42)]
    for k, (x, y) in enumerate(path):
        r = .115 if k < len(path) - 1 else .17
        t.put(ellipsoid((x, y, -.02), (r, r, r)), GOLD if k < len(path) - 1 else RED, .05)
    return t


def sticks():
    """Glued together from ice cream sticks. You can see through, more or less."""
    t = lens("sticks")
    outline = rounded(1.26, 1.06, .42)
    t.put(flat(lambda x, y: np.maximum(outline(x, y), -grown(outline, -.22)(x, y)), .15, .08), GREEN)
    for y, color in ((.42, PINK), (.0, YELLOW), (-.42, BLUE)):
        t.put(limb((-1.12, y, .03), (1.12, y, .03), .095, .095), color, .01)
    arm(t, GREEN, 1.18, y=.35, r=.12)
    return t


def sticks_bridge(): return bridge("sticks", GREEN, .15, .06)


ALL = ["round_", "round_bridge", "shades", "shades_bridge", "stars", "stars_bridge", "hearts", "hearts_bridge", "cinema", "cinema_r", "cinema_bridge",
       "goggles", "goggles_bridge", "cat", "cat_bridge", "monocle", "sticks", "sticks_bridge"]


def build(name):
    globals()[name]().bake()


if __name__ == "__main__":
    os.makedirs(toybox.OUT, exist_ok=True)
    with ProcessPoolExecutor(6) as pool:
        list(pool.map(build, sys.argv[1:] or ALL))
