"""Two metres of panelling for the lower part of a wall: a skirting board in layers, a sunken field in a frame, and a rail on top. Repeats without a seam."""
from wood import *

LONG, HIGH = 3.0, 4.10
PAINT = Stuff("#f6ecdd", .55, PLAIN, second="#efe1cb", blotch=.25, spread=.9, edge=.35, dirt=.75, near=.09, bump=[("noise", .32, .0045), ("grain", .12, .0025)], vary=.08)
BOARD = Stuff("#fff6ea", .50, PLAIN, second="#f2e6d2", blotch=.25, spread=.9, edge=.35, dirt=.75, near=.08, bump=[("noise", .32, .004), ("grain_u", .12, .0025)], vary=.08)


def run(profile, q, high=4):
    """A moulding along x: (how far to the front, height)."""
    pr = soft_line(profile, q, 1, high); v, f, uv = [], [], []
    up = np.concatenate([[0], np.cumsum([math.dist(pr[i], pr[i + 1]) for i in range(len(pr) - 1)])])
    for out, z in pr: v += [(-LONG / 2, -out, z), (LONG / 2, -out, z)]
    for i in range(len(pr) - 1):
        f.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2)); uv.append(((-LONG / 2, up[i]), (LONG / 2, up[i]), (LONG / 2, up[i + 1]), (-LONG / 2, up[i + 1])))
    return Mesh(v, f, uv)


def build():
    a = Asset("panel")
    a.part(lambda q: run([(.34, 0), (.34, .16), (.31, .20), (.24, .205), (.24, .78), (.225, .82), (.18, .84), (.165, .88), (.12, .92), (.075, .98), (.07, 1.02), (.05, 1.03)], q), BOARD, sharp=30)
    a.part(lambda q: plate([(-LONG / 2, .95), (LONG / 2, .95), (LONG / 2, 3.78), (-LONG / 2, 3.78)], .10, .001, q, [rounded(2.30, 2.12, .03, 3, (0, 2.38))[::-1]]).move(0, -.03, 0), PAINT)
    a.part(lambda q: box((2.5, .04, 2.3), (0, .0, 2.38), .005, q), PAINT)
    a.part(lambda q: wrap(soft_line([(.03, -.005), (.028, .025), (-.02, .035), (-.045, .018), (-.07, .012), (-.10, -.030), (-.13, -.045), (-.14, -.062)], q, 1, 4), 2.30, 2.12).turn(x=90).move(0, -.08, 2.38), BOARD)
    a.part(lambda q: wrap(soft_line([(0, -.03), (-.004, .012), (-.05, .022), (-.06, .010), (-.065, -.03)], q, 1, 4), 1.74, 1.56).turn(x=90).move(0, -.02, 2.38), BOARD)
    a.part(lambda q: run([(.08, 3.70), (.10, 3.72), (.13, 3.78), (.13, 3.82), (.19, 3.86), (.24, 3.90), (.25, 3.96), (.24, 4.01), (.18, 4.04), (.15, 4.07), (.04, 4.10), (0, 4.10)], q), BOARD, sharp=30)
    a.build(1024, cage=.03, reach=.07)


if __name__ == "__main__":
    build()
