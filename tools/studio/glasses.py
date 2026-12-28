"""The aliens' glasses: frames with bevels, hinges and screws, and glass that is really glass (a model of its own: NAME_lens).
One set of pictures for all of them (glasses_color, glasses_normal, glasses_orm).

Run: sh tools/studio/run.sh glasses     then python tools/studio/imports.py and import the project.
One frame per file, for the alien's LEFT eye: the middle of the eye is 0, the eye is 1 big, +x is away from the nose, the front is -y here (+Z in the game).
The game turns it round for the other eye and stretches NAME_bridge (1 wide) between the two, so they fit every face: game/scripts/alien_glasses.gd.
"""
from studio import *

RED, YELLOW, GREEN, TEAL, BLUE, PURPLE, PINK, CREAM, INK, WHITE = "#f0504a", "#fbcb3a", "#5cc065", "#48c4b8", "#4f97ea", "#8b60d4", "#f787a8", "#fff0da", "#2c2540", "#faf6ee"


def acetate(color, second=None): return Stuff(color, .20, PLAIN, second=second, blotch=.45, spread=.7, edge=.22, dirt=.55, near=.07, bump=[("noise", .5, .006)], vary=.05)
def wire(color="#f0b844"): return Stuff(color, .24, METAL, second="#c98a28", blotch=.3, spread=.5, edge=.40, dirt=.6, near=.05, bump=[("noise", .2, .003)], vary=.08)
def rubber(color, second=None): return Stuff(color, .55, PLAIN, second=second, blotch=.2, spread=.6, edge=.2, dirt=.7, near=.08, bump=[("fine", .05, .006)], vary=.06)
def paper(color): return Stuff(color, .78, PLAIN, second="#e6ddcb", blotch=.3, spread=.5, edge=.35, dirt=.5, near=.05, bump=[("fine", .06, .008)], vary=.06)
STEEL = lambda: Stuff("#d5d9e4", .28, METAL, edge=.4, dirt=.6, near=.03)


def closed(fn, many): return [fn(TAU * i / many) for i in range(many)]
def circle(r, many): return closed(lambda t: (r * math.cos(t), r * math.sin(t)), many)


def inset(outline, by):
    """The same outline, `by` smaller all round."""
    p = np.array(outline, float); a, b = np.roll(p, 1, 0), np.roll(p, -1, 0); d1, d2 = p - a, b - p
    d1 /= np.maximum(np.linalg.norm(d1, axis=1, keepdims=True), 1e-9); d2 /= np.maximum(np.linalg.norm(d2, axis=1, keepdims=True), 1e-9)
    n = np.stack([-(d1 + d2)[:, 1], (d1 + d2)[:, 0]], 1); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9); k = np.clip((n * np.stack([-d1[:, 1], d1[:, 0]], 1)).sum(1), .5, 1)
    return p + n * (by / k)[:, None]


def even(outline, many):
    """Points at even distances along an outline."""
    p = np.array(outline, float); p = np.vstack([p, p[:1]]); l = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); t = np.linspace(0, l[-1], many + 1)[:-1]
    return np.stack([np.interp(t, l, p[:, 0]), np.interp(t, l, p[:, 1])], 1)


def soften(outline, rounds=3):
    """Cuts the corners off, again and again."""
    p = np.array(outline, float)
    for _ in range(rounds):
        q = np.roll(p, -1, 0); p = np.stack([p * .75 + q * .25, p * .25 + q * .75], 1).reshape(-1, 2)
    return p


def frame(outline, wide, thick, q, base=.0, bevel=.045):
    """A rim round a hole: cut from a slab, bevelled in front and behind, with a groove for the glass. `outline` goes round to the left, evenly spaced."""
    ins = [0, bevel, wide - bevel * .8, wide, wide, wide - bevel * .8, bevel, 0]; ys = [-thick / 2 + bevel, -thick / 2, -thick / 2, -thick / 2 + bevel * .8, thick / 2 - bevel * .8, thick / 2, thick / 2, thick / 2 - bevel]
    prof = np.array(list(zip(ins, ys)), float)
    if q > 1: prof = soften(prof, 2)
    rings = np.stack([np.concatenate([inset(outline, i)[:, :1], np.full((len(outline), 1), y), inset(outline, i)[:, 1:]], 1) for i, y in prof], 0)  # around the profile, along the outline
    n, m = len(prof), len(outline); f, uv = [], []; g = lambda i, j: (i % n) * m + (j % m)
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([outline, outline[:1]]), axis=0), axis=1))]); up = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([prof, prof[:1]]), axis=0), axis=1))])
    for i in range(n):
        for j in range(m):
            f.append((g(i, j), g(i, j + 1), g(i + 1, j + 1), g(i + 1, j))); uv.append(((along[j], up[i]), (along[j + 1], up[i]), (along[j + 1], up[i + 1]), (along[j], up[i + 1])))
    v = rings.reshape(-1, 3)
    m_ = Mesh(v + np.array([0, base, 0]), f, uv)
    mid = m_.v[[k for k in f[1 * m]]]; nn = np.cross(mid[1] - mid[0], mid[2] - mid[0])  # the front face has to look forward
    if nn[1] > 0: m_.f = [t[::-1] for t in m_.f]; m_.uv = [t[::-1] for t in m_.uv]
    return clean(m_)


def pane(outline, bulge=.10, at=0.0, rings_=4):
    """The glass: a shallow dome that fills an outline. UV = its own x and z, which the glass shader reads."""
    o = np.array(outline, float); mid = o.mean(0); v, m = [[mid[0], at - bulge, mid[1]]], len(o)
    for k in range(1, rings_ + 1):
        s = k / rings_
        for x, z in o: v.append([mid[0] + (x - mid[0]) * s, at - bulge * (1 - s * s), mid[1] + (z - mid[1]) * s])
    f = [(0, 1 + j, 1 + (j + 1) % m) for j in range(m)]
    for k in range(1, rings_):
        for j in range(m): a, b = 1 + (k - 1) * m, 1 + k * m; f.append((a + j, b + j, b + (j + 1) % m, a + (j + 1) % m))
    v = np.array(v)
    if (o[:, 0] * np.roll(o[:, 1], -1) - np.roll(o[:, 0], -1) * o[:, 1]).sum() < 0: f = [x[::-1] for x in f]  # which way the outline goes round, all of it together
    return Mesh(v, f, [tuple((v[i][0], v[i][2]) for i in x) for x in f])


def arm(a, stuff, x, z, high=.13, wide=.075, long=1.62, screws=True):
    """The hinge with its two screws, and the arm that goes back past the head."""
    a.part(lambda q: box((.20, .20, high * 1.9), (x + .06, .02, z), .035, q), stuff)
    if screws:
        a.part(lambda q: outward(lathe([(0, 0), (.040, .004), (.040, .020), (.030, .032), (0, .034)], 8 if q == 1 else 28).turn(x=90)).move(x + .06, -.076, z), STEEL(), lambda q: [(box((.052, .010, .010), (x + .06, -.112, z), .002, 1), Stuff("#5a5f70", .5, METAL, edge=0))])
    a.part(lambda q: lathe(soft_line([(0, -high * .8), (.050, -high * .8), (.055, -high * .7), (.055, high * .7), (.050, high * .8), (0, high * .8)], q, 1, 3), 8 if q == 1 else 28).move(x + .165, .10, z), STEEL(),
           lambda q: [(lathe([(.056, k - .008), (.049, k), (.056, k + .008)], 28).move(x + .165, .10, z), Stuff("#5a5f70", .5, METAL, edge=0)) for k in (-high * .25, high * .25)])
    def cut(q): return [(np.sign(math.cos(t)) * abs(math.cos(t)) ** .55 * wide * 20, np.sign(math.sin(t)) * abs(math.sin(t)) ** .55 * high * 20) for t in np.linspace(0, TAU, (8 if q == 1 else 40) + 1)[:-1]]
    a.part(lambda q: outward(tube([(x + .175, .11, z), (x + .19, .45, z), (x + .185, 1.05, z), (x + .165, long, z - .05)], [.05, .05, .052, .043], 8, 2 if q == 1 else 6, shape=cut(q), up=(0, 0, 1))), stuff, sharp=80)


def bridge(a, name, stuff, r=.13, bend_=.16, tall=1.0, front=0.0):
    a.begin(f"glasses_{name}_bridge")
    def cut(q): return [(np.sign(math.cos(t)) * abs(math.cos(t)) ** .7, tall * np.sign(math.sin(t)) * abs(math.sin(t)) ** .7) for t in np.linspace(0, TAU, (8 if q == 1 else 40) + 1)[:-1]]
    a.part(lambda q: outward(tube([(-.50, front + .03, 0), (-.27, front - .010, bend_ * .75), (0, front - .020, bend_), (.27, front - .010, bend_ * .75), (.50, front + .03, 0)], [r * .92, r * .94, r * .90, r * .94, r * .92], 8, 1 if q == 1 else 8, shape=cut(q), up=(0, 0, 1))), stuff, sharp=80)


def pad(a, x, z):
    """What rests on the nose."""
    a.part(lambda q: ball((.055, .035, .12), (x, .10, z), 10, 1 if q == 1 else 3), Stuff("#f6e9d8", .25, PLAIN, edge=.1, dirt=.4))


# ---- one pair after the other -----------------------------------------------------------------------------------------------

def round_(a):
    a.begin("glasses_round"); g = wire()
    a.part(lambda q: tube([(x * 1.13, 0, z * 1.13) for x, z in circle(1, 36 if q == 1 else 180)], .098, 8 if q == 1 else 32, 1, closed=True, soft=False, up=(0, 1, 0)), g, lambda q: [(tube([(x * 1.13, -.094, z * 1.13) for x, z in circle(1, 200)], .012, 8, 1, closed=True, soft=False), wire("#fbdc8e"))], sharp=80)
    arm(a, g, 1.17, .10, .075, .055); pad(a, -1.02, -.36)
    a.bare("glasses_round_lens", pane(circle(1.06, 32), .10)); bridge(a, "round", g, .088, .20)


def shades(a):
    a.begin("glasses_shades"); s = acetate(INK, "#4a3a72")
    out = lambda q: even(soften([(1.22, .98), (-1.10, .98), (-1.14, .55), (-1.02, -.55), (-.62, -.98), (.55, -1.02), (1.10, -.62), (1.26, .35)], 4), 40 if q == 1 else 200)
    a.part(lambda q: frame(out(q), .20, .30, q), s, sharp=50)
    a.part(lambda q: join([ball((.040, .022, .040), (.98 + k * .11, -.150, .72 - k * .03), 8, 1 if q == 1 else 3) for k in (0, 1)]), STEEL())
    arm(a, s, 1.17, .52, .16, .075); a.bare("glasses_shades_lens", pane(inset(out(1), .17), .08)); bridge(a, "shades", s, .125, .08, 1.35)


def star_line(r, inner, points=5): return [(r * (1 if i % 2 == 0 else inner) * math.sin(-TAU * i / (2 * points)), r * (1 if i % 2 == 0 else inner) * math.cos(TAU * i / (2 * points))) for i in range(2 * points)]


def stars(a):
    a.begin("glasses_stars"); s = acetate(YELLOW, "#f3a722")
    out = lambda q: even(soften(star_line(1.80, .66), 3), 60 if q == 1 else 240)
    a.part(lambda q: frame(out(q), .24, .28, q), s, sharp=50); a.bare("glasses_stars_lens", pane(inset(out(1), .21), .10))
    arm(a, s, 1.16, .46, .12, .07); bridge(a, "stars", s, .125, .12, 1.15)


def hearts(a):
    a.begin("glasses_hearts"); s = acetate(RED, "#d62f4c")
    line = [(16 * math.sin(t) ** 3 / 13.0, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 12.2 + .02) for t in np.linspace(TAU, 0, 120)[:-1]]
    out = lambda q: even(soften(even(line, 60), 4), 48 if q == 1 else 220)
    a.part(lambda q: frame(out(q), .19, .30, q), s, sharp=50); a.bare("glasses_hearts_lens", pane(inset(out(1), .16), .09))
    arm(a, s, 1.14, .46, .12, .07); bridge(a, "hearts", s, .125, .12, 1.15)


def cinema(a):
    """Folded from card, printed along the edge, with a film in every window."""
    a.begin("glasses_cinema"); p = paper(WHITE)
    a.part(lambda q: plate(rounded(2.68, 1.96, .20, 3 if q == 1 else 8), .13, .030, q, [rounded(1.96, 1.30, .17, 3 if q == 1 else 8)[::-1]]), p,
           lambda q: [(join([box((.13, .012, .055), (-1.12 + .28 * k, -.068, side * .86), .004, 1) for k in range(9) for side in (-1, 1)]), Stuff(INK, .7, PLAIN, edge=0))], sharp=40)
    a.part(lambda q: box((.085, 1.66, .74), (1.355, .90, .14), .022, q), p, lambda q: [(box((.012, 1.30, .10), (1.397, .95, .14 + k), .003, 1), Stuff(c, .7, PLAIN, edge=0)) for k, c in ((.10, RED), (-.10, BLUE))] + [(box((.012, .014, .74), (1.397, .18, .14), .003, 1), Stuff("#cfc4b2", .8, PLAIN, edge=0))])
    a.bare("glasses_cinema_lens", pane(even(rounded(2.02, 1.36, .17, 3), 28), .012, .0))
    a.begin("glasses_cinema_bridge"); a.part(lambda q: plate(soften([(-.56, .74), (-.56, -.16), (-.26, -.16), (-.10, .10), (.10, .10), (.26, -.16), (.56, -.16), (.56, .74)], 0 if q == 1 else 2), .12, .028, q), p, sharp=40)


def goggles(a):
    """For the bath: a soft cup that sits on the face, a hard ring, a strap with a buckle."""
    a.begin("glasses_goggles")
    ringed = lambda r, y, w, d: (lambda q: tube([(x * r, y, z * r * .955) for x, z in circle(1, 34 if q == 1 else 170)], 1.0, 8, 1, closed=True, soft=False, up=(0, 1, 0), shape=[(w * math.cos(t), d * math.sin(t)) for t in np.linspace(0, TAU, (8 if q == 1 else 36) + 1)[:-1]]))
    a.part(ringed(1.20, .06, .20, .25), rubber(TEAL, "#33a79f"), sharp=80); a.part(ringed(1.20, -.20, .135, .085), acetate("#ff8f3a", "#f0701c"), sharp=80)
    a.part(lambda q: join([ball((.034, .020, .034), (1.20 * math.sin(t), -.280, 1.146 * math.cos(t)), 8, 1 if q == 1 else 3) for t in np.linspace(0, TAU, 9)[:-1]]), STEEL())
    a.part(lambda q: box((.18, .16, .74), (1.42, .10, 0), .05, q), acetate("#ff8f3a", "#f0701c"), sharp=60)
    a.part(lambda q: outward(tube([(1.45, .12, 0), (1.50, .50, 0), (1.46, 1.1, 0), (1.40, 1.66, 0)], .05, 8, 2 if q == 1 else 6, shape=[(np.sign(math.cos(t)) * abs(math.cos(t)) ** .5 * 1.1, np.sign(math.sin(t)) * abs(math.sin(t)) ** .5 * 6.0) for t in np.linspace(0, TAU, (8 if q == 1 else 40) + 1)[:-1]], up=(0, 0, 1))), rubber(INK),
           lambda q: [(join([box((.012, 1.0, .018), (1.542, .95, z), .003, 1) for z in (-.12, 0, .12)]), rubber("#5a4d80"))], sharp=80)
    a.bare("glasses_goggles_lens", pane([(x, z * .955) for x, z in circle(1.10, 32)], .13, -.20)); bridge(a, "goggles", acetate("#ff9d4d", "#f0701c"), .13, .03, 1.1, -.10)


def cat(a):
    a.begin("glasses_cat"); s = acetate(PURPLE, "#6a3fc0")
    line = [(.98, 1.04), (.30, .98), (-.55, .98), (-1.08, .62), (-1.22, .02), (-1.02, -.62), (-.45, -1.02), (.28, -1.05), (.88, -.74), (1.20, -.12), (1.42, .62), (1.78, 1.30), (1.66, 1.32)]
    out = lambda q: even(soften(line, 3), 46 if q == 1 else 220); hole = lambda q: even(closed(lambda t: (-.02 + .98 * math.cos(t), -.04 + .84 * math.sin(t)), 100), 46 if q == 1 else 220)
    a.part(lambda q: slab(out(q), hole(q), .26, .045, q), s, sharp=50)
    for x, z, r, c in ((1.42, 1.02, .115, "#ffe27a"), (1.15, .88, .072, "#ffd9ec"), (.92, .84, .055, "#ffd9ec")):
        a.part(lambda q, x=x, z=z, r=r: ring(r, r * .28, 10, 5, 1 if q == 1 else 3).move(x, -.135, z), wire()); a.part(lambda q, x=x, z=z, r=r: outward(ball((r * .92, r * .92, r * .6), (0, 0, 0), 8, 1).turn(x=90)).move(x, -.135, z), Stuff(c, .08, PLAIN, edge=.3, dirt=.3), sharp=12)
    arm(a, s, 1.24, .46, .12, .07, screws=False); a.bare("glasses_cat_lens", pane(inset(hole(1), -.03), .09)); bridge(a, "cat", s, .12, .12, 1.1)


def slab(outer, inner, thick, bevel, q):
    """A slab between two outlines with the same number of points, bevelled."""
    o, i = np.array(outer), np.array(inner); k = [int(np.argmin(((o[0] - i) ** 2).sum(1)))][0]; i = np.roll(i, -k, 0)
    best = min(range(-4, 5), key=lambda s: ((o - np.roll(i, s, 0)) ** 2).sum()); i = np.roll(i, best, 0)
    steps = 1 if q == 1 else 5; loops = []
    def side(line, sign, order):
        out = []
        for t in np.linspace(0, math.pi / 2, steps + 1): out.append((inset(line, sign * bevel * (1 - math.sin(t))), thick / 2 - bevel * (1 - math.cos(t))))
        return out if order else out[::-1]
    fo, fi = side(o, 1, True), side(i, -1, True)
    loops = [(l, -y) for l, y in fo] + [(l, y) for l, y in fo[::-1]] + [(l, y) for l, y in fi] + [(l, -y) for l, y in fi[::-1]]
    n, m = len(loops), len(o); v = np.concatenate([np.stack([l[:, 0], np.full(m, y), l[:, 1]], 1) for l, y in loops]); f, uv = [], []; al = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([o, o[:1]]), axis=0), axis=1))])
    up = np.concatenate([[0], np.cumsum([np.linalg.norm(np.concatenate([loops[(a + 1) % n][0] - loops[a][0], np.full((m, 1), loops[(a + 1) % n][1] - loops[a][1])], 1), axis=1).mean() for a in range(n)])])
    for a in range(n):
        for j in range(m):
            b, c = (a + 1) % n, (j + 1) % m; f.append((a * m + j, a * m + c, b * m + c, b * m + j)); uv.append(((al[j], up[a]), (al[j + 1], up[a]), (al[j + 1], up[a + 1]), (al[j], up[a + 1])))
    m_ = Mesh(v, f, uv); front_ = [t for t in f if all(abs(v[x][1] + thick / 2) < 1e-6 for x in t)][0]; w = v[list(front_)]
    if np.cross(w[1] - w[0], w[2] - w[0])[1] > 0: m_.f = [t[::-1] for t in m_.f]; m_.uv = [t[::-1] for t in m_.uv]
    return clean(m_)


def monocle(a):
    """One is enough for a gentleman. A milled edge, a string of beads, a red stone at the end."""
    a.begin("glasses_monocle"); g = wire()
    a.part(lambda q: tube([(x * 1.15, 0, z * 1.15) for x, z in circle(1, 36 if q == 1 else 180)], .115, 8 if q == 1 else 32, 1, closed=True, soft=False, up=(0, 1, 0)), g,
           lambda q: [(join([box((.05, .15, .020), (1.262, 0, 0), .006, 1).turn(y=360 * k / 96) for k in range(96)]), g)], sharp=80)
    a.part(lambda q: ring(.10, .030, 12, 6, 1 if q == 1 else 3).move(1.26, 0, -.26), g)
    path = smooth_line([(1.30, 0, -.36), (1.40, .01, -.72), (1.47, .02, -1.16), (1.42, .02, -1.62), (1.26, .02, -2.02), (1.08, .02, -2.30)], 24); l = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    for d in np.linspace(.04, l[-1] - .02, 13):
        p = [float(np.interp(d, l, path[:, k])) for k in range(3)]; a.part(lambda q, p=p: ball(.072, p, 7, 1 if q == 1 else 3), g)
    a.part(lambda q: outward(ball((.17, .17, .13), (0, 0, 0), 8, 1).turn(x=90)).move(1.02, .02, -2.44), Stuff("#e8304a", .08, PLAIN, edge=.3, dirt=.3), sharp=12); a.part(lambda q: ring(.17, .040, 14, 6, 1 if q == 1 else 3).move(1.02, .02, -2.44), g)
    a.bare("glasses_monocle_lens", pane(circle(1.07, 32), .13))


def sticks(a):
    """Ice cream sticks and glue. You can see through, more or less."""
    a.begin("glasses_sticks"); wood = lambda c, d: Stuff(c, .62, PLAIN, second=d, blotch=.5, spread=.5, edge=.45, dirt=.6, near=.06, bump=[("grain_u", .10, .016)], vary=.08)
    a.part(lambda q: frame(even(rounded(2.54, 2.14, .44, 4 if q == 1 else 12), 40 if q == 1 else 200), .23, .24, q), acetate(GREEN, "#3f9d4c"), sharp=50)
    for z, c, d, lean in ((.44, PINK, "#e4608a", 2.5), (.0, YELLOW, "#eda724", -1.5), (-.44, BLUE, "#3874c8", 1.0)):
        a.part(lambda q, z=z, lean=lean: plate(rounded(2.52, .24, .119, 3 if q == 1 else 8), .075, .022, q).turn(y=lean).move(0, -.135, z), wood(c, d), sharp=60)
        a.part(lambda q, z=z: join([ball((.10, .045, .06), (s * 1.12, -.165, z - .03), 8, 1 if q == 1 else 3) for s in (-1, 1)]), Stuff("#fff6e2", .15, PLAIN, edge=.1, dirt=.4))
    arm(a, acetate(GREEN, "#3f9d4c"), 1.20, .38, .12, .07); bridge(a, "sticks", acetate(GREEN, "#3f9d4c"), .13, .05, 1.2)


if __name__ == "__main__":
    a = Asset("glasses", "glasses")
    for make in (round_, shades, stars, hearts, cinema, goggles, cat, monocle, sticks): make(a)
    a.build(1024, margin=5, cage=.035, reach=.11)
