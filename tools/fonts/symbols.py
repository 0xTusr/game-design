"""Makes game/assets/fonts/symbols.ttf: the few symbols our letters (Fredoka) do not have.
Windows borrows them from another font by itself, a browser cannot: lives were invisible there until 0.5.2.

Run: python tools/fonts/symbols.py   (needs fontTools)
"""
import math
import os
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets", "fonts", "symbols.ttf")
MID, WIDE = 350, 620


def shape(*rings):
    pen = TTGlyphPen(None)
    for ring in rings:
        pen.moveTo(ring[0])
        for point in ring[1:]:
            pen.lineTo(point)
        pen.closePath()
    return pen.glyph()


def round_(size, turn=-1, steps=40):
    return [(round(WIDE / 2 + size * math.cos(turn * math.tau * i / steps)), round(MID + size * math.sin(turn * math.tau * i / steps))) for i in range(steps)]


def heart(steps=60):
    at = []
    for i in range(steps):
        t = math.tau * i / steps
        at.append((round(WIDE / 2 + 16.5 * 16 * math.sin(t) ** 3), round(MID + 20 + 16.5 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)))))
    return at


def star():
    return [(round(WIDE / 2 + r * math.sin(math.tau * i / 10)), round(MID + r * math.cos(math.tau * i / 10))) for i in range(10) for r in [290 if i % 2 == 0 else 130]]


def poly(corners, size, turn=0.0):
    return [(round(WIDE / 2 + size * math.sin(math.tau * (i / corners + turn))), round(MID + size * math.cos(math.tau * (i / corners + turn)))) for i in range(corners)]


def plus(big=265, small=92):
    b, s = big, small
    return [(WIDE // 2 + x, MID + y) for x, y in [(-s, b), (s, b), (s, s), (b, s), (b, -s), (s, -s), (s, -b), (-s, -b), (-s, -s), (-b, -s), (-b, s), (-s, s)]]


def moon(steps=36):
    """A thick crescent, open to the right."""
    outer = [(math.cos(a) * 265, math.sin(a) * 265) for a in [math.radians(62 + (360 - 124) * i / steps) for i in range(steps + 1)]]
    x0, y0 = outer[0]
    r = math.hypot(x0 - 105, y0)
    top = math.atan2(y0, x0 - 105)
    inner = [(105 + r * math.cos(a), r * math.sin(a)) for a in [-top - (math.tau - 2 * top) * i / steps for i in range(1, steps)]]
    return [(round(WIDE / 2 - 30 + x), round(MID + y)) for x, y in reversed(outer + inner)]


def line(points, half):
    """A bent line with a width, one ring per piece."""
    rings = []
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        l = math.hypot(bx - ax, by - ay)
        nx, ny = -(by - ay) / l * half, (bx - ax) / l * half
        rings.append([(round(ax + nx), round(ay + ny)), (round(bx + nx), round(by + ny)), (round(bx - nx), round(by - ny)), (round(ax - nx), round(ay - ny))])
    return rings


GLYPHS = {
    # The shape that goes with each player colour (Marks.SHAPES), and the check mark and the cross.
    0x25B2: ("up", shape([(310, MID + 255), (585, MID - 215), (35, MID - 215)])),
    0x25A0: ("square", shape(poly(4, 310, 0.125))),
    0x25C6: ("diamond", shape(poly(4, 300))),
    0x2B22: ("hexagon", shape(poly(6, 270))),
    0x271A: ("plus", shape(plus())),
    0x263E: ("moon", shape(moon())),
    0x29D7: ("hourglass", shape([(70, MID + 260), (550, MID + 260), (350, MID), (550, MID - 260), (70, MID - 260), (270, MID)])),
    0x2713: ("check", shape(*line([(80, MID + 10), (245, MID - 165), (545, MID + 190)], 52))),
    0x2715: ("cross", shape(*line([(105, MID + 205), (515, MID - 205)], 52), *line([(105, MID - 205), (515, MID + 205)], 52))),
    0x25CF: ("dot", shape(round_(235))),
    0x25CB: ("ring", shape(round_(235), round_(150, 1))),
    0x2665: ("heart", shape(heart())),
    0x2605: ("star", shape(star())),
    0x25C0: ("left", shape([(80, MID), (520, MID + 250), (520, MID - 250)])),
    0x25B6: ("right", shape([(540, MID), (100, MID - 250), (100, MID + 250)])),
    0x25C4: ("left_flat", shape([(60, MID), (560, MID + 190), (560, MID - 190)])),
    0x25BA: ("right_flat", shape([(560, MID), (60, MID - 190), (60, MID + 190)])),
    0x25B8: ("right_small", shape([(470, MID), (170, MID - 170), (170, MID + 170)])),
    0x25BC: ("down", shape([(310, MID - 220), (60, MID + 220), (560, MID + 220)])),
}
order = [".notdef"] + [name for name, _ in GLYPHS.values()]
font = FontBuilder(1000, isTTF=True)
font.setupGlyphOrder(order)
font.setupCharacterMap({code: name for code, (name, _) in GLYPHS.items()})
font.setupGlyf({".notdef": shape([(0, 0), (1, 0), (1, 1)]), **dict(GLYPHS.values())})
font.setupHorizontalMetrics({name: (WIDE, 60) for name in order})
font.setupHorizontalHeader(ascent=974, descent=-236)
font.setupNameTable({"familyName": "Party Symbols", "styleName": "Regular"})
font.setupOS2(sTypoAscender=974, usWinAscent=974, usWinDescent=236)
font.setupPost()
font.save(OUT)
print(OUT, os.path.getsize(OUT), "bytes")
