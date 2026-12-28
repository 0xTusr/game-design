"""The playable characters, sculpted in code on one shared skeleton: four aliens, and four that came as a medieval party.

Run: python tools/characters/aliens.py [name ...]   then re-import the Godot project.
Shapes differ, but bone names, hand and foot positions and the collision body do not,
so every animation in game/scripts/alien_rig.gd works on all of them.
"""
import os, pickle, sys, tempfile
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from clay import Clay, ellipsoid, limb, curve, rot, smax
import skin
from skin import bump, step, noise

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
        c.relief(folds((s * x * .98, .285, .035), (0, 1, .1), .11, 3, .020, .0034))


def folds(at, along, reach, count=3, gap=.024, high=.0042):
    """Where a limb bends: a few creases across it."""
    a, d = np.array(at, np.float32), np.array(along, np.float32); d /= np.linalg.norm(d)

    def f(p):
        q = p - a; t = q @ d + .35 * gap * noise(p, .06); away = np.linalg.norm(q, axis=-1)
        return -high * sum(bump(t - (k - (count - 1) / 2) * gap, .0050) for k in range(count)) * np.exp(-(away / reach) ** 4)
    return f


def stitches(line, along, long=.016, high=.0032, wide=.0045):
    """A seam: a row of threads where `line` is 0, counted by `along` (metres)."""
    return lambda p: high * bump(line(p), wide) * np.clip(np.sin(along(p) * 2 * np.pi / long) * 2.2, 0, 1)


def sneakers(c, x, foot=1.0, boot=False):
    """What only the pictures know: a sole with ribs, the edge of the toe cap, laces, a knitted collar, stitches."""
    for s, n in SIDES:
        turn, mid = rot(yaw=s * 13), np.array([s * x * 1.05, .098, .075], np.float32)
        here = lambda q, y=.24: step(q[..., 1] - (y - .098), .02)
        local = lambda p, m=mid, r=turn: (p - m) @ r
        side = lambda p, m=mid: step(-(p[..., 0] - 0) * np.sign(m[0]), .02)

        def low(p, local=local, side=side, s=s, foot=foot):
            q = local(p); on = side(p) * here(q); y = p[..., 1]
            turnabout = np.arctan2(q[..., 0] / .118, q[..., 2] / .195)
            sole = step(y - .042, .008)
            h = -.0052 * bump(y - .050, .0045) + .0030 * bump(y - .026, .006)                       # the welt, and a line round the sole
            h = h + .0026 * np.sin(turnabout * 46) * sole * step(.006 - y, .01)                       # ribs
            toe = ellipsoid((s * x * 1.05 + s * .035, .07, .25 * foot), (.10, .075, .07))(p)
            up = 1 - sole
            if not boot:
                h = h + up * (.0050 * step(toe, .010) - .0030 * bump(toe - .010, .005))
                h = h + up * .0030 * bump(toe - .022, .0040) * np.clip(np.sin(np.arctan2(q[..., 0], q[..., 1] + .1) * 60) * 2.2, 0, 1)
                for i, z in enumerate((.052, .086, .120)):                                            # laces over a tongue
                    slant = q[..., 2] / foot - z - (q[..., 0] * (.32 if i % 2 else -.32))
                    h = h + up * step(np.abs(q[..., 0]) - .052, .010) * step(-q[..., 1] + .045, .02) * (.0095 * np.sqrt(np.clip(1 - (slant / .0125) ** 2, 0, 1)))
                h = h - up * .0036 * bump(np.abs(q[..., 0]) - .060, .0045) * step(-q[..., 1] + .045, .02) * step(np.abs(q[..., 2] - .085) - .06, .02)
            else:
                strap = q[..., 2] * .9 + q[..., 1] * .35 - .052
                h = h + up * step(-q[..., 1] - .02, .02) * (.0060 * step(np.abs(strap) - .017, .006) - .0026 * bump(np.abs(strap) - .021, .004))
                h = h + up * .0022 * bump(q[..., 0], .004) * step(-q[..., 2] + .10, .02)
            return h * on

        def collar(p, s=s, side=side):
            a = np.arctan2(p[..., 0] - s * x * 1.02, p[..., 2] + .035); on = side(p) * step(np.abs(p[..., 1] - .195) - .036, .012)
            return on * .0030 * np.sin(a * 26) if not boot else on * -.0026 * (bump(p[..., 1] - .215, .004) + bump(p[..., 1] - .255, .004))
        c.relief(low).relief(collar)
    c.stuff(lambda p: np.maximum(p[..., 1] - .046, np.abs(p[..., 0]) - .45), .82, "rubber")
    if not boot:
        c.stuff(lambda p: np.maximum(np.maximum(np.abs(p[..., 1] - .115) - .066, -p[..., 2] - .22), np.abs(p[..., 0]) - .45), .74, "cloth")
        for s, n in SIDES:
            c.stuff(ellipsoid((s * x * 1.05 + s * .035, .07, .25 * foot), (.10, .075, .07)), .66, "rubber")
            c.stuff(ellipsoid((s * x * 1.02, .195, -.035), (.16, .032, .16)), .88, "cloth")


def shoes(c, x, foot=1.0):
    """The paint of the sneakers, after the paint of the body: sole and toe in the light colour, the collar in the accent."""
    for s, n in SIDES:
        c.paint(0, ellipsoid((s * x * 1.05, .0, .08), (.30, .046, .34)), .010)
        c.paint(0, ellipsoid((s * x * 1.05 + s * .035, .07, .25 * foot), (.10, .075, .07)), .012)
        c.paint(1, ellipsoid((s * x * 1.02, .195, -.035), (.16, .032, .16)), .010)
    sneakers(c, x, foot)


def arms(c, r=.072, hand=.112, shoulder=(.33, .74), elbow=(.50, .57), wrist=(.60, .39), blend=.07):
    """Relaxed arms held out from the body, ending in mittens with a thumb."""
    for s, n in SIDES:
        a, b, w = (s * shoulder[0], shoulder[1], 0), (s * elbow[0], elbow[1], .04), (s * wrist[0], wrist[1], .08)
        c.add(curve([a, b, w], [r * 1.15, r * .95, r * .95]), blend)
        c.skin("arm_" + n, limb(a, b, r, r * .9)).skin("hand_" + n, limb(b, w, r * .9, r))
        h = (s * (wrist[0] + .035), wrist[1] - .055, .10)
        c.add(ellipsoid(h, (hand * .95, hand * 1.08, hand)), .05, "hand_" + n)
        thumb = limb(h, (h[0] - s * hand * .55, h[1] + hand * .35, h[2] + hand * 1.05), hand * .48, hand * .42)
        c.add(thumb, .03, "hand_" + n); c.thumbs.append(thumb)
        c.relief(folds(b, np.array(w) - np.array(a), r * 1.9, 3, .021, .0036))                                  # elbow
        c.relief(folds(w, np.array(w) - np.array(b), r * 1.8, 2, .022, .0036))                                  # wrist
        c.relief(folds(np.array(a) + (np.array(b) - np.array(a)) * .16, np.array(b) - np.array(a), r * 2.0, 2, .026, .0026))  # shoulder
        out = np.array(h, np.float32)  # two soft grooves over the knuckles, where fingers would part
        c.relief(lambda p, o=out: -.0040 * sum(bump(p[..., 0] - o[0] - (p[..., 1] - o[1]) * .18 * np.sign(o[0]) - k * hand * .33, .0062) for k in (-1, 1)) * step(o[2] + hand * .25 - p[..., 2], .03) * step(np.linalg.norm(p - o, axis=-1) - hand * 1.35, .02) * step(p[..., 1] - o[1] - hand * .35, .03))
        c.relief(lambda p, t=thumb: -.0042 * bump(t(p) - .012, .0055))                                          # round the thumb


def eyes(c, x, y, z, size, yaw=8, pitch=0, bone="head"):
    for s, n in SIDES:
        c.mark("eye_" + n, (s * x, y, z), size, yaw=s * yaw, pitch=pitch, bone=bone if bone == "head" else f"{bone}_{n}")


def lips(c, mouth, high=.0075, away=.017):
    """A soft lip round the mouth and a fold outside it."""
    c.relief(lambda p: high * bump(mouth(p) - away, .0105) - .0040 * bump(mouth(p) - away * 2.3, .0085))


def plates(c, belly, low, top, gap=.048, high=.0044):
    """Broad scales across the belly, like the underside of a lizard, each lying a little over the next."""
    def f(p):
        t = (p[..., 1] - low + .10 * p[..., 0] ** 2) / gap; k = t - np.floor(t)
        on = step(belly(p) + .008, .02) * step(low - p[..., 1], .02) * step(p[..., 1] - top, .02) * step(-p[..., 2], .05)
        return on * high * (np.minimum(k / .72, (1 - k) / .28) ** 1.2 - .5) + .0040 * step(belly(p) + .004, .010)
    c.relief(f)


def warts(c, spots, high=.0068):
    """Spots that stand out a little, with a rim round them."""
    for s in spots:
        c.relief(lambda p, s=s: high * step(s(p) + .012, .034) - .0030 * bump(s(p) - .004, .007))


def seams(c, shapes, deep=.0040, wide=.0052):
    """A groove round every piece of a costume, so one lies on the other."""
    for s in shapes:
        c.relief(lambda p, s=s: -deep * bump(s(p) - .008, wide))


def rivets(c, places, r=.0125, high=.0075):
    for at in places:
        a = np.array(at, np.float32)
        c.relief(lambda p, a=a: high * np.sqrt(np.clip(1 - ((p - a) ** 2).sum(-1) / r ** 2, 0, 1)))


def hair_of(c, shape, high=.0050, size=.017, along=(1, .11, 1)):
    """Combed hair, a beard: locks that run down."""
    a = np.array(along, np.float32)
    c.relief(lambda p: step(shape(p) - .012, .012) * (high * noise(p * a + np.array([0, 0, .02], np.float32) * noise(p, .15)[..., None], size) + high * .9 * noise(p * a, size * 2.6)))


def plume_of(c, line, shape, high=.0045, tight=150):
    """A feather: a quill down the middle and barbs that slant away from it. `line(p)` = (how far along, how far beside)."""
    def f(p):
        t, x = line(p); on = step(shape(p) - .010, .012)
        return on * (.0060 * bump(x, .007) + high * np.sin((t + np.abs(x) * .9) * tight + 2.5 * noise(p, .07)))
    c.relief(f)


def hang(c, y0, y1, folds_=9, high=.0065, turn=0.0):
    """Cloth that hangs: soft folds that grow towards the hem at y0, and a sewn hem."""
    def f(p):
        a = np.arctan2(p[..., 0], p[..., 2]) + turn; k = step(p[..., 1] - (y0 * .55 + y1 * .45), y1 - y0) * step(np.abs(p[..., 0]) - .37, .02)
        return k * high * np.sin(a * folds_ + 1.3 * np.sin(a * 2 + 1)) + step(np.abs(p[..., 0]) - .37, .02) * (-.0030 * bump(p[..., 1] - y0 - .040, .0045) + .0026 * bump(p[..., 1] - y0 - .026, .0040) * np.clip(np.sin(a * 60) * 2.2, 0, 1))
    c.relief(f)


def cuffs(c, wrist):
    """Gloves: a sewn edge, and three seams on the back of the hand."""
    for s, n in SIDES:
        at = np.array([s * (wrist[0] + .035), wrist[1] - .065, .11], np.float32); g = ellipsoid(tuple(at), (.165, .125, .20), rot(roll=s * 30))
        c.relief(lambda p, g=g: -.0034 * bump(g(p) + .016, .0050) + .0026 * bump(g(p) + .026, .0040) * np.clip(np.sin(np.arctan2(p[..., 0], p[..., 2]) * 90 + p[..., 1] * 200) * 2.2, 0, 1))
        c.relief(lambda p, at=at, s=s: -.0030 * sum(bump(p[..., 2] - at[2] - .032 * k + .012, .0045) for k in (-1, 0, 1)) * step(at[0] * s - p[..., 0] * s + .02, .03) * step(np.abs(p[..., 1] - at[1]) - .05, .02))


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
    belly = ellipsoid((0, .53, .31), (.24, .22, .26)); round_ = belly; belly = lambda p: smax(round_(p), .040 - smile(p), .03)  # it stops below the lip
    c.paint(0, belly, .014); plates(c, belly, .36, .70)
    spots = [ellipsoid((x, y, z), (r, r, r)) for x, y, z, r in ((.27, 1.00, -.14, .08), (.12, 1.10, -.22, .052), (-.27, .96, -.18, .092), (-.06, .92, -.32, .068), (.21, .74, -.30, .076), (-.24, .66, -.28, .052))]
    for spot in spots:
        c.paint(1, spot, .010)
    warts(c, spots); lips(c, smile)
    for s, n in SIDES:  # the stalks wrinkle where they bend, and hold the eye in a ring
        c.relief(folds((s * .17, 1.21, .08), (s * .3, 1, .1), .10, 4, .024, .0036)).relief(lambda p, s=s: .0045 * bump(p[..., 1] - 1.375 + .1 * np.abs(p[..., 0] - s * .22), .008) * step(np.abs(p[..., 0] - s * .22) - .10, .02) * step(1.25 - p[..., 1], .02))
    for z in (-.42, -.50, -.58): c.relief(folds((0, .40, z), (0, .1, 1), .10, 1, .02, .0034))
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
    belly = ellipsoid((0, .56, .20), (.14, .17, .15)); c.paint(0, belly, .014); plates(c, belly, .42, .72, .040); lips(c, mouth, .0062, .014)
    c.paint(1, ellipsoid((.17, 1.70, .04), (.15, .125, .125)), .030)
    # onion: ribs that run up the head and into the curl
    c.relief(lambda p: -.0052 * np.clip(1 - np.abs(np.sin(np.arctan2(p[..., 0], p[..., 2] + .02) * 5.5 + .5 * noise(p, .3))) * 5.5, 0, 1) * step(1.13 - p[..., 1], .16) * step(np.hypot(p[..., 0], p[..., 2]) - .42, .05) * step(p[..., 1] - 1.56, .10))
    for s, n in SIDES:
        fin = ellipsoid((s * .51, 1.12, .02), (.135, .060, .09), rot(yaw=-s * 24, roll=s * 30)); c.paint(1, fin, .014)
        c.relief(lambda p, s=s, fin=fin: -.0040 * step(fin(p) + .004, .012) + .0030 * step(fin(p) + .006, .012) * np.sin((p[..., 1] - 1.12 - s * (p[..., 0] - s * .40) * .5) * 190))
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
    belly = ellipsoid((0, .60, .28), (.20, .20, .19)); c.paint(0, belly, .014); plates(c, belly, .42, .76, .052, .0055); lips(c, slit, .0070, .016)
    # a thick hide: scales on the back and shoulders
    c.relief(lambda p: -.0060 * np.clip(1 - np.abs(skin.cells(p, .072) - .62) * 7, 0, 1) * step(p[..., 2] - .02 + .25 * noise(p, .2), .12) * step(.42 - p[..., 1], .06) * step(np.abs(p[..., 0]) - .40, .05))
    c.paint(2, lambda p: slit(p) - .012, .014)
    for x in (-.20, .20):
        c.paint(0, limb((x, .87, .388), (x * .97, .88 + .10, .384), .052, .030), .010)
    for s, n in SIDES:
        c.paint(1, limb((s * .32, 1.35, -.03), (s * .33, 1.54, -.02), .085, .07), .012)
        c.relief(lambda p, s=s: -.0040 * np.clip(np.sin(p[..., 1] * 165 + 4 * p[..., 2]) * 1.6 - .6, 0, 1) * step(1.24 - p[..., 1], .02) * step(np.abs(p[..., 0] - s * .31) - .11, .02))
        c.relief(lambda p, s=s: .0060 * bump(ellipsoid((s * .235, 1.195, -.02), (.10, .05, .10))(p), .012))
    for y, z, r in ((1.20, -.23, .08), (1.02, -.385, .082), (.80, -.41, .08), (.60, -.36, .068)):
        c.paint(1, ellipsoid((0, y, z), (.055, r, r)), .010)
        c.relief(lambda p, y=y, z=z, r=r: .0030 * np.sin((p[..., 1] - y) * 260) * step(ellipsoid((0, y, z), (.055, r, r))(p), .01))
    for z in (-.46, -.56, -.66): c.relief(folds((0, .36, z), (0, .2, 1), .13, 1, .02, .0036))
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
    c.kinds = {-1: (.62, "cloth"), 0: (.30, "metal"), 1: (.24, "skin")}
    c.paint(0, ellipsoid((0, .84, 0), (.42, .050, .42)), .008); lips(c, mouth, .0055, .013)
    c.relief(lambda p: -.0045 * bump(p[..., 1] - .852, .0045) * step(.25 - np.hypot(p[..., 0], p[..., 2]), .02) + .0028 * np.sin(np.arctan2(p[..., 0], p[..., 2]) * 40) * step(np.abs(p[..., 1] - .826) - .014, .006))
    c.relief(lambda p: (-.0052 * bump(p[..., 0], .0055) + .0036 * bump(np.abs(p[..., 0]) - .012, .005) * np.clip(np.sin(p[..., 1] * 480) * 2, 0, 1)) * step(p[..., 1] - .585, .01) * step(.42 - p[..., 1], .01) * step(-p[..., 2], .02))
    c.relief(lambda p: -.0044 * bump(p[..., 1] - .505 - .03 * np.cos(np.arctan2(p[..., 0], p[..., 2]) * 2), .0050) * step(np.abs(p[..., 0]) - .27, .02))
    c.relief(lambda p: -.0042 * bump(ellipsoid((0, .67, .245), (.127, .092, .05))(p), .005))
    c.relief(lambda p: .0062 * step(np.abs(np.abs(p[..., 0]) - .055) - .022, .006) * step(np.abs(p[..., 1] - .66) - .016, .006) * step(.2 - p[..., 2], .02))
    rivets(c, [(np.sin(a) * .325, .838, np.cos(a) * .305) for a in np.linspace(0, 2 * np.pi, 11)[:-1]], .013, .008)
    for s, n in SIDES:
        c.paint(0, ellipsoid((s * .635, .335, .11), (.155, .145, .20)), .008); c.stuff(ellipsoid((s * .635, .335, .11), (.155, .145, .20)), .55, "rubber")
        c.relief(lambda p, s=s: .0055 * bump(ellipsoid((s * .635, .335, .11), (.155, .145, .20))(p) - .004, .009))
    for thumb in c.thumbs: c.paint(0, lambda p, f=thumb: f(p) - .008, .008); c.stuff(lambda p, f=thumb: f(p) - .008, .55, "rubber")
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
    sneakers(c, x, boot=True)


def gloves(c, wrist, paint):
    for s, n in SIDES:
        a = (s * (wrist[0] - .010), wrist[1] + .035, .072)
        c.add(ellipsoid(a, (.100, .042, .100), rot(roll=s * 30)), .018, "hand_" + n)
        c.paint(paint, ellipsoid((s * (wrist[0] + .035), wrist[1] - .065, .11), (.165, .125, .20), rot(roll=s * 30)), .012)
    for thumb in c.thumbs: c.paint(paint, lambda p, f=thumb: f(p) - .008, .012)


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
    c.paint(3, lambda p: np.maximum(np.abs(p[..., 1] - .575) - .026, skirt(p) - .016), .010)
    c.paint(4, ellipsoid((0, .575, .235), (.050, .040, .05)), .008)
    for tip in arrows:
        c.paint(0, lambda p, f=tip: f(p) - .010, .010)
    c.paint(2, lambda p: mouth(p) - .010, .012)
    c.kinds = {-1: (.82, "cloth"), 0: (.50, "skin"), 1: (.78, "cloth"), 3: (.56, "leather"), 4: (.26, "metal"), 5: (.62, "skin")}
    c.stuff(feather, .7, "skin"); c.stuff(bow, .5, "wood")
    hair_of(c, lambda p: np.maximum(hair(p), -face(p) + .01)); lips(c, mouth, .0055, .013); hang(c, .40, .60)
    c.relief(lambda p: -.0040 * (bump(crown(p) - .014, .006) + bump(brim(p) - .016, .006)) + step(brim(p) - .012, .01) * .0028 * bump(ellipsoid((0, 1.225, .03), (.365, .3, .53), rot(pitch=5))(p), .0045) * np.clip(np.sin(np.arctan2(p[..., 0], p[..., 2]) * 70) * 2.2, 0, 1))
    c.relief(lambda p: .0040 * bump(np.abs(p[..., 1] - 1.262 + p[..., 2] * .06) - .020, .005) * step(crown(p) - .03, .01))
    plume_of(c, lambda p: (p[..., 1] - p[..., 2], (p[..., 0] - .335)), feather)
    q = lambda p: (p - np.array([-.17, .70, -.265], np.float32)) @ r
    c.relief(lambda p: step(quiver(p) - .012, .01) * (.0060 * (step(np.abs(np.abs(q(p)[..., 1]) - .165) - .016, .006)) + .0030 * bump(q(p)[..., 2] + .088, .02) * np.clip(np.sin(q(p)[..., 1] * 380) * 2, 0, 1)))
    c.relief(lambda p: step(bow(p) - .012, .01) * .0040 * np.sin(p[..., 1] * 420) * step(np.abs(p[..., 1] - .70) - .085, .01))
    c.relief(lambda p: step(strap(p) - .010, .008) * .0032 * bump(np.abs((p[..., 0] * .72 + p[..., 1] * .69) - .46) - .021, .004) * np.clip(np.sin((p[..., 0] - p[..., 1]) * 300) * 2.2, 0, 1))
    c.relief(lambda p: .0055 * step(ellipsoid((0, .575, .235), (.050, .040, .05))(p), .008) - .0060 * step(ellipsoid((0, .575, .235), (.028, .020, .05))(p), .008) - .0040 * bump(np.abs(p[..., 1] - .575) - .031, .005) * step(np.abs(p[..., 0]) - .30, .02))
    for s, n in SIDES:
        c.relief(lambda p, s=s: -.0065 * bump(limb((s * .40, 1.075, .03), (s * .54, 1.155, -.02), .012, .006)(p), .018))
    gloves(c, wrist, 3); cuffs(c, wrist); boots(c, .145, 3)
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
    rim = lambda p: np.maximum(np.maximum(np.maximum(np.abs(p[..., 1] - 1.075) - .150, np.abs(np.arctan2(p[..., 0], p[..., 2])) * .39 - .403), -slit(p) + .012), np.maximum(-p[..., 2], ellipsoid((0, 1.045, 0), (.407, .387, .397))(p)))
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
    c.paint(5, lambda p: np.maximum(np.abs(p[..., 1] - .535) - .024, skirt(p) - .016), .010)
    c.paint(3, lambda p: collar(p) - .012, .010)
    c.paint(3, lambda p: rim(p) - .008, .008); c.paint(3, lambda p: nose(p) - .008, .008); c.paint(3, lambda p: ridge(p) - .008, .008)
    c.paint(4, lambda p: np.maximum(slit(p) - .004, ellipsoid((0, 1.045, 0), (.34, .33, .335))(p)), .010)
    c.paint(0, lambda p: plume(p) - .014, .012)
    for plate in plates:
        c.paint(3, lambda p, f=plate: f(p) - .010, .010)
    c.paint(3, lambda p: shield(p) - .010, .010)
    c.paint(-1, lambda p: np.maximum(shield_line((p - np.array([0, .60, -.315], np.float32)) @ tilt) + .040, ((p - np.array([0, .60, -.315], np.float32)) @ tilt)[..., 2] + .012), .008)
    c.paint(5, lambda p: boss(p) - .010, .008)
    c.kinds = {-1: (.80, "cloth"), 0: (.78, "cloth"), 1: (.6, "cloth"), 3: (.30, "metal"), 4: (.85, "cloth"), 5: (.24, "metal")}
    c.stuff(lambda p: np.maximum(helm(p) - .03, -slit(p)), .30, "metal"); c.stuff(plume, .82, "cloth"); hang(c, .36, .58, 8, .0060)
    plume_of(c, lambda p: (np.arctan2(p[..., 1] - 1.36, -p[..., 2] - .24) * .3, p[..., 0]), plume, .0060, 110)
    seams(c, [rim, nose, ridge, collar, *plates], .0036, .0050)
    ring_ = [(np.sin(a), np.cos(a)) for a in np.linspace(-1.15, 1.15, 9)]
    rivets(c, [(x * .398, y, z * .39) for y in (.952, 1.198) for x, z in ring_ if abs(x) > .15], .0125, .0085)
    rivets(c, [(x, y, .40) for x, y in ((0, .80), (0, .86), (0, .92))], .012, .0085)
    c.relief(lambda p: step(ellipsoid((0, 1.045, 0), (.40, .38, .39))(p), .01) * -.0060 * sum(step(np.maximum(np.abs(p[..., 1] - .885 - k * .030) - .0055, np.abs(np.abs(p[..., 0]) - .115) - .035), .006) for k in (-1, 0, 1)) * step(-p[..., 2], .02))
    for s, n in SIDES:
        c.relief(lambda p, s=s: .0050 * bump(ellipsoid((s * .315, .735, 0), (.135, .115, .135), rot(roll=s * -24))(p) - .0, .02) * 0 - .0038 * bump(((p - np.array([s * .315, .735, 0], np.float32)) @ rot(roll=s * -24))[..., 1] + .020, .0055) * step(np.abs(p[..., 0] - s * .33) - .13, .02) * step(.62 - p[..., 1], .01))
        c.relief(lambda p, s=s: -.0036 * sum(bump(np.abs(np.linalg.norm(p - np.array([s * .44, .56, .04], np.float32), axis=-1) - d), .005) for d in (.055, .085)))
    q = lambda p: (p - np.array([0, .60, -.315], np.float32)) @ tilt
    c.relief(lambda p: step(shield(p) - .012, .01) * (-.0050 * bump(shield_line(q(p)) + .040, .006) - .0030 * bump(q(p)[..., 0], .005) * step(q(p)[..., 2], .01)))
    rivets(c, [tuple(np.array([0, .60, -.315]) + np.array(at) @ tilt.T) for at in ((-.17, .205, -.036), (.17, .205, -.036), (-.205, .04, -.036), (.205, .04, -.036), (-.12, -.13, -.036), (.12, -.13, -.036))], .014, .009)
    gloves(c, wrist, 3); cuffs(c, wrist); boots(c, .15, 3, sole=4)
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
    lips_ = []
    for s, n in SIDES:
        lip = curve([(s * .015, .945, .345), (s * .13, .935, .345), (s * .26, .865, .30)], [.046, .052, .016])
        lips_.append(lip); c.add(lip, .010)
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
    for hair in (beard, side, *lips_):
        c.paint(3, lambda p, f=hair: np.maximum(f(p) - .010, -nose(p)), .010)
    c.paint(-1, lambda p: brim(p) - .010, .010); c.paint(-1, lambda p: cone(p) - .012, .012)
    c.paint(1, lambda p: np.maximum(np.abs(p[..., 1] - 1.315 - p[..., 2] * .27) - .034, np.hypot(p[..., 0], p[..., 2]) - .40), .010)
    c.paint(4, star_of((0, 1.462, .02), .080), .008)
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
    c.kinds = {-1: (.84, "cloth"), 0: (.50, "skin"), 1: (.80, "cloth"), 3: (.66, "skin"), 4: (.26, "metal"), 5: (.58, "leather")}
    for hair in (beard, side, *lips_):
        hair_of(c, hair, .0060, .020)
    c.relief(lambda p: -.0040 * bump(nose(p) - .012, .007)); hang(c, .16, .55, 8, .0085)
    hat_ = lambda p: np.minimum(brim(p), cone(p))
    c.relief(lambda p: step(cone(p) - .014, .012) * step(1.36 - p[..., 1], .04) * (.0075 * noise(p * np.array([.5, 1.6, .5], np.float32), .055) - .0055 * np.clip(1 - np.abs(noise(p * np.array([.4, 1.5, .4], np.float32) + 3, .07)) * 4, 0, 1)))
    c.relief(lambda p: step(brim(p) - .012, .01) * .0028 * bump(ellipsoid((0, 1.240, -.01), (.465, .3, .420), lean)(p), .0045) * np.clip(np.sin(np.arctan2(p[..., 0], p[..., 2]) * 80) * 2.2, 0, 1))
    c.relief(lambda p: .0045 * step(star_of((0, 1.462, .02), .080)(p) + .002, .008) - .0030 * bump(star_of((0, 1.462, .02), .080)(p) - .006, .005))
    c.relief(lambda p: step(robe(p) - .02, .01) * step(beard(p) * -1 + .01, .01) * (-.0036 * bump(np.abs(p[..., 1] - .555) - .027, .0045) + .0030 * np.sin((p[..., 1] * 1 + np.arctan2(p[..., 0], p[..., 2]) * .25) * 400) * step(np.abs(p[..., 1] - .555) - .022, .006)))
    b = lambda p: (p - np.array([-.285, .47, .16], np.float32)) @ rot(yaw=-28)
    c.relief(lambda p: step(book(p) - .010, .008) * (.0040 * step(np.maximum(np.abs(np.abs(b(p)[..., 1]) - .055) - .010, -9), .005) - .0045 * bump(np.abs(b(p)[..., 1]) - .068, .005)))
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
    c.kinds = {-1: (.84, "cloth"), 0: (.50, "skin"), 1: (.70, "cloth"), 3: (.80, "cloth"), 4: (.82, "cloth"), 5: (.60, "leather")}
    c.stuff(bag, .58, "leather"); c.stuff(neck, .58, "leather"); hang(c, .42, .60, 9, .0055)
    c.relief(lambda p: step(cloth(p) - .010, .010) * step(-p[..., 2] + .05, .05) * (.0055 * np.sin((p[..., 1] - .22 * np.abs(p[..., 0])) * 95 + 1.4 * noise(p, .16)) - .0035 * bump(p[..., 1] - .970 - .10 * np.abs(p[..., 0]), .005)))
    c.relief(lambda p: step(hood(p) - .012, .012) * step(p[..., 2] - .22, .06) * (-.0044 * bump(p[..., 0], .0055) + .0030 * bump(np.abs(p[..., 0]) - .014, .0045) * np.clip(np.sin((p[..., 1] - p[..., 2]) * 300) * 2.2, 0, 1)) * step(1.42 - p[..., 1] - 9 * step(p[..., 2] + .1, .05), 9))
    c.relief(lambda p: step(hood(p) - .012, .012) * .0065 * np.sin(np.hypot(p[..., 0] * .8, p[..., 1] - 1.02) * 58 + 2 * noise(p, .25)) * step(.10 - p[..., 2] * -1, .14))
    c.relief(lambda p: -.0042 * bump(edge(p) - .012, .0055) + .0030 * bump(edge(p) - .026, .0045) * np.clip(np.sin(np.arctan2(p[..., 0], p[..., 1] - 1.015) * 70) * 2.2, 0, 1))
    c.relief(lambda p: step(scarf(p) - .014, .012) * .0060 * np.sin(p[..., 1] * 150 + 2.4 * np.sin(np.arctan2(p[..., 0], p[..., 2]) * 3)))
    for end in ends:
        c.relief(lambda p, f=end: step(f(p) - .014, .012) * .0050 * np.sin(p[..., 0] * 170 + 1.5 * noise(p, .1)))
    c.relief(lambda p: -.0045 * bump(np.abs(p[..., 1] - .575) - .030, .0050) * step(np.hypot(p[..., 0], p[..., 2]) - .30, .02))
    c.relief(lambda p: step(bag(p) - .012, .01) * .0055 * np.sin(np.arctan2(p[..., 0] - .265, p[..., 2] - .10) * 9) * step(.44 - p[..., 1], .06) + .0040 * step(ellipsoid((.255, .505, .09), (.070, .013, .068))(p), .006) * np.sin(p[..., 1] * 900))
    c.relief(lambda p: step(grip(p) - .010, .008) * .0040 * np.sin((p[..., 1] + p[..., 0] * .5) * 420))
    gloves(c, wrist, 3); cuffs(c, wrist); boots(c, .14, 3)
    c.mouth = (mouth, .07)
    eyes(c, .130, 1.075, .225, (.112, .112, .112), yaw=9, pitch=-2)
    c.mark("hat", (0, 1.415, -.05), bone="head")
    return c


LO, HI, STEP = (-1.1, -0.05, -0.9), (1.1, 2.1, 0.9), .0155


def build(name):
    c = globals()[name](); c.near = .0013
    return c.mesh(LO, HI, STEP)


def dress(name, mesh, corner):
    skin.write(globals()[name](), mesh, corner, OUT)


if __name__ == "__main__":
    # `--details`: only the pictures again, on the meshes of the last run (when no shape has changed)
    names = [a for a in sys.argv[1:] if a[0] != "-"] or ["gloop", "sprout", "chomp", "bubble", "archer", "knight", "mage", "thief"]
    kept = os.path.join(tempfile.gettempdir(), "party_%s.pickle")
    with ProcessPoolExecutor(4) as pool:
        if "--details" in sys.argv:
            meshes, places = zip(*(pickle.load(open(kept % n, "rb")) for n in names))
        else:
            meshes = list(pool.map(build, names))
            places = skin.unfold([(m[0], m[3]) for m in meshes])
            for n, m, u in zip(names, meshes, places): skin.report(n, u)
            for n, m, u in zip(names, meshes, places): pickle.dump((m, u), open(kept % n, "wb"))
        list(pool.map(dress, names, meshes, places))
