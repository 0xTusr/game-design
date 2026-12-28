"""Tells Godot how to keep the studio's pictures: packed the way graphics cards read them, small to download (Basis Universal).
Run after a new picture was made, before `--import`: python tools/studio/imports.py"""
import glob, os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "assets")
for folder in ("studio", "characters", "hats", "glasses"):
    for path in glob.glob(os.path.join(ROOT, folder, "*.png")):
        name = os.path.basename(path); note = path + ".import"
        normal = name.endswith("_normal.png")
        if os.path.exists(note) and 'compress/mode=4' in open(note, encoding="utf8").read():
            continue
        with open(note, "w", encoding="utf8", newline="\n") as f:
            f.write(f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://assets/{folder}/{name}"\n\n[params]\n\n'
                    f'compress/mode=4\ncompress/high_quality=false\ncompress/uastc_level=1\ncompress/rdo_quality_loss=1.0\ncompress/normal_map={1 if normal else 2}\ncompress/channel_pack=0\nmipmaps/generate=true\nmipmaps/limit=-1\nroughness/mode=1\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n')
        print("import:", folder, name)

# The models: they are light already, and Godot's own simplifying would bend the edges the pictures were baked for.
for path in glob.glob(os.path.join(ROOT, "studio", "*.glb.import")):
    text = open(path, encoding="utf8").read()
    new = text.replace("meshes/generate_lods=true", "meshes/generate_lods=false").replace("meshes/light_baking=1", "meshes/light_baking=0")
    if new != text:
        open(path, "w", encoding="utf8", newline="\n").write(new)
        print("import: no simplifying for", os.path.basename(path)[:-11])
