"""A painted wooden block of the wall round a room, and the post at its corners. Nearly white: the room gives the colour."""
from wood import *

PAINT = Stuff("#e9e9e9", .50, PLAIN, second="#d6d6da", blotch=.35, spread=.45, edge=.50, dirt=.75, near=.06, bump=[("grain_u", .10, .005), ("noise", .24, .004)], vary=.12)
INSET = Stuff("#d9d9de", .58, PLAIN, second="#c9c9d0", blotch=.35, spread=.4, edge=.4, dirt=.75, near=.06, bump=[("grain_u", .10, .006)], vary=.10)
KNOB = Stuff("#e9e9e9", .34, PLAIN, second="#d9d9dc", blotch=.3, spread=.3, edge=.5, dirt=.6, near=.05, bump=[("noise", .3, .003)], vary=.10)


def worn(m, much, seed):
    """Little dents where it was dropped: only near an edge."""
    lo, hi = m.v.min(0), m.v.max(0); mid = (lo + hi) / 2
    def go(p):
        near = np.sort(np.minimum(p - lo, hi - p), axis=1); edge = np.exp(-(near[:, 1] / .05) ** 2)
        d = np.clip(lump(p, .16, seed) - .42, 0, 1) * edge * much
        way = mid - p; way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-9)
        return p + way * d[:, None]
    return m.bend(go)


def dense(size, at, soft, q, cut):
    return box(size, at, soft, 1 if q == 1 else q, 1 if q == 1 else cut)


def build():
    W, D, H = 1.735, .50, 1.20
    a = Asset("block"); a.floor = True
    a.part(lambda q: worn(dense((W, D - .06, H), (0, 0, H / 2), .075, q, 30), .10 if q > 1 else 0, 3), PAINT)
    for s in (-1, 1):  # front and back: a frame with a sunken field
        out = [(W - .10, H - .10)]
        a.part(lambda q, s=s: plate(rounded(W - .06, H - .06, .09, 4), .05, .02, q, [rounded(W - .36, H - .36, .06, 3)[::-1]]).turn(z=0 if s < 0 else 180).move(0, s * (D / 2 - .018), H / 2), PAINT)
        a.part(lambda q, s=s: wrap(soft_line([(0, -.030), (-.022, -.024), (-.040, .0), (-.055, .006)], q, 1, 4), W - .34, H - .34).turn(x=90).turn(z=0 if s < 0 else 180).move(0, s * (D / 2 - .010), H / 2), INSET)
    a.build(512, cage=.03, reach=.07)
    a = Asset("post"); a.floor = True
    P, T = .78, 1.44
    a.part(lambda q: worn(dense((P - .06, P - .06, T), (0, 0, T / 2), .10, q, 26), .10 if q > 1 else 0, 8), PAINT)
    a.part(lambda q: worn(dense((P + .06, P + .06, .20), (0, 0, .10), .05, q, 20), .06 if q > 1 else 0, 5), PAINT)
    a.part(lambda q: dense((P + .04, P + .04, .13), (0, 0, T - .02), .05, q, 6), PAINT)
    a.part(lambda q: lathe(soft_line([(.25, T + .03), (.27, T + .05), (.24, T + .09), (.17, T + .115), (.16, T + .14)], q, 1, 4), 16 * (3 if q > 1 else 1)), KNOB)
    a.part(lambda q: ball(.33, (0, 0, T + .42), 18, 1 if q == 1 else 3), KNOB)
    a.build(512, cage=.03, reach=.07)


if __name__ == "__main__":
    build()
