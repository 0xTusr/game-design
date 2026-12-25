"""Every size of the logo and the icon that the website needs, and the picture people see when somebody sends the link."""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
SITE, FROM = os.path.join(ROOT, "web", "site"), sys.argv[1]
WALL, INK, GOLD = "#7389c9", "#2b2050", "#ffc93c"


def scaled(picture, width):
    return picture.resize((width, round(picture.height * width / picture.width)), Image.LANCZOS)


logo = Image.open(os.path.join(FROM, "logo.png")).convert("RGBA")
logo = logo.crop(logo.getbbox())
for name, width in (("logo", 1520), ("logo-small", 760)):
    out = scaled(logo, width)
    out.save(os.path.join(SITE, "img", name + ".webp"), quality=88, method=6)
    print(name, out.size)

alien = Image.open(os.path.join(FROM, "icon.png")).convert("RGBA")
middle = (alien.crop(alien.getbbox()), alien.crop((138, 120, 878, 860)))  # all of it, and close enough to see the face when it is tiny


def icon(size, round_corners=True, room=.92, close=True):
    big = size * 4
    back = Image.new("RGBA", (big, big), WALL)
    alien = middle[close]
    part = scaled(alien, round(big * room))
    if part.height > big * room:
        part = part.resize((round(part.width * big * room / part.height), round(big * room)), Image.LANCZOS)
    back.alpha_composite(part, ((big - part.width) // 2, big - part.height if close else (big - part.height) // 2))
    if round_corners:
        mask = Image.new("L", (big, big), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), big * .22, fill=255)
        back.putalpha(mask)
    return back.resize((size, size), Image.LANCZOS)


icon(192, room=1).save(os.path.join(SITE, "icon.png"), optimize=True)
icon(512, False, .78, False).save(os.path.join(SITE, "icon-512.png"), optimize=True)  # phones cut a circle out of it
icon(180, False, .95).convert("RGB").save(os.path.join(SITE, "apple-touch-icon.png"), optimize=True)
icon(48, room=1).save(os.path.join(SITE, "favicon.ico"), sizes=[(16, 16), (32, 32), (48, 48)])

# The link preview: 1200 x 630, and under 300 KB or WhatsApp may leave it out.
card = Image.open(os.path.join(ROOT, "tools", "logo", "behind.jpg")).convert("RGB")
wide = max(1200 / card.width, 630 / card.height)
card = card.resize((round(card.width * wide), round(card.height * wide)), Image.LANCZOS)
card = card.crop(((card.width - 1200) // 2, card.height - 630, (card.width - 1200) // 2 + 1200, card.height)).convert("RGBA")
veil = Image.new("L", (1, 630))
veil.putdata([round(255 * (1 - min(max((y - 300) / 170, 0), 1))) for y in range(630)])
card.paste(Image.new("RGBA", card.size, WALL), (0, 0), veil.resize(card.size))
sign = scaled(logo, 730)
shade = Image.new("RGBA", card.size)
shade.paste(Image.new("RGBA", sign.size, INK), (235, 22), sign.getchannel("A").point(lambda a: a // 3))
card = Image.alpha_composite(card, shade.filter(ImageFilter.GaussianBlur(9)))
card.alpha_composite(sign, (235, 12))
font = ImageFont.truetype(os.path.join(FROM, "fredoka-700.ttf"), 38)
text = "23 minigames for 2 to 8 friends. Free, in your browser."
brush = ImageDraw.Draw(card)
long = brush.textlength(text, font=font)
brush.rounded_rectangle((600 - long / 2 - 34, 556, 600 + long / 2 + 34, 620), 32, fill=INK)
brush.text((600, 587), text, font=font, fill=GOLD, anchor="mm")
card.convert("RGB").save(os.path.join(SITE, "img", "share.jpg"), quality=86, optimize=True, progressive=True)
print("share.jpg", os.path.getsize(os.path.join(SITE, "img", "share.jpg")) // 1024, "KB")
