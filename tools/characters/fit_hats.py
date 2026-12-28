"""Seats every hat on every alien: finds where the rim of the hat touches the head and writes that into
game/assets/characters/fit/<alien>.tres (only the hat numbers, the glasses stay).

Run: python tools/characters/fit_hats.py          `--look` only prints. Afterwards tune by eye in Godot's Inspector if you like,
but a new run writes over the hat numbers. How big a hat is and how it leans is chosen here, in WEAR.
"""
import json, math, os, re, struct, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "..", "..", "game", "assets", "characters")
# alien: size, lean (degrees: nod, turn, side), and whether the hat may slide forwards and back to sit straight on the head
WEAR = {
    "gloop": (.80, (-19, 0, 0), True), "sprout": (1.16, (-5, 0, -7), True), "chomp": (.86, (-6, 0, 5), False), "bubble": (1.02, (-2, 0, -9), True),
    "archer": (1.22, (-7, 0, -6), True), "knight": (1.16, (-6, 0, 6), True), "mage": (1.18, (-7, 0, 5), True), "thief": (1.16, (-8, 0, -6), True),
}
# hat: radius and height of the edge that touches the head, before scaling (tools/studio/hats.py)
RIMS = {"party": (.240, -.025), "crown": (.245, -.030), "cap": (.262, -.040), "flower": (.150, -.018), "sock": (.235, -.044), "cone": (.190, .016), "cupcake": (.180, -.024),
        "duck": (.150, .004), "plunger": (.250, -.046), "egg": (.255, .000), "cup": (.248, -.020), "bow": (.095, .060)}
# Heads with something in the way (stalks, horns) or made of glass: the plain shape under it (aliens.py), middle and half sizes.
ROUND = {"gloop": ((0, .80, 0), (.365, .40, .33)), "chomp": ((0, .86, -.02), (.385, .40, .34)), "bubble": ((0, 1.14, 0), (.385, .385, .385))}
# Lower than it would sit by itself, because something of the alien's own headgear would look out under it.
LOWER = {"archer": {"duck": .045, "bow": .045, "flower": .015, "cupcake": .01, "cone": -.014}}
SINK = .014  # metres the edge goes into the head


def glb(path):
    data = open(path, "rb").read()
    n = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + n]), data[28 + n:]


def read(doc, blob, index):
    a = doc["accessors"][index]; v = doc["bufferViews"][a["bufferView"]]
    kind = {5121: np.uint8, 5125: np.uint32, 5126: np.float32}[a["componentType"]]
    return np.frombuffer(blob, kind, offset=v["byteOffset"], count=v["byteLength"] // kind().itemsize).reshape(a["count"], -1)


def head(name):
    """The points of the model as it looks with a hat on (whatever hangs on "tip1" is folded away), and the hat mark."""
    doc, blob = glb(os.path.join(ASSETS, name + ".glb"))
    at = doc["meshes"][0]["primitives"][0]["attributes"]
    points, joints, weights = (read(doc, blob, at[k]) for k in ("POSITION", "JOINTS_0", "WEIGHTS_0"))
    nodes, parent = doc["nodes"], {c: i for i, n in enumerate(doc["nodes"]) for c in n.get("children", [])}
    world = lambda i: np.array(nodes[i].get("translation", [0, 0, 0])) + (world(parent[i]) if i in parent else 0)
    names = [nodes[j]["name"] for j in doc["skins"][0]["joints"]]
    pivot = world(doc["skins"][0]["joints"][names.index("tip1")])
    tip = sum(weights[:, k] * np.isin(joints[:, k], [names.index("tip1"), names.index("tip2")]) for k in range(4))[:, None]
    points = points * (1 - tip) + (pivot + (points - pivot) * .02) * tip
    find = lambda what: next(i for i, n in enumerate(nodes) if n["name"] == what)
    mark = world(find("hat"))
    if name in ROUND:
        middle, size = ROUND[name]
        a, b = np.meshgrid(np.linspace(0, 2 * np.pi, 160), np.linspace(0, 1.4, 80))
        points = np.array(middle) + np.array(size) * np.stack([np.sin(b) * np.sin(a), np.cos(b), np.sin(b) * np.cos(a)], -1).reshape(-1, 3)
    return points.astype(float), mark


def heights(points, xz):
    out = []
    for x, z in xz:
        d = np.hypot(points[:, 0] - x, points[:, 2] - z)
        near = points[d < .03]
        out.append(near[:, 1].max() if len(near) else np.nan)
    return np.array(out)


def turn(nod, yaw, side):  # Godot's order: yaw, nod, side
    x, y, z = (math.radians(a) for a in (nod, yaw, side))
    ry = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    rx = np.array([[1, 0, 0], [0, math.cos(x), -math.sin(x)], [0, math.sin(x), math.cos(x)]])
    rz = np.array([[math.cos(z), -math.sin(z), 0], [math.sin(z), math.cos(z), 0], [0, 0, 1]])
    return ry @ rx @ rz


def touch(points, x, z, basis, size, rim):
    """How high the hat has to be for each part of its edge to touch the head."""
    a = np.arange(20) / 20 * 2 * np.pi
    edge = np.stack([np.sin(a) * rim[0], np.full(20, rim[1]), np.cos(a) * rim[0]], -1) * size @ basis.T
    return heights(points, edge[:, [0, 2]] + [x, z]) - edge[:, 1]


def fit(name):
    points, mark = head(name)
    size, lean, slide = WEAR[name]
    basis = turn(*lean)
    best = (9, 0, 0)
    for x in np.arange(-.09, .091, .015) if slide and lean[2] else [0]:
        for z in np.arange(-.24, .10, .015):
            gaps = touch(points, mark[0] + x, mark[2] + z, basis, size, (.25, -.02))
            if np.isnan(gaps).mean() > .2:
                continue
            rough = np.nanstd(gaps) + .01 * abs(z)
            if rough < best[0]:
                best = (rough, x, z)
    _, x, z = best
    level = {hat: float(np.nanpercentile(touch(points, mark[0] + x, mark[2] + z, basis, size, rim), 35)) - SINK - LOWER.get(name, {}).get(hat, 0) - mark[1] for hat, rim in RIMS.items()}
    base = round(float(np.median(list(level.values()))), 3)
    lifts = {hat: round(float(y) - base, 3) for hat, y in level.items() if abs(y - base) >= .004}
    print(f"{name:7} at ({x:+.3f}, {base:+.3f}, {z:+.3f})  uneven {best[0]:.3f}  lifts {lifts}")
    return (round(float(x), 3), base, round(float(z), 3)), lean, size, lifts


def write(name, where, lean, size, lifts):
    path = os.path.join(ASSETS, "fit", name + ".tres")
    text = re.sub(r"^hat_(position|rotation|scale|lift) = .*\n", "", open(path, encoding="utf8").read(), flags=re.M)
    vector = lambda v: "Vector3(%s)" % ", ".join("%g" % a for a in v)
    ours = f"hat_position = {vector(where)}\nhat_rotation = {vector(lean)}\nhat_scale = {size:g}\n"
    ours += "hat_lift = Dictionary[String, float]({%s})\n" % ", ".join(f'"{h}": {v:g}' for h, v in lifts.items())
    line = 'script = ExtResource("1")\n'
    open(path, "w", encoding="utf8", newline="\n").write(text.replace(line, line + ours))


if __name__ == "__main__":
    for alien in WEAR:
        found = fit(alien)
        if "--look" not in sys.argv:
            write(alien, *found)
