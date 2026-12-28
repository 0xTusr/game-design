"""A string of warm bulbs along the rod of the curtain. The bulbs are a model of their own (garland_bulbs): they glow."""
from hats import *


def build():
    a = Asset("garland"); SPANS, PER, WIDE, TOP = 5, 3, 6.3, 4.62
    def at(t):
        k = t * SPANS; f = k - np.floor(k) if t < 1 else 1.0; return np.array([(t - .5) * WIDE, -.215 - .02 * math.sin(k * 4), TOP - (.20 + .03 * math.sin(math.floor(min(k, SPANS - .01)) * 2.3)) * 4 * f * (1 - f)])
    wire_ = Stuff("#4a3a5e", .55, PLAIN, edge=.2, dirt=.5, near=.03)
    a.part(lambda q: tube([at(t) for t in np.linspace(0, 1, SPANS * 8 + 1)], .017, 5 if q == 1 else 16, 1, soft=False), wire_)
    socket, bulb = Stuff("#5c4a74", .40, PLAIN, second="#46365e", blotch=.3, edge=.35, dirt=.6, near=.03), []
    G = gold()
    for i in range(SPANS * PER):
        p = at((i + .5) / (SPANS * PER)); lean = (8, -6, 3, -9, 5)[i % 5]
        a.part(lambda q, p=p, lean=lean: lathe([(0, .012)] + soft_line([(.024, .010), (.030, -.004), (.030, -.070), (.036, -.074), (.036, -.090)], q, 1, 3) + [(0, -.092)][::1], 8 if q == 1 else 30).turn(y=lean).move(*p), socket)
        b = lathe([(0, -.215), (.030, -.206), (.050, -.180), (.052, -.150), (.034, -.108), (.028, -.088)], 10).turn(y=lean).move(*p); bulb.append(outward(b))
        if i % PER == 0: a.part(lambda q, i=i: ring(.026, .008, 8, 4, 1 if q == 1 else 3).move(*(at(i / (SPANS * PER)) + np.array([0, .02, .01]))), G)
    a.bare("garland_bulbs", join(bulb)); a.build(512, margin=3, cage=.012, reach=.05)


if __name__ == "__main__":
    build()
