"""The aliens' hats: things they found in the bedroom, built in layers. One set of pictures for all of them (hats_color, hats_normal, hats_orm).

Run: sh tools/studio/run.sh hats     then python tools/studio/imports.py and import the project.
A hat stands on z = 0 with its middle on the axis, about 0.24 wide to each side: that is one alien head. Front is -y here, +Z in the game.
Where it sits on each alien: game/assets/characters/fit/. Names and order: game/scripts/alien_hat.gd.
"""
from studio import *

RED, ORANGE, YELLOW, GREEN, TEAL, BLUE, PURPLE, PINK, CREAM, DARK, WHITE = "#ee5148", "#ff8d3c", "#ffd743", "#5fbd5a", "#4cc3b5", "#4f97ea", "#8f66d6", "#f787a8", "#fff0da", "#332c48", "#faf6ee"


def felt(color, second=None, paint=None): return Stuff(color, .88, CLOTH, second=second, blotch=.30, spread=.12, edge=.10, dirt=.65, near=.020, bump=[("noise", .05, .0040), ("fine", .012, .0014)], vary=.05, paint=paint)
def card(color, second=None, paint=None, rough=.62): return Stuff(color, rough, PLAIN, second=second, blotch=.18, spread=.14, edge=.40, dirt=.55, near=.018, bump=[("noise", .07, .0022)], vary=.07, paint=paint)
def gum(color, second=None, rough=.38): return Stuff(color, rough, PLAIN, second=second, blotch=.16, spread=.16, edge=.24, dirt=.60, near=.022, bump=[("noise", .06, .0014)], vary=.08)
def glaze(color, rough=.14, second=None): return Stuff(color, rough, PLAIN, second=second, blotch=.12, spread=.12, edge=.12, dirt=.55, near=.018, bump=[("noise", .08, .0012)], vary=.05)
def gold(color="#f2bd4a"): return Stuff(color, .30, METAL, second="#cf8f2a", blotch=.35, spread=.09, edge=.45, dirt=.6, near=.014, bump=[("noise", .03, .0008)], vary=.10)
def thread(color): return Stuff(color, .8, CLOTH, edge=0, dirt=.15, near=.01)


def fine(q, low, times=4): return low if q == 1 else low * times


def bands(color, wide, part=.5, along=1, shift=0.0):
    """Paint: stripes, `wide` metres from one to the next."""
    def go(t, col):
        sep = t["N"]("ShaderNodeSeparateXYZ"); t["L"](t["meter"], sep.inputs[0])
        w = t["math"]("FRACT", t["math"]("ADD", t["math"]("DIVIDE", sep.outputs[along], wide), shift))
        return t["mix"](t["math"]("LESS_THAN", w, part), col, rgb(color))
    return go


def dots(color, gap, r):
    """Paint: rows of dots, every second row moved over."""
    def go(t, col):
        m = t["math"]; sep = t["N"]("ShaderNodeSeparateXYZ"); t["L"](t["meter"], sep.inputs[0]); y = m("DIVIDE", sep.outputs[1], gap * .87)
        x = m("ADD", m("DIVIDE", sep.outputs[0], gap), m("MULTIPLY", m("FLOOR", m("MODULO", y, 2.0)), .5)); dx = m("SUBTRACT", m("FRACT", x), .5); dy = m("MULTIPLY", m("SUBTRACT", m("FRACT", y), .5), .87)
        return t["mix"](m("LESS_THAN", m("ADD", m("MULTIPLY", dx, dx), m("MULTIPLY", dy, dy)), (r / gap) ** 2), col, rgb(color))
    return go


def revolve(profile):
    """The surface of a lathe as a function, to put things on. v = 0..1 along the profile, u = 0 is the front."""
    pr = np.array(soft_line(profile, 1, 4), float); l = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pr, axis=0), axis=1))]); l /= l[-1]

    def fn(u, v):
        a = TAU * np.asarray(u, float); r, z = np.interp(v, l, pr[:, 0]), np.interp(v, l, pr[:, 1])
        return r * np.sin(a), -r * np.cos(a), z
    return fn


def spot(cu, cv, ru, rv): return lambda a, b: (cu + ru * b * np.sin(TAU * a), cv + rv * b * np.cos(TAU * a))
def starry(cu, cv, ru, rv, points=5, inner=.52):
    k = lambda a: inner + (1 - inner) * np.abs(((a * points) % 1) - .5) * 2
    return lambda a, b: (cu + ru * k(a) * b * np.sin(TAU * a), cv + rv * k(a) * b * np.cos(TAU * a))
def sticker(fn, area, thick=.004): return skin(fn, area, thick, 40, 4, .06, .004, q=2, fine=1)
def level(fn, v, high, around=(0, 1), many=240): return on(fn, np.linspace(*around, many), np.full(many, v), high)


# ---- the hats ------------------------------------------------------------------------------------------------------------

def party(a):
    """Printed card rolled into a cone and glued, a crepe paper frill, a pompom of wool, foil stars."""
    side = [(.226, -.012), (.150, .185), (.075, .372), (.030, .478)]; fn = revolve(side)
    a.part(lambda q: lathe(soft_line(side, q, 1, 8), 26 * (1 if q == 1 else 4), wave=None if q == 1 else (lambda t, z: 1 + .012 * np.sin(3 * t + z * 9))), card(PINK, "#ec7098", paint=bands(CREAM, .150, .46, 1, .10)),
           lambda q: [(plate_on(fn, (.44, .47), (.0, .99), .004), card(CREAM))] + [(sticker(fn, starry(u, v, .058 / max(.3, 1.35 * (1 - v)), .062)), gold()) for u, v in ((.03, .30), (.31, .17), (.69, .20), (.90, .56), (.20, .56))])
    a.part(lambda q: lathe(soft_line([(.196, -.030), (.262, -.030), (.274, -.006), (.246, .022), (.206, .020)], q, 1, 5), 40 if q == 1 else 320, wave=lambda t, z: 1 + (.045 if q == 1 else .05) * np.sin(20 * t) * np.clip((z + .05) * 20, .3, 1)), felt("#ffd64a", "#ffc434"), sharp=70)
    wooly = felt("#ffd64a", "#ffc434"); wooly.dirt = .28
    a.part(lambda q: ball(.082, (0, 0, .492), 12, q).bend(lambda p: wool(p, (0, 0, .492), .082, q)), wooly, sharp=80)


def wool(p, c, r, q):
    if q == 1: return p
    d = p - np.array(c); n = d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
    return p + n * (r * .20 * lump(n, .16, 2) + r * .10 * lump(n, .07, 5))[:, None]


def plate_on(fn, us, vs, thick):
    """A strip that lies on a surface: the glued seam."""
    return skin(fn, lambda a, b: (us[0] + (us[1] - us[0]) * a, vs[0] + (vs[1] - vs[0]) * b), thick, 6, 40, .1, .003, q=2, fine=1)


def crown(a):
    """Gold card, a little crooked: a rolled band with rivets, seven points with a ball on each, set stones."""
    T = .016
    def zig(u): return np.abs((np.asarray(u) * 7) % 1 - .5) * 2
    def top(u): return .118 + .150 * zig(u) ** 1.08 + .010 * np.sin(TAU * np.asarray(u) + 1)
    ts, off = [0, .5, 1, 1, 1, .5, 0], [0, 0, 0, .5, 1, 1, 1]

    def wall(u, v, extra=0.0):
        k = np.asarray(v) * 6; t, o = np.interp(k, range(7), ts), np.interp(k, range(7), off)
        z = -.020 + (top(u) + .020) * t + .006 * np.sin(np.pi * o) * (t > .99); r = .235 + z * .10 + T * (.5 - o) + extra + .003 * np.sin(4 * np.pi * np.asarray(u))
        x = TAU * np.asarray(u); return r * np.sin(x), -r * np.cos(x), z
    fn = lambda u, v: wall(u, np.asarray(v) / 3)
    a.part(lambda q: sheet(wall, 28 if q == 1 else 196, 6 if q == 1 else 36, loop=True), gold("#ffc941"),
           lambda q: [(tube(np.stack(wall(np.linspace(0, 1, 393)[:-1], np.full(392, .23)), -1) + 0, .0035, 6, 1, closed=True, soft=False), gold("#ffdf83"))], sharp=60)
    band = [(.236, -.034), (.260, -.030), (.266, -.012), (.262, .022), (.268, .038), (.256, .050), (.240, .048)]; bf = revolve(band)
    a.part(lambda q: lathe(soft_line(band, q, 1, 5), 28 if q == 1 else 168), gold("#eeb03a"), lambda q: [(join([ball(.0085, on(bf, np.array([(i + .5) / 28]), np.array([.46]), .001)[0], 10, 1) for i in range(28)]), gold("#ffdf83"))])
    for i, c in enumerate((RED, BLUE, GREEN, PINK, TEAL, "#ff7a3c", PURPLE)):
        u = (i + .5) / 7; tip = i / 7; p, n = on(fn, np.array([u]), np.array([.50]), .0)[0], None; ang = math.degrees(TAU * u)
        out = np.array([math.sin(TAU * u), -math.cos(TAU * u), 0]); p = np.array([out[0] * .2505, out[1] * .2505, .088])
        a.part(lambda q, p=p, ang=ang: ring(.034, .0085, 12, 5, 1 if q == 1 else 4).turn(z=ang).move(*p), gold("#ffdf83"))
        a.part(lambda q, p=p, ang=ang: ball((.031, .024, .031), (0, 0, 0), 10, 1 if q == 1 else 1).turn(x=90).scale(1, 1, 1).turn(z=ang).move(*p), glaze(c, .10), sharp=12)
        z = float(top(np.array([tip]))[0]); r = .235 + z * .10
        a.part(lambda q, tip=tip, z=z, r=r: ball(.0205, (r * math.sin(TAU * tip), -r * math.cos(TAU * tip), z + .010), 8, 1 if q == 1 else 3), gold("#ffdf83"))


def dome(u, v, r=.272, h=.252, z0=-.020):
    f = np.asarray(v) * math.pi / 2 * .985; x = TAU * np.asarray(u)
    return r * np.cos(f) * np.sin(x), -r * np.cos(f) * np.cos(x), z0 + h * np.sin(f)


def cap(a):
    """Six sewn panels with a double row of stitches, a covered button, a bent peak with rows of sewing, a sweatband."""
    for k, c in enumerate((RED, YELLOW, BLUE, RED, YELLOW, BLUE)):
        def panel(u, v, k=k, q=1):
            x, y, z = dome((k - .5 + np.asarray(u)) / 6, v); s = 1 + (0 if q == 1 else 1) * (.012 * np.sin(np.pi * np.asarray(u)) ** .5 - .010)
            return x * s, y * s, z
        a.part(lambda q, panel=panel: sheet(lambda u, v: panel(u, v, q=q), fine(q, 4, 8), fine(q, 6, 8)), felt(c),
               lambda q, k=k: [(stitches(on(dome, np.full(60, (k + s * (.5 - .055)) / 6), np.linspace(.03, .86, 60), .004), .011, .007, .0020), thread(CREAM)) for s in (-1, 1)], sharp=80)
    a.part(lambda q: lathe(soft_line([(.250, -.046), (.272, -.044), (.281, -.030), (.280, -.004), (.271, .008), (.262, .008)], q, 1, 4), 28 if q == 1 else 168), felt("#3f7fd0"),
           lambda q: [(stitches(level(revolve([(.281, -.030), (.280, -.004)]), v, .001), .012, .008, .0020), thread(CREAM)) for v in (.05, .95)], sharp=70)

    def peak(u, v):
        s = (.5 - np.asarray(u, float)) * 2; w = np.asarray(v, float) * 6; o = np.interp(w, range(7), [0, .5, .97, 1, .97, .5, 0]); d = np.interp(w, range(7), [.5, .5, .42, 0, -.42, -.5, -.5]) * .022
        t = s * 1.22; deep = .205 * np.cos(s * np.pi / 2 * .93) ** .62
        x = .262 * np.sin(t) * (1 + .07 * o); y = -.262 * np.cos(t) - deep * o
        return x, y, -.012 + d - .30 * x ** 2 * (.35 + .65 * o) - .20 * deep * o - .55 * (deep * o) ** 2
    def over(u, v): return peak(u, np.asarray(v) / 3)
    a.part(lambda q: outward(sheet(peak, 14 if q == 1 else 84, 6 if q == 1 else 48)), felt(BLUE, "#3b7fd4"), lambda q: [(stitches(on(over, np.linspace(.06, .94, 120), np.full(120, v), .0015), .012, .008, .0020), thread(CREAM)) for v in (.34, .52, .70, .86)], sharp=70)
    a.part(lambda q: lathe([(0, .222), (.03, .222)] + soft_line([(.036, .234), (.028, .246), (.013, .250)], q, 1, 4) + [(.011, .300), (0, .304)], 10 * (1 if q == 1 else 3)), gum(DARK, rough=.3))


def cap_top(a):
    """Two twisted blades on a hub with a screw. A model of its own: it turns."""
    for s, c in ((1, YELLOW), (-1, TEAL)):
        def blade(u, v, s=s):
            t = np.asarray(v, float); w = TAU * np.asarray(u, float); wide = .062 * np.sin(np.pi * np.clip(t * .82 + .13, 0, 1)) ** .7 * np.clip((1.001 - t) * 14, 0, 1) ** .5; tilt = math.radians(30 - 0) * (1 - .45 * t)
            c_, h = wide * np.cos(w), .0085 * np.sin(w) * (1 - .4 * t) + .010 * (1 - np.cos(w) ** 2) * 0
            return s * (.018 + .262 * t), (c_ * np.cos(tilt) - h * np.sin(tilt)) * s, c_ * np.sin(tilt) + h * np.cos(tilt)
        a.part(lambda q, blade=blade: outward(sheet(blade, fine(q, 8), fine(q, 7), loop=True)), gum(c, rough=.32), sharp=80)
    a.part(lambda q: lathe([(0, -.026)] + soft_line([(.030, -.026), (.040, -.014), (.041, .014), (.032, .028), (.018, .031)], q, 1, 4) + [(0, .031)], 14 * (1 if q == 1 else 3)), gum(RED, rough=.3),
           lambda q: [(lathe([(0, .030), (.013, .031), (.014, .036), (.010, .040), (0, .040)], 24), gold()), (box((.020, .004, .004), (0, 0, .040), .001, 1), gum(DARK))])


def flower(a):
    """A clay pot with a thick rim, damp soil, and a daisy with ribbed petals on a bent stalk."""
    pot = [(.146, -.024), (.154, -.018), (.206, .190), (.208, .196), (.236, .198), (.246, .206), (.250, .262), (.242, .274), (.218, .274), (.210, .264), (.204, .214)]
    a.part(lambda q: lathe([(0, -.024)] + soft_line(pot, q, 1, 4), 26 if q == 1 else 156), Stuff("#d97a50", .78, PLAIN, second="#c4623c", blotch=.6, spread=.10, edge=.45, dirt=.7, near=.02, bump=[("noise", .05, .0022), ("fine", .012, .0014)], vary=.08),
           lambda q: [(lathe([(r + .001, z), (r + .0035, z + .003), (r + .001, z + .006)], 120), Stuff("#f2c6a4", .85, PLAIN, edge=0)) for r, z in ((.171, .060), (.176, .080))])
    a.part(lambda q: lathe([(.206, .222), (.12, .236), (0, .242)], 18 if q == 1 else 120).bend(lambda p: p if q == 1 else p + np.stack([p[:, 0] * 0, p[:, 0] * 0, .010 * lump(p, .030, 3) + .005 * lump(p, .012, 1)], 1)), Stuff("#5d3f33", .95, PLAIN, second="#3f2a25", blotch=.9, spread=.03, edge=.1, dirt=.8, near=.015, bump=[("fine", .008, .003)]))
    leafy = Stuff("#58b356", .48, LEAF, second="#3f9147", blotch=.5, spread=.06, edge=.2, dirt=.6, near=.015, bump=[("noise", .03, .001)])
    a.part(lambda q: tube([(0, 0, .22), (.022, 0, .32), (.012, -.008, .42), (-.010, -.020, .50)], [.020, .015, .013, .014], 7 * (1 if q == 1 else 3), 3 if q == 1 else 10), leafy)
    for x, y, z, yaw, size in ((.018, 0, .31, 8, 1.0), (.020, .01, .275, 176, .8)):
        def leaf(u, v):
            t = np.asarray(v, float); w = TAU * np.asarray(u, float); wide = .048 * np.sin(np.pi * np.clip(t, .015, 1) ** .72) ** .85 + .002; c, s = np.cos(w), np.sin(w)
            return .150 * t, wide * c, .070 * t - .085 * t ** 2 + .0045 * s + .22 * np.abs(wide * c) - .0055 * np.exp(-(wide * c / .004) ** 2) * (s > 0)
        a.part(lambda q, leaf=leaf, x=x, y=y, z=z, yaw=yaw, size=size: outward(sheet(leaf, fine(q, 8, 6), fine(q, 6, 6), loop=True)).scale(size).turn(z=yaw).move(x, y, z), leafy, sharp=90)
    head = lambda m: m.turn(x=16).move(-.012, -.030, .515)
    for ringed, (many, long, back, lift) in enumerate(((9, .112, .012, 0), (7, .088, -.004, .3))):
        for k in range(many):
            def petal(u, v, long=long, back=back):
                t = np.asarray(v, float); w = TAU * np.asarray(u, float); wide = .031 * np.sin(np.pi * np.clip(t * .80 + .10, 0, 1)) ** .55 * np.clip((1.0005 - t) * 9, 0, 1) ** .5; c, s = np.cos(w), np.sin(w)
                return wide * c, back - .030 * t ** 2 * 0 - .012 * np.sin(np.pi * t) - .0055 * s + .9 * (wide * c) ** 2 / .03 * .35 + (.0022 * np.cos(wide * c / .031 * 9)) * (s > 0), .030 + long * t
            a.part(lambda q, petal=petal, k=k, many=many, lift=lift: head(outward(sheet(petal, fine(q, 6, 7), fine(q, 5, 6), loop=True)).turn(y=360 * (k + lift) / many)), glaze(WHITE, .5, "#f3e4ee"), sharp=90)
    a.part(lambda q: head(ball((.044, .044, .026), (0, 0, 0), 14, 1 if q == 1 else 3).turn(x=90).move(0, -.014, 0)), felt(YELLOW, "#ee9a22"),
           lambda q: [(head(join([ball(.0042, (math.sqrt(i / 90) * .041 * math.sin(i * 2.39996), -.014 - .026 * math.sqrt(max(0, 1 - i / 92)), math.sqrt(i / 90) * .041 * math.cos(i * 2.39996)), 8, 1) for i in range(90)])), felt("#f0a42a"))])


def sock(a):
    """An old striped sock: knitted ribs at the cuff, creases where it bends, a darned toe and a patch."""
    way = [(0, .02), (-.012, .14), (-.012, .245), (.045, .365), (.17, .425), (.295, .375), (.362, .25), (.372, .16), (.373, .085)]
    rad = [.214, .212, .188, .152, .122, .108, .100, .099, .080]
    pts = [(x, .006 * math.sin(i * 1.3), z) for i, (x, z) in enumerate(way)]
    def creased(p, q):
        if q == 1: return p
        return p + np.stack([.007 * np.sin(p[:, 2] * 46 + 3 * lump(p, .16, 1) * 2 + p[:, 0] * 20) * np.clip((p[:, 2] - .22) * 8, 0, 1) * np.clip((.36 - p[:, 0]) * 9, 0, 1), .004 * lump(p, .06, 2), .006 * lump(p, .09, 4)], 1)
    a.part(lambda q: tube(pts, rad, 18 if q == 1 else 90, 2 if q == 1 else 12, caps=True).bend(lambda p: creased(p, q)), knit(TEAL, "#36a99c", bands(CREAM, .152, .36, 1, .02)), sharp=90)
    a.part(lambda q: tube([(.372, .008, .165), (.3725, .008, .10), (.373, .008, .04), (.373, .008, -.004), (.373, .008, -.030)], [.107, .110, .104, .080, .040], 16 if q == 1 else 80, 2 if q == 1 else 8), knit(ORANGE, "#f07a28"),
           lambda q: [(stitches([(.3725 + .1105 * math.cos(t), .008 + .1105 * math.sin(t), .140) for t in np.linspace(0, TAU, 80)], .014, .008, .0035), thread(CREAM))], sharp=90)
    a.part(lambda q: lathe(soft_line([(.196, -.046), (.232, -.050), (.256, -.030), (.260, .004), (.244, .036), (.214, .044), (.200, .030)], q, 1, 6), 28 if q == 1 else 280, wave=None if q == 1 else (lambda t, z: 1 + .014 * np.sin(56 * t))), knit(ORANGE, "#f07a28"), sharp=90)
    cloth_ = felt(YELLOW, "#eeb12c")
    lie = lambda p: np.stack([p[:, 0], -np.sqrt(np.maximum(.2065 ** 2 - (p[:, 0] + .008) ** 2, 0)) + p[:, 1], p[:, 2]], 1)
    a.part(lambda q: plate(rounded(.098, .088, .014, 1 if q == 1 else 4), .010, .003, q).move(.055, -.001, .135).turn(z=0).bend(lie), cloth_,
           lambda q: [(join([tube(lie(np.array([[.055 + x - dx, -.008, .135 + z - dz], [.055 + x, -.011, .135 + z], [.055 + x + dx, -.004, .135 + z + dz]])), .0028, 6, 2) for x, z, dx, dz in
                             [(sx * .049, t, .010, 0) for sx in (-1, 1) for t in (-.028, 0, .028)] + [(t, sz * .044, 0, .010) for sz in (-1, 1) for t in (-.030, 0, .030)]]), thread(RED))])


def knit(color, second, paint=None):
    s = felt(color, second, paint); s.bump = [("noise", .05, .0040), ("ribs", .0165, .0040)]; return s


def cone(a):
    """A traffic cone: a heavy rubber foot with cut corners, two bands that shine back, a worn top."""
    side = [(.196, .034), (.180, .052), (.050, .505), (.047, .522), (.036, .526), (.030, .515), (.028, .44)]; fn = revolve([(.180, .052), (.050, .505)])
    a.part(lambda q: lathe(soft_line(side, q, 1, 4) + [(0, .44)], 24 if q == 1 else 144), gum(ORANGE, "#f5752a", .46))
    for v0, v1 in ((.24, .44), (.60, .74)):
        a.part(lambda q, v0=v0, v1=v1: lathe([(.180 - .130 * v + o, .052 + .453 * v) for v, o in ((v0, -.001), (v0 + .008, .005), (v1 - .008, .005), (v1, -.001))], 24 if q == 1 else 144), Stuff("#f8f5ee", .30, PLAIN, second="#e4e8f2", blotch=.3, spread=.05, edge=.1, dirt=.4, near=.012, bump=[("ribs", .010, .0012)]))
    foot = [(-.27, -.21), (-.21, -.27), (.21, -.27), (.27, -.21), (.27, .21), (.21, .27), (-.21, .27), (-.27, .21)]
    a.part(lambda q: outward(plate(foot, .044, .010, q).turn(x=90)).move(0, 0, .004), gum(ORANGE, "#ee6c22", .50), sharp=40)
    a.part(lambda q: outward(plate([(x * .80, y * .80) for x, y in foot], .020, .007, q).turn(x=90)).move(0, 0, .032), gum("#ff9a4e", ORANGE, .46), sharp=40)


def cupcake(a):
    """A pleated paper case, a piped swirl of cream that ends in a tip, sugar sprinkles and a cherry with a stalk."""
    def pleat(q): return lambda t, z: 1 + (.050 * (2 / np.pi * np.arcsin(np.sin(20 * t))) if q == 1 else .050 * np.tanh(2.2 * np.sin(20 * t)) / .98)
    a.part(lambda q: lathe([(0, -.030)] + soft_line([(.176, -.030), (.184, -.022), (.246, .196), (.248, .204)], q, 1, 4) + [(.236, .200), (.205, .150)], 40 if q == 1 else 320, wave=pleat(q)), card(BLUE, "#3d80d6", rough=.5), sharp=32)
    a.part(lambda q: lathe(soft_line([(.205, .150), (.232, .186), (.226, .222), (.150, .250)], q, 1, 4) + [(0, .26)], 20 if q == 1 else 100), Stuff("#d99a58", .9, PLAIN, second="#b97538", blotch=.7, spread=.03, edge=.1, dirt=.7, near=.02, bump=[("fine", .012, .004)]), seen=.5)
    def cream(u, v, fine=False):
        """One dome of piped cream: a ridge that climbs round it, with the grooves of the nozzle in it."""
        turn = TAU * u; r = .232 * (1 - v ** 1.25) ** .80; z = .196 + .262 * v ** .92; up = np.radians(4 + 62 * v)
        lap = 3.4 * v - u; ridge = np.abs(np.sin(np.pi * lap)) ** .55; out = (.046 * (1 - v) ** .55 + .004) * ridge
        if fine: out = out + .0050 * (1 - v) ** .4 * np.cos(TAU * lap * 5) * ridge
        out = out * np.clip(v / .05, .25, 1); r = r + out * np.cos(up); z = z + out * np.sin(up) - .012 * (1 - np.clip(v / .05, 0, 1))
        return r * np.sin(turn), -r * np.cos(turn), z
    a.part(lambda q: sheet(lambda u, v: cream(u, v, q > 1), 26 if q == 1 else 200, 18 if q == 1 else 150, loop=True), Stuff("#ffc3d4", .42, PLAIN, second="#ff9fbb", blotch=.35, spread=.08, edge=.30, dirt=.7, near=.024, bump=[("noise", .04, .0015)]), sharp=80)
    a.part(lambda q: ball(.054, (0, 0, .468), 14, 1 if q == 1 else 3).bend(lambda p: p - np.stack([p[:, 0] * 0, p[:, 0] * 0, .020 * np.exp(-((p[:, 0] ** 2 + p[:, 1] ** 2) / .018 ** 2)) * (p[:, 2] > .468)], 1)), glaze("#e0263a", .10, "#b3102c"))
    a.part(lambda q: tube([(0, 0, .500), (.010, .004, .535), (.034, .010, .565)], [.0055, .0045, .0075], 5 if q == 1 else 14, 3 if q == 1 else 8), gum("#6a8f3a", rough=.5))
    colors = (YELLOW, TEAL, PURPLE, WHITE, RED, BLUE)
    for k in range(18):  # sugar, on the ridges
        v = .10 + .72 * (k / 17) ** 1.1; u = (3.4 * v - .5 + (k * 5 % 4)) % 1.0 if k % 2 else (3.4 * v - .42) % 1.0
        e = 1e-3; at, du, dv = (np.array(cream(np.float64(a_), np.float64(b_))) for a_, b_ in ((u, v), (u + e, v), (u, v + e))); d = np.cross(du - at, dv - at); d /= np.linalg.norm(d); at = at + d * .004
        side = np.cross(d, [0, 0, 1.0]); side /= np.linalg.norm(side); w = side * math.cos(k * 2.1) + np.cross(side, d) * math.sin(k * 2.1)
        a.part(lambda q, at=at, w=w: tube([at - w * .017, at + w * .017], .0072, 5 if q == 1 else 14, 1), gum(colors[k % 6], rough=.28))


def duck(a):
    """A bath duck: poured in one, with a neck that runs over into the body, feathers pressed into the wings and a smiling bill."""
    y_ = gum("#ffcd33", "#ffb91f", .30)
    def body(p, q):
        x, y, z = p.T; t = np.clip((y - .10) / .19, 0, 1.3); return np.stack([x * (1 - .52 * t ** 1.6), y, z + .125 * t ** 1.7 - .016 * np.exp(-((z + .035) / .02) ** 2)], 1)
    a.part(lambda q: ball((.212, .262, .150), (0, .030, .112), 22, 1 if q == 1 else 4).bend(lambda p: body(p, q)), y_, sharp=80)
    a.part(lambda q: lathe(soft_line([(.124, .150), (.127, .196), (.117, .236), (.111, .268), (.118, .320)], q, 1, 6), 20 if q == 1 else 90).move(0, -.085, 0), y_, lambda q: [(tube([(.1215 * math.sin(t), -.085 - .1215 * math.cos(t), .233 - .012 * math.cos(t)) for t in np.linspace(0, TAU, 90)[:-1]], .003, 6, 1, closed=True, soft=False), y_)], sharp=80)
    a.part(lambda q: ball((.138, .136, .132), (0, -.100, .350), 20, 1 if q == 1 else 4), y_, sharp=80)
    a.part(lambda q: tube([(0, -.10, .465), (.010, -.095, .505), (.040, -.075, .520)], [.024, .017, .006], 6 if q == 1 else 20, 3 if q == 1 else 8), y_)
    for s in (-1, 1):
        def wing(p, q, s=s):
            x, y, z = p.T; k = np.clip((y + .02) / .16, 0, 1); z2 = z + .085 * k ** 2
            if q > 1: x = x + s * (.0075 * np.sin((y * .9 + z2 * .35) * 120) * np.clip((y + .05) * 9, 0, 1))
            return np.stack([x, y, z2], 1)
        a.part(lambda q, s=s, wing=wing: ball((.040, .135, .078), (0, 0, 0), 14, 1 if q == 1 else 5).bend(lambda p: wing(p, q)).turn(z=s * 8, x=-8).move(s * .200, .050, .150), gum("#ffe06a", "#ffcb38", .32), sharp=80)
        a.part(lambda q, s=s: ball((.026, .012, .034), (0, 0, 0), 12, 1 if q == 1 else 3).turn(z=s * 32).move(s * .066, -.216, .388), glaze("#2b2440", .08), lambda q, s=s: [(ball((.0085, .006, .010), (s * .060, -.2275, .401), 14, 1), glaze("#ffffff", .1))])
    bill = Stuff(ORANGE, .30, PLAIN, second="#f36f22", blotch=.3, spread=.08, edge=.2, dirt=.6, near=.015, bump=[("noise", .04, .001)])
    lift = lambda p: np.stack([p[:, 0], p[:, 1], p[:, 2] + 3.2 * p[:, 0] ** 2 + .9 * np.clip(-p[:, 1] - .01, 0, 1) ** 1.6], 1)
    a.part(lambda q: ball((.070, .070, .021), (0, 0, 0), 14, 1 if q == 1 else 4).bend(lift).move(0, -.232, .338), bill, lambda q: [(ball((.004, .009, .003), (s * .018, -.262, .3595), 8, 1), gum("#a8440f")) for s in (-1, 1)])
    a.part(lambda q: ball((.054, .054, .016), (0, 0, 0), 12, 1 if q == 1 else 4).bend(lift).move(0, -.222, .312), bill)


def plunger(a):
    """Red rubber in two steps with a rolled lip, a wooden stick that has been turned on a lathe."""
    a.part(lambda q: lathe(soft_line([(.196, -.030), (.224, -.052), (.258, -.046), (.268, -.020), (.256, .006), (.244, .014), (.240, .060), (.205, .130), (.158, .172), (.150, .180), (.136, .182), (.118, .206), (.088, .222), (.082, .236), (.078, .268), (.062, .276), (.034, .276)], q, 1, 5), 28 if q == 1 else 168), gum(RED, "#d8383a", .42),
           lambda q: [(lathe([(r, z), (r + .0035, z + .004), (r - .001, z + .008)], 160), gum("#f77a6d", rough=.42)) for r, z in ((.2435, .030), (.2425, .044))])
    wood = Stuff("#e3b27a", .55, PLAIN, second="#c48a52", blotch=.7, spread=.05, edge=.4, dirt=.6, near=.015, bump=[("grain", .018, .0020)], vary=.10)
    a.part(lambda q: lathe(soft_line([(.035, .262), (.034, .300), (.030, .330), (.030, .640), (.036, .664), (.030, .680), (.036, .700), (.043, .726), (.040, .752), (.024, .770)], q, 1, 5) + [(0, .773)], 12 if q == 1 else 60), wood, lambda q: [(lathe([(.0305, z), (.0335, z + .004), (.0305, z + .008)], 60), gum(RED)) for z in (.62, .605)])


def egg(a):
    """The upper half of a shell, just hatched: a broken edge as thick as a shell is, cracks that run up, speckles."""
    def zig(u): u = np.asarray(u); return np.abs((u * 9) % 1 - .5) * 2 * (.8 + .35 * np.sin(TAU * u * 2 + 1)) + .10 * np.sin(TAU * u * 3)
    def shell(u, v, thin=0.0):
        k = np.interp(np.asarray(v, float), [0, .25, 1], [0, 2, 8]); low = -.052 + .078 * zig(u); f0 = np.arcsin(np.clip((low - .03) / .315, -.6, .9)); t = np.interp(k, [0, 1, 2, 8], [.10, 0, .008, 1]); d = np.interp(k, [0, 1, 2], [.017, .015, 0]) + thin
        f = f0 + (math.pi / 2 * .992 - f0) * t; x = TAU * np.asarray(u); r = (.264 - d) * np.cos(f); return r * np.sin(x), -r * np.cos(x), .03 + (.315 - d) * np.sin(f)
    out = lambda u, v: shell(u, .25 + .75 * np.asarray(v))
    white = Stuff("#fbf5ea", .46, PLAIN, second="#efe2d2", blotch=.35, spread=.08, edge=.2, dirt=.55, near=.016, bump=[("fine", .010, .0010), ("noise", .06, .001)], vary=.05)
    rng = np.random.default_rng(4); spots = [(rng.random(), .10 + .62 * rng.random() ** .8, .012 + .020 * rng.random()) for _ in range(34)]
    def crack(u0, seed):
        r = np.random.default_rng(seed); k = 9; v = np.linspace(.0, .20 + .16 * r.random(), k); u = u0 + np.cumsum(np.where(np.arange(k) % 2, 1, -1) * (.006 + .010 * r.random(k))); return on(out, u, v, .0005)
    a.part(lambda q: sheet(shell, 36 if q == 1 else 180, 12 if q == 1 else 48, loop=True), white,
           lambda q: [(join([sticker(out, spot(u, v, r / max(1.65 * math.cos(v * 1.45), .35), r / .42), .0016) for u, v, r in spots]), Stuff("#8fcbd8", .46, PLAIN, second="#74b7c8", blotch=.3, spread=.05, edge=0)),
                      (join([tube(crack(u, s), .0024, 5, 1, soft=False) for u, s in ((.055, 1), (.27, 2), (.50, 3), (.72, 4), (.94, 6))]), Stuff("#a08a86", .8, PLAIN, edge=0))], sharp=60)


def cup(a):
    """A tea cup upside down: glazed, with a foot ring, a painted rim with a gold line and a handle for an ear."""
    side = [(.226, .004), (.238, -.022), (.252, -.024), (.260, -.012), (.2575, .040), (.243, .125), (.220, .200), (.190, .252), (.158, .278), (.128, .284), (.124, .312), (.112, .318), (.096, .314), (.092, .290)]
    fn = revolve(side[3:9]); white = glaze(WHITE, .12, "#efe9f3")
    a.part(lambda q: lathe(soft_line(side, q, 1, 5) + [(0, .286)], 28 if q == 1 else 168), white,
           lambda q: [(lathe([(.2612, -.012), (.2598, .022)], 160), glaze(BLUE, .12)), (lathe([(.2596, .028), (.2590, .035)], 160), gold()), (lathe([(.128, .2875), (.1262, .300)], 120), glaze(BLUE, .12))]
           + [(sticker(fn, spot(k / 7 + .035, .42 if k % 2 else .50, .034, .13), .0012), glaze((PINK, BLUE, YELLOW)[k % 3], .12)) for k in range(7)] + [(sticker(fn, spot(k / 7 + .105, .74, .014, .045), .0012), glaze(TEAL, .12)) for k in range(7)])
    a.part(lambda q: tube([(.214, 0, .212), (.262, 0, .232), (.318, 0, .212), (.334, 0, .150), (.312, 0, .092), (.270, 0, .062), (.246, 0, .072)], [.022, .019, .017, .0165, .017, .019, .024], 8 if q == 1 else 32, 2 if q == 1 else 8, shape=[(1.25 * math.cos(t), .85 * math.sin(t)) for t in np.linspace(0, TAU, (8 if q == 1 else 32) + 1)[:-1]], up=(0, 1, 0)), white, sharp=80)


def bow(a):
    """Satin ribbon with dots, tied by somebody with mittens: two loops you can look into from the side, two tails with a notch, a knot with folds."""
    satin = Stuff(PURPLE, .40, PLAIN, second="#7a50c6", blotch=.3, spread=.10, edge=.18, dirt=.75, near=.022, bump=[("noise", .07, .0022)], vary=.06, paint=dots("#f3e3ff", .070, .0150))
    knot = Stuff("#a27be2", .40, PLAIN, second="#8558cf", blotch=.3, spread=.08, edge=.2, dirt=.8, near=.02, bump=[("noise", .05, .002)])
    for s in (-1, 1):
        def loop(u, v, s=s, q=1):
            """v: once round the loop, out in front and back behind. u: round the edge of the ribbon, which stands upright."""
            w = TAU * np.asarray(v, float); e = TAU * np.asarray(u, float); c, n = np.cos(e), np.sin(e); c, n = np.sign(c) * np.abs(c) ** .45, np.sign(n) * np.abs(n) ** .8
            out = (1 - np.cos(w)) / 2; x = .025 + .330 * out ** .85; y = -.082 * np.sin(w) * np.sin(w / 2) ** .7; h = 1e-3
            half = .034 + .098 * np.sin(np.pi * np.clip(out, 0, 1) * .60) ** 1.1; tilt = .17
            crease = .009 * np.sin(c * 6.5 + 1) * np.exp(-out * 3.2) * (q > 1); y = y + (.0065 * n + crease) * np.where(np.sin(w) >= 0, -1, 1) * np.abs(np.sin(w)) ** .3; x = x + .0065 * n * np.abs(np.cos(w / 2)) * 0 + .0065 * n * out ** 6
            z = half * c * (1 - .06 * np.cos(w)); r = np.arctan(tilt); return s * (x * np.cos(r) - z * np.sin(r)), y, .150 + x * np.sin(r) + z * np.cos(r)
        a.part(lambda q, loop=loop: outward(sheet(lambda u, v: loop(u, v, q=q), 10 if q == 1 else 80, 20 if q == 1 else 140, loop=True)), satin, sharp=70)
        def tail(u, v, s=s, q=1):
            t = np.asarray(v, float); e = TAU * np.asarray(u, float); c, n = np.cos(e), np.sin(e); c, n = np.sign(c) * np.abs(c) ** .45, np.sign(n) * np.abs(n) ** .8
            half = .026 + .044 * t ** .8; far = .050 * np.abs(c) * np.clip(t * 4 - 3, 0, 1); x = .015 + .165 * t + far * .62; z = .118 - .112 * t - far * .78
            y = -.072 - .085 * t - .020 * np.sin(np.pi * 1.6 * t) + .0065 * n + (.006 * np.sin(c * 7) * np.exp(-t * 4) if q > 1 else 0) + .0 * c
            return s * (x + half * c * .78), y, z + half * c * .62
        a.part(lambda q, tail=tail: outward(sheet(lambda u, v: tail(u, v, q=q), 10 if q == 1 else 80, 7 if q == 1 else 56, loop=True)), satin, sharp=70)
    size = np.array([.064, .076, .070])
    def tied(p, q):
        p = np.sign(p) * np.abs(p / size) ** .82 * size
        return p if q == 1 else p * (1 + .050 * np.sin(p[:, 2:] * 95 + p[:, :1] * 14))
    a.part(lambda q: ball(tuple(size), (0, 0, 0), 14, 1 if q == 1 else 5).bend(lambda p: tied(p, q)).move(0, -.022, .150), knot, sharp=80)


if __name__ == "__main__":
    a = Asset("hats", "hats")
    for make in (party, crown, cap, cap_top, flower, sock, cone, cupcake, duck, plunger, egg, cup, bow):
        a.begin("hat_" + make.__name__); make(a)
    a.build(2048, margin=8, cage=.010, reach=.032)
