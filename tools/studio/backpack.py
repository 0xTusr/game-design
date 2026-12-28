"""A purple rucksack, stuffed and half open: stitched pieces with piping, a pocket with a flap and a buckle, zippers with teeth and a pull, padded straps, books and a ruler that look out. 3 m."""
from wood import *

PURPLE = cloth(PLUM, "#5d3ea3"); LIGHT = cloth("#8a68cc", "#7b58c0"); BASE = Stuff("#3c2b63", .70, PLAIN, second="#332454", blotch=.4, edge=.3, dirt=.6, near=.05, bump=[("fine", .05, .006)], vary=.08)
PIPE = Stuff(LIME, .55, PLAIN, edge=.2, dirt=.5, near=.04); PAD = cloth("#4b3580", "#412d72"); LINING = cloth("#f0b7d0", "#dc9cb9")
TAPE = Stuff("#2f2350", .85, CLOTH, edge=.1, dirt=.5); TOOTH = Stuff("#dfe3ea", .30, METAL, edge=.3, dirt=.5, near=.02); SEAM = Stuff("#cdb6f2", .85, CLOTH, edge=0, dirt=.1)
BRASS = brass(); PAPER = Stuff("#fff4de", .9, PLAIN, second="#eadbbd", blotch=.5, spread=.05, edge=0, dirt=.5, bump=[("grain_u", .02, .006)])
TOP = 2.36


def body(u, v):
    """v = 0 at the floor, 1 at the opening. A box that has been filled until its sides are round."""
    a = TAU * np.asarray(u, float); v = np.asarray(v, float)
    c, s = np.sin(a), -np.cos(a)                                   # u = 0 is the front (-y)
    k = .62; cx, sy = np.sign(c) * np.abs(c) ** k, np.sign(s) * np.abs(s) ** k
    w = np.interp(v, np.linspace(0, 1, 9), [.98, 1.22, 1.34, 1.38, 1.36, 1.30, 1.20, 1.06, .94]); d = np.interp(v, np.linspace(0, 1, 9), [.66, .84, .93, .96, .94, .88, .79, .67, .56])
    w = w * (1 + .012 * np.sin(5 * a + 3 * v)); d = d * (1 + .02 * np.sin(3 * a + 5 * v))
    z = .02 + TOP * v + .10 * np.abs(cx) ** 2 * v ** 3 - .05 * v ** 4 * (s < 0) * np.abs(s) ** 2
    return w * cx, d * sy + .06 * v, z


def soft(u, v):
    r = 0
    for dv, w in ((-.05, .2), (-.025, .2), (0, .2), (.025, .2), (.05, .2)):
        r = r + w * np.stack(body(u, np.clip(np.asarray(v, float) + dv, 0, 1)), 0)
    p = np.stack(body(u, v), 0); e = np.clip(np.minimum(np.asarray(v, float), 1 - np.asarray(v, float)) / .05, 0, 1)
    r = r * e + p * (1 - e); return r[0], r[1], r[2]


def crumple(u, v):
    x, y, z = soft(u, v); a = TAU * np.asarray(u, float)
    w = .022 * np.sin(v * 21 + 2.3 * np.sin(2 * a)) * np.sin(3 * a + 1) * np.sin(np.pi * v) + .016 * lump(np.stack(np.broadcast_arrays(x, y, z), -1).reshape(-1, 3), .42, 4).reshape(np.shape(x)) * np.sin(np.pi * v)
    r = np.maximum(np.hypot(x, y), 1e-6); return x + w * x / r, y + w * y / r, z


def zipper(line, face, q, pull=None):
    """A track along a line: tape, two rows of teeth, a slider with a pull tab. `face`: which way is out, per point."""
    return None


def track(a, fn, uv, high, pull_at, w=.055):
    """Zipper along a path (u(t), v(t)) on the surface."""
    t = np.linspace(0, 1, 26); path = on(fn, *uv(t), high)
    a.part(lambda q: tube(path if q == 1 else on(fn, *uv(np.linspace(0, 1, 160)), high), w, 6 if q == 1 else 12, 1, soft=False, shape=None if q == 1 else None).bend(lambda p: p), TAPE, lambda q: teeth(fn, uv, high, w))
    p, p2 = on(fn, *uv(np.array([pull_at])), high + w * .9)[0], on(fn, *uv(np.array([pull_at + .01])), high + w * .9)[0]
    n = on(fn, *uv(np.array([pull_at])), high + w * .9 + .1)[0] - p
    a.part(lambda q: box((.13, .15, .05), (0, 0, 0), .02, q).bend(lambda c: base(c, p2 - p, n)).move(*p), BRASS)
    drop = p + n / np.linalg.norm(n) * .035
    a.part(lambda q: ring(.045, .012, 12, 5, 1 if q == 1 else 3).turn(y=90).move(*(drop + np.array([0, -.01, -.03]))), BRASS)
    a.part(lambda q: plate(rounded(.10, .30, .045, 4), .035, .012, q, [rounded(.035, .06, .015, 3, (0, .10))[::-1]]).turn(x=-8, y=7).move(*(drop + np.array([.01, -.035, -.20]))), PIPE)


def teeth(fn, uv, high, w):
    t = np.linspace(.004, .996, 420); p = on(fn, *uv(t), high + w * .80); long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    out = []; k = int(long[-1] / .048)
    for i in range(k):
        for side in (-1, 1):
            d = (i + .5 + .25 * side) / k * long[-1]; q = np.array([np.interp(d, long, p[:, c]) for c in range(3)]); q2 = np.array([np.interp(d + .01, long, p[:, c]) for c in range(3)])
            tt = np.interp(d, long, t); n = on(fn, *uv(np.array([tt])), high + w)[0] - on(fn, *uv(np.array([tt])), high)[0]
            out.append(box((.040, .024, .030), (side * .014, 0, 0), .006, 1).bend(lambda c, q=q, q2=q2, n=n: base(c, q2 - q, n)).move(*q))
    return [(join(out), TOOTH)]


def base(c, along, up):
    y = along / np.linalg.norm(along); z = up - y * (up @ y); z = z / np.linalg.norm(z); x = np.cross(y, z)
    return c[:, :1] * x + c[:, 1:2] * y + c[:, 2:] * z


def book(x, wide, high, deep, col, seed):
    """Cover, block of pages with a hollow edge, ribs on the back."""
    cov = paint(col, rough=.6)
    return [(lambda q: box((.05, deep, high), (x - wide / 2, 0, 0), .015, q), cov), (lambda q: box((.05, deep, high), (x + wide / 2, 0, 0), .015, q), cov),
            (lambda q: tube([(x, -deep / 2 + .01, -high / 2), (x, -deep / 2 + .01, high / 2)], wide / 2 + .02, 10 * (2 if q > 1 else 1), 1, caps=False, soft=False, shape=None), cov),
            (lambda q: box((wide - .02, deep - .08, high - .09), (x, .02, 0), .012, q), PAPER)]


def build():
    a = Asset("backpack"); a.floor = True
    n = lambda q, k, f=5: k if q == 1 else k * f
    a.part(lambda q: sheet(crumple if q > 1 else soft, n(q, 30), n(q, 11, 7), loop=True), PURPLE, sharp=80)
    a.part(lambda q: sheet(lambda u, v: tuple(c * k for c, k in zip(soft(1 - u, v * 0 + 1), (.985 * (1 - .10 * (1 - v)), .97 * (1 - .10 * (1 - v)), 1))) [:2] + (soft(1 - u, v * 0 + 1)[2] - .75 * (1 - v),), n(q, 30, 3), 3, loop=True), LINING, sharp=80)
    # a firm bottom, sewn on
    a.part(lambda q: skin(soft, lambda p, t: (p * .9999, .0 + .17 * t), .030, 30, 3, .05, q=q, fine=5), BASE, lambda q: [(stitches(on(soft, np.linspace(0, .998, 300), np.full(300, .150), .032), .045, .03, .008), SEAM)])
    # piping over the front and back edges, from the bottom up
    for u in (.115, .885, .385, .615):
        a.part(lambda q, u=u: tube(on(soft, np.full(n(q, 14, 4), u), np.linspace(.17, .985, n(q, 14, 4)), .008), .026, 6 * (2 if q > 1 else 1), 1, soft=False), PIPE,
               lambda q, u=u: [(stitches(on(soft, np.full(120, u + o), np.linspace(.18, .97, 120), .004), .04, .03, .007), SEAM) for o in (-.012, .012)])
    # the opening: a zipper that stands open all the way round, its slider at the front left
    track(a, soft, lambda t: (.04 + t * .955, np.full_like(t, .972)), .018, .06, .045)
    # front pocket: a puffed cushion with its own zipper and a flap with a strap and buckle
    pocket = softer(lambda p, t: (-.094 + .188 * p, .20 + .37 * t))
    a.part(lambda q: skin(soft, pocket, .17, 9, 8, .22, .02, q=q, puff=.14), LIGHT, sharp=80)
    pk = lambda u, v: tuple(on(soft, np.asarray(u), np.asarray(v), 0).T)
    front_ = bulge(pocket, .17, .14)
    edge = lambda t: around(t, .045)
    a.part(lambda q: tube(np.stack(front_(*edge(np.linspace(0, 1, n(q, 32, 5) + 1)[:-1])), -1), .024, 6 * (2 if q > 1 else 1), 1, soft=False, closed=True), PIPE)
    track(a, front_, lambda t: (.10 + .80 * t, .66 + .10 * np.sin(np.pi * t)), .010, .22, .040)
    flap = lambda p, t: (.02 + .96 * p, 1.02 - (.30 + .10 * np.sin(np.pi * p)) * (1 - t) )
    # the label
    a.part(lambda q: skin(front_, lambda p, t: (.36 + .28 * p, .24 + .22 * t), .030, 4, 3, .12, q=q), BASE, lambda q: [(stitches(np.stack(front_(*[c for c in box_line(.375, .625, .262, .438)]), -1) + np.array([0, -.032, 0]), .03, .022, .006), PIPE),
        (sewn(front_, .5, .345, plate([(math.sin(k * TAU / 10) * (.098 if k % 2 == 0 else .046), math.cos(k * TAU / 10) * (.098 if k % 2 == 0 else .046)) for k in range(10)], .030, .008, 4), .036), PIPE)])
    # side pockets with elastic, one with a bottle
    for s in (-1, 1):
        mid = .25 * s
        side_ = softer(lambda p, t, mid=mid: (mid - .072 + .144 * p, .19 + .30 * t), .25)
        a.part(lambda q, side_=side_: skin(soft, side_, .15, 7, 5, .22, .02, q=q, puff=.10), LIGHT, sharp=80)
        f2 = bulge(side_, .15, .10)
        a.part(lambda q, f2=f2: tube(np.stack(f2(np.linspace(.03, .97, n(q, 10, 5)), np.full(n(q, 10, 5), .95)), -1), .045, 6 * (2 if q > 1 else 1), 1, soft=False).bend(lambda p: p + np.stack([p[:, 0] * 0, p[:, 0] * 0, .010 * np.sin(p[:, 1] * 70)], -1) * (q > 1)), PAD)
    bx, by, bz = 1.47, .06, .98
    a.part(lambda q: lathe([(0, 0)] + soft_line([(.20, 0), (.235, .03), (.24, .10), (.24, .72), (.22, .82), (.13, .90), (.125, .96)], q, 1, 4), 16 * (3 if q > 1 else 1)).turn(y=2).move(bx, by, bz - .35), Stuff(MINT, .28, PLAIN, second="#62c4ae", edge=.3, dirt=.5, near=.05))
    a.part(lambda q: lathe(soft_line([(.13, .93), (.165, .94), (.17, .97), (.17, 1.10), (.15, 1.13), (0, 1.14)], q, 1, 4), 14 * (3 if q > 1 else 1), wave=(lambda t, z: 1 + (.03 * np.sin(26 * t) if q > 1 else 0))).turn(y=2).move(bx, by, bz - .35), Stuff(INK, .5, PLAIN, edge=.35, dirt=.5))
    # padded straps at the back, over the top edge and down, with their webbing and slides
    for s in (-1, 1):
        way = [(s * .42, .60, 2.36), (s * .50, .92, 2.58), (s * .62, 1.22, 2.30), (s * .74, 1.36, 1.72), (s * .84, 1.28, 1.14), (s * .88, 1.06, .72)]
        pad = lambda q, k: [(k[0] * math.cos(t), k[1] * math.sin(t)) for t in np.linspace(0, TAU, (10 if q == 1 else 40) + 1)[:-1]]
        a.part(lambda q, way=way: tube(way, [.15, .19, .20, .19, .16, .12], 10, 3 if q == 1 else 12, shape=pad(q, (1.0, .42)), up=(0, 1, 0)), PAD, sharp=80)
        a.part(lambda q, way=way, s=s: tube([way[-1], (s * .92, .92, .52), (s * .96, .82, .30)], .075, 6, 3 if q == 1 else 8, shape=pad(q, (1.0, .22)), up=(0, 1, 0)), TAPE)
        a.part(lambda q, way=way: plate(rounded(.26, .15, .04, 3), .05, .014, q, [rounded(.18, .05, .015, 2, (0, -.02))[::-1]]).turn(x=20).move(*way[-1]), BASE)
    a.part(lambda q: tube([(-.26, .56, 2.34), (-.22, .66, 2.62), (0, .70, 2.74), (.22, .66, 2.62), (.26, .56, 2.34)], [.06, .075, .085, .075, .06], 8 * (3 if q > 1 else 1), 3 if q == 1 else 10), PAD)
    # what is in it
    for i, (x, w, h, d, col, lean, turn) in enumerate([(-.44, .20, 1.25, .78, CORAL, 9, 4), (-.12, .15, 1.40, .70, SKY, 3, -3), (.14, .17, 1.12, .74, YELLOW, -4, 5)]):
        for make, stuff in book(0, w, h, d, col, i):
            a.part(lambda q, make=make, x=x, lean=lean, turn=turn, h=h: make(q).turn(x=0, y=-lean, z=turn).move(x, .06, 1.72 + h / 2 - .10), stuff)
    a.part(lambda q: plate(rounded(.17, 1.55, .02, 2), .035, .010, q).turn(y=13, z=20).move(.60, .02, 2.32), Stuff("#ffe08a", .5, PLAIN, edge=.3, dirt=.4), lambda q: [(join([box((.17 * (.5 if k % 5 else .8), .012, .010), (-.085 + .085 * (.5 if k % 5 else .8), -.018, -.7 + k * .05), .002, 1) for k in range(29)]).turn(y=13, z=20).move(.60, .02, 2.32), TAPE)])
    pen = lambda m: m.turn(y=-6, x=8).move(.44, -.26, 1.75)
    a.part(lambda q: pen(lathe([(.06, 0), (.06, 1.02), (.052, 1.03), (.020, 1.20)], 6 if q == 1 else 6)), Stuff("#ff9a4a", .4, PLAIN, edge=.4, dirt=.3), sharp=30)
    a.part(lambda q: pen(lathe([(.021, 1.19), (.004, 1.25), (0, 1.25)], 6 * (3 if q > 1 else 1))), TAPE)
    a.build(1024, cage=.04, reach=.09)


def softer(area, k=.32):
    """The same patch with its corners taken in."""
    def go(p, t):
        a, b = 2 * np.asarray(p, float) - 1, 2 * np.asarray(t, float) - 1
        return area(.5 + .5 * a * np.sqrt(1 - k * b ** 4), .5 + .5 * b * np.sqrt(1 - k * a ** 4))
    return go


def bulge(area, thick, puff):
    """The surface of a puffed patch itself, to sew things on: (a, b) on the patch."""
    def fn(p, t):
        p, t = np.clip(np.asarray(p, float), 0, 1), np.clip(np.asarray(t, float), 0, 1)
        u, v = area(p, t); d = np.minimum(np.minimum(p, 1 - p), np.minimum(t, 1 - t))
        r = thick * (np.sqrt(np.clip(1 - (1 - np.clip(d / .22, 0, 1)) ** 2, 0, 1)) * .55 + .45) + puff * 16 * p * (1 - p) * t * (1 - t)
        shp = np.shape(np.broadcast_to(u, np.shape(p))); u, v, r = (np.broadcast_to(c, shp).ravel() for c in (u, v, r))
        h = 1e-3; P = lambda uu, vv: np.stack(soft(uu, vv), -1); nn = np.cross(P(u + h, v) - P(u - h, v), P(u, v + h) - P(u, v - h)); nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-12)
        out = P(u, v) + nn * r[:, None]; return tuple(out[:, i].reshape(shp) for i in range(3))
    return fn


def around(t, inn):
    """Round the edge of a patch with soft corners."""
    c = np.array([(x + .5, y + .5) for x, y in rounded(1 - 2 * inn, 1 - 2 * inn, .16, 6)]); c = np.vstack([c, c[:1]])
    l = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]); l /= l[-1]
    return np.interp(t, l, c[:, 0]), np.interp(t, l, c[:, 1])


def box_line(a, b, c, d):
    t = np.linspace(0, 4, 121); x = np.interp(t, [0, 1, 2, 3, 4], [a, b, b, a, a]); y = np.interp(t, [0, 1, 2, 3, 4], [c, c, d, d, c]); return x, y


def sewn(fn, p, t, mesh, out):
    """A flat thing (made upright, looking to -y) laid onto the patch at (p, t)."""
    at = lambda a, b: np.array([float(np.asarray(c).ravel()[0]) for c in fn(np.array([a]), np.array([b]))])
    here, x = at(p, t), at(p + .01, t) - at(p - .01, t); x /= np.linalg.norm(x); z = at(p, t + .01) - at(p, t - .01); z -= x * (z @ x); z /= np.linalg.norm(z); y = np.cross(z, x)
    mesh.v = here - y * out + mesh.v @ np.stack([x, y, z]); return mesh


if __name__ == "__main__":
    build()
