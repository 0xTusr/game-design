"""Writes game/boards/great_bedroom.tres: the map, the items and the events of the second board (docs/design/11-great-bedroom.md).

Run: python tools/board/great_bedroom.py      A map is a few lines through the room; the tiles are laid along them.
"""
import math, os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "boards", "great_bedroom.tres")
PITCH = 2.25
KIND = dict(w=0, g=1, r=2, y=3, b=4, p=5, s=6)

# name: (way through the room as x, y, z; the tiles on it, one letter each; where it leads; extras)
# Capital G / R count twice. "*" after a letter: rocket parts can be sold there.
WAYS = {
    "rug": ([(-18.6, 0, 1.2), (-18.6, 0, 8.6), (-1.5, 0, 9.6)], "w g p g* y s r b g g", ["front", "cat"], {}),
    "front": ([(3.0, 0, 9.4), (13.0, 0, 8.6)], "g y* r g b", ["inner", "desk"], dict(name="Along the carpet")),
    "cat": ([(0.6, 0, 6.6), (0.6, 0, -6.4)], "y b g p* r y", ["back"], dict(name="Past the cat", toll=4)),
    "inner": ([(12.6, 0, 5.6), (9.4, 0, 1.6), (9.4, 0, -4.6), (7.0, 0, -8.2)], "r g y* g r g p", ["back0"], dict(name="Between the shelves")),
    "desk": ([(16.0, 0, 7.6), (19.0, 0, 3.6), (19.0, 0, -7.0), (10.0, 0, -10.4)], "g s g y g* p g s b g y g", ["back0"], dict(name="Round the desk")),
    "back0": ([(5.0, 0, -9.0), (2.8, 0, -9.0)], "g r", ["back"], {}),
    "back": ([(0.4, 0, -9.0), (-3.8, 0, -8.6)], "s g y", ["bed", "under"], dict(swept=True)),
    "bed": ([(-6.2, .7, -9.6), (-8.4, 1.5, -10.0), (-16.6, 1.5, -10.0), (-18.2, 1.5, -8.5)], "g p g y* g b g r", ["rug"],
            dict(name="Over the bed", tail=[(-18.4, 0, -2.6)])),  # the last step is the slide,
    "under": ([(-4.6, 0, -6.4), (-7.6, 0, -4.4), (-14.0, 0, -4.4), (-15.9, 0, -1.2)], "R G y R G* R G", ["rug"], dict(name="Past the monsters")),
}
SWEPT = ("rug", "front")

E = dict(MORE_DICE=0, PICK_NUMBER=1, TO_GOAL=2, SWAP=3, TRAP=4, KNOCK_BACK=5, STEAL_ITEM=6, TAKE_COINS=7, HALF_PRICE=8, HAZARD=9, SHIELD=10)
ITEMS = [  # title, help, effect, price, power, spill, reach, model, size, colour, weight
    ("Two dice", "Roll two dice", "MORE_DICE", 5, 2, 0, 0, "die", .55, "f4f1ff", 1.4),
    ("Three dice", "Roll three dice", "MORE_DICE", 10, 3, 0, 0, "die", .75, "ffd35a", .8),
    ("Loaded die", "You pick the number", "PICK_NUMBER", 7, 1, 0, 0, "gear", .4, "8fd0ff", 1.),
    ("Paper plane", "Flies you to five steps before the light", "TO_GOAL", 12, 5, 0, 0, "paper", .5, "ffffff", .7),
    ("Swap", "Change places with somebody", "SWAP", 9, 0, 0, 0, "tape", .45, "ff9ad5", .9),
    ("Banana peel", "The next one on this tile stops there and drops 4 marbles", "TRAP", 4, 0, 4, 0, "banana", .9, "ffe14a", 1.2),
    ("Pillow", "Somebody within 10 steps flies 4 steps back and drops 5 marbles", "KNOCK_BACK", 6, 4, 5, 10, "pillow", .4, "a8d8ff", 1.2),
    ("Sticky hand", "Take an item from somebody, or 4 marbles", "STEAL_ITEM", 8, 4, 0, 0, "cat_paw", .1, "8dff9e", .8),
    ("Magnet", "Pull 7 marbles out of somebody's pockets", "TAKE_COINS", 8, 7, 0, 0, "gear", .45, "ff6a5a", 1.),
    ("Coupon", "Works by itself: your next rocket part for half", "HALF_PRICE", 6, 0, 0, 0, "books", .3, "ffb347", .8),
    ("Catnip", "The cat goes for somebody: 8 marbles", "HAZARD", 8, 8, 0, 0, "plant", .35, "6fd38a", .9),
    ("Umbrella", "Works by itself: stops the next bad thing", "SHIELD", 5, 0, 0, 0, "lava_lamp", .35, "a68bff", 1.3),
]
V = dict(DARK=0, HAZARD=1, SWEEP=2, SWAP=3, MOVE_GOAL=4, EVERYBODY_GETS=5, SALE=6, COLLECT=7)
EVENTS = [
    ("LIGHTS OUT!", "Where were the rocket parts again?", "DARK", 0, 1., "6f7bd8"),
    ("THE CAT WAKES UP!", "She smells rocket parts", "HAZARD", 8, 1.2, "ff9a6a"),
    ("RUNAWAY SKATEBOARD!", "Everybody on the long carpet: off to the rug", "SWEEP", 3, 1., "5cc3ea"),
    ("MUSICAL CHAIRS!", "Two of you change places", "SWAP", 0, 1., "ff8fd0"),
    ("IT MOVES!", "The rocket parts are somewhere else", "MOVE_GOAL", 0, .9, "ffd35a"),
    ("POCKET MONEY!", "5 marbles for everybody", "EVERYBODY_GETS", 5, 1., "8fe3a0"),
    ("SALE!", "Rocket parts for half, this round", "SALE", 0, .8, "ff7f6e"),
    ("THE VACUUM!", "3 marbles from everybody, for whoever has the least", "COLLECT", 3, 1., "a8b4d8"),
]


def along(points, count):
    """`count` places evenly along a line through the room."""
    if count == 1:
        return [points[0]]
    gaps = [math.dist(a, b) for a, b in zip(points, points[1:])]
    out = []
    for i in range(count):
        d = sum(gaps) * i / (count - 1)
        for (a, b), g in zip(zip(points, points[1:]), gaps):
            if d <= g + 1e-6:
                out.append(tuple(p + (q - p) * d / g for p, q in zip(a, b)))
                break
            d -= g
    return out


def main():
    first, tiles = {}, []
    for name, (points, kinds, leads, extra) in WAYS.items():
        first[name] = len(tiles)
        kinds = kinds.split()
        places = along(points, len(kinds) - len(extra.get("tail", []))) + extra.get("tail", [])
        for i, (letter, at) in enumerate(zip(kinds, places)):
            tiles.append(dict(at=at, kind=KIND[letter[0].lower()], times=2 if letter[0] in "GR" else 1, goal="*" in letter, swept=name in SWEPT,
                              name=extra.get("name", "") if i == 0 else "", toll=extra.get("toll", 0) if i == 0 else 0,
                              next=[len(tiles) + 1] if i + 1 < len(kinds) else leads))
        step = min((math.dist(a, b) for a, b in zip(places, places[1:])), default=9)
        assert step > 1.75, f"{name}: tiles only {step:.2f} m apart"
        print(f"{name:7} {len(kinds):2} tiles, {step:.2f} m apart")
    for tile in tiles:
        tile["next"] = [first[n] if isinstance(n, str) else n for n in tile["next"]]
    for i, a in enumerate(tiles):
        for j in range(i):
            d = math.dist(a["at"], tiles[j]["at"])
            if d < 1.8:
                print(f"  too close: {j} and {i}: {d:.2f} m")
    s = ['[gd_resource type="Resource" script_class="BoardData" format=3]\n']
    for i, file in enumerate(("board_data", "tile_node_data", "item_definition", "event_definition", "board_theme_config")):
        s.append(f'[ext_resource type="Script" path="res://scripts/trek/{file}.gd" id="{i + 1}"]')
    s.append('\n[sub_resource type="Resource" id="theme"]\nscript = ExtResource("5")\ntitle = "THE GREAT BEDROOM"\ncoin = "marble"\n')
    color = lambda h: "Color(%s, 1)" % ", ".join("%.3f" % (int(h[k:k + 2], 16) / 255) for k in (0, 2, 4))
    for i, t in enumerate(tiles):
        s.append(f'[sub_resource type="Resource" id="t{i}"]\nscript = ExtResource("2")\nat = Vector3({", ".join("%.3f" % v for v in t["at"])})\nkind = {t["kind"]}\nnext = PackedInt32Array({", ".join(map(str, t["next"]))})')
        for key, value in (("toll", t["toll"]), ("times", t["times"] if t["times"] > 1 else 0), ("goal_spot", t["goal"]), ("swept", t["swept"]), ("way_name", t["name"])):
            if value:
                s.append(f'{key} = {"true" if value is True else chr(34) + value + chr(34) if isinstance(value, str) else value}')
        s.append("")
    for i, (title, text, effect, price, power, spill, reach, model, size, col, weight) in enumerate(ITEMS):
        s.append(f'[sub_resource type="Resource" id="i{i}"]\nscript = ExtResource("3")\ntitle = "{title}"\nhelp = "{text}"\neffect = {E[effect]}\nprice = {price}\npower = {power}\nspill = {spill}\nreach = {reach}\nmodel = "{model}"\nmodel_size = {size}\ncolor = {color(col)}\nweight = {weight}\n')
    for i, (title, text, effect, power, weight, col) in enumerate(EVENTS):
        s.append(f'[sub_resource type="Resource" id="e{i}"]\nscript = ExtResource("4")\ntitle = "{title}"\nline = "{text}"\neffect = {V[effect]}\npower = {power}\nweight = {weight}\ncolor = {color(col)}\n')
    many = lambda kind, script, count: f'Array[ExtResource("{script}")]([{", ".join(f"SubResource({chr(34)}{kind}{i}{chr(34)})" for i in range(count))}])'
    s.append(f'[resource]\nscript = ExtResource("1")\ntheme = SubResource("theme")\ntiles = {many("t", 2, len(tiles))}\nitems = {many("i", 3, len(ITEMS))}\nevents = {many("e", 4, len(EVENTS))}\nstart = {first["rug"]}\n')
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(s))
    print(len(tiles), "tiles,", sum(t["goal"] for t in tiles), "places for the goal")


if __name__ == "__main__":
    main()
