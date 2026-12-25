"""The cover of the page on itch.io: 630 x 500, the size they ask for. python tools/logo/itch_cover.py"""
import os
from PIL import Image, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
WIDE, HIGH, WALL = 1260, 1000, "#7389c9"
back = Image.open(os.path.join(ROOT, "tools", "logo", "behind.jpg")).convert("RGB")
size = max(WIDE / back.width, HIGH * .8 / back.height) * 1.32  # so the words on the floor (they grow old) hide behind the logo
back = back.resize((round(back.width * size), round(back.height * size)), Image.LANCZOS)
left = (back.width - WIDE) // 2
card = Image.new("RGB", (WIDE, HIGH), WALL)
card.paste(back.crop((left, 0, left + WIDE, back.height)), (0, HIGH - back.height))
card = card.convert("RGBA")
veil = Image.new("L", (1, HIGH))
veil.putdata([round(255 * (1 - min(max((y - 560) / 130, 0), 1))) for y in range(HIGH)])
card.paste(Image.new("RGBA", card.size, WALL), (0, 0), veil.resize(card.size))
logo = Image.open(os.path.join(ROOT, "web", "site", "img", "logo.webp")).convert("RGBA")
logo = logo.resize((1180, round(logo.height * 1180 / logo.width)), Image.LANCZOS)
shade = Image.new("RGBA", card.size)
shade.paste(Image.new("RGBA", logo.size, "#2b2050"), (40, 44), logo.getchannel("A").point(lambda a: a // 3))
card = Image.alpha_composite(card, shade.filter(ImageFilter.GaussianBlur(14)))
card.alpha_composite(logo, (40, 28))
card.convert("RGB").resize((630, 500), Image.LANCZOS).save(os.path.join(ROOT, "docs", "itch", "cover.png"), optimize=True)
