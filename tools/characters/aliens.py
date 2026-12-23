"""The four playable aliens, sculpted in code on one shared skeleton.

Run: python tools/characters/aliens.py [name ...]   then re-import the Godot project.
Shapes differ, but bone names, hand and foot positions and the collision body do not,
so every animation in game/scripts/alien_rig.gd works on all of them.
"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from clay import Clay, ellipsoid, limb, curve, rot

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "characters")
SIDES = ((1, "L"), (-1, "R"))


def skeleton(c, hips=.34, head=.72, mouth=(0, .75, .40), arm=(.40, .60), elbow=(.60, .47), leg=.20,
             top1=(.18, 1.0, .08), top2=(.24, 1.2, .1), tail1=(0, .34, -.40), tail2=(0, .27, -.60),
             tip1=(0, 1.4, 0), tip2=(0, 1.55, 0)):
    c.bone("root", None, (0, 0, 0)).bone("hips", "root", (0, hips, 0)).bone("head", "hips", (0, head, 0))
    c.bone("mouth", "head", mouth)
    for s, n in SIDES:
        c.bone("arm_" + n, "hips", (s * arm[0], arm[1], 0)).bone("hand_" + n, "arm_" + n, (s * elbow[0], elbow[1], .04))
        c.bone("leg_" + n, "root", (s * leg, .30, 0))
        c.bone(f"top1_{n}", "head", (s * top1[0], top1[1], top1[2])).bone(f"top2_{n}", f"top1_{n}", (s * top2[0], top2[1], top2[2]))
    c.bone("tail1", "hips", tail1).bone("tail2", "tail1", tail2)
    c.bone("tip1", "head", tip1).bone("tip2", "tip1", tip2)


def legs(c, x, size=(.17, .11, .235), hip=.34, r=.12):
    for s, n in SIDES:
        c.add(limb((s * x * .9, hip, 0), (s * x, .12, 0), r * 1.15, r * .95), .10, "leg_" + n)
        c.add(ellipsoid((s * x * 1.08, size[1] * .92, .10), size, rot(yaw=s * 14)), .05, "leg_" + n)


def arms(c, r=.10, hand=.135, shoulder=(.40, .60), elbow=(.60, .47), wrist=(.74, .33), blend=.09):
    """Relaxed arms held out from the body, ending in big mittens with a thumb."""
    for s, n in SIDES:
        a, b, w = (s * shoulder[0], shoulder[1], 0), (s * elbow[0], elbow[1], .04), (s * wrist[0], wrist[1], .08)
        c.add(curve([a, b, w], [r * 1.15, r * .95, r * .95]), blend)
        c.skin("arm_" + n, limb(a, b, r, r * .9)).skin("hand_" + n, limb(b, w, r * .9, r))
        h = (s * (wrist[0] + .035), wrist[1] - .055, .10)
        c.add(ellipsoid(h, (hand * .95, hand * 1.08, hand)), .05, "hand_" + n)
        c.add(limb(h, (h[0] - s * hand * .55, h[1] + hand * .35, h[2] + hand * 1.05), hand * .48, hand * .42), .03, "hand_" + n)


def eyes(c, x, y, z, size, yaw=8, pitch=0, bone="head"):
    for s, n in SIDES:
        c.mark("eye_" + n, (s * x, y, z), size, yaw=s * yaw, pitch=pitch, bone=bone if bone == "head" else f"{bone}_{n}")


def gloop():
    """Gumdrop with eyes on wobbly stalks, a huge grin, a spotted back and a tail."""
    c = Clay("gloop")
    skeleton(c, mouth=(0, .72, .40), top1=(.17, .98, .08), top2=(.23, 1.20, .10), leg=.25)
    c.add(ellipsoid((0, .62, 0), (.50, .46, .44)), bone="hips")
    c.add(ellipsoid((0, .40, .01), (.55, .30, .48)), .16, "hips")
    legs(c, .25); arms(c, r=.095)
    for s, n in SIDES:
        c.add(curve([(s * .17, .95, .08), (s * .22, 1.16, .10), (s * .27, 1.33, .12)], [.105, .075, .085]), .10)
        c.skin("top1_" + n, limb((s * .17, 1.0, .08), (s * .22, 1.17, .10), .09, .075))
        c.skin("top2_" + n, limb((s * .235, 1.22, .10), (s * .27, 1.33, .12), .075, .085))
        c.add(ellipsoid((s * .28, 1.42, .11), (.15, .16, .15)), .05, "top2_" + n)
    c.add(curve([(0, .34, -.40), (0, .26, -.60), (0, .42, -.74)], [.15, .09, .05]), .12)
    c.skin("tail1", limb((0, .33, -.42), (0, .27, -.58), .13, .09)).skin("tail2", limb((0, .28, -.62), (0, .42, -.74), .08, .05))
    mouth, top = ellipsoid((0, .72, .47), (.29, .135, .17), rot(pitch=-14)), ellipsoid((0, .93, .50), (.42, .16, .4), rot(pitch=-14))
    smile = lambda p: np.maximum(mouth(p), -top(p))
    c.cut(smile, .025)
    c.add(ellipsoid((0, .59, .33), (.14, .06, .10)), .02)
    c.paint(0, ellipsoid((0, .34, .42), (.36, .30, .36)), .035)
    for x, y, z, r in ((.36, .88, -.18, .10), (.16, .97, -.30, .065), (-.36, .82, -.24, .115), (-.08, .80, -.42, .085), (.27, .60, -.40, .095), (-.33, .50, -.38, .065)):
        c.paint(1, ellipsoid((x, y, z), (r, r, r)), .022)
    c.paint(2, lambda p: smile(p) - .012, .014)
    c.paint(1, ellipsoid((0, .60, .36), (.14, .055, .11)), .022)
    c.split, c.mouth = (.50, .85), (mouth, .09)
    eyes(c, .285, 1.46, .12, .20, yaw=6, bone="top2")
    c.mark("hat", (0, 1.05, 0), bone="head")
    return c


def sprout():
    """Big onion head with a curled tip and ear fins on a tiny body."""
    c = Clay("sprout")
    skeleton(c, hips=.30, head=.62, mouth=(0, .70, .42), arm=(.24, .52), elbow=(.42, .42), leg=.17,
             top1=(.46, .98, -.02), top2=(.60, 1.03, -.05), tip1=(0, 1.32, -.03), tip2=(.05, 1.58, -.04))
    c.add(ellipsoid((0, .40, 0), (.31, .30, .27)), bone="hips")
    legs(c, .17, size=(.155, .105, .215), hip=.30, r=.10)
    arms(c, r=.072, hand=.115, shoulder=(.24, .52), elbow=(.42, .42), wrist=(.55, .30), blend=.06)
    c.add(ellipsoid((0, .95, .02), (.53, .42, .46)), .07, "head")
    c.add(ellipsoid((0, .84, .05), (.55, .30, .46)), .10, "head")
    c.add(curve([(0, 1.25, -.02), (0, 1.47, -.06), (.05, 1.66, -.03), (.19, 1.73, .03), (.25, 1.63, .06)], [.24, .135, .085, .072, .066]), .14)
    c.skin("tip1", limb((0, 1.38, -.04), (0, 1.52, -.06), .17, .12)).skin("tip2", curve([(.02, 1.60, -.04), (.05, 1.66, -.03), (.19, 1.73, .03), (.25, 1.63, .06)], [.09, .085, .072, .066]))
    for s, n in SIDES:
        c.add(ellipsoid((s * .60, 1.02, -.05), (.21, .13, .055), rot(yaw=-s * 24, roll=s * 26)), .06)
        c.skin("top1_" + n, ellipsoid((s * .54, 1.0, -.03), (.10, .12, .055))).skin("top2_" + n, ellipsoid((s * .70, 1.06, -.09), (.11, .10, .05)))
    mouth = ellipsoid((0, .70, .47), (.10, .07, .10))
    c.cut(mouth, .02)
    c.paint(0, ellipsoid((0, .36, .24), (.21, .23, .20)), .035)
    c.paint(1, ellipsoid((.20, 1.68, .04), (.17, .14, .14)), .05)
    for s, n in SIDES:
        c.paint(1, ellipsoid((s * .61, 1.02, .03), (.14, .075, .10), rot(yaw=-s * 24, roll=s * 26)), .03)
        c.paint(1, ellipsoid((s * .37, .74, .40), (.085, .055, .12)), .05)
    c.paint(2, lambda p: mouth(p) - .012, .014)
    c.split, c.mouth = (.58, .70), (mouth, .07)
    eyes(c, .215, .90, .335, (.165, .20, .165), yaw=12, pitch=-3)
    c.mark("hat", (0, 1.3, 0), bone="head")
    return c


def chomp():
    """Horned little monster with an underbite, big fists and a dinosaur tail."""
    c = Clay("chomp")
    skeleton(c, mouth=(0, .79, .40), top1=(.27, 1.12, -.02), top2=(.36, 1.27, -.03), tail1=(0, .32, -.36), tail2=(0, .21, -.62), leg=.24)
    c.add(ellipsoid((0, .72, -.02), (.44, .50, .40)), bone="hips")
    c.add(ellipsoid((0, .42, 0), (.45, .32, .41)), .14, "hips")
    c.add(ellipsoid((0, .67, .20), (.47, .19, .32)), .07, "hips")
    legs(c, .24, size=(.17, .11, .22)); arms(c, r=.108, hand=.165)
    for s, n in SIDES:
        c.add(curve([(s * .25, 1.10, -.02), (s * .37, 1.25, -.03), (s * .36, 1.42, 0)], [.105, .08, .03]), .06)
        c.skin("top1_" + n, limb((s * .27, 1.14, -.02), (s * .37, 1.42, 0), .09, .03))
    c.add(curve([(0, .34, -.34), (0, .20, -.62), (.03, .26, -.86)], [.21, .13, .05]), .14)
    c.skin("tail1", limb((0, .30, -.42), (0, .21, -.60), .17, .13)).skin("tail2", limb((0, .20, -.66), (.03, .26, -.86), .11, .05))
    for y, z, r in ((1.17, -.20, .075), (.98, -.38, .085), (.74, -.43, .08), (.50, -.46, .07)):
        c.add(ellipsoid((0, y, z), (.04, r, r * 1.1)), .03)
    slit = ellipsoid((0, .79, .47), (.36, .045, .24), rot(pitch=6))
    c.cut(slit, .02)
    teeth = [limb((x, .76, .455), (x * .97, .76 + .12, .46), .052, .02) for x in (-.24, .24)]
    for t in teeth:
        c.add(t, .012)
    c.paint(0, ellipsoid((0, .47, .40), (.31, .27, .26)), .035)
    c.paint(2, lambda p: slit(p) - .012, .014)
    for x in (-.24, .24):
        c.paint(0, limb((x, .765, .465), (x * .97, .78 + .12, .46), .062, .036), .012)
    for s, n in SIDES:
        c.paint(1, limb((s * .35, 1.27, -.02), (s * .36, 1.46, 0), .10, .08), .03)
    for y, z, r in ((1.17, -.24, .09), (.98, -.44, .09), (.74, -.50, .09), (.50, -.54, .08)):
        c.paint(1, ellipsoid((0, y, z), (.065, r, r)), .022)
    c.split, c.mouth = (.50, .85), (slit, .07)
    c.stiff = lambda p: np.minimum(teeth[0](p), teeth[1](p)) - .02
    eyes(c, .155, .985, .275, .155, yaw=7, pitch=-6)
    c.mark("hat", (0, 1.2, 0), bone="head")
    return c


def bubble():
    """A jelly creature riding in a chunky toy space suit with a glass dome."""
    c = Clay("bubble")
    skeleton(c, hips=.32, head=.76, mouth=(0, .88, .26), arm=(.42, .56), elbow=(.60, .45), top1=(.10, 1.25, 0), top2=(.14, 1.36, 0))
    c.add(ellipsoid((0, .43, 0), (.40, .33, .35)), bone="hips")
    legs(c, .20, size=(.18, .13, .235), hip=.30, r=.13)
    c.add(ellipsoid((0, .70, 0), (.41, .075, .39)), .03, "hips")
    for s, n in SIDES:
        c.add(ellipsoid((s * .41, .56, 0), (.13, .13, .13)), .03, "arm_" + n)
    arms(c, r=.092, hand=.14, shoulder=(.44, .55), elbow=(.60, .45), wrist=(.72, .32), blend=.03)
    c.add(ellipsoid((0, 1.00, 0), (.30, .31, .28)), .03, "head")
    for s, n in SIDES:
        c.add(curve([(s * .10, 1.24, 0), (s * .15, 1.36, 0)], [.05, .06]), .05)
        c.skin("top1_" + n, limb((s * .11, 1.28, 0), (s * .13, 1.32, 0), .05, .055)).skin("top2_" + n, ellipsoid((s * .15, 1.36, 0), (.065, .065, .065)))
    mouth = ellipsoid((0, .88, .275), (.105, .055, .08))
    c.cut(mouth, .015)
    c.add(ellipsoid((0, .45, .33), (.15, .10, .05)), .015)
    c.add(ellipsoid((0, .47, -.33), (.22, .20, .12)), .03, "hips")
    c.paint(0, ellipsoid((0, .70, 0), (.50, .062, .5)), .014)
    for s, n in SIDES:
        c.paint(0, ellipsoid((s * .22, 0, .05), (.40, .075, .5)), .014)
        c.paint(0, ellipsoid((s * .80, .24, .12), (.19, .165, .24)), .014)
    c.paint(0, ellipsoid((0, .45, .36), (.17, .12, .08)), .014)
    c.paint(1, ellipsoid((0, 1.12, 0), (.38, .39, .38)), .014)
    c.paint(2, lambda p: mouth(p) - .010, .014)
    c.split, c.mouth = (.72, .80), (mouth, .055)
    eyes(c, .115, 1.045, .19, .12, yaw=7)
    c.mark("dome", (0, 1.06, 0), .43, bone="hips")
    c.mark("hat", (0, 1.5, 0), bone="hips")
    return c


def build(name):
    globals()[name]().save(os.path.join(OUT, name + ".glb"))


if __name__ == "__main__":
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(build, sys.argv[1:] or ["gloop", "sprout", "chomp", "bubble"]))
