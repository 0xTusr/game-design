"""A high canvas sneaker, toe to the camera, 3 m long, its laces undone: sole with a tread, rubber band and toe cap, a canvas upper of several pieces, eyelets, tongue, laces."""
from wood import *

CANVAS = cloth(NAVY, "#38458a"); PANEL = cloth("#3b4a96", "#33408a"); LINING = cloth("#f3dfc6", "#e2c9a8"); RED = cloth(CORAL, "#e85a4e")
RUBBER = Stuff("#f8f3e8", .78, PLAIN, second="#eadfcb", blotch=.4, spread=.3, edge=.2, dirt=.7, near=.05, bump=[("fine", .03, .0018)], vary=.06)
CAP = Stuff("#fbf7ee", .62, PLAIN, second="#efe6d4", blotch=.35, spread=.3, edge=.2, dirt=.6, near=.05, bump=[("noise", .10, .002)], vary=.05)
SOLE = Stuff("#c9855a", .88, PLAIN, second="#b06f48", blotch=.4, edge=.25, dirt=.7, near=.05, bump=[("fine", .03, .004)])
STRIPE = Stuff(CORAL, .6, PLAIN, edge=.2, dirt=.4)
LACE = Stuff("#fffaf0", .9, CLOTH, second="#f1e7d6", blotch=.2, edge=.1, dirt=.7, near=.03, bump=[("fine", .02, .003)])
SEAM = Stuff("#ffe9cf", .85, CLOTH, edge=0, dirt=.1)

# outline of the sole from the toe round to the heel and back, as seen from above (x, y); the inside of the foot is straighter
OUT = [(.02, -1.60), (.40, -1.47), (.66, -1.08), (.70, -.62), (.60, -.10), (.53, .40), (.55, .90), (.45, 1.34), (0, 1.53), (-.45, 1.34), (-.56, .90), (-.50, .40), (-.50, -.10), (-.62, -.62), (-.60, -1.08), (-.34, -1.47)]
_c = smooth_line([OUT[-1]] + OUT + [OUT[0], OUT[1]], 24)[24:-24]
_u = np.linspace(0, 1, len(_c))


def outline(u, grow=0.0):
    u = np.asarray(u, float) % 1.0
    x, y = np.interp(u, _u, _c[:, 0]), np.interp(u, _u, _c[:, 1]); h = .004
    dx = np.interp((u + h) % 1, _u, _c[:, 0]) - np.interp((u - h) % 1, _u, _c[:, 0]); dy = np.interp((u + h) % 1, _u, _c[:, 1]) - np.interp((u - h) % 1, _u, _c[:, 1])
    n = np.maximum(np.hypot(dx, dy), 1e-9)
    return x + grow * dy / n, y - grow * dx / n


def upper(u, v):
    """The canvas: v = 0 at the sole, 1 at the collar. The toe lies far in front, so there the line runs back over the instep and then up."""
    u = np.asarray(u, float) % 1.0; v = np.clip(np.asarray(v, float), 0, 1.02)
    x0, y0 = outline(u, -.055)
    a = TAU * u
    x1, y1 = .43 * np.sin(a), .80 - .55 * np.cos(a) * np.where(np.cos(a) > 0, 1.0, .98)
    f = np.clip(np.cos(a), 0, 1) ** 1.3; b = np.clip(-np.cos(a), 0, 1)
    k = [0, .14, .30, .50, .70, .86, 1.0]
    front = np.interp(v, k, [0, .015, .13, .42, .72, .90, 1.0]); side = np.interp(v, k, [0, -.10, -.06, .22, .62, .90, 1.0])
    z_f = np.interp(v, k, [.30, .56, .80, 1.02, 1.32, 1.62, 1.92]); z_s = np.interp(v, k, [.30, .52, .76, 1.08, 1.42, 1.68, 1.86])
    g = f * front + (1 - f) * side; z = f * z_f + (1 - f) * z_s + .07 * b * v ** 2 - .05 * np.sin(a) ** 2 * v ** 3
    wob = .010 * np.sin(9 * v + 4 * np.sin(a)) * np.sin(3 * a) * np.sin(np.pi * v)
    return x0 + (x1 - x0) * g + wob * np.sin(a), y0 + (y1 - y0) * g, z


def smooth_upper(u, v):
    """The same with the corners of its tables taken off."""
    r = 0
    for d, w in ((-.05, .2), (-.025, .2), (0, .2), (.025, .2), (.05, .2)):
        r = r + w * np.stack(upper(u, np.clip(np.asarray(v, float) + d, 0, 1)), 0)
    p = np.stack(upper(u, v), 0); e = np.clip(np.minimum(np.asarray(v, float), 1 - np.asarray(v, float)) / .05, 0, 1)
    r = r * e + p * (1 - e)
    return r[0], r[1], r[2]


def crumple(u, v):
    x, y, z = smooth_upper(u, v); a = TAU * np.asarray(u, float)
    f = np.clip(np.cos(a), 0, 1) ** 1.5
    bend = np.exp(-((v - .42) / .10) ** 2) * (1 - f * .5) * np.sin(v * 70 + 2 * np.sin(a)) * .014 + np.exp(-((v - .80) / .12) ** 2) * np.sin(v * 48 + 3 * np.cos(a)) * .010
    return x + bend * np.sin(a), y, z + bend * .5


S = smooth_upper


def strip(u0, u1, v0, v1):
    return lambda a, b: (u0 + (u1 - u0) * a, v0 + (v1 - v0) * b)


def build():
    a = Asset("sneaker"); a.floor = True
    n = lambda q, k=40, f=5: k if q == 1 else k * f

    def band(q, levels, grow):
        """A ring round the shoe: heights and how far out."""
        L_ = soft_line([(g, z) for g, z in zip(grow, levels)], q, 1, 4)
        k = len(L_) - 1
        def fn(u, v):
            t = v * k; i = np.minimum(t.astype(int), k - 1); w = t - i; gg = np.array(L_)
            g, z = gg[i, 0] * (1 - w) + gg[i + 1, 0] * w, gg[i, 1] * (1 - w) + gg[i + 1, 1] * w
            x, y = outline(u, g); return x, y, z
        return sheet(fn, n(q), k, loop=True)

    def under(q):
        c = np.stack(outline(np.linspace(0, 1, n(q, 40, 4) + 1)[:-1], -.01), -1)
        return plate([tuple(p) for p in c], .11, .02, q).turn(x=90).move(0, 0, .055)
    a.part(under, SOLE)
    def tread(q):
        out = []
        for i in range(74):
            u = np.array([(i + .5) / 74]); x, y = outline(u, .012); x2, y2 = outline(u + .001, .012)
            out.append(box((.050, .045, .075), (0, 0, 0), .010, q).turn(z=math.degrees(math.atan2(float((y2 - y)[0]), float((x2 - x)[0])))).move(float(x[0]), float(y[0]), .055))
        return [(join(out), SOLE)]
    a.part(lambda q: band(q, [.095, .10, .13, .30, .40, .435, .43, .38], [-.03, .035, .050, .040, .030, .010, -.03, -.07]), RUBBER, lambda q: tread(q) + [
        (tube(np.stack([*outline(np.linspace(0, 1, 260)[:-1], .043), np.full(259, .255)], -1), .020, 10, 1, soft=False, closed=True), STRIPE),
        (stitches(np.stack([*outline(np.linspace(0, 1, 300), .030), np.full(300, .385)], -1), .040, .026, .0075), SEAM)])
    a.part(lambda q: sheet(crumple if q > 1 else S, n(q, 36, 5), n(q, 11, 7), loop=True), CANVAS, lambda q: [(stitches(on(S, np.linspace(.5, .5, 60), np.linspace(.18, .96, 60), .004), .03, .02, .006), SEAM)])
    # toe: a rubber cap and in front of it a strip with ribs
    a.part(lambda q: skin(S, lambda s, t: (-.165 + .33 * s, .02 + (.205 + .085 * np.sin(np.pi * s)) * t), .030, 12, 5, .16, q=q), CAP,
           lambda q: [(stitches(on(S, np.linspace(-.155, .155, 120), .02 + (.205 + .085 * np.sin(np.pi * np.linspace(.03, .97, 120))) + .022, .006), .03, .02, .007), SEAM)])
    def ribs(q):
        out = []
        for i in range(46):
            u = np.array([-.13 + .26 * i / 45]); x, y = outline(u, .062); x2, y2 = outline(u + .001, .062)
            out.append(box((.020, .02, .17), (0, 0, 0), .007, q).turn(z=math.degrees(math.atan2(float((y2 - y)[0]), float((x2 - x)[0])))).move(float(x[0]), float(y[0]), .235))
        return [(join(out), RUBBER)]
    def bumper(q):
        k = 14 if q == 1 else 80
        sec = [(.030, .125), (.068, .135), (.075, .16), (.075, .31), (.066, .335), (.030, .345)]
        return sheet(lambda s, t: (*outline(-.15 + .30 * s, np.interp(t * 5, range(6), [c[0] for c in sec]) * np.clip(np.minimum(s, 1 - s) * 14, .3, 1)), np.interp(t * 5, range(6), [c[1] for c in sec])), k, 5)
    a.part(bumper, RUBBER, ribs)
    # the sides: a facing with eyelets left and right, a strap down the heel, a reinforcement low at the heel
    for s in (-1, 1):
        a.part(lambda q, s=s: skin(S, (lambda p, t, s=s: (s * (.050 + (.055 + .03 * (1 - t)) * (p if s > 0 else 1 - p)), .40 + .57 * t)), .022, 3, 9, .14, q=q), PANEL,
               lambda q, s=s: [(stitches(on(S, s * (.050 + .055 + .03 * (1 - np.linspace(.03, .97, 90)) - .010), .40 + .57 * np.linspace(.03, .97, 90), .024), .03, .02, .006), SEAM), (stitches(on(S, np.full(90, s * .058), .40 + .57 * np.linspace(.03, .97, 90), .024), .03, .02, .006), SEAM)])
        a.part(lambda q, s=s: skin(S, (lambda p, t, s=s: ((.5 - s * .035) - s * (.13 - .05 * t) * (p if s < 0 else 1 - p), .02 + (.34 - .10 * (p if s < 0 else 1 - p)) * t)), .020, 6, 4, .14, q=q), PANEL,
               lambda q, s=s: [(stitches(on(S, (.5 - s * .035) - s * .075 * np.linspace(.05, 1.0, 60), .345 - .10 * np.linspace(.05, 1.0, 60) * .8, .022), .03, .02, .006), SEAM)])
        # the badge: a round patch with a star, on the ankle
        cu = .25 * s
        disc = lambda r, s=s, cu=cu: (lambda p, t: (cu + r / scale_at(cu, .72)[0] * (2 * p - 1) * np.sqrt(np.clip(1 - .5 * (2 * t - 1) ** 2, 0, 1)), .72 + r / scale_at(cu, .72)[1] * (2 * t - 1) * np.sqrt(np.clip(1 - .5 * (2 * p - 1) ** 2, 0, 1))))
        a.part(lambda q, d=disc(.25): skin(S, d, .020, 5, 5, .10, q=q), LINING, lambda q, d=disc(.25), cu=cu: [
            (skin(S, star(cu, .72, .20, .085), .038, 40, 6, .05, q=2, fine=1), RED),
            (stitches(on(S, *ring_on(d, .93), .022), .03, .02, .006), SEAM)])
    a.part(lambda q: skin(S, lambda p, t: (.5 + .030 * (2 * p - 1), .10 + .86 * t), .034, 3, 9, .2, q=q), RED, lambda q: [(stitches(on(S, np.full(100, .5 + o), .10 + .86 * np.linspace(.02, .98, 100), .036), .03, .02, .006), SEAM) for o in (-.024, .024)])
    # collar: a padded edge, and the inside down to the insole
    rim = lambda q: on(S, np.linspace(0, 1, n(q, 28, 4) + 1)[:-1], np.full(n(q, 28, 4), .985), -.012)
    a.part(lambda q: tube(rim(q), .048, 6 * (3 if q > 1 else 1), 1, soft=False, closed=True), PANEL)
    a.part(lambda q: sheet(lambda u, v: tuple(c for c in inside(u, v)), n(q, 24, 3), 6 if q == 1 else 24, loop=True), LINING)
    # tongue: comes up under the laces and flops forward
    def tongue(p, t, q=1):
        w = .25 + .07 * t
        base = np.array([[0, -.60, .93], [0, -.22, 1.16], [0, .10, 1.62], [0, .13, 2.02], [0, -.05, 2.30]])
        l = smooth_line(base, 12); k = np.linspace(0, 1, len(l)); y, z = np.interp(t, k, l[:, 1]), np.interp(t, k, l[:, 2]); s = 2 * p - 1
        tip = np.clip((t - .86) / .14, 0, 1); w = w * np.sqrt(1 - .55 * tip ** 2)
        free = np.stack([s * w, y + .13 * s ** 2 - .02, z - .05 * s ** 2]); k = np.clip((t - .42) / .34, 0, 1); k = k * k * (3 - 2 * k)
        flat = np.stack(S(s * .047, .40 + .74 * np.minimum(t, .78))); return tuple(flat * (1 - k) + free * k)  # low down it lies on the canvas between the two facings
    a.part(lambda q: skin(tongue, lambda p, t: (p, t), .030, 5, 10, .12, .030, q=q, puff=.02), LINING, lambda q: [(stitches(np.concatenate([on(tongue, np.full(60, .08), np.linspace(.4, .93, 60), .032), on(tongue, np.linspace(.08, .92, 30), np.full(30, .94), .032), on(tongue, np.full(60, .92), np.linspace(.93, .4, 60), .032)]), .03, .02, .006), SEAM)])
    a.part(lambda q: skin(tongue, lambda p, t: (.28 + .44 * p, .70 + .16 * t), .050, 3, 2, .2, q=q), RED)
    # eyelets and laces: five holes a side, crossed, both ends loose
    holes = {}
    for s in (-1, 1):
        for i in range(5):
            u, v = np.array([s * (.070 + .010 * (1 - i / 4))]), np.array([.46 + .115 * i])
            c = on(S, u, v, .026)[0]; d = on(S, u, v, .126)[0] - c; holes[s, i] = (c, d / np.linalg.norm(d))
            a.part(lambda q, c=c, d=d: aim(lathe([(.020, -.012), (.022, .012), (.036, .018), (.050, .010), (.052, -.012)], 9 * (3 if q > 1 else 1)), d).move(*c), brass_)
    flat = [(1.9 * math.cos(t), .55 * math.sin(t)) for t in np.linspace(0, TAU, 7)[:-1]]
    lace = lambda pts, q: tube(pts, .030, 6, 3 if q == 1 else 10, shape=flat if q == 1 else [(1.9 * math.cos(t), .55 * math.sin(t)) for t in np.linspace(0, TAU, 17)[:-1]])
    for i in range(5):
        for s in ((-1, 1) if i < 4 else (1,)):
            (p0, n0), (p1, n1) = holes[s, i], holes[-s, i + 1] if i < 4 else holes[-s, i]
            up = .085 if s > 0 else .045
            m0, m1 = p0 * .66 + p1 * .34 + np.array([0, -up, up * .9]), p0 * .34 + p1 * .66 + np.array([0, -up, up * .9])
            a.part(lambda q, L_=[p0 - n0 * .01, p0 + n0 * .035, m0, m1, p1 + n1 * .035, p1 - n1 * .01]: lace(L_, q), LACE)
    for s, pts in ((1, [(.10, -.10, .02), (.32, -.26, -.10), (.50, -.36, -.48), (.56, -.40, -.88), (.66, -.52, -1.26), (.80, -.86, -1.47), (.70, -1.20, -1.475)]), (-1, [(-.08, -.12, .03), (-.26, -.30, -.04), (-.44, -.34, -.36), (-.52, -.34, -.62), (-.56, -.40, -.78)])):
        p, d = holes[s, 4]
        L_ = [p - d * .01, p + d * .04] + [p * np.array([0, 1, 1]) + np.array([s * .22, 0, 0]) + np.array([x - s * .10, y, z]) for x, y, z in pts]
        a.part(lambda q, L_=L_: lace(L_, q), LACE)
        e, f = np.array(L_[-1]), np.array(L_[-1]) - np.array(L_[-2]); f = f / np.linalg.norm(f)
        a.part(lambda q, e=e, f=f: tube([e - f * .02, e + f * .13], .030, 7 * (2 if q > 1 else 1), 1, soft=False), RUBBER)
    a.build(1024, cage=.03, reach=.07)


brass_ = brass()


def inside(u, v):
    x, y, z = S(np.asarray(u), np.full_like(u, .985)); k = np.interp(v, [0, .15, .8, 1], [.0, .05, .10, 1.0]); d = np.interp(v, [0, .15, .8, 1], [0, -.10, -1.15, -1.18])
    return x * (1 - k), .82 + (y - .82) * (1 - k), z + d


def scale_at(cu, cv):
    """Metres for one step of u and of v at this place, so a circle comes out round."""
    h = 2e-3; P = lambda u, v: np.array([float(c) for c in S(np.array(u), np.array(v))])
    return np.linalg.norm(P(cu + h, cv) - P(cu - h, cv)) / (2 * h), np.linalg.norm(P(cu, cv + h) - P(cu, cv - h)) / (2 * h)


def star(cu, cv, big, small):
    def go(a, b):
        t = TAU * a; k = (t / (TAU / 10)); r = np.where(np.round(k) % 2 == 0, big, small)
        i = np.floor(k); w = k - i; r = np.where(i % 2 == 0, big * (1 - w) + small * w, small * (1 - w) + big * w) * b
        return cu + r / scale_at(cu, cv)[0] * np.sin(t), cv + r / scale_at(cu, cv)[1] * np.cos(t)
    return go


def ring_on(d, k):
    t = np.linspace(0, TAU, 140); c, s = np.cos(t), np.sin(t); m = np.maximum(np.abs(c), np.abs(s))
    return d(.5 + .5 * k * c / m, .5 + .5 * k * s / m)


def aim(m, d):
    d = np.array(d) / np.linalg.norm(d); a = np.cross([0, 0, 1.0], d); a = a / np.linalg.norm(a) if np.linalg.norm(a) > 1e-6 else np.array([1.0, 0, 0]); b = np.cross(d, a)
    return m.bend(lambda p: p[:, :1] * a + p[:, 1:2] * b + p[:, 2:] * d)


if __name__ == "__main__":
    build()
