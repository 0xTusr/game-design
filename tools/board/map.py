"""Draws the plan of the first board, Big Little House:  python tools/board/map.py  -> docs/pictures/board-house.png"""
from PIL import Image, ImageDraw, ImageFont

S = 2
W, H = 1600, 900
FONT = "game/assets/fonts/Fredoka.ttf"
INK = "#2b2145"
img = Image.new("RGB", (W * S, H * S), "#7389cb")
d = ImageDraw.Draw(img)


def font(size):
    import glob
    f = ImageFont.truetype(glob.glob("game/assets/**/*redoka*.ttf", recursive=True)[0], size * S)
    try: f.set_variation_by_axes([600])
    except Exception: pass
    return f


def box(x0, y0, x1, y1, fill, r=18, line=None, w=0):
    d.rounded_rectangle([v * S for v in (x0, y0, x1, y1)], r * S, fill=fill, outline=line, width=w * S)


def text(x, y, words, size=22, fill=INK, anchor="mm"):
    d.multiline_text((x * S, y * S), words, font=font(size), fill=fill, anchor=anchor, align="center", spacing=4 * S)


def oval(x, y, rx, ry, fill, line=None, w=0):
    d.ellipse([(x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S], fill=fill, outline=line, width=w * S)


text(W / 2, 38, "BIG LITTLE HOUSE: everybody runs at once, flags show who took a tile", 32, "#fff6dc")
rooms = [("BEDROOM", 60, 80, 560, 420, "#c9b6f2"), ("BATHROOM", 580, 80, 1020, 420, "#a9e0ec"), ("LIVING ROOM", 1040, 80, 1540, 420, "#ffd9a0"),
         ("KITCHEN", 60, 440, 800, 780, "#ffc9c4"), ("HALLWAY", 820, 440, 1540, 780, "#d7e8b4")]
for name, x0, y0, x1, y1, c in rooms:
    box(x0, y0, x1, y1, c, 24, "#fff6dc", 5)

# the loop: 11 along the top, 5 down each side counted once, 11 along the bottom
top = [(130 + i * 134, 145) for i in range(11)]
right = [(1470, 145 + i * 95) for i in range(1, 6)]
bottom = [(1470 - i * 134, 715) for i in range(11)]
left = [(130, 715 - i * 95) for i in range(1, 6)]
loop = top + right + bottom + left
assert len(loop) == 32
COLORS = {"g": "#58c96b", "r": "#ef5a55", "p": "#9a62e8", "b": "#4aa8f0", "y": "#ffc93c"}
order = "gpgrgbgpgrygpgrgbgpgrgygpgrgpgbr"
order = order[:31] + "p"
for i, (x, y) in enumerate(loop):
    a, b = (x, y), loop[(i + 1) % 32]
    d.line([a[0] * S, a[1] * S, b[0] * S, b[1] * S], fill="#fff6dc", width=16 * S)
for i, (x, y) in enumerate(loop):
    oval(x, y + 5, 37, 33, "#5b4f7a"); oval(x, y, 37, 33, COLORS[order[i]], "#fff6dc", 4)

# start, rocket stand, cat, short cuts
text(130, 145, "START", 17, "#ffffff")
for name, x0, y0, x1, y1, _ in rooms:
    text((x0 + x1) / 2 + (60 if name == "BEDROOM" else 0), y0 + 128 if y0 < 400 else y1 - 128, name, 26)
box(1180, 270, 1390, 365, "#fff6dc", 16, INK, 3); text(1285, 300, "ROCKET STAND", 20); text(1285, 337, "1 part = 20 marbles\nmoves after each sale", 15)
oval(1120, 580, 92, 40, "#6b5a57"); oval(1035, 562, 38, 32, "#6b5a57")
d.polygon([v * S for v in (1008, 545, 1012, 512, 1032, 534)], fill="#6b5a57"); d.polygon([v * S for v in (1040, 532, 1062, 512, 1062, 547)], fill="#6b5a57")
d.arc([1180 * S, 520 * S, 1260 * S, 610 * S], 270, 120, fill="#6b5a57", width=14 * S)
text(1120, 582, "THE CAT", 20, "#fff6dc"); text(1130, 505, "hunts whoever has the most parts", 17)
for k, (x, y) in enumerate([(960, 610), (915, 640), (868, 600), (835, 560)]):          # paw prints
    oval(x, y, 11, 9, "#8d9c6a")
    for a in (-11, 0, 11): oval(x + a, y - 14 + abs(a) // 4, 4, 5, "#8d9c6a")
for i, c in [(2, "#e8413c"), (5, "#2f8fe0"), (8, "#e8413c"), (12, "#ffb400"), (17, "#8b4fe0"), (21, "#ffb400"), (24, "#2f8fe0"), (27, "#e8413c")]:   # flags
    x, y = loop[i]
    d.line([x * S, (y + 8) * S, x * S, (y - 46) * S], fill=INK, width=5 * S)
    d.polygon([v * S for v in (x, y - 48, x + 34, y - 36, x, y - 22)], fill=c, outline="#fff6dc")
for a, b, label, at in [((666, 178), (532, 682), "LAUNDRY CHUTE", (640, 560)), ((264, 178), (264, 682), "ROBOT VACUUM", (375, 480))]:
    n = 16
    for k in range(n):
        x, y = a[0] + (b[0] - a[0]) * (k + .5) / n, a[1] + (b[1] - a[1]) * (k + .5) / n
        oval(x, y, 6, 6, INK)
    box(at[0] - 92, at[1] - 18, at[0] + 92, at[1] + 18, INK, 14); text(at[0], at[1], label, 17, "#fff6dc")

legend = [("g", "+6 marbles"), ("r", "spill 5 marbles"), ("p", "free gadget"), ("b", "duel"), ("y", "surprise")]
for k, (c, words) in enumerate(legend):
    x = 200 + k * 270
    oval(x, 840, 22, 20, COLORS[c], "#fff6dc", 3); text(x + 34, 840, words, 24, "#fff6dc", "lm")
img.resize((W, H), Image.LANCZOS).save("docs/pictures/board-house.png", optimize=True)
