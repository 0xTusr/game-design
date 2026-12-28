"""Tells Godot how to keep the studio's pictures: packed the way graphics cards read them, small to download (Basis Universal).
Also makes the light set for the browser and phones (assets/light/): the same pictures in half the size, roughness and shade in a quarter.
Run after a new picture was made, before `--import`: python tools/studio/imports.py"""
import glob, os
import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets")
FOLDERS = ("studio", "characters", "hats", "glasses")
SMALL = {"boards_color.png": 1024, "boards_normal.png": 512, "wardrobe_color.png": 1024, "wardrobe_normal.png": 512, "hats_normal.png": 512, "foam.png": 512, "weave.png": 512, "sparkle.png": 128}  # where half would show


def note(folder, name, loss=1.0, webp=False):
    """What stands beside the picture for Godot's importer. webp: a quarter of the download, four times the memory, too rough for normal maps."""
    path = os.path.join(ROOT, folder, name + ".import"); normal = name.endswith("_normal.png")
    if os.path.exists(path):
        text = open(path, encoding="utf8").read()
        if ("compress/mode=1\n" in text and "compress/lossy_quality=0.8\n" in text) if webp else ("compress/mode=4\n" in text and f"compress/rdo_quality_loss={loss}\n" in text): return
    with open(path, "w", encoding="utf8", newline="\n") as f:
        f.write(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://assets/{folder}/{name}"\n\n[params]\n\n'
                f'compress/mode={1 if webp else 4}\ncompress/lossy_quality=0.8\ncompress/high_quality=false\ncompress/uastc_level=1\ncompress/rdo_quality_loss={loss}\ncompress/normal_map={1 if normal else 2}\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nroughness/mode=1\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n')
    print("import:", folder, name)


for folder in FOLDERS:
    os.makedirs(os.path.join(ROOT, "light", folder), exist_ok=True)
    for path in glob.glob(os.path.join(ROOT, folder, "*.png")):
        name = os.path.basename(path); note(folder, name)
        small = os.path.join(ROOT, "light", folder, name)
        if not os.path.exists(small) or os.path.getmtime(small) < os.path.getmtime(path):
            im = Image.open(path); size = SMALL.get(name, im.width // (4 if name.endswith("_orm.png") and im.width >= 1024 else 2)); size = min(size, im.width)
            im = im.resize((size, size * im.height // im.width), Image.BOX)
            if name.endswith("_normal.png"):  # made as long as they were
                a = np.asarray(im.convert("RGB"), np.float32) / 127.5 - 1; a /= np.maximum(np.linalg.norm(a, axis=2, keepdims=True), 1e-6); im = Image.fromarray(((a + 1) * 127.5 + .5).clip(0, 255).astype(np.uint8))
            im.save(small, optimize=True)
        note("light/" + folder, name, 8.0, not name.endswith("_normal.png") and name != "sparkle.png")
    for path in glob.glob(os.path.join(ROOT, "light", folder, "*.png")):  # gone in the big set, gone here
        if not os.path.exists(os.path.join(ROOT, folder, os.path.basename(path))): os.remove(path); print("no longer there:", path)

# The models: they are light already, and Godot's own simplifying would bend the edges the pictures were baked for.
for path in [p for folder in FOLDERS for p in glob.glob(os.path.join(ROOT, folder, "*.glb.import"))]:
    text = open(path, encoding="utf8").read()
    new = text.replace("meshes/generate_lods=true", "meshes/generate_lods=false").replace("meshes/light_baking=1", "meshes/light_baking=0")
    if new != text:
        open(path, "w", encoding="utf8", newline="\n").write(new)
        print("import: no simplifying for", os.path.basename(path)[:-11])
