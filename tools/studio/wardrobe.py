"""The wardrobe: a painted cupboard with a frame, inset panels and mouldings, doors on brass hinges, and clothes on hangers.
It is also the building "WARDROBE" in the lobby: the middle (2.4 m wide, 2.6 m high) stays free, there you walk in."""
from wood import *

W, D, H = 4.9, 2.4, 5.85             # the box without cornice and foot
FRONT, BACK = -1.05, 1.35            # y of its front and back (front looks to -y)
IN_W = 4.16
BODY, PANEL, TRIM, DEEP_, BRASS = paint(MINT, "#6cc8b3"), paint(ICE, "#b5dcec"), paint(CREAM, "#f0dcc0"), paint(MINT_DEEP, "#3f9786", .62), brass()
WOOD = oak(); WOOD.paint = lengthwise
SEAM = Stuff("#fff6ea", .8, CLOTH, edge=0, dirt=.1)
BUTTON = Stuff("#fff3d8", .35, PLAIN, edge=.3, dirt=.5, near=.02)


def door(side):
    """One leaf: stiles and rails with two sunken panels, each in a bead, its knob on a rosette, three hinges."""
    w, h, t = 1.52, 5.30, .13
    holes = [(0, .95, 1.02, 2.72), (0, -1.62, 1.02, 1.56)]       # x, z, wide, high
    parts = []
    face = lambda q: plate(rounded(w, h, .04, 3), t, .022, q, [rounded(a, b, .03, 3, (x, z))[::-1] for x, z, a, b in holes])
    parts.append((face, BODY, None))
    for x, z, a, b in holes:
        bead = [(.0, -.075), (-.018, -.082), (-.040, -.070), (-.052, -.045), (-.066, -.020), (-.090, -.012), (-.095, 0)]
        parts.append((lambda q, x=x, z=z, a=a, b=b: wrap(soft_line(bead, q, 1, 4), a, b).turn(x=90).move(x, .0, z), PANEL, None))
        parts.append((lambda q, x=x, z=z, a=a, b=b: box((a - .16, .05, b - .16), (x, .012, z), .02, q, 1), PANEL, None))
        field = [(0, -.012), (-.03, -.014), (-.10, -.040), (-.115, -.046), (-.125, -.047)]
        parts.append((lambda q, x=x, z=z, a=a, b=b: wrap(soft_line(field, q, 1, 4), a - .26, b - .26).turn(x=90).move(x, 0, z), PANEL, None))
        parts.append((lambda q, x=x, z=z, a=a, b=b: box((a - .50, .02, b - .50), (x, -.036, z), .008, q), PANEL, None))
        parts.append((lambda q, x=x, z=z, a=a, b=b: box((a - .10, .03, b - .10), (x, .058, z), .01, q), DEEP_, None))
    kx = -side * (w / 2 - .13)
    parts.append((lambda q: lathe(soft_line([(0, .0), (.105, 0), (.115, .012), (.10, .028), (.06, .034), (.045, .05), (.042, .10), (.075, .13), (.115, .165), (.120, .20), (.095, .235), (.05, .252), (0, .256)], q, 1, 4), 16 * (2 if q > 1 else 1)).turn(x=90).move(kx, -t / 2, -.30), BRASS, None))
    parts.append((lambda q: plate(rounded(.10, .34, .05, 4), .015, .006, q).move(kx, -t / 2 - .006, -.30), BRASS, None))
    for z in (-2.1, .05, 2.2):
        parts.append((lambda q, z=z: join([tube([(side * (w / 2 + .02), -t / 2 - .01, z - .16), (side * (w / 2 + .02), -t / 2 - .01, z + .16)], .034, 8 * (2 if q > 1 else 1), 1, soft=False),
            plate(rounded(.20, .24, .05, 4), .016, .006, q).move(side * (w / 2 - .11), -t / 2 - .007, z)]), BRASS, None))
    return parts


def garment(kind, long, wide, seed):
    """A shirt on its hanger, from the front, its shoulders at z = 0. Gives the parts: (make, name of the stuff, extra)."""
    rng = np.random.default_rng(seed); ph = rng.uniform(0, 6, 6)
    sh = wide / 2

    def body(u, v, fine):
        a = TAU * u - math.pi / 2
        cx, sy = np.cos(a), np.sin(a)
        cx = np.sign(cx) * np.abs(cx) ** .72
        w = sh * (1 - .10 * np.sin(np.pi * np.clip(v * 1.2, 0, 1))) * (1 + .10 * v)
        d = .035 + (.135 + .05 * v) * np.clip(v * 5, 0, 1) ** .6
        fold = (.030 * np.sin(3 * a + ph[0] + 1.5 * v) + .022 * np.sin(7 * a + ph[1] - 2.0 * v) + .016 * np.sin(11 * a + ph[2])) * np.clip(v * 1.4, 0, 1)
        x = w * cx + fold * .4 * cx
        y = d * sy + fold * np.sign(sy)
        drop = .26 * (np.abs(x) / sh) ** 1.4 * np.clip(1 - v, 0, 1) ** 3
        neck = .07 * np.exp(-(x / .13) ** 2) * (1 - v) ** 6 * np.where(sy < 0, 1.6, .4)
        z = -v * long - drop - neck + .02 * np.sin(2 * a + ph[3]) * v
        if fine:
            pull = np.exp(-((np.abs(x) - sh * .75) / .16) ** 2) * np.exp(-((v - .22) / .20) ** 2)
            y = y + np.sign(sy) * .014 * pull * np.sin(18 * v + 9 * x) + np.sign(sy) * .008 * np.sin(23 * a * .5 + 6 * v + ph[4]) * v
        return x, y, z
    main = lambda q: clean(sheet(lambda u, v: body(u, 1 - v, q > 1), 22 if q == 1 else 110, 9 if q == 1 else 60, loop=True))
    hem_ = lambda q: clean(sheet(lambda u, w: tuple(c + o for c, o in zip(body(u, 1 - w * .10, False), (0, 0, 0))) if False else (body(u, np.ones_like(u), False)[0] * (1 - .10 * w), body(u, np.ones_like(u), False)[1] * (1 - .30 * w), body(u, np.ones_like(u), False)[2] + .06 * w), 22 if q == 1 else 110, 1, loop=True)).bend(lambda p: p)
    out = []

    def seams(q):
        u = np.linspace(0, .999, 260); x, y, z = body(u, u * 0 + .955, True)
        ln = [stitches(np.stack([x, y - np.sign(-y) * .006, z], -1), .030, .024, .0055)]
        return [(join(ln), "seam")]
    out.append((main, "main", seams)); out.append((lambda q: flip(hem_(q)), "main", None))
    # sleeves: hang from the shoulder, a little bent, with a cuff
    if kind != "dress":
        for s in (-1, 1):
            sl = long * (.78 if kind in ("shirt", "jacket", "hoodie") else .36)
            pts = [(s * sh * .82, 0, -.20), (s * sh * 1.10, -.01, -.42), (s * (sh * 1.20), -.03, -.42 - sl * .42), (s * (sh * 1.17), -.09, -.36 - sl)]
            rad = [.15, .135, .115, .095] if sl > .6 else [.16, .165, .165, .165]
            wob = lambda q, pts=pts, rad=rad, s=s: tube(pts, rad, 10 if q == 1 else 40, 4 if q == 1 else 18, caps=True, shape=[(1.05 * math.cos(t), .72 * math.sin(t)) for t in np.linspace(0, TAU, (10 if q == 1 else 40) + 1)[:-1]], up=(0, 1, 0)).bend(
                lambda p: p + (np.stack([.012 * np.sin(p[:, 2] * 23 + ph[1]) * np.sign(p[:, 0]), .014 * np.sin(p[:, 2] * 17 + p[:, 0] * 9 + ph[2]), p[:, 0] * 0], -1) if q > 1 else 0))
            out.append((wob, "main", None))
            c0, c1 = pts[-1], tuple(np.array(pts[-1]) + np.array([0, -.012, -.085]))
            out.append((lambda q, c0=c0, c1=c1, r=rad[-1]: tube([c0, tuple(np.array(c0) * .2 + np.array(c1) * .8), c1, tuple(np.array(c0) * .25 + np.array(c1) * .75)], [r * 1.02, r * 1.12, r * 1.08, r * .80], 10 if q == 1 else 40, 1, caps=False, shape=[(1.05 * math.cos(t), .76 * math.sin(t)) for t in np.linspace(0, TAU, (10 if q == 1 else 40) + 1)[:-1]], up=(0, 1, 0), soft=False), "trim", None))
    # collar, buttons, pocket
    if kind in ("shirt", "jacket"):
        for s in (-1, 1):
            flap = [(0, 0), (s * .17, .055), (s * .21, -.10), (s * .055, -.20)]
            out.append((lambda q, flap=flap, s=s: plate(flap if s < 0 else flap[::-1], .028, .010, q).turn(x=-14).move(0, -.085, .015), "trim", None))
        out.append((lambda q: box((.085, .02, long * .84), (0, 0, 0), .008, q, 1).bend(lambda p: drape(p, body, long)), "trim", None))
        out.append((lambda q: join([lathe([(0, 0), (.036, 0), (.036, .012), (.030, .018), (.012, .013), (0, .013)], 8 if q == 1 else 20).turn(x=90).move(0, front(body, 0, .16 + k * .17) - .022, -long * (.16 + k * .17)) for k in range(5)]), "button", None))
        px = -sh * .48
        out.append((lambda q: plate([(-.09, .10), (.09, .10), (.09, -.06), (0, -.12), (-.09, -.06)][::-1], .016, .006, q).move(px, front(body, px, .30) - .010, -long * .30), "trim", None))
    if kind == "hoodie":
        out.append((lambda q: tube([(-.17, -.02, -.05), (-.10, -.13, -.10), (.10, -.13, -.10), (.17, -.02, -.05), (.10, .12, .05), (-.10, .12, .05)], .062, 8 * (2 if q > 1 else 1), 3 if q == 1 else 8, closed=True), "trim", None))
        out.append((lambda q: ball((.24, .13, .24), (0, .15, -.05), 12, 1 if q == 1 else 3), "main", None))
        out.append((lambda q: join([tube([(s * .06, -.17, -.13), (s * .075, front(body, s * .07, .22) - .02, -.28), (s * .07, front(body, .07 * s, .36) - .02, -.44)], .011, 6, 3) for s in (-1, 1)]), "seam", None))
        out.append((lambda q: plate([(-.24, 0), (.24, 0), (.32, -.25), (-.32, -.25)][::-1], .03, .012, q).bend(lambda p: p + np.stack([p[:, 0] * 0, np.array([front(body, x, .66) for x in p[:, 0]]) - .012, p[:, 0] * 0 - long * .55], -1)), "trim", None))
    if kind in ("tee", "dress"):
        out.append((lambda q: tube([(-.15, -.01, -.03), (-.08, -.08, -.10), (.08, -.08, -.10), (.15, -.01, -.03), (.08, .06, .0), (-.08, .06, .0)], .022, 6 * (2 if q > 1 else 1), 3 if q == 1 else 8, closed=True), "trim", None))
    # the hanger: a curved wooden bow and a brass hook over the rail
    out.append((lambda q: tube([(-sh * .72, 0, -.155), (-sh * .36, 0, -.03), (0, 0, .025), (sh * .36, 0, -.03), (sh * .72, 0, -.155)], .030, 6 * (2 if q > 1 else 1), 3 if q == 1 else 8, shape=[(1.3 * math.cos(t), .7 * math.sin(t)) for t in np.linspace(0, TAU, 9)[:-1]]), "wood", None))
    hook = [(0, 0, .03), (0, 0, .12), (.012, 0, .17), (.075, 0, .215), (.082, 0, .285), (.02, 0, .335), (-.052, 0, .305), (-.066, 0, .265)]
    out.append((lambda q: tube(hook, .013, 6, 2 if q == 1 else 6), "brass", None))
    return out


def flip(m):
    m.f = [f[::-1] for f in m.f]; m.uv = [u[::-1] for u in m.uv]; return m


def front(body, x, v):
    """How far to the front the cloth lies at this place."""
    u = np.linspace(.5, 1.0, 200) - .25; u = np.linspace(-.22, .22, 220)
    a, b, _ = body(u % 1.0, u * 0 + v, False); a = np.where(np.abs(u) > .24, 9, a)
    return float(b[np.argmin(np.abs(a - x))])


def drape(p, body, long):
    q = p.copy()
    for i, (x, y, z) in enumerate(p):
        v = min(max(.50 - z / long * 1.0, .02), .98)
        q[i] = (x, front(body, x, v) - .010 + y, -v * long - (.07 * math.exp(-(x / .13) ** 2) * (1 - v) ** 6 * 1.6))
    return q


def build():
    a = Asset("wardrobe"); a.floor = True
    put = lambda make, stuff, extra=None, **k: a.part(make, stuff, extra, **k)
    yc, side_w = (FRONT + BACK) / 2, (W - IN_W) / 2
    # the box: two sides with a sunken panel, a back of boards, floor and ceiling
    for s in (-1, 1):
        put(lambda q, s=s: box((side_w - .10, D, H), (s * (W / 2 - (side_w - .10) / 2), yc, H / 2 + .28), .03, q), BODY)
        put(lambda q, s=s: plate(rounded(D - .02, H - .02, .03, 3), .06, .018, q, [rounded(D - .60, 2.9, .03, 3, (0, 1.0))[::-1], rounded(D - .60, 1.55, .03, 3, (0, -1.75))[::-1]]).turn(z=90 * s).move(s * (W / 2 + .03), yc, H / 2 + .28), BODY)
    for k in range(7):
        w = (IN_W + .26) / 7
        put(lambda q, k=k, w=w: box((w - .015, .08, H - .1), (-(IN_W + .26) / 2 + w * (k + .5), BACK - .06, H / 2 + .28), .022, q), DEEP_)
    put(lambda q: box((IN_W + .34, .04, H), (0, BACK - .01, H / 2 + .25), .01, q), DEEP_)
    put(lambda q: box((IN_W + .1, D - .1, .10), (0, yc, .33), .02, q), WOOD)
    put(lambda q: box((IN_W + .1, D - .1, .10), (0, yc, H + .22), .02, q), BODY)
    # the frame round the opening, standing out a little, with a bead on its inner edge
    fw = side_w + .06
    put(lambda q: plate(rounded(W + .06, H + .04, .03, 3), .12, .024, q, [rounded(W - 2 * fw + .06, H - .52, .16, 5, (0, .06))[::-1]]).move(0, FRONT - .02, H / 2 + .28), BODY)
    for s in (-1, 1):
        put(lambda q, s=s: join([tube([(s * (W / 2 - fw / 2 + .02 + d), FRONT - .082, .75), (s * (W / 2 - fw / 2 + .02 + d), FRONT - .082, 5.75)], .022, 8 * (2 if q > 1 else 1), 1, soft=False) for d in (-.07, 0, .07)]), TRIM)
        put(lambda q, s=s: lathe(soft_line([(0, 0), (.10, 0), (.115, .015), (.10, .035), (.075, .03), (.06, .045), (.03, .055), (0, .056)], q, 1, 4), 14 * (2 if q > 1 else 1)).turn(x=90).move(s * (W / 2 - fw / 2 + .02), FRONT - .08, 5.93), BRASS)
    # cornice and foot: mouldings that run round, with teeth under the upper one
    top = [(.02, 0), (.05, .02), (.05, .07), (.09, .10), (.16, .14), (.20, .20), (.21, .26), (.26, .28), (.26, .36), (.24, .385), (0, .39)]
    put(lambda q: wrap(soft_line(top, q, 1, 3), W + .02, D + .02, closed=True).move(0, yc, H + .22), TRIM, sharp=35)
    n = 22
    put(lambda q: join([box((.12, .05, .075), (-W / 2 + (k + .5) * W / n, FRONT - .10, H + .20), .012, q) for k in range(n)]), TRIM)
    foot = [(.18, 0), (.18, .20), (.165, .225), (.12, .24), (.10, .27), (.06, .30), (.0, .31)]
    put(lambda q: wrap(soft_line(foot, q, 1, 3), W, D, closed=True).move(0, yc, .0), TRIM, sharp=35)
    # the rail with its cups, and a shelf above it with folded jumpers
    rail = 5.32
    put(lambda q: tube([(-IN_W / 2, .12, rail), (IN_W / 2, .12, rail)], .045, 10 * (2 if q > 1 else 1), 1, soft=False), BRASS)
    for s in (-1, 1):
        put(lambda q, s=s: lathe(soft_line([(0, 0), (.10, 0), (.11, .02), (.085, .045), (.06, .06), (.058, .10), (0, .10)], q, 1, 3), 14 * (2 if q > 1 else 1)).turn(y=-90 * s).move(s * IN_W / 2, .12, rail), BRASS)
    clothes = [("shirt", -1.62, 1.42, .92, CORAL, CREAM, 24, None), ("tee", -.98, 1.18, .94, YELLOW, CORAL, 40, ("#fff1dc", .26)), ("jacket", -.32, 1.62, .98, NAVY, SKY, 33, None),
               ("hoodie", .38, 1.36, .98, PLUM, "#8f6fd6", 30, None), ("dress", 1.04, 1.95, .80, "#ff8fbc", CREAM, 42, ("#ffd2e4", .34)), ("shirt", 1.66, 1.45, .92, SKY, WHITE, 22, ("#e9f8ff", .20))]
    for i, (kind, x, long, wide, col, trim, yaw, stripes) in enumerate(clothes):
        long = min(long, 2.45) if abs(x) > 1.2 else min(long, 2.05)
        stuffs = {"main": cloth(col, paint=bands(stripes[0], stripes[1]) if stripes else None), "trim": cloth(trim), "seam": SEAM, "button": BUTTON, "wood": WOOD, "brass": BRASS}
        for make, what, extra in garment(kind, long, wide, i + 5):
            move = lambda m, x=x, yaw=yaw: m.turn(z=yaw).move(x, .12, rail - .29)
            put(lambda q, make=make, move=move: move(make(q)), stuffs[what], (lambda q, extra=extra, move=move: [(move(m), SEAM) for m, _ in extra(q)]) if extra else None, sharp=70)
    # the doors, open
    for s in (-1, 1):
        for make, stuff, _ in door(-s):
            put(lambda q, make=make, s=s: make(q).turn(z=-s * 34).move(s * (W / 2 + .06 + .76 * math.cos(math.radians(34))), FRONT - .13 - .76 * math.sin(math.radians(34)), 3.18), stuff)
    # boxes on top: round, with a lid and a ribbon; a folded pile; the tall hat
    def hatbox(x, y, r, h, col, lid, z=H + .61):
        put(lambda q: lathe([(0, 0)] + soft_line([(r - .02, 0), (r, .02), (r, h)], q, 1, 2), 26 * (2 if q > 1 else 1)).move(x, y, z), paint(col, rough=.7))
        put(lambda q: lathe(soft_line([(r + .005, h - .16), (r + .035, h - .165), (r + .045, h - .14), (r + .045, h + .03), (r + .02, h + .06), (r - .10, h + .075)], q, 1, 3) + [(0, h + .085)], 26 * (2 if q > 1 else 1)).move(x, y, z), paint(lid, rough=.62))
        rib = cloth(lid if col == PLUM else YELLOW, rough=.7)
        put(lambda q: join([box((.13, .016, h - .15), (0, -r - .006, (h - .15) / 2), .006, q).turn(z=t).move(x, y, z) for t in (-20, 70, 160, 250)]), rib)
        for s in (-1, 1):
            put(lambda q, s=s: tube([(x, y, z + h + .10), (x + s * .20, y - .06, z + h + .26), (x + s * .36, y - .05, z + h + .20), (x + s * .24, y + .03, z + h + .09), (x, y, z + h + .10)], [.03, .05, .055, .05, .03], 8, 3 if q == 1 else 8, shape=[(1.5 * math.cos(t), .28 * math.sin(t)) for t in np.linspace(0, TAU, 9)[:-1]], up=(0, 1, 0)), rib)
        put(lambda q: ball((.07, .06, .055), (x, y, z + h + .115), 8, 1 if q == 1 else 2), rib)
    hatbox(-1.35, .10, .84, .78, CORAL, CREAM); hatbox(.62, .10, .74, .52, PLUM, YELLOW)
    a.build(2048, samples=8, margin=8)


if __name__ == "__main__":
    build()
