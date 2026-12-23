"""ARCHIVED: the first shape studies. No longer runs with today's clay.py; the game uses aliens.py."""
import os, sys
from clay import Clay, ellipsoid, limb, curve, rot

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "game", "assets", "characters", "concepts")


def feet(c, x, z=0.05, size=(0.17, 0.11, 0.235), hip=0.34, r=0.12):
    c.both(lambda s: limb((s * x * 0.9, hip, 0), (s * x, 0.12, 0.0), r * 1.15, r * 0.95), 0.10)
    c.both(lambda s: ellipsoid((s * x * 1.08, size[1] * 0.92, z + 0.05), size, rot(yaw=s * 14)), 0.05)
    return c


def hand(c, s, wrist, tip, size=0.115):
    """A mitten with a thumb."""
    c.add(ellipsoid(tip, (size, size * 1.1, size)), 0.05)
    c.add(limb(tip, (tip[0] - s * size * 0.7, tip[1] + size * 0.75, tip[2] + size * 0.75), size * 0.45, size * 0.42), 0.03)


def gloop():
    """A: squat gumdrop, eyes on wobbly stalks, huge grin."""
    c = Clay("gloop")
    c.add(ellipsoid((0, 0.62, 0), (0.50, 0.46, 0.44)))
    c.add(ellipsoid((0, 0.40, 0.01), (0.55, 0.30, 0.48)), 0.16)
    feet(c, 0.25)
    for s in (1, -1):
        c.add(curve([(s * .17, .95, .08), (s * .22, 1.16, .10), (s * .27, 1.33, .12)], [.105, .075, .085]), 0.10)
        c.add(ellipsoid((s * .28, 1.42, .11), (.15, .16, .15)), 0.05)
    c.add(curve([(.46, .62, .06), (.64, .60, .14), (.76, .78, .20)], [.115, .09, .085]), 0.09)
    c.add(curve([(-.46, .60, .06), (-.63, .46, .12), (-.70, .30, .22)], [.115, .09, .085]), 0.09)
    hand(c, 1, None, (.80, .88, .22)); hand(c, -1, None, (-.73, .20, .26))
    c.add(curve([(0, .34, -.40), (0, .26, -.60), (0, .42, -.74)], [.15, .09, .05]), 0.12)
    mouth = ellipsoid((0, .72, .47), (.29, .135, .17), rot(pitch=-14))
    top = ellipsoid((0, .93, .50), (.42, .16, .4), rot(pitch=-14))
    smile = lambda p: __import__("numpy").maximum(mouth(p), -top(p))
    c.cut(smile, 0.025)
    c.add(ellipsoid((.03, .59, .33), (.13, .06, .10)), 0.02)
    c.paint(0, ellipsoid((0, .34, .42), (.36, .30, .36)), 0.03)
    for x, y, z, r in ((.40, .84, -.16, .10), (.22, .93, -.30, .07), (-.38, .80, -.22, .12), (-.12, .80, -.42, .09), (.30, .62, -.38, .10), (-.36, .52, -.36, .07)):
        c.paint(1, ellipsoid((x, y, z), (r, r, r)), 0.02)
    import numpy as np
    c.paint(2, lambda p: np.maximum(np.maximum(mouth(p), -top(p)) - .012, p[..., 2] * 0 - 1), 0.012)
    c.paint(1, ellipsoid((.03, .60, .36), (.13, .055, .11)), 0.02)
    for s in (1, -1):
        c.mark("eye_L" if s > 0 else "eye_R", (s * .285, 1.46, .12), .20, yaw=s * 6)
    c.mark("hat", (0, 1.05, 0), 1)
    return c


def sprout():
    """B: big onion head with a curled tip, ear fins, small body: clear head and body."""
    c = Clay("sprout")
    c.add(ellipsoid((0, .40, 0), (.31, .30, .27)))
    feet(c, .17, size=(.15, .10, .21), hip=.30, r=.10)
    c.add(ellipsoid((0, .95, .02), (.53, .42, .46)), 0.07)
    c.add(ellipsoid((0, .84, .05), (.55, .30, .46)), 0.10)
    c.add(curve([(0, 1.25, -.02), (0, 1.47, -.06), (.05, 1.66, -.03), (.19, 1.71, .03), (.22, 1.60, .06)], [.24, .135, .085, .07, .055]), 0.14)
    for s in (1, -1):
        c.add(ellipsoid((s * .60, 1.02, -.05), (.20, .115, .05), rot(yaw=-s * 24, roll=s * 26)), 0.06)
    c.add(curve([(.26, .50, .03), (.48, .46, .10), (.70, .58, .18)], [.08, .07, .07]), 0.05)
    c.add(curve([(-.26, .52, .03), (-.42, .42, .10), (-.46, .28, .18)], [.08, .07, .07]), 0.06)
    hand(c, 1, None, (.75, .66, .20), .10); hand(c, -1, None, (-.48, .20, .21), .10)
    mouth = ellipsoid((0.02, .70, .47), (.095, .07, .10))
    c.cut(mouth, 0.02)
    c.paint(0, ellipsoid((0, .36, .24), (.21, .23, .20)), 0.03)
    c.paint(1, ellipsoid((.20, 1.66, .04), (.16, .13, .14)), 0.05)
    for s in (1, -1):
        c.paint(1, ellipsoid((s * .61, 1.02, .03), (.135, .065, .10), rot(yaw=-s * 24, roll=s * 26)), 0.03)
        c.paint(1, ellipsoid((s * .37, .75, .40), (.085, .055, .12)), 0.05)
        c.mark("eye_L" if s > 0 else "eye_R", (s * .215, .89, .335), (.165, .20, .165), yaw=s * 12, pitch=-3)
    c.paint(2, lambda p: mouth(p) - .012, 0.012)
    c.mark("hat", (0, 1.3, 0), 1)
    return c


def chomp():
    """C: a wide jaw monster: underbite with teeth, tiny horns, big fists, dinosaur tail."""
    c = Clay("chomp")
    c.add(ellipsoid((0, .72, -.02), (.44, .50, .40)))
    c.add(ellipsoid((0, .42, 0), (.45, .32, .41)), 0.14)
    c.add(ellipsoid((0, .67, .20), (.47, .19, .32)), 0.07)
    feet(c, .24, size=(.17, .11, .22))
    for s in (1, -1):
        c.add(curve([(s * .25, 1.10, -.02), (s * .37, 1.25, -.03), (s * .36, 1.42, .0)], [.105, .08, .03]), 0.06)
    c.add(curve([(.42, .66, .0), (.62, .60, .08), (.70, .46, .20)], [.12, .10, .10]), 0.08)
    c.add(curve([(-.42, .66, .0), (-.62, .70, .08), (-.70, .90, .16)], [.12, .10, .10]), 0.08)
    hand(c, 1, None, (.72, .37, .26), .15); hand(c, -1, None, (-.72, 1.02, .19), .15)
    c.add(curve([(0, .34, -.34), (0, .20, -.62), (.06, .26, -.86)], [.21, .13, .05]), 0.14)
    for i, (y, z, r) in enumerate(((1.17, -.20, .075), (.98, -.38, .085), (.74, -.43, .08), (.50, -.46, .07))):
        c.add(ellipsoid((0, y, z), (.035, r, r * 1.1)), 0.03)
    slit = ellipsoid((0, .80, .47), (.40, .032, .24), rot(pitch=6))
    c.cut(slit, 0.02)
    for x, h in ((-.24, .12), (.24, .12)):
        c.add(limb((x, .77, .455), (x * .97, .77 + h, .46), .052, .018), 0.012)
    c.paint(0, ellipsoid((0, .47, .40), (.31, .27, .26)), 0.03)
    c.paint(2, lambda p: slit(p) - .010, 0.012)
    for x, h in ((-.24, .12), (.24, .12)):
        c.paint(0, limb((x, .775, .465), (x * .97, .79 + h, .46), .06, .035), 0.012)
    for s in (1, -1):
        c.paint(1, limb((s * .35, 1.27, -.02), (s * .36, 1.46, 0), .10, .08), 0.03)
        c.mark("eye_L" if s > 0 else "eye_R", (s * .155, .98, .275), .155, yaw=s * 7, pitch=-6)
    for y, z, r in ((1.17, -.24, .09), (.98, -.44, .09), (.74, -.50, .09), (.50, -.54, .08)):
        c.paint(1, ellipsoid((0, y, z), (.06, r, r)), 0.02)
    c.mark("hat", (0, 1.2, 0), 1)
    return c


def bubble():
    """D: a jelly creature riding in a chunky toy space suit with a glass dome."""
    c = Clay("bubble")
    c.add(ellipsoid((0, .43, 0), (.40, .33, .35)))
    feet(c, .20, size=(.18, .13, .235), hip=.30, r=.13)
    c.add(ellipsoid((0, .70, 0), (.41, .075, .39)), 0.03)
    for s in (1, -1):
        c.add(ellipsoid((s * .41, .56, 0), (.13, .13, .13)), 0.03)
    c.add(curve([(.44, .56, .02), (.60, .60, .12), (.66, .80, .20)], [.10, .095, .095]), 0.03)
    c.add(curve([(-.44, .54, .02), (-.60, .44, .08), (-.62, .28, .16)], [.10, .095, .095]), 0.03)
    hand(c, 1, None, (.68, .90, .22), .125); hand(c, -1, None, (-.62, .20, .20), .125)
    c.add(ellipsoid((0, 1.00, .0), (.30, .31, .28)), 0.03)
    for s in (1, -1):
        c.add(curve([(s * .10, 1.26, 0), (s * .15, 1.38, .0)], [.05, .06]), 0.05)
    mouth = ellipsoid((0, .87, .275), (.10, .05, .08))
    c.cut(mouth, 0.015)
    c.add(ellipsoid((0, .45, .33), (.15, .10, .05)), 0.015)
    c.paint(0, ellipsoid((0, .70, 0), (.50, .062, .5)), 0.012)
    for s in (1, -1):
        c.paint(0, ellipsoid((s * .43, .56, .0), (.17, .17, .055)), 0.012)
        c.paint(0, ellipsoid((s * .22, .0, .05), (.40, .075, .5)), 0.012)
    c.paint(0, ellipsoid((.68, .92, .22), (.2, .17, .2)), 0.012)
    c.paint(0, ellipsoid((-.62, .19, .20), (.2, .17, .2)), 0.012)
    c.paint(0, ellipsoid((0, .45, .36), (.17, .12, .08)), 0.012)
    c.paint(1, ellipsoid((0, 1.12, 0), (.38, .39, .38)), 0.012)
    c.paint(2, lambda p: mouth(p) - .010, 0.012)
    for s in (1, -1):
        c.mark("eye_L" if s > 0 else "eye_R", (s * .115, 1.04, .19), .12, yaw=s * 7)
    c.mark("dome", (0, 1.06, 0), .43)
    c.mark("hat", (0, 1.5, 0), 1)
    return c


if __name__ == "__main__":
    wanted = sys.argv[1:]
    for make in (gloop, sprout, chomp, bubble):
        if not wanted or make.__name__ in wanted:
            c = make()
            c.save(os.path.join(OUT, c.name + ".glb"))
