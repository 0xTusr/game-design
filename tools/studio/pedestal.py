"""Where the crown stands: a turned wooden foot, a drum padded in velvet, gold trim, two brass posts for the sign. And the cushion, which turns by itself.
The sizes are those of the stands in the lobby (game/scripts/lobby_stand.gd): 0.64 high, the posts end at 3.25."""
from hats import *

N = 18  # padded channels round the drum


def velvet(color, second): return Stuff(color, .80, CLOTH, second=second, blotch=.35, spread=.25, edge=.22, dirt=.85, near=.07, bump=[("noise", .10, .005), ("fine", .02, .002)], vary=.06)
def lacquer(color, second): return Stuff(color, .24, PLAIN, second=second, blotch=.4, spread=.4, edge=.35, dirt=.65, near=.06, bump=[("grain_u", .06, .0015)], vary=.06)
def brass_(): return Stuff("#f0b844", .26, METAL, second="#c98a28", blotch=.3, spread=.2, edge=.45, dirt=.6, near=.04, bump=[("noise", .08, .0010)], vary=.08)


def firm(points, q, low, high):
    """Like soft_line, without the swing that a smooth line makes next to a long straight piece."""
    out = []
    for i in range(0, len(points)):
        (r0, z0), (r1, z1) = points[max(i - 1, 0)], points[i]
        if q > 1 and i and abs(z1 - z0) < .1: out += [(r0 + (r1 - r0) * (3 * t * t - 2 * t ** 3), z0 + (z1 - z0) * t) for t in (.25, .5, .75)]
        out.append((r1, z1))
    return out


def build():
    a = Asset("pedestal"); a.floor = True; G = brass_()
    foot = [(1.235, .0), (1.245, .030), (1.235, .060), (1.190, .072), (1.180, .092), (1.150, .124), (1.090, .138), (1.075, .150), (1.070, .168), (1.000, .178), (.800, .180)]
    a.part(lambda q: lathe(soft_line(foot, q, 1, 4), 44 if q == 1 else 220), lacquer("#7c2d4c", "#5c1c3a"))
    bead = lambda r, z, n, size: (lambda q: join([ball(size, (r * math.sin(TAU * i / n), -r * math.cos(TAU * i / n), z), 8, 1) for i in range(n)]))
    a.part(lambda q: ring(1.080, .020, 44, 6, 1 if q == 1 else 4).turn(x=90).move(0, 0, .182), G, lambda q: [(bead(1.152, .1235, 72, .0125)(q), G)])
    def drum(t, z):
        k = np.abs(np.sin(N / 2 * t)); mid = np.clip(1 - np.abs(z - .365) / .19, 0, 1); return 1 + (.072 * k ** .55 - .045) * (.30 + .70 * mid ** .5)
    a.part(lambda q: lathe(soft_line([(.955, .186), (.985, .235), (.998, .365), (.985, .490), (.955, .540)], q, 1, 6), N * 4 if q == 1 else N * 22, wave=drum), velvet("#ff8fbc", "#f06ca4"), sharp=70,
           extra=lambda q: [(join([ball((.022, .022, .022), ((.965) * math.sin(TAU * i / N), -(.965) * math.cos(TAU * i / N), .365), 12, 1) for i in range(N)]), G)])
    a.part(lambda q: ring(1.000, .030, 44, 8, 1 if q == 1 else 4).turn(x=90).move(0, 0, .548), G)
    a.part(lambda q: lathe(soft_line([(.985, .556), (.985, .590), (.955, .622), (.880, .634), (.45, .638)], q, 1, 5) + [(0, .638)], 44 if q == 1 else 220), velvet("#ffb3d1", "#ff98c2"),
           lambda q: [(tube([(.905 * math.sin(t), -.905 * math.cos(t), .632) for t in np.linspace(0, TAU, 161)[:-1]], .011, 8, 1, closed=True, soft=False), G), (sticker(lambda u, v: (.62 * (np.asarray(u) - .5) * 2, .62 * (np.asarray(v) - .5) * 2, .638 + 0 * np.asarray(u)), starry(.5, .5, .5, .5, 5, .46), .006), velvet("#ffd9e8", "#ffc6dc"))])
    for s in (-1, 1):
        a.part(lambda q, s=s: lathe([(0, .50)] + firm([(.115, .50), (.125, .66), (.105, .675), (.075, .690), (.062, .72), (.050, .76), (.050, .84), (.050, 1.20), (.050, 2.60), (.050, 2.97), (.050, 3.05), (.068, 3.07), (.068, 3.11), (.050, 3.13), (.050, 3.25)], q, 1, 3), 10 if q == 1 else 40).move(s * .90, .50, 0), G, seen=.6)
    a.begin("pedestal_cushion")
    a.part(lambda q: lathe(soft_line([(.215, .0), (.225, .018), (.205, .036), (.120, .048), (.060, .080), (.045, .16), (.075, .205), (.045, .250), (.045, .40), (.085, .46), (.20, .505), (.205, .525)], q, 1, 4) + [(0, .53)], 16 if q == 1 else 80), G)
    def pillow(u, v):
        th, ph = TAU * np.asarray(u, float), np.pi * (np.asarray(v, float) - .5); e = lambda c, p: np.sign(c) * np.abs(c) ** p
        x, y = e(np.cos(ph), .55) * e(np.cos(th), .50), e(np.cos(ph), .55) * e(np.sin(th), .50); corner = np.abs(x * y) ** 1.5
        return .325 * x * (1 + .07 * corner), .325 * y * (1 + .07 * corner), .640 + e(np.sin(ph), 1.05) * .135 * (1 - .80 * corner)
    def creased(m, q):
        if q == 1: return m
        def go(p):
            r = np.hypot(p[:, 0], p[:, 1]); t = np.arctan2(p[:, 1], p[:, 0]); return p + np.stack([0 * r, 0 * r, .010 * np.sin(t * 4 * 3 + 2 * lump(p, .1, 3)) * np.clip(r * 3.4 - .35, 0, 1) * np.sign(p[:, 2] - .64)], 1)
        return m.bend(go)
    a.part(lambda q: outward(creased(sheet(pillow, 24 if q == 1 else 150, 8 if q == 1 else 70, loop=True), q)), velvet("#7a4fd0", "#5f38b4"), sharp=80)
    edge = [tuple(float(c) for c in np.array(pillow(np.array([t]), np.array([.5]))).reshape(3)) for t in np.linspace(0, 1, 65)[:-1]]
    a.part(lambda q: tube(edge if q == 1 else edge, .016, 5 if q == 1 else 14, 1, closed=True, soft=False), G)
    for sx in (-1, 1):
        for sy in (-1, 1):
            a.part(lambda q, sx=sx, sy=sy: lathe([(0, .0)] + soft_line([(.034, .0), (.030, .070), (.014, .088), (.022, .104), (.016, .122)], q, 1, 4) + [(0, .126)], 8 if q == 1 else 60, wave=None if q == 1 else (lambda t, z: 1 + .07 * np.sin(14 * t) * (z < .08))).move(sx * .325, sy * .325, .525), G)
    a.build(1024, margin=5, cage=.030, reach=.10)


if __name__ == "__main__":
    build()
