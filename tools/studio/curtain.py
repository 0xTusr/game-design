"""The curtain of the wardrobe: cloth in uneven folds on rings, its rod with brackets, and the hem."""
from studio import *

WIDE, HIGH = 6.3, 4.42            # of the cloth
ROD_Z, ROD_R = 4.72, 0.085
RINGS = 14                         # per whole curtain
PINK = "#ff9cc0"


def ring_u():
    """Where the rings sit: never at quite the same distance."""
    rng = np.random.default_rng(4)
    w = 1 + rng.uniform(-.28, .28, RINGS - 1); u = np.concatenate([[0], np.cumsum(w)]); return u / u[-1]


def cloth(u, v, side, fine):
    """u across one half (0 = its left edge), v from the hem (0) to the top (1)."""
    left, right = (-WIDE / 2, .36) if side == 0 else (.24, WIDE / 2)
    rings = [r for r in ring_x() if left - .02 <= r <= right + .02]
    n = len(rings)
    # Folds: one at every ring on top, further down two and two melt together, and none is as wide as the next.
    at = np.clip((np.array(rings) - left) / (right - left), 0, 1)
    at[0], at[-1] = min(at[0], .02), max(at[-1], .98)
    warp = u + .044 * noise2(u * 3.1, v * .9 + side * 5, 1) * (1 - v)
    k = np.interp(warp, at, np.arange(n))
    seed = 3 + side
    low = 1 - v
    top = np.cos(TAU * k)
    slack = .5 + .5 * noise2(np.round(k) * 1.7, v * .35, seed)          # each fold hangs deeper or flatter
    wide_ = np.cos(TAU * k * .5 + 1.9 * noise2(u * 2.0, v * .8, 8) + side * 1.3)
    grow = np.clip(low * 1.9, 0, 1); grow = grow * grow * (3 - 2 * grow)
    y = (.075 + .062 * grow) * top * (.30 + 1.25 * slack) + .135 * grow * wide_
    # a fold bulges to both sides and is narrow behind: that is what makes it look like cloth and not like a wave
    x = left + (right - left) * u + (.050 + .035 * grow) * np.sin(TAU * k) * (.6 + .8 * slack) * np.clip(np.minimum(u, 1 - u) * 14, 0, 1)
    sway = .10 * np.sin(2.4 * low + side * 1.4) * low * (.4 + .6 * np.clip(np.minimum(u, 1 - u) * 5, 0, 1))
    x = x + sway * (.5 if side == 0 else -.35)
    # gathered under every ring, hanging a little between two
    pinch = np.exp(-(low * HIGH / .24) ** 2)
    y = y * (1 - .80 * pinch)
    sag = .085 * (1 - top) * .5 * np.exp(-(low * HIGH / .5) ** 2)
    z = .035 + (HIGH + .10) * v - sag
    # the hem: heavy, resting on the floor here and there
    foot = np.exp(-(v * HIGH / .30) ** 2)
    y = y * (1 + .20 * foot) + .03 * foot * noise2(u * 9, v * 0, 5)
    z = z + foot * .030 * (1 + noise2(u * 7, v * 0, 2))
    z = z + low ** 3 * .050 * (1 + noise2(u * 4.3, v * 0, 21))                           # no fold hangs quite as low as the next
    if fine:  # creases that pull away from the rings, and soft dents
        pull = np.exp(-(low * HIGH / .9) ** 2)
        y = y + .016 * pull * np.sin(TAU * k * 3 + 5 * low) * (1 - pinch)
        y = y - .020 * np.abs(noise2(u * 26, v * 5.5 + u * 9, 11)) * (1 - pull * .4) + .010 * noise2(u * 60, v * 16, 12)
    return x, -y * 1.0, z


def ring_x():
    return -WIDE / 2 + .10 + ring_u() * (WIDE - .20)


def half(side):
    def make(q):
        nu, nv = 92 * (3 if q > 1 else 1), 22 * (5 if q > 1 else 1)
        m = sheet(lambda u, v: cloth(u, v, side, q > 1), nu, nv)
        # The cloth is folded back at its sides and its foot, so you see how thick it is.
        def lip(line_u, line_v):
            pass
        def edge(fn, n):
            def go(t, w):
                a = np.stack(fn(t), -1)
                turn = np.clip(w * 2, 0, 1) * math.pi
                back = np.clip(w * 2 - 1, 0, 1)
                out = np.array(fn.out)
                p = a + out * .022 * np.sin(turn)[..., None] + np.array([0, 1, 0]) * (.022 * (1 - np.cos(turn)))[..., None] - out * (.14 * back)[..., None]
                return p[..., 0], p[..., 1], p[..., 2]
            return go
        def foot(t): return cloth(t, t * 0, side, False)
        foot.out = (0, 0, -1)
        def leftside(t): return cloth(t * 0, 1 - t, side, False)
        leftside.out = (-1, 0, 0)
        def rightside(t): return cloth(t * 0 + 1, t, side, False)
        rightside.out = (1, 0, 0)
        parts = [m]
        for fn, n in ((foot, nu), (leftside, nv), (rightside, nv)):
            e = sheet(lambda t, w, fn=fn: edge(fn, 0)(1 - t, w) if False else edge(fn, 0)(t, w), n, 6 if q == 1 else 12)
            e.f = [f[::-1] for f in e.f]; e.uv = [c[::-1] for c in e.uv]
            parts.append(e)
        return clean(join(parts))
    return make


CLOTH_ = Stuff(PINK, .88, CLOTH, second="#f884ae", blotch=.30, spread=.9, edge=.10, dirt=.62, near=.16, bump=[("noise", .16, .006)], vary=.05)
THREAD = Stuff("#ffd0e2", .8, CLOTH, edge=0, dirt=.1)
BRASS = Stuff("#e8a93a", .34, METAL, second="#c98524", blotch=.35, spread=.25, edge=.45, dirt=.5, near=.03, bump=[("brushed", .02, .0006)], vary=.12)


def hem(side):
    def more(q):
        out = []
        for v in (.044, .050):
            u = np.linspace(.004, .996, 900); x, y, z = cloth(u, u * 0 + v, side, True)
            out.append((stitches(np.stack([x, y - .004, z], -1), .050, .034, .0085), THREAD))
        for s in (.010, .990):
            v = np.linspace(.03, .97, 500); x, y, z = cloth(v * 0 + s, v, side, True)
            out.append((stitches(np.stack([x, y - .004, z], -1), .050, .034, .0075), THREAD))
        return out
    return more


def build():
    a = Asset("curtain"); a.floor = True
    for side in (0, 1):
        a.part(half(side), CLOTH_, hem(side), sharp=80)
    # The rod: a turned bar with a bead at every bracket, and an end like a chess piece.
    a.part(lambda q: lathe([(0, -3.45), (ROD_R, -3.45), (ROD_R, -1.7), (ROD_R, 0)], 16 * (3 if q > 1 else 1)).turn(y=90).move(0, 0, ROD_Z), BRASS)
    a.part(lambda q: lathe([(ROD_R, 0), (ROD_R, 1.7), (ROD_R, 3.45), (0, 3.45)], 16 * (3 if q > 1 else 1)).turn(y=90).move(0, 0, ROD_Z), BRASS)
    end = [(0, 0), (.11, 0), (.125, .02), (.125, .05), (.10, .075), (.075, .10), (.07, .13), (.10, .16), (.155, .21), (.175, .28), (.165, .35), (.12, .41), (.07, .445), (.045, .46), (.06, .49), (.05, .53), (0, .55)]
    for s in (-1, 1):
        a.part(lambda q, s=s: lathe(smooth_line([(r, 0, z) for r, z in end], 1 if q == 1 else 4)[:, [0, 2]], 14 * (3 if q > 1 else 1)).turn(y=90 * s).move(s * 3.45, 0, ROD_Z), BRASS)
        # bracket: a plate on the wall behind, an arm, and a cup the rod lies in
        x = s * 3.28
        a.part(lambda q, x=x: plate(rounded(.26, .46, .12, 5 if q > 1 else 3), .05, .015, q).move(x, .44, ROD_Z - .02), BRASS)
        a.part(lambda q, x=x: tube([(x, .43, ROD_Z - .10), (x, .22, ROD_Z - .16), (x, .06, ROD_Z - .13)], [.042, .036, .05], 8 * (2 if q > 1 else 1), 5 * (2 if q > 1 else 1)), BRASS)
        a.part(lambda q, x=x: lathe([(ROD_R + .002, -.055), (ROD_R + .035, -.05), (ROD_R + .042, 0), (ROD_R + .035, .05), (ROD_R + .002, .055)], 14 * (3 if q > 1 else 1)).turn(y=90).move(x, 0, ROD_Z), BRASS)
        a.part(lambda q, x=x: join([ball((.028, .014, .028), (x + dx, .405, ROD_Z - .02 + dz), 8, 1 if q == 1 else 2) for dx, dz in ((0, .155), (0, -.165))]), BRASS)
    rng = np.random.default_rng(9)
    for i, x in enumerate(ring_x()):
        side = 0 if x <= .30 else 1
        left, right = (-WIDE / 2, .36) if side == 0 else (.24, WIDE / 2)
        u = np.clip(np.array([(x - left) / (right - left)]), .015, .985)
        px, py, pz = (float(c[0]) for c in cloth(u, np.array([.978]), side, False))
        lean, off = rng.uniform(-9, 9), rng.uniform(-14, 14)
        # the ring goes round the rod and through an eyelet in the cloth
        a.part(lambda q, px=px, pz=pz, py=py, lean=lean, off=off: ring(.165, .019, 20, 6, 1 if q == 1 else 3).turn(z=90 + off).turn(y=lean).move(px, py * .5, (pz + ROD_Z + ROD_R) / 2 + .005).bend(
            lambda p: p), BRASS)
        a.part(lambda q, px=px, pz=pz, py=py: lathe([(.030, -.014), (.060, -.016), (.070, 0), (.060, .016), (.030, .014), (.030, -.014)], 14 * (2 if q > 1 else 1)).turn(x=90).move(px, py - .006, pz), BRASS)
    a.build(2048 if "--big" in sys.argv else 1024, samples=10)


if __name__ == "__main__":
    build()
