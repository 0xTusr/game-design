"""The aliens' hats: things they found in the bedroom, sculpted with the same clay as the toys.

Run: python tools/characters/hats.py [name ...]   then re-import the Godot project.
A hat stands on y = 0 with its middle on the axis, about 0.24 wide to each side: that is one alien head.
Front is +Z. Where it sits on each alien: SEATS in game/scripts/alien_hat.gd.
"""
import math, os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "props"))
import toybox  # noqa: E402
from toybox import (Toy, box, can, ring, star, curve, ellipsoid, limb, rot,  # noqa: E402
                    RED, ORANGE, YELLOW, GREEN, TEAL, BLUE, PURPLE, PINK, CREAM, WOOD, DARK, WHITE, GREY)

toybox.OUT = os.path.join(HERE, "..", "..", "game", "assets", "hats")
STEP = .0115


def hat(name, wide=.34, top=.62, deep=None):
    deep = deep or wide
    return Toy("hat_" + name, (-wide, -.09, -deep), (wide, top, deep), STEP)


def hollow(shape, inside):
    return lambda p: np.maximum(shape(p), -inside(p))


def party():
    t = hat("party")
    t.put(can((0, .22, 0), .225, .235, .02, top=.035), PINK)
    for y in (.09, .23, .36):
        t.coat(can((0, y, 0), .4, .032, .01), CREAM, .008)
    t.put(ring((0, .0, 0), .215, .028), YELLOW)
    t.put(ellipsoid((0, .49, 0), (.085, .08, .085)), YELLOW)
    return t


def crown():
    """Cut from yellow paper, a little crooked, with crayon jewels."""
    t = hat("crown", top=.42)

    def paper(p):
        a = np.arctan2(p[..., 0], p[..., 2])
        zig = np.abs((a / (2 * math.pi) * 7) % 1 - .5) * 2
        r = np.hypot(p[..., 0], p[..., 2])
        wall = np.abs(r - (.235 + p[..., 1] * .09)) - .017
        return np.maximum(np.maximum(wall, -p[..., 1] - .02), (p[..., 1] - (.13 + .15 * zig)) * .62)
    t.put(paper, YELLOW)
    for i, color in enumerate((RED, BLUE, GREEN, PINK, TEAL, RED, PURPLE)):
        a = 2 * math.pi * (i + .5) / 7
        t.put(ellipsoid((math.sin(a) * .255, .115, math.cos(a) * .255), (.037, .037, .037)), color, .004)
    return t


def cap():
    """Propeller cap. The blades are a part of their own, so they can turn."""
    t = hat("cap", wide=.42, top=.36)
    dome = ellipsoid((0, -.01, 0), (.27, .25, .27))
    t.put(lambda p: np.maximum(dome(p), -p[..., 1] - .03), RED)

    def slice_of(k):
        return lambda p: np.maximum(np.abs((np.arctan2(p[..., 0], p[..., 2]) - k * math.pi / 3 + math.pi) % (2 * math.pi) - math.pi) - math.pi / 6, -.2) * np.maximum(np.hypot(p[..., 0], p[..., 2]), .03)
    for k, color in enumerate((RED, YELLOW, BLUE, RED, YELLOW, BLUE)):
        t.coat(slice_of(k), color, .008)
    t.put(ellipsoid((0, .0, .25), (.19, .028, .15), rot(pitch=8)), BLUE, .015)
    t.coat(ellipsoid((0, .0, .30), (.21, .06, .13)), BLUE, .01)
    t.put(can((0, .27, 0), .022, .05, .008), DARK)
    return t


def cap_top():
    t = Toy("hat_cap_top", (-.30, -.06, -.10), (.30, .08, .10), .0075)
    for s, color in ((1, YELLOW), (-1, TEAL)):
        t.put(ellipsoid((s * .145, 0, 0), (.135, .020, .062), rot(pitch=s * 24)), color, .01)
    t.put(ellipsoid((0, .01, 0), (.042, .038, .042)), RED, .01)
    return t


def flower():
    """A flower pot, upside up, with something growing in it."""
    t = hat("flower", wide=.36, top=.72)
    pot = can((0, .11, 0), .165, .13, .02, top=.215)
    t.put(hollow(pot, can((0, .24, 0), .17, .05, .02)), "d9774f")
    t.put(hollow(can((0, .235, 0), .245, .04, .02), can((0, .27, 0), .19, .06, .02)), "e58a5f")
    t.put(can((0, .20, 0), .19, .03, .02), "6b4a3a")
    t.put(curve([(0, .2, 0), (.03, .34, 0), (-.01, .50, .02)], [.026, .022, .022]), GREEN)
    t.put(ellipsoid((.10, .33, .02), (.085, .022, .045), rot(roll=28)), GREEN, .015)
    for k in range(6):
        a = 2 * math.pi * k / 6
        t.put(ellipsoid((-.01 + math.sin(a) * .092, .54 + math.cos(a) * .092, .05), (.052, .052, .03)), WHITE, .008)
    t.put(ellipsoid((-.01, .54, .07), (.056, .056, .036)), YELLOW, .006)
    return t


def sock():
    """An old striped sock pulled over the ears, the toe hanging down one side."""
    t = hat("sock", wide=.50, top=.56)
    t.put(curve([(0, .06, 0), (-.02, .22, -.01), (.05, .38, -.02), (.21, .42, -.02), (.34, .29, -.01), (.37, .11, 0)], [.225, .20, .15, .11, .10, .10]), TEAL)
    for x, y, turn, r in ((-.02, .19, 4, .24), (.02, .315, 28, .20), (.13, .41, 72, .15), (.28, .37, 122, .145)):
        t.coat(can((x, y, -.01), r, .026, .008, turn=rot(roll=-turn)), CREAM, .008)
    t.coat(ellipsoid((.375, .07, 0), (.14, .12, .14)), ORANGE, .008)
    t.put(ring((0, .0, 0), .205, .052), ORANGE, .02)
    return t


def cone():
    t = hat("cone", wide=.35, top=.58)
    t.put(can((0, .27, 0), .185, .25, .025, top=.045), ORANGE)
    for y, h in ((.19, .045), (.36, .035)):
        t.coat(can((0, y, 0), .4, h, .01), WHITE, .008)
    t.put(box((0, .012, 0), (.27, .028, .27), .02), ORANGE, .02)
    return t


def cupcake():
    t = hat("cupcake", top=.58)

    def case(p):
        a = np.arctan2(p[..., 0], p[..., 2])
        return can((0, .085, 0), .185, .115, .02, top=.245)(p) - .011 * np.sin(a * 18)
    t.put(case, BLUE)
    t.put(ellipsoid((0, .21, 0), (.262, .075, .262)), "fbd3df", .02)
    t.put(ellipsoid((.012, .30, 0), (.195, .075, .195)), "fbd3df", .03)
    t.put(ellipsoid((-.008, .385, 0), (.115, .065, .115)), "fbd3df", .03)
    t.put(ellipsoid((0, .47, 0), (.062, .06, .062)), RED, .004)
    for k, color in enumerate((YELLOW, TEAL, PURPLE, WHITE, YELLOW, ORANGE, TEAL, PURPLE, WHITE, ORANGE)):
        a = k * 2.4
        r, y = ((.235, .245), (.165, .345))[k % 2]
        t.put(ellipsoid((math.sin(a) * r, y, math.cos(a) * r), (.026, .02, .02)), color, .004)
    return t


def duck():
    t = hat("duck", wide=.34, top=.56)
    t.put(ellipsoid((0, .12, -.03), (.21, .155, .255)), YELLOW)
    t.put(limb((0, .17, -.24), (0, .26, -.30), .06, .025), YELLOW, .06)
    t.put(ellipsoid((0, .345, .10), (.135, .13, .135)), YELLOW, .03)
    for s in (1, -1):
        t.put(ellipsoid((s * .195, .15, -.05), (.045, .085, .14), rot(pitch=-14)), "f9d57c", .02)
        t.coat(ellipsoid((s * .062, .385, .225), (.024, .032, .04)), DARK, .006)
    t.put(ellipsoid((0, .325, .245), (.068, .026, .065)), ORANGE, .008)
    return t


def plunger():
    t = hat("plunger", top=.80)
    cup = ellipsoid((0, -.01, 0), (.25, .235, .25))
    t.put(lambda p: np.maximum(cup(p), -p[..., 1] - .03), RED)
    t.put(ring((0, -.01, 0), .235, .035), RED, .015)
    t.put(can((0, .225, 0), .075, .045, .02), RED, .03)
    t.put(can((0, .48, 0), .034, .26, .02), "e0b07c", .005)
    t.put(ellipsoid((0, .735, 0), (.042, .036, .042)), "e0b07c", .01)
    return t


def egg():
    """The upper half of a shell, as if just hatched."""
    t = hat("egg", top=.42)
    shell = ellipsoid((0, .03, 0), (.262, .31, .262))

    def cracked(p):
        a = np.arctan2(p[..., 0], p[..., 2])
        zig = np.abs((a / (2 * math.pi) * 9) % 1 - .5) * 2
        return np.maximum(shell(p), (.075 * zig - .045 - p[..., 1]) * .75)
    t.put(cracked, WHITE)
    for x, y, z, r in ((.12, .20, .19, .045), (-.16, .13, .16, .035), (-.05, .30, .10, .035), (.21, .10, -.08, .04), (-.18, .20, -.10, .045), (.04, .24, -.18, .05)):
        t.coat(ellipsoid((x, y, z), (r, r, r * 1.4)), "9fd3dc", .01)
    return t


def cup():
    """A toy tea cup, upside down, with its handle for an ear."""
    t = hat("cup", wide=.40, top=.40)
    t.put(can((0, .13, 0), .252, .155, .035, top=.175), WHITE)
    t.put(ring((0, .295, 0), .105, .02), WHITE, .008)
    t.put(ring((.24, .13, 0), .085, .026, axis=2), WHITE, .01)
    t.coat(can((0, -.005, 0), .4, .028, .006), BLUE, .006)
    for k in range(6):
        a = 2 * math.pi * k / 6 + .26
        t.coat(ellipsoid((math.sin(a) * .215, .14, math.cos(a) * .215), (.05, .05, .05)), (PINK, BLUE)[k % 2], .008)
    return t


def bow():
    """Gift ribbon, tied by somebody with mittens."""
    t = hat("bow", wide=.42, top=.40, deep=.24)
    for s in (1, -1):
        loop = ellipsoid((s * .19, .17, 0), (.185, .125, .10), rot(roll=s * 16))
        hole = ellipsoid((s * .215, .175, 0), (.095, .055, .2), rot(roll=s * 16))
        t.put(hollow(loop, hole), PURPLE, .02)
        t.put(limb((s * .05, .10, .04), (s * .19, .0, .10), .045, .06), PURPLE, .02)
        for k in (-1, 0, 1):
            t.coat(ellipsoid((s * (.19 + k * .085), .17 + abs(k) * .055 * (1 if k else 1.9), .085), (.022, .022, .05)), CREAM, .006)
    t.put(ellipsoid((0, .145, .02), (.075, .085, .095)), "b59ae0", .012)
    return t


ALL = ["party", "crown", "cap", "cap_top", "flower", "sock", "cone", "cupcake", "duck", "plunger", "egg", "cup", "bow"]


def build(name):
    globals()[name]().bake()


if __name__ == "__main__":
    os.makedirs(toybox.OUT, exist_ok=True)
    with ProcessPoolExecutor(6) as pool:
        list(pool.map(build, sys.argv[1:] or ALL))
