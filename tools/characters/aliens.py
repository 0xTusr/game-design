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


def skeleton(c, hips=.46, head=.80, mouth=(0, .82, .36), arm=(.33, .74), elbow=(.50, .57), leg=.16, leg_y=.44,
             top1=(.18, 1.0, .08), top2=(.24, 1.2, .1), tail1=(0, .46, -.32), tail2=(0, .36, -.52),
             tip1=(0, 1.4, 0), tip2=(0, 1.55, 0)):
    c.bone("root", None, (0, 0, 0)).bone("hips", "root", (0, hips, 0)).bone("head", "hips", (0, head, 0))
    c.bone("mouth", "head", mouth)
    for s, n in SIDES:
        c.bone("arm_" + n, "hips", (s * arm[0], arm[1], 0)).bone("hand_" + n, "arm_" + n, (s * elbow[0], elbow[1], .04))
        c.bone("leg_" + n, "root", (s * leg, leg_y, 0))
        c.bone(f"top1_{n}", "head", (s * top1[0], top1[1], top1[2])).bone(f"top2_{n}", f"top1_{n}", (s * top2[0], top2[1], top2[2]))
    c.bone("tail1", "hips", tail1).bone("tail2", "tail1", tail2)
    c.bone("tip1", "head", tip1).bone("tip2", "tip1", tip2)


def legs(c, x, hip=.46, r=.088, foot=1.0):
    """A long leg with a bent knee, in a chunky sneaker: a high collar, a light toe cap and a light sole."""
    for s, n in SIDES:
        c.add(curve([(s * x * .86, hip, -.01), (s * x * .98, .28, .035), (s * x, .15, -.01)], [r * 1.25, r * .98, r * .92]), .07, "leg_" + n)
        turn = rot(yaw=s * 13)
        c.add(ellipsoid((s * x * 1.05, .098, .075), (.118 * foot, .092, .195 * foot), turn), .035, "leg_" + n)
        c.add(ellipsoid((s * x * 1.02, .17, -.035), (.108 * foot, .062, .108 * foot)), .02, "leg_" + n)


def shoes(c, x, foot=1.0):
    """The paint of the sneakers, after the paint of the body: sole and toe in the light colour, the collar in the accent."""
    for s, n in SIDES:
        c.paint(0, ellipsoid((s * x * 1.05, .0, .08), (.30, .046, .34)), .010)
        c.paint(0, ellipsoid((s * x * 1.05 + s * .035, .07, .25 * foot), (.10, .075, .07)), .012)
        c.paint(1, ellipsoid((s * x * 1.02, .195, -.035), (.16, .032, .16)), .010)


def arms(c, r=.072, hand=.112, shoulder=(.33, .74), elbow=(.50, .57), wrist=(.60, .39), blend=.07):
    """Relaxed arms held out from the body, ending in mittens with a thumb."""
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
    """Slim gumdrop with eyes on wobbly stalks, a crooked grin, a spotted back and a tail."""
    c = Clay("gloop")
    skeleton(c, mouth=(0, .84, .33), top1=(.14, 1.08, .06), top2=(.19, 1.27, .08), leg=.17)
    c.add(ellipsoid((0, .80, 0), (.365, .40, .33)), bone="hips")
    c.add(ellipsoid((0, .56, .005), (.33, .23, .30)), .16, "hips")
    legs(c, .17); arms(c)
    for s, n in SIDES:
        c.add(curve([(s * .14, 1.06, .06), (s * .18, 1.25, .08), (s * .225, 1.40, .10)], [.085, .060, .068]), .09)
        c.skin("top1_" + n, limb((s * .14, 1.10, .06), (s * .18, 1.25, .08), .08, .06))
        c.skin("top2_" + n, limb((s * .195, 1.29, .08), (s * .225, 1.40, .10), .06, .068))
        c.add(ellipsoid((s * .235, 1.47, .10), (.125, .132, .125)), .045, "top2_" + n)
    c.add(curve([(0, .48, -.28), (0, .36, -.50), (0, .50, -.70)], [.125, .075, .040]), .12)
    c.skin("tail1", limb((0, .46, -.32), (0, .37, -.48), .11, .08)).skin("tail2", limb((0, .37, -.52), (0, .50, -.70), .07, .04))
    # The grin goes up on one side.
    mouth, top = ellipsoid((.02, .845, .36), (.225, .105, .15), rot(pitch=-12, roll=7)), ellipsoid((.02, .995, .40), (.36, .12, .4), rot(pitch=-12, roll=7))
    smile = lambda p: np.maximum(mouth(p), -top(p))
    c.cut(smile, .02)
    c.add(ellipsoid((.02, .745, .255), (.11, .048, .08)), .02)
    c.paint(0, ellipsoid((0, .53, .31), (.24, .22, .26)), .03)
    for x, y, z, r in ((.27, 1.00, -.14, .08), (.12, 1.10, -.22, .052), (-.27, .96, -.18, .092), (-.06, .92, -.32, .068), (.21, .74, -.30, .076), (-.24, .66, -.28, .052)):
        c.paint(1, ellipsoid((x, y, z), (r, r, r)), .02)
    c.paint(2, lambda p: smile(p) - .012, .014)
    c.paint(1, ellipsoid((.02, .755, .285), (.11, .045, .09)), .02)
    shoes(c, .17)
    c.split, c.mouth = (.66, .94), (mouth, .08)
    eyes(c, .238, 1.505, .115, .162, yaw=6, bone="top2")
    c.mark("hat", (0, 1.15, 0), bone="head")
    return c


def sprout():
    """Onion head with a curled tip and ear fins, on a lanky body."""
    c = Clay("sprout")
    skeleton(c, hips=.44, head=.76, mouth=(0, .845, .35), arm=(.20, .69), elbow=(.355, .53), leg=.13,
             top1=(.385, 1.07, -.02), top2=(.50, 1.12, -.05), tip1=(0, 1.36, -.03), tip2=(.05, 1.60, -.04))
    c.add(ellipsoid((0, .63, 0), (.215, .215, .185)), bone="hips")
    c.add(ellipsoid((0, .52, 0), (.205, .15, .185)), .08, "hips")
    legs(c, .13, hip=.44, r=.074, foot=.95)
    arms(c, r=.058, hand=.10, shoulder=(.20, .69), elbow=(.355, .53), wrist=(.45, .37), blend=.05)
    c.add(ellipsoid((0, 1.055, .02), (.435, .35, .38)), .06, "head")
    c.add(ellipsoid((0, .955, .04), (.41, .235, .365)), .10, "head")
    c.add(curve([(0, 1.29, -.02), (0, 1.50, -.06), (.05, 1.68, -.03), (.17, 1.74, .03), (.22, 1.65, .06)], [.20, .112, .072, .062, .056]), .13)
    c.skin("tip1", limb((0, 1.40, -.04), (0, 1.54, -.06), .15, .10)).skin("tip2", curve([(.02, 1.61, -.04), (.05, 1.68, -.03), (.17, 1.74, .03), (.22, 1.65, .06)], [.08, .072, .062, .056]))
    for s, n in SIDES:
        c.add(ellipsoid((s * .50, 1.12, -.05), (.20, .105, .046), rot(yaw=-s * 24, roll=s * 30)), .05)
        c.skin("top1_" + n, ellipsoid((s * .445, 1.10, -.03), (.09, .10, .05))).skin("top2_" + n, ellipsoid((s * .60, 1.17, -.09), (.11, .09, .045)))
    mouth = ellipsoid((.015, .845, .385), (.095, .048, .09), rot(roll=9))
    c.cut(mouth, .016)
    c.paint(0, ellipsoid((0, .56, .20), (.14, .17, .15)), .03)
    c.paint(1, ellipsoid((.17, 1.70, .04), (.15, .125, .125)), .045)
    for s, n in SIDES:
        c.paint(1, ellipsoid((s * .51, 1.12, .02), (.135, .060, .09), rot(yaw=-s * 24, roll=s * 30)), .025)
    c.paint(2, lambda p: mouth(p) - .012, .014)
    shoes(c, .13, .95)
    c.split, c.mouth = (.74, .86), (mouth, .06)
    eyes(c, .172, 1.02, .283, (.135, .160, .135), yaw=12, pitch=-3)
    c.mark("hat", (0, 1.34, 0), bone="head")
    return c


def chomp():
    """Horned monster with broad shoulders, an underbite, big fists and a dinosaur tail."""
    c = Clay("chomp")
    skeleton(c, mouth=(0, .89, .34), arm=(.36, .78), elbow=(.55, .60), top1=(.23, 1.20, -.02), top2=(.31, 1.34, -.03), tail1=(0, .47, -.28), tail2=(0, .33, -.54), leg=.17)
    c.add(ellipsoid((0, .86, -.02), (.385, .40, .34)), bone="hips")
    c.add(ellipsoid((0, .56, 0), (.285, .22, .27)), .15, "hips")
    c.add(ellipsoid((0, .785, .17), (.385, .145, .265)), .06, "hips")
    legs(c, .17, r=.098, foot=1.06); arms(c, r=.086, hand=.142, shoulder=(.36, .78), elbow=(.55, .60), wrist=(.65, .41))
    for s, n in SIDES:
        c.add(curve([(s * .22, 1.17, -.02), (s * .33, 1.31, -.04), (s * .33, 1.50, -.02)], [.088, .066, .022]), .05)
        c.skin("top1_" + n, limb((s * .24, 1.21, -.02), (s * .33, 1.50, -.02), .08, .025))
    c.add(curve([(0, .48, -.24), (0, .31, -.52), (.03, .36, -.80)], [.165, .105, .040]), .12)
    c.skin("tail1", limb((0, .44, -.32), (0, .33, -.50), .14, .11)).skin("tail2", limb((0, .32, -.56), (.03, .36, -.80), .09, .04))
    for y, z, r in ((1.20, -.19, .068), (1.02, -.335, .078), (.80, -.355, .072), (.60, -.30, .060)):
        c.add(ellipsoid((0, y, z), (.034, r, r * 1.15)), .025)
    slit = ellipsoid((0, .89, .39), (.30, .034, .20), rot(pitch=6))
    c.cut(slit, .016)
    teeth = [limb((x, .865, .378), (x * .97, .865 + .10, .384), .043, .016) for x in (-.20, .20)]
    for t in teeth:
        c.add(t, .010)
    c.paint(0, ellipsoid((0, .60, .28), (.20, .20, .19)), .03)
    c.paint(2, lambda p: slit(p) - .012, .014)
    for x in (-.20, .20):
        c.paint(0, limb((x, .87, .388), (x * .97, .88 + .10, .384), .052, .030), .010)
    for s, n in SIDES:
        c.paint(1, limb((s * .32, 1.35, -.03), (s * .33, 1.54, -.02), .085, .07), .025)
    for y, z, r in ((1.20, -.23, .08), (1.02, -.385, .082), (.80, -.41, .08), (.60, -.36, .068)):
        c.paint(1, ellipsoid((0, y, z), (.055, r, r)), .02)
    shoes(c, .17, 1.06)
    c.split, c.mouth = (.66, .96), (slit, .06)
    c.stiff = lambda p: np.minimum(teeth[0](p), teeth[1](p)) - .02
    eyes(c, .132, 1.055, .235, .126, yaw=7, pitch=-6)
    c.mark("hat", (0, 1.26, 0), bone="head")
    return c


def bubble():
    """A jelly creature in a slim space suit with a glass dome."""
    c = Clay("bubble")
    skeleton(c, hips=.46, head=.88, mouth=(0, .985, .235), arm=(.33, .74), elbow=(.49, .57), top1=(.09, 1.31, 0), top2=(.13, 1.41, 0), leg=.155)
    c.add(ellipsoid((0, .65, 0), (.300, .245, .255)), bone="hips")
    c.add(ellipsoid((0, .51, 0), (.245, .15, .22)), .07, "hips")
    legs(c, .155, r=.100, foot=1.08)
    c.add(ellipsoid((0, .84, 0), (.335, .062, .315)), .03, "hips")
    for s, n in SIDES:
        c.add(ellipsoid((s * .315, .73, 0), (.105, .105, .105)), .03, "arm_" + n)
    arms(c, r=.074, hand=.116, shoulder=(.335, .73), elbow=(.49, .57), wrist=(.585, .40), blend=.03)
    c.add(ellipsoid((0, 1.09, 0), (.262, .275, .245)), .03, "head")
    for s, n in SIDES:
        c.add(curve([(s * .09, 1.30, 0), (s * .135, 1.41, 0)], [.042, .050]), .045)
        c.skin("top1_" + n, limb((s * .10, 1.33, 0), (s * .12, 1.37, 0), .042, .046)).skin("top2_" + n, ellipsoid((s * .135, 1.41, 0), (.055, .055, .055)))
    mouth = ellipsoid((.012, .985, .245), (.095, .040, .07), rot(roll=8))
    c.cut(mouth, .013)
    c.add(ellipsoid((0, .67, .245), (.115, .080, .04)), .012)
    c.add(ellipsoid((0, .68, -.25), (.185, .175, .105)), .03, "hips")
    c.paint(0, ellipsoid((0, .84, 0), (.42, .050, .42)), .012)
    for s, n in SIDES:
        c.paint(0, ellipsoid((s * .635, .335, .11), (.155, .145, .20)), .012)
    c.paint(0, ellipsoid((0, .67, .27), (.13, .095, .06)), .012)
    c.paint(1, ellipsoid((0, 1.19, 0), (.34, .34, .34)), .012)
    c.paint(2, lambda p: mouth(p) - .010, .014)
    shoes(c, .155, 1.08)
    c.split, c.mouth = (.86, .92), (mouth, .05)
    eyes(c, .100, 1.125, .165, .102, yaw=7)
    c.mark("dome", (0, 1.14, 0), .385, bone="hips")
    c.mark("hat", (0, 1.53, 0), bone="hips")
    return c


def build(name):
    globals()[name]().save(os.path.join(OUT, name + ".glb"))


if __name__ == "__main__":
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(build, sys.argv[1:] or ["gloop", "sprout", "chomp", "bubble"]))
