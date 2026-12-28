"""Does every model keep to the contract in docs/knowledge/toy-sculpting.md? Reads the .glb files themselves, needs no Blender.
Run: python tools/props/check_glb.py   (ends with ALL PASSED or a list)."""
import json, struct, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2] / "game/assets"
MOST_TRIANGLES = 60000  # one toy, near the camera


def read(path):
    raw = path.read_bytes()
    magic, version, _ = struct.unpack_from("<4sII", raw, 0)
    assert magic == b"glTF" and version == 2, "not glTF 2"
    size = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20:20 + size])


def look(path):
    said, data = [], read(path)
    animated = bool(data.get("skins"))
    for node in data.get("nodes", []):
        if "mesh" not in node or animated:
            continue
        scale, turn = node.get("scale", [1, 1, 1]), node.get("rotation", [0, 0, 0, 1])
        if any(abs(s - 1) > 1e-4 for s in scale): said.append(f"scale {scale} is not applied ({node.get('name')})")
        if any(abs(a) > 1e-4 for a in turn[:3]): said.append(f"rotation is not applied ({node.get('name')})")
    triangles, paints = 0, 0
    for mesh in data.get("meshes", []):
        for part in mesh["primitives"]:
            paints += 1
            has = part["attributes"]
            if part.get("mode", 4) != 4: said.append("not made of triangles")
            if "NORMAL" not in has: said.append("no normals")
            if "COLOR_0" not in has and "TEXCOORD_0" not in has: said.append("neither painted corners nor UVs")
            material = data.get("materials", [{}])[part.get("material", 0)] if data.get("materials") else {}
            if "normalTexture" in material and "TANGENT" not in has: said.append("a normal map without tangents")
            corners = data["accessors"][part["indices"]]["count"] if "indices" in part else data["accessors"][has["POSITION"]]["count"]
            triangles += corners // 3
    if triangles > MOST_TRIANGLES: said.append(f"{triangles} triangles")
    return said, triangles, paints


if __name__ == "__main__":
    bad = total = count = 0
    most = []
    for path in sorted(p for p in ROOT.rglob("*.glb") if "concepts" not in p.parts):  # the first sketches are not in the game
        try:
            said, triangles, paints = look(path)
        except Exception as error:  # a broken file is a finding too
            said, triangles, paints = [str(error)], 0, 0
        count += 1; total += triangles; most.append((triangles, path.stem))
        for line in said:
            bad += 1; print("FAIL", path.relative_to(ROOT), line)
    print(count, "models,", total, "triangles; the heaviest:", ", ".join(f"{n} {t}" for t, n in sorted(most)[-5:][::-1]))
    print("ALL PASSED" if not bad else f"{bad} FAILED")
    sys.exit(bool(bad))
