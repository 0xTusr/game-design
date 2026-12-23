"""Puts the pictures of web/browser_test.mjs on two sheets, to look at them quickly: python tools/pictures.py"""
import sys
from pathlib import Path
from PIL import Image

folder = Path(__file__).parent.parent / "web" / "pictures"
for name, pattern, across in [("sheet-games", "game-*.jpg", 4), ("sheet-online", "online-*.jpg", 3), ("sheet-live", "live-*.jpg", 3)]:
    files = sorted(folder.glob(pattern))
    if not files:
        continue
    sheet = Image.new("RGB", (480 * across, 270 * -(-len(files) // across)))
    for i, file in enumerate(files):
        sheet.paste(Image.open(file).resize((480, 270)), (i % across * 480, i // across * 270))
    sheet.save(folder / f"{name}.jpg", quality=85)
    print(folder / f"{name}.jpg")
