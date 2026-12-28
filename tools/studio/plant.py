"""A plant in a glazed pot: bent stems, cupped leaves with a pointed tip and veins, loose earth. 2.9 m."""
from wood import *

GREEN = Stuff("#4fae58", .46, LEAF, second="#3a944f", blotch=.5, spread=.35, edge=.10, dirt=.35, near=.03, bump=[("noise", .07, .006)], vary=.08)
VEIN = Stuff("#a5e08a", .5, LEAF, edge=0, dirt=.15)
UNDER = Stuff("#6fbf62", .62, LEAF, second="#59ac58", blotch=.4, edge=.05, dirt=.3, near=.03, bump=[("noise", .06, .004)])
STEM = Stuff("#5f9f4e", .55, LEAF, second="#7a8a48", blotch=.5, spread=.2, edge=.12, dirt=.6, near=.05, bump=[("grain", .03, .003)])
EARTH = Stuff("#4a3028", .96, PLAIN, second="#2f1d1a", blotch=.9, spread=.09, edge=.15, dirt=.8, near=.05, bump=[("fine", .05, .02)])
CLAY = Stuff("#d9825c", .92, PLAIN, second="#c26c4b", blotch=.5, spread=.12, edge=.30, dirt=.5, near=.05, bump=[("fine", .035, .004)], vary=.05)


def zigzag(t, col):
    """Two lines of glaze painted round the belly by hand."""
    m = t["math"]; sep = t["N"]("ShaderNodeSeparateXYZ"); t["L"](t["meter"], sep.inputs[0])
    w = m("ADD", sep.outputs[0], m("MULTIPLY", m("SUBTRACT", t["noisy"](.25), .5), .03))
    tri = m("MULTIPLY", m("ABSOLUTE", m("SUBTRACT", m("FRACT", m("DIVIDE", w, .4418)), .5)), .52)
    line = lambda up, half: m("LESS_THAN", m("ABSOLUTE", m("SUBTRACT", sep.outputs[1], m("ADD", tri, up))), half)
    col = t["mix"](line(.52, .050), col, rgb(CORAL))
    return t["mix"](line(.40, .018), col, rgb("#3d9c94"))


GLAZE = Stuff("#fbeede", .12, PLAIN, second="#efd9c0", blotch=.5, spread=.5, edge=.25, dirt=.5, near=.06, bump=[("noise", .35, .010)], vary=.05, paint=zigzag)


def leaf(long, wide, curl, cup, seed, q, under=False, twist=0.0):
    """Along -y, its top to z. `curl`: degrees it bends down from foot to tip."""
    def fn(u, v):
        s = (u - .5) * 2
        w = wide * np.sin(np.pi * np.clip(v, 0, 1) ** .72) ** .78 * (1 - .22 * v)      # widest near the foot, a pointed tip
        w = np.where(v > .86, w * (1 - ((v - .86) / .14) ** 2 * .55), w) + .004
        steps = np.linspace(0, 1, 60); ang = np.radians(-curl * steps ** 1.35)
        cy = np.concatenate([[0], np.cumsum(np.cos(ang[:-1]))]) / 59 * long; cz = np.concatenate([[0], np.cumsum(np.sin(ang[:-1]))]) / 59 * long
        y, z, a = np.interp(v, steps, cy), np.interp(v, steps, cz), np.interp(v, steps, ang)
        up = cup * w * np.abs(s) ** 1.6 + .035 * wide * np.abs(s) ** 2 * np.sin(v * 13 + seed + np.sign(s) * 1.3) * 2.2
        up = up - .045 * wide * np.exp(-(s / .10) ** 2)                                   # the fold down the middle
        if q > 1:  # soft pillows between the side veins
            up = up + .020 * wide * np.abs(np.sin((v * 9.0 - np.abs(s) * 1.6) * np.pi)) * np.clip(np.abs(s) * 4, 0, 1) * np.clip((1 - np.abs(s)) * 4, 0, 1)
        up = up - (.012 if under else 0) * np.clip((1 - np.abs(s)) * 6, 0, 1)
        t = np.radians(twist) * v
        x = s * w
        x, up = x * np.cos(t) - up * np.sin(t), x * np.sin(t) + up * np.cos(t)
        return x, -(y - up * np.sin(a)), z + up * np.cos(a)
    nu, nv = (6, 24) if q == 1 else (72, 200)
    near = lambda v: v - .11 * np.sin(2 * np.pi * v)      # more points at the foot and the tip, where the outline bends
    m = sheet(lambda u, v: fn(1 - u, near(v)) if not under else fn(u, near(v)), nu, nv)
    m.fn = fn
    return m


def build():
    a = Asset("plant"); a.floor = True
    pot = [(0, .05), (.40, .05), (.42, .055), (.455, .09), (.52, .30), (.575, .55), (.60, .74), (.595, .83)]
    a.part(lambda q: lathe(soft_line(pot, q, 1, 5), 24 * (3 if q > 1 else 1)), GLAZE)
    rim = [(.585, .815), (.640, .825), (.665, .85), (.668, .93), (.650, .965), (.615, .97), (.585, .945), (.575, .80), (.57, .74)]
    a.part(lambda q: lathe(soft_line(rim, q, 1, 4), 24 * (3 if q > 1 else 1)), CLAY)
    dish = [(0, 0), (.54, 0), (.62, .03), (.68, .09), (.665, .10), (.60, .055), (.45, .045)]
    a.part(lambda q: lathe(soft_line(dish, q, 1, 4), 24 * (3 if q > 1 else 1)), CLAY)
    rng = np.random.default_rng(3)

    def earth(q):
        m = lathe([(.585 * (1 - i / 6), .855 + .035 * math.sin(i / 6 * math.pi / 2)) for i in range(7)] if q == 1 else [(.585 * (1 - i / 40), .855 + .035 * math.sin(i / 40 * math.pi / 2)) for i in range(41)], 18 if q == 1 else 90)
        return m.bend(lambda p: p + np.stack([p[:, 0] * 0, p[:, 0] * 0, .030 * lump(p, .13, 2) + (.028 * np.abs(lump(p, .045, 5)) if q > 1 else 0)], -1))
    a.part(earth, EARTH)
    stones = [(rng.uniform(0, TAU), rng.uniform(.18, .50), rng.uniform(.020, .045)) for _ in range(9)]
    a.part(lambda q: join([ball((r * 1.3, r, r * .8), (d * math.cos(t), d * math.sin(t), .885), 8, 1 if q == 1 else 2) for t, d, r in stones]), CLAY)
    # way it looks (0 = to the camera), height of the stem, how far out, size, how much the leaf bends, twist
    plan = [(4, 2.02, .46, 1.10, 74, 6), (52, 1.70, .62, 1.0, 62, -10), (98, 2.02, .55, 1.02, 80, 8), (146, 2.42, .42, 1.0, 58, -6), (196, 2.30, .34, 1.06, 50, 10), (238, 1.92, .60, 1.04, 72, -8),
            (287, 2.12, .56, 1.06, 66, 12), (324, 1.52, .66, .92, 84, -12), (22, 1.34, .62, .80, 70, 10), (128, 1.40, .70, .82, 88, 6), (262, 1.42, .74, .84, 78, 0), (170, 2.62, .10, .74, 24, 0)]
    for i, (way, high, out, size, curl, twist) in enumerate(plan):
        turn = lambda m, way=way: m.turn(z=way)
        foot = .10 + .10 * rng.random(); bow = rng.uniform(-.10, .10)
        line = [(bow * .2, -foot * .5, .84), (bow, -foot - out * .12, .84 + (high - .84) * .38), (bow * .9, -foot - out * .42, .84 + (high - .84) * .76), (0, -foot - out, high)]
        thick = .040 * size + .008
        a.part(lambda q, line=line, thick=thick, turn=turn: turn(tube(line, [thick * 1.35, thick, thick * .78, thick * .52], 6 if q == 1 else 16, 4 if q == 1 else 10)), STEM)
        way_up = math.degrees(math.atan2(high - line[2][2], out * .58)) * .62
        long, wide, cup = 1.02 * size, .30 * size, .30 + .2 * rng.random()
        place = lambda m, line=line, way_up=way_up, turn=turn: turn(m.turn(x=-way_up).move(*line[-1]))
        def veins(q, long=long, wide=wide, curl=curl, cup=cup, i=i, twist=twist, place=place):
            fn = leaf(long, wide, curl, cup, i, 1, twist=twist).fn
            out_ = []
            v = np.linspace(.0, .985, 110); x, y, z = fn(v * 0 + .5, v)
            out_.append(tube(np.stack([x, y, z + .004], -1), [.022 * size, .015 * size, .004], 8, 1, soft=False))
            for k in range(8):
                for s in (-1, 1):
                    t = np.linspace(0, 1, 48); vv = (k + .35 * (k == 0) + 1.6 * t * .93) / 9.0; uu = .5 + s * t * .465  # in the dents between the pillows
                    x, y, z = fn(uu, np.clip(vv, 0, .97))
                    out_.append(tube(np.stack([x, y, z + .006], -1), [.0115 * size, .0050], 8, 1, soft=False))
            return [(place(join(out_)), VEIN)]
        a.part(lambda q, long=long, wide=wide, curl=curl, cup=cup, i=i, twist=twist, place=place: place(leaf(long, wide, curl, cup, i, q, twist=twist)), GREEN, veins, sharp=180)
        a.part(lambda q, long=long, wide=wide, curl=curl, cup=cup, i=i, twist=twist, place=place: place(leaf(long, wide, curl, cup, i, q, True, twist=twist)), UNDER, sharp=180)
    a.build(1024, cage=.022, reach=.05)


if __name__ == "__main__":
    build()
