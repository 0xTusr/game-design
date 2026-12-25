"""Turns the pictures of icon_maker into stickers: cut to size, a dark edge around it, small. Run by make.sh."""
import glob, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

SRC, OUT = sys.argv[1:3]
INK = np.array([43, 29, 79], np.float32)
for file in sorted(glob.glob(os.path.join(SRC, "*.png"))):
    name, face = os.path.basename(file), os.path.basename(file).startswith("face_")
    a = np.asarray(Image.open(file).convert("RGBA")).astype(np.float32)
    alpha = a[..., 3] / 255
    side, edge = (192, 13) if face else (128, 15)
    away = ndimage.distance_transform_edt(alpha < .5)
    rim = np.clip(edge + .5 - away, 0, 1)
    rgb = a[..., :3] * alpha[..., None] + INK * (1 - alpha[..., None])
    out = np.dstack([rgb, np.maximum(rim, alpha) * 255])
    # Shrink with the colour already mixed in, otherwise the edge gets a pale seam.
    out[..., :3] *= out[..., 3:] / 255
    small = np.asarray(Image.fromarray(out.clip(0, 255).astype(np.uint8), "RGBA").resize((side, side), Image.BOX if side == 128 else Image.LANCZOS)).astype(np.float32)
    small = np.dstack([small[..., :3] / np.maximum(small[..., 3:] / 255, 1e-3), small[..., 3]]).clip(0, 255).astype(np.uint8)
    Image.fromarray(small, "RGBA").save(os.path.join(OUT, name), optimize=True)
print(len(glob.glob(os.path.join(OUT, "*.png"))), "icons in", OUT)
