"""The playable characters, sculpted in code on one shared skeleton: four aliens, and four that came as a medieval party.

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


# ---- the medieval four (0.12.0). Paint 3, 4 and 5 are their kit colours, see KITS in alien_rig.gd ----

def person(c, **bones):
    """The body they share: slim, with a big round head, on the same feet and hands as the aliens."""
    skeleton(c, **{**dict(hips=.46, head=.82, mouth=(0, .925, .33), arm=(.24, .72), elbow=(.41, .56), leg=.145, tip1=(0, 1.30, -.02), tip2=(0, 1.52, -.05),
                          top1=(.34, 1.05, 0), top2=(.46, 1.09, -.03), tail1=(0, .78, -.24), tail2=(0, .56, -.34)), **bones})
    c.add(ellipsoid((0, .63, 0), (.245, .235, .210)), bone="hips")
    c.add(ellipsoid((0, .50, 0), (.225, .14, .20)), .08, "hips")
    c.split = (.80, .88)


def boots(c, x, paint, sole=0):
    """High boots over the feet that legs() made."""
    for s, n in SIDES:
        c.add(ellipsoid((s * x * 1.01, .235, -.012), (.115, .050, .115)), .018, "leg_" + n)
        c.paint(paint, ellipsoid((s * x * 1.03, .10, .05), (.20, .178, .34)), .012)
        c.paint(sole, ellipsoid((s * x * 1.05, .0, .08), (.30, .040, .34)), .010)


def gloves(c, wrist, paint):
    for s, n in SIDES:
        a = (s * (wrist[0] - .010), wrist[1] + .035, .072)
        c.add(ellipsoid(a, (.100, .042, .100), rot(roll=s * 30)), .018, "hand_" + n)
        c.paint(paint, ellipsoid((s * (wrist[0] + .035), wrist[1] - .065, .11), (.165, .125, .20), rot(roll=s * 30)), .012)


def archer():
    """Forest hat with a long feather, elf ears, a quiver full of arrows and the bow on the back."""
    c = Clay("archer")
    wrist = (.515, .39)
    person(c, tip1=(0, 1.26, -.02), tip2=(.24, 1.46, -.10), top1=(.33, 1.04, -.01), top2=(.46, 1.10, -.04))
    legs(c, .145, r=.078, foot=.98); arms(c, r=.064, hand=.105, shoulder=(.235, .72), elbow=(.41, .56), wrist=wrist, blend=.05)
    skirt = can_cone((0, .50, 0), .30, .215, .10)
    c.add(skirt, .03, "hips")
    head = ellipsoid((0, 1.03, 0), (.350, .310, .330))
    c.add(head, .05, "head")
    hair = lambda p: np.maximum(ellipsoid((0, 1.065, -.055), (.385, .335, .355))(p), -ellipsoid((0, .985, .33), (.30, .262, .30))(p))
    c.add(hair, .02, "head")
    for s, n in SIDES:  # ears
        ear = curve([(s * .32, 1.03, .02), (s * .45, 1.09, -.02), (s * .60, 1.19, -.08)], [.078, .058, .016])
        c.add(ear, .025)
        c.skin("top1_" + n, limb((s * .36, 1.05, .01), (s * .45, 1.09, -.02), .06, .05)).skin("top2_" + n, limb((s * .48, 1.11, -.03), (s * .60, 1.19, -.08), .05, .016))
    # The hat: a low crown, a brim that is long and pointed in front, turned up at the back.
    crown = ellipsoid((0, 1.285, -.055), (.300, .175, .300), rot(pitch=-8))
    brim = lambda p: np.maximum(ellipsoid((0, 1.225, .03), (.395, .050, .56), rot(pitch=5))(p), -p[..., 2] - .40)
    back = ellipsoid((0, 1.285, -.32), (.300, .100, .070), rot(pitch=-18))
    for part in (crown, brim, back):
        c.add(part, .03, "tip1")
    feather = curve([(.23, 1.27, -.02), (.32, 1.46, -.12), (.36, 1.62, -.30), (.34, 1.66, -.48)], [.030, .062, .066, .018])
    c.add(feather, .015, "tip2")
    # Quiver and arrows over the right shoulder, the bow over the left.
    r = rot(roll=44)
    quiver = lambda p: np.maximum(np.hypot(*(((p - np.array([-.17, .70, -.265], np.float32)) @ r)[..., i] for i in (0, 2))) - .088, np.abs(((p - np.array([-.17, .70, -.265], np.float32)) @ r)[..., 1]) - .20)
    c.add(quiver, .015, "hips")
    arrows = []
    for dx, dz, up in ((-.045, .0, .0), (.035, .035, .06), (.03, -.045, -.03)):
        foot = r @ np.array([dx, .18, dz]) + np.array([-.17, .70, -.265]); top = r @ np.array([dx, .36 + up, dz]) + np.array([-.17, .70, -.265])
        c.add(limb(foot, top, .017, .017), .006, "hips"); tip = ellipsoid(top, (.046, .062, .046)); arrows.append(tip); c.add(tip, .006, "hips")
    bow = curve([(.36, .30, -.30), (.41, .52, -.40), (.30, .74, -.43), (.18, .98, -.42), (.16, 1.14, -.38)], [.018, .030, .036, .030, .018])
    c.add(bow, .012, "hips")
    strap = lambda p: np.maximum(np.abs((p[..., 0] * .72 + p[..., 1] * .69) - .46) - .030, ellipsoid((0, .63, 0), (.272, .262, .238))(p))
    c.add(strap, .008, "hips")
    mouth = ellipsoid((.01, .905, .325), (.085, .036, .08), rot(roll=8))
    c.cut(mouth, .014)
    face = ellipsoid((0, .985, .33), (.292, .254, .30))
    c.paint(0, lambda p: np.maximum(np.maximum(head(p) - .02, .745 - p[..., 1]), -p[..., 2] - .05), .012)
    c.paint(5, lambda p: hair(p) - .012, .012)
    c.paint(0, lambda p: np.maximum(face(p), head(p) - .02), .012)
    for s, n in SIDES:
        c.paint(0, curve([(s * .34, 1.04, .02), (s * .45, 1.09, -.02), (s * .60, 1.19, -.08)], [.095, .078, .040]), .015)
    for part in (crown, brim, back):
        c.paint(-1, lambda p, f=part: f(p) - .012, .012)
    c.paint(1, lambda p: np.maximum(np.abs(p[..., 1] - 1.262 - p[..., 2] * -.06) - .022, crown(p) - .03), .010)
    c.paint(0, lambda p: feather(p) - .012, .012)
    c.paint(3, lambda p: quiver(p) - .010, .010); c.paint(3, lambda p: bow(p) - .010, .010); c.paint(3, lambda p: strap(p) - .010, .010)
    c.paint(3, ellipsoid((0, .575, 0), (.36, .030, .34)), .010)
    c.paint(4, ellipsoid((0, .575, .235), (.050, .040, .05)), .008)
    for tip in arrows:
        c.paint(0, lambda p, f=tip: f(p) - .010, .010)
    c.paint(2, lambda p: mouth(p) - .010, .012)
    gloves(c, wrist, 3); boots(c, .145, 3)
    c.mouth = (mouth, .06)
    eyes(c, .135, 1.045, .222, (.112, .128, .112), yaw=9, pitch=-2)
    c.mark("hat", (0, 1.335, -.01), bone="head")
    return c


def can_cone(center, bottom, top, half, r=.03):
    """A rounded cone standing up: the skirt of a tunic, a robe."""
    c = np.array(center, np.float32)

    def f(p):
        q = p - c
        t = np.clip((q[..., 1] + half) / (2 * half), 0, 1)
        dr, dy = np.hypot(q[..., 0], q[..., 2] * 1.10) - (bottom + (top - bottom) * t) + r, np.abs(q[..., 1]) - half + r
        return (np.minimum(np.maximum(dr, dy), 0) + np.hypot(np.maximum(dr, 0), np.maximum(dy, 0)) - r) * .88
    return f


def knight():
    """A round helmet with a slit to look through, a plume, shoulder plates, and a shield on the back."""
    c = Clay("knight")
    wrist = (.545, .39)
    person(c, arm=(.27, .72), elbow=(.44, .56), tip1=(0, 1.38, -.05), tip2=(0, 1.52, -.28))
    legs(c, .15, r=.088, foot=1.06); arms(c, r=.074, hand=.118, shoulder=(.27, .72), elbow=(.44, .56), wrist=wrist, blend=.04)
    skirt = can_cone((0, .47, 0), .315, .245, .11)
    c.add(skirt, .02, "hips")
    helm = ellipsoid((0, 1.045, 0), (.385, .365, .375))
    c.add(helm, .02, "head")
    collar = ellipsoid((0, .795, 0), (.300, .050, .280))
    c.add(collar, .015, "hips")
    slit = lambda p: np.maximum(np.maximum(np.abs(p[..., 1] - 1.075) - .098, np.abs(p[..., 0]) - .285), -p[..., 2])
    window = lambda p: np.maximum(slit(p), -ellipsoid((0, 1.045, 0), (.315, .30, .305))(p))
    c.cut(window, .02)
    rim = lambda p: np.maximum(np.maximum(np.maximum(np.abs(p[..., 1] - 1.075) - .150, np.abs(p[..., 0]) - .335), -slit(p) + .012), np.maximum(-p[..., 2], ellipsoid((0, 1.045, 0), (.407, .387, .397))(p)))
    c.add(rim, .012, "head")
    nose = lambda p: np.maximum(np.maximum(np.abs(p[..., 0]) - .040, -p[..., 2]), np.maximum(ellipsoid((0, 1.045, 0), (.418, .396, .408))(p), np.maximum(p[..., 1] - .985, -p[..., 1] + .74)))
    c.add(nose, .012, "head")
    ridge = lambda p: np.maximum(np.maximum(np.abs(p[..., 0]) - .040, 1.215 - p[..., 1]), ellipsoid((0, 1.045, 0), (.410, .398, .402))(p))
    c.add(ridge, .012, "head")
    plume = curve([(0, 1.40, .02), (0, 1.60, -.06), (0, 1.62, -.30), (0, 1.40, -.50), (0, 1.22, -.58)], [.045, .092, .112, .090, .030])
    c.add(plume, .02)
    c.skin("tip1", limb((0, 1.42, .02), (0, 1.60, -.10), .05, .10)).skin("tip2", curve([(0, 1.62, -.24), (0, 1.40, -.50), (0, 1.22, -.58)], [.11, .09, .03]))
    plates = []
    for s, n in SIDES:
        plate = ellipsoid((s * .315, .735, 0), (.135, .115, .135), rot(roll=s * -24))
        plates.append(plate); c.add(plate, .012, "arm_" + n)
    tilt = rot(pitch=8)
    shield = lambda p: np.maximum(np.abs(((p - np.array([0, .60, -.315], np.float32)) @ tilt)[..., 2]) - .032, shield_line(((p - np.array([0, .60, -.315], np.float32)) @ tilt)))
    c.add(shield, .012, "hips")
    boss = ellipsoid((0, .625, -.355), (.062, .062, .040)); c.add(boss, .008, "hips")
    mouth = ellipsoid((0, .87, .40), (.05, .02, .03))
    c.paint(3, lambda p: np.maximum(ellipsoid((0, .60, 0), (.9, .9, .9))(p), p[..., 1] - .69), .012)  # arms, legs: steel
    body = ellipsoid((0, .60, 0), (.262, .30, .29))
    c.paint(-1, lambda p: np.minimum(body(p), skirt(p) - .012), .012)
    c.paint(0, lambda p: np.maximum(np.maximum(np.abs(p[..., 0]) - .036, -p[..., 2]), np.minimum(body(p), skirt(p) - .02)), .010)
    c.paint(0, lambda p: np.maximum(np.maximum(np.abs(p[..., 1] - .655) - .034, np.abs(p[..., 0]) - .13), np.maximum(-p[..., 2], body(p))), .010)
    c.paint(5, ellipsoid((0, .535, 0), (.40, .028, .38)), .010)
    c.paint(3, lambda p: collar(p) - .012, .010)
    c.paint(3, lambda p: rim(p) - .008, .008); c.paint(3, lambda p: nose(p) - .008, .008); c.paint(3, lambda p: ridge(p) - .008, .008)
    c.paint(4, lambda p: np.maximum(slit(p) - .004, ellipsoid((0, 1.045, 0), (.34, .33, .335))(p)), .010)
    c.paint(0, lambda p: plume(p) - .014, .012)
    for plate in plates:
        c.paint(3, lambda p, f=plate: f(p) - .010, .010)
    c.paint(3, lambda p: shield(p) - .010, .010)
    c.paint(-1, lambda p: np.maximum(shield_line((p - np.array([0, .60, -.315], np.float32)) @ tilt) + .040, ((p - np.array([0, .60, -.315], np.float32)) @ tilt)[..., 2] + .012), .008)
    c.paint(5, lambda p: boss(p) - .010, .008)
    gloves(c, wrist, 3); boots(c, .15, 3, sole=4)
    c.mouth = (mouth, .02)
    eyes(c, .128, 1.075, .232, (.098, .100, .098), yaw=8)
    c.mark("hat", (0, 1.415, -.01), bone="head")
    return c


def shield_line(q):
    """The outline of a shield, flat: straight on top, pointed below."""
    x, y = np.abs(q[..., 0]), q[..., 1]
    side = np.hypot(x + .16, np.minimum(y - .06, 0)) - .39
    return np.maximum(np.maximum(side, x - .23), y - .235)


def mage():
    """A big hat with a bent tip and a gold star, a white beard, and a robe down to the floor."""
    c = Clay("mage")
    wrist = (.515, .40)
    person(c, tip1=(0, 1.30, -.03), tip2=(.03, 1.66, -.10), top1=(.10, .93, .32), top2=(.21, .90, .33))
    legs(c, .135, r=.075, foot=.98); arms(c, r=.070, hand=.105, shoulder=(.235, .72), elbow=(.41, .56), wrist=wrist, blend=.05)
    robe = can_cone((0, .435, 0), .345, .205, .265, .04)
    c.add(robe, .05, "hips")
    sleeves = []
    for s, n in SIDES:
        sleeve = limb((s * .43, .535, .045), (s * .505, .415, .075), .078, .112)
        sleeves.append(sleeve); c.add(sleeve, .03, "hand_" + n)
    head = ellipsoid((0, 1.03, 0), (.340, .300, .320))
    c.add(head, .05, "head")
    beard = curve([(0, .90, .22), (0, .76, .285), (.01, .62, .30), (.045, .50, .33)], [.195, .150, .100, .030])
    c.add(beard, .03, "head")
    side = lambda p: np.maximum(ellipsoid((0, .99, -.03), (.370, .24, .33))(p), -ellipsoid((0, 1.04, .30), (.275, .22, .30))(p))
    c.add(side, .02, "head")
    lips = []
    for s, n in SIDES:
        lip = curve([(s * .015, .945, .345), (s * .13, .935, .345), (s * .26, .865, .30)], [.046, .052, .016])
        lips.append(lip); c.add(lip, .010)
        c.skin("top1_" + n, limb((s * .06, .94, .345), (s * .13, .935, .345), .05, .05)).skin("top2_" + n, limb((s * .16, .925, .335), (s * .26, .865, .30), .05, .02))
    nose = ellipsoid((0, .990, .350), (.056, .050, .056)); c.add(nose, .012, "head")
    lean = rot(pitch=-15, roll=3)
    brim = lambda p: ellipsoid((0, 1.240, -.01), (.500, .046, .455), lean)(p) * .8
    c.add(brim, .02, "tip1")
    cone = curve([(0, 1.24, -.01), (0, 1.42, -.05), (.02, 1.62, -.09), (.12, 1.78, -.12), (.27, 1.80, -.10)], [.300, .215, .125, .070, .034])
    c.add(cone, .035)
    c.skin("tip1", limb((0, 1.31, -.03), (.01, 1.56, -.08), .27, .15)).skin("tip2", curve([(.02, 1.65, -.09), (.12, 1.78, -.12), (.27, 1.80, -.10)], [.11, .07, .034]))
    bob = ellipsoid((.305, 1.785, -.095), (.056, .056, .056)); c.add(bob, .008, "tip2")
    book = box_of((-.285, .47, .16), (.055, .085, .070), .018, rot(yaw=-28)); c.add(book, .010, "hips")
    mouth = ellipsoid((0, .868, .385), (.075, .034, .08))
    c.cut(mouth, .014)
    c.paint(0, lambda p: np.maximum(head(p) - .02, .84 - p[..., 1]), .012)
    c.paint(0, lambda p: nose(p) - .008, .010)
    for hair in (beard, side, *lips):
        c.paint(3, lambda p, f=hair: np.maximum(f(p) - .010, -nose(p)), .010)
    c.paint(-1, lambda p: brim(p) - .010, .010); c.paint(-1, lambda p: cone(p) - .012, .012)
    c.paint(1, lambda p: np.maximum(np.abs(p[..., 1] - 1.315 - p[..., 2] * .27) - .034, np.hypot(p[..., 0], p[..., 2]) - .40), .010)
    c.paint(4, star_of((0, 1.455, .20), .080), .008)
    c.paint(4, lambda p: bob(p) - .010, .008)
    c.paint(1, lambda p: np.maximum(np.abs(p[..., 1] - .215) - .036, robe(p) - .02), .010)
    c.paint(4, lambda p: np.maximum(np.abs(p[..., 1] - .262) - .011, robe(p) - .02), .006)
    c.paint(4, lambda p: np.maximum(np.maximum(np.abs(p[..., 1] - .555) - .024, robe(p) - .02), -beard(p)), .008)
    for (s, n), sleeve in zip(SIDES, sleeves):
        c.paint(4, lambda p, s=s: np.maximum(np.abs((p - np.array([s * .515, .398, .08], np.float32)) @ np.array([s * .53, -.83, .17], np.float32)) - .014, np.linalg.norm(p - np.array([s * .515, .398, .08], np.float32), axis=-1) - .15), .006)
    for s, n in SIDES:
        c.paint(0, ellipsoid((s * (wrist[0] + .045), wrist[1] - .085, .115), (.14, .095, .19)), .012)
    c.paint(5, lambda p: book(p) - .010, .008)
    c.paint(2, lambda p: mouth(p) - .008, .010)
    for s, n in SIDES:
        c.paint(5, ellipsoid((s * .140, .075, .07), (.17, .090, .30)), .010)
    c.mouth = (mouth, .05)
    eyes(c, .118, 1.075, .230, (.098, .112, .098), yaw=8, pitch=-2)
    c.mark("hat", (0, 1.295, 0), bone="head")
    return c


def box_of(center, half, r, turn):
    c, h = np.array(center, np.float32), np.array(half, np.float32) - r

    def f(p):
        q = np.abs((p - c) @ turn) - h
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
    return f


def star_of(center, size, inner=.46):
    """A five-pointed star to paint on something that faces the front."""
    c, step = np.array(center, np.float32), 2 * np.pi / 5

    def f(p):
        q = p - c
        a = np.arctan2(q[..., 0], q[..., 1])
        a = np.abs((a + step / 2) % step - step / 2)
        l = np.hypot(q[..., 0], q[..., 1])
        ix, iy = size * inner * np.cos(step / 2), size * inner * np.sin(step / 2)
        nx, ny = iy, size - ix
        return np.maximum(((l * np.cos(a) - size) * nx + l * np.sin(a) * ny) / np.hypot(nx, ny), -q[..., 2])
    return f


def thief():
    """A hood, a dark cloth over nose and mouth, a scarf that flutters behind, and a bag that rings."""
    c = Clay("thief")
    wrist = (.500, .39)
    person(c, tip1=(0, 1.36, -.12), tip2=(0, 1.44, -.32), tail1=(.06, .80, -.26), tail2=(.09, .66, -.46), arm=(.225, .71), elbow=(.395, .55))
    legs(c, .14, r=.074, foot=.96); arms(c, r=.060, hand=.102, shoulder=(.225, .71), elbow=(.395, .55), wrist=wrist, blend=.05)
    c.add(can_cone((0, .485, 0), .275, .215, .075), .03, "hips")
    head = ellipsoid((0, 1.025, .01), (.330, .295, .320))
    c.add(head, .05, "head")
    shell = ellipsoid((0, 1.055, -.045), (.405, .375, .390))
    hood = lambda p: np.maximum(shell(p), -ellipsoid((0, 1.015, .38), (.305, .262, .33))(p))
    c.add(hood, .015, "head")
    edge = lambda p: np.maximum(np.abs(ellipsoid((0, 1.015, .38), (.318, .275, .34))(p)) - .026, ellipsoid((0, 1.055, -.045), (.428, .398, .413))(p))
    c.add(edge, .012, "head")
    point = curve([(0, 1.30, -.12), (0, 1.42, -.28), (0, 1.38, -.47)], [.205, .115, .034])
    c.add(point, .06)
    c.skin("tip1", limb((0, 1.36, -.17), (0, 1.41, -.26), .15, .11)).skin("tip2", limb((0, 1.42, -.32), (0, 1.38, -.47), .10, .034))
    cloth = lambda p: np.maximum(np.maximum(ellipsoid((0, 1.020, .015), (.348, .312, .340))(p), p[..., 1] - .985 - .10 * np.abs(p[..., 0])), -p[..., 2] - .05)
    c.add(cloth, .010, "head")
    scarf = ellipsoid((0, .800, .0), (.300, .072, .285)); c.add(scarf, .02, "hips")
    ends = [curve([(.05, .80, -.25), (.10, .70, -.42), (.12, .55, -.56), (.17, .47, -.72)], [.058, .062, .070, .034]), curve([(.03, .79, -.26), (-.04, .66, -.40), (-.05, .50, -.50)], [.052, .058, .036])]
    for end in ends:
        c.add(end, .02)
    c.skin("tail1", limb((.05, .78, -.27), (.09, .71, -.40), .06, .06)).skin("tail2", ends[0]).skin("tail2", limb((-.03, .68, -.38), (-.05, .50, -.50), .05, .036))
    bag = ellipsoid((.265, .435, .10), (.092, .095, .088)); neck = ellipsoid((.255, .530, .09), (.044, .036, .042))
    c.add(bag, .012, "hips"); c.add(neck, .010, "hips")
    grip = limb((-.26, .56, .10), (-.285, .445, .12), .026, .026); c.add(grip, .008, "hips")
    mouth = ellipsoid((0, .90, .36), (.10, .05, .06))
    c.paint(4, lambda p: np.maximum(ellipsoid((0, .60, 0), (.9, .9, .9))(p), p[..., 1] - .76), .012)
    c.paint(0, lambda p: np.maximum(ellipsoid((0, 1.015, .38), (.30, .258, .34))(p), head(p) - .02), .010)
    c.paint(3, lambda p: cloth(p) - .006, .008)
    c.paint(-1, lambda p: np.maximum(hood(p) - .010, -cloth(p)), .010)
    c.paint(1, lambda p: edge(p) - .008, .010)
    c.paint(-1, lambda p: scarf(p) - .012, .010)
    for end in ends:
        c.paint(-1, lambda p, f=end: f(p) - .012, .012)
    c.paint(1, lambda p: np.maximum(np.abs(p[..., 1] - .575) - .028, np.hypot(p[..., 0], p[..., 2]) - .30), .010)
    c.paint(5, lambda p: bag(p) - .010, .010); c.paint(5, lambda p: neck(p) - .008, .008)
    c.paint(1, ellipsoid((.255, .505, .09), (.070, .013, .068)), .006)
    c.paint(3, lambda p: grip(p) - .008, .008)
    gloves(c, wrist, 3); boots(c, .14, 3)
    c.mouth = (mouth, .07)
    eyes(c, .130, 1.075, .225, (.112, .112, .112), yaw=9, pitch=-2)
    c.mark("hat", (0, 1.415, -.05), bone="head")
    return c


def build(name):
    globals()[name]().save(os.path.join(OUT, name + ".glb"))


if __name__ == "__main__":
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(build, sys.argv[1:] or ["gloop", "sprout", "chomp", "bubble", "archer", "knight", "mage", "thief"]))
