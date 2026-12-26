"""Writes game/boards/great_bedroom.tres: the map, the items and the events of the second board (docs/design/11-great-bedroom.md).

Run: python tools/board/great_bedroom.py      A map is a few lines through the room; the tiles are laid along them.
Numbers you tuned in Godot are kept (see kept); --fresh forgets them.
"""
import math, os

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "game", "boards", "great_bedroom.tres")
PITCH = 2.25
# w plain, g adds, r takes, y event, b duel, p item, s shop
KIND = dict(w=0, g=1, r=2, y=3, b=4, p=5, s=6)

# name: (way through the room as x, y, z; the tiles on it, one letter each; where it leads; extras)
# Capital G / R count twice. "*" after a letter: rocket parts can be sold there.
WAYS = {
    "rug": ([(-18.6, 0, 1.2), (-18.6, 0, 8.6), (-1.5, 0, 9.6)], "w g p g* y s r b g g", ["front", "cat"], {}),
    "front": ([(3.0, 0, 9.4), (13.0, 0, 8.6)], "g y* r g b", ["inner", "desk"], dict(name="Along the carpet")),
    "cat": ([(0.6, 0, 6.6), (0.6, 0, -6.4)], "y b g p* r y", ["back"], dict(name="Past the cat", toll=4)),
    "inner": ([(12.6, 0, 5.6), (9.4, 0, 1.6), (9.4, 0, -4.6), (7.0, 0, -8.2)], "r g y* s r g p", ["back0"], dict(name="Between the shelves")),
    "desk": ([(16.0, 0, 7.6), (19.0, 0, 3.6), (19.0, 0, -7.0), (10.0, 0, -10.4)], "g r g y g* s g p b g y g", ["back0"], dict(name="Round the desk")),
    "back0": ([(5.0, 0, -9.0), (2.8, 0, -9.0)], "g r", ["back"], {}),
    "back": ([(0.4, 0, -9.0), (-3.8, 0, -8.6)], "s g y", ["bed", "under"], dict(swept=True)),
    "bed": ([(-6.2, .7, -9.6), (-8.4, 1.5, -10.0), (-16.6, 1.5, -10.0), (-18.2, 1.5, -8.5)], "g p g y* g b g r", ["rug"],
            dict(name="Over the bed", tail=[(-18.4, 0, -2.6)])),  # the last step is the slide,
    "under": ([(-4.6, 0, -6.4), (-7.6, 0, -4.4), (-14.0, 0, -4.4), (-15.9, 0, -1.2)], "R G y R G* R G", ["rug"], dict(name="Past the monsters")),
}
SWEPT = ("rug", "front")

# One stall per "s" above, in that order: title, what the keeper says, where it stands from its tile, turned, model, colour, what it sells (empty = everything).
SHOPS = [
    ("Toy box", "Everything half chewed, nothing broken", (0, 0, -2.45), 0, "shop_toybox", "ff6f61", []),
    ("Backpack", "Look in the front pocket", (-3.1, 0, -.5), 22, "shop_backpack", "34a08c", []),
    ("Desk drawer", "Mind the paper clips", (3.2, 0, -.5), -22, "shop_drawer", "5b7fe0", []),
    ("Nightstand", "Open all night", (0, 0, -2.45), 0, "shop_night", "9a7fe0", []),
]
E = dict(MORE_DICE=0, PICK_NUMBER=1, TO_GOAL=2, SWAP=3, TRAP=4, KNOCK_BACK=5, STEAL_ITEM=6, TAKE_COINS=7, HALF_PRICE=8, HAZARD=9, SHIELD=10)
# From the weakest to the strongest. The prices are a first guess, to be tuned in Godot (they are kept, see below).
ITEMS = [  # title, help, effect, price, power, spill, reach, model (also its picture), size on the counter, colour, weight
    ("Banana peel", "The next one on this tile stops there and drops 4 {coins}", "TRAP", 3, 0, 4, 0, "banana", .75, "ffe14a", 1.2),
    ("Umbrella", "Works by itself: stops the next bad thing", "SHIELD", 4, 0, 0, 0, "item_umbrella", .62, "a68bff", 1.3),
    ("Two dice", "Roll two dice", "MORE_DICE", 5, 2, 0, 0, "item_dice2", .62, "f4f1ff", 1.4),
    ("Pillow", "Somebody within 10 steps flies 4 steps back and drops 5 {coins}", "KNOCK_BACK", 6, 4, 5, 10, "pillow", .27, "a8d8ff", 1.2),
    ("Coupon", "Works by itself: your next {part} for half", "HALF_PRICE", 7, 0, 0, 0, "item_coupon", .62, "ffb347", .8),
    ("Magnet", "Pull 7 {coins} out of somebody's pockets", "TAKE_COINS", 8, 7, 0, 0, "item_magnet", .60, "ff6a5a", 1.),
    ("Catnip", "{hazard} goes for somebody: 8 {coins}", "HAZARD", 9, 8, 0, 0, "item_catnip", .60, "6fd38a", .9),
    ("Sticky hand", "Take an item from somebody, or 4 {coins}", "STEAL_ITEM", 10, 4, 0, 0, "item_hand", .62, "8dff9e", .8),
    ("Loaded die", "You pick the number", "PICK_NUMBER", 11, 1, 0, 0, "item_loaded", .62, "8fd0ff", 1.),
    ("Swap", "Change places with somebody", "SWAP", 12, 0, 0, 0, "item_swap", .60, "ff9ad5", .9),
    ("Three dice", "Roll three dice", "MORE_DICE", 13, 3, 0, 0, "item_dice3", .60, "ffd35a", .8),
    ("Paper plane", "Flies you to five steps before the light", "TO_GOAL", 15, 5, 0, 0, "item_plane", .62, "ffffff", .7),
]
EVENTS = [  # script in scripts/trek/events, title, line, power, weight, colour, picture, extra values
    ("event_dark", "LIGHTS OUT!", "Where were the {parts} again?", 0, .8, "6f7bd8", "flashlight", {}),
    ("event_hazard", "THE CAT WAKES UP!", "She goes for whoever is winning", 8, 1., "ff9a6a", "cat_awake", {}),
    ("event_sweep", "RUNAWAY SKATEBOARD!", "Everybody on the long carpet: off to the rug", 3, .9, "5cc3ea", "skateboard", {}),
    ("event_trade_places", "MUSICAL CHAIRS!", "Two of you change places", 0, .9, "ff8fd0", "item_swap", {}),
    ("event_move_goals", "IT MOVES!", "The {parts} are somewhere else", 0, .8, "ffd35a", "rocket", {}),
    ("event_everybody", "POCKET MONEY!", "{power} {coins} for everybody", 5, .9, "8fe3a0", "marble", {}),
    ("event_sale", "SALE!", "{parts} for half, this round", 0, .7, "ff7f6e", "item_coupon", {}),
    ("event_collect", "THE VACUUM!", "{power} {coins} from everybody, for whoever has the least", 3, .9, "a8b4d8", "vacuum", {}),
    ("event_tile_swap", "THE FLOOR TURNS OVER!", "{power} tiles change places", 8, 1.4, "7fd0c0", "crate", {}),
    ("event_money", "BEHIND THE SOFA!", "You find {power} {coins}", 8, 1.1, "8fe3a0", "sneaker", {}),
    ("event_money", "A HOLE IN YOUR POCKET!", "There go {power} {coins}", 6, 1.1, "ff8a7a", "sneaker", {"lose": "true"}),
    ("event_gift", "LOST AND FOUND!", "Something for your pockets", 6, 1., "c9a5ff", "backpack", {}),
    ("event_battle", "PILLOW FIGHT!", "Stop your die: the higher number takes {power} {coins}", 7, 1.6, "ffb0c8", "pillow", {}),
    ("event_teams", "TEAM UP!", "The next {power} minigames are played in two teams", 2, 1.2, "7ec8ff", "flags", {}),
]


def kept():
    """What somebody changed in Godot stays: all plain numbers of the board, and those of every item, event and shop with the same name.
    Start with --fresh to forget them."""
    import re, sys
    if "--fresh" in sys.argv or not os.path.exists(OUT):
        return {}, {}
    board, named = {}, {}
    for block in re.split(r"\n(?=\[)", open(OUT, encoding="utf-8").read()):
        values = dict(re.findall(r"^(\w+) = (-?[\d.]+|Vector4\(.*\)|true|false)$", block, re.M))
        name = re.search(r'^title = "(.*)"$', block, re.M)
        if block.startswith("[resource]"):
            values.pop("start", None); board = values
        elif name:
            named[name[1]] = {k: v for k, v in values.items() if k in ("price", "power", "spill", "reach", "weight", "seconds", "model_size")}
    return board, named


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
    board, named = kept()
    color = lambda h: "Color(%s, 1)" % ", ".join("%.3f" % (int(h[k:k + 2], 16) / 255) for k in (0, 2, 4))
    pictures = sorted({i[7] for i in ITEMS} | {e[6] for e in EVENTS} | {"marble", "rocket"})
    scripts = ["board_data", "tile_node_data", "item_definition", "event_definition", "board_theme_config", "shop_definition"] + sorted({"events/" + e[0] for e in EVENTS})
    ext = {name: f'ExtResource("{i + 1}")' for i, name in enumerate(scripts)}
    icon = {name: f'ExtResource("icon_{name}")' for name in pictures}
    s = ['[gd_resource type="Resource" script_class="BoardData" format=3]\n']
    s += [f'[ext_resource type="Script" path="res://scripts/trek/{file}.gd" id="{i + 1}"]' for i, file in enumerate(scripts)]
    s += [f'[ext_resource type="Texture2D" path="res://assets/icons/{name}.png" id="icon_{name}"]' for name in pictures]

    def put(letter, number, script, **values):
        values.update(named.get(str(values.get("title", "")).strip('"'), {}))
        s.append(f'\n[sub_resource type="Resource" id="{letter}{number}"]\nscript = {ext[script]}')
        s.extend(f"{key} = {value}" for key, value in values.items())
    quote = lambda text: f'"{text}"'
    put("theme", "", "board_theme_config", title=quote("THE GREAT BEDROOM"), coin=quote("marble"), coins=quote("marbles"), coin_icon=icon["marble"], goal_icon=icon["rocket"])
    for i, t in enumerate(tiles):
        more = {k: v for k, v in dict(toll=t["toll"], times=t["times"] if t["times"] > 1 else 0, goal_spot="true" if t["goal"] else "", swept="true" if t["swept"] else "",
                                      way_name=quote(t["name"]) if t["name"] else "").items() if v}
        put("t", i, "tile_node_data", at=f'Vector3({", ".join("%.3f" % v for v in t["at"])})', kind=t["kind"], next=f'PackedInt32Array({", ".join(map(str, t["next"]))})', **more)
    for i, (title, text, effect, price, power, spill, reach, model, size, col, weight) in enumerate(ITEMS):
        put("i", i, "item_definition", title=quote(title), help=quote(text), icon=icon[model], effect=E[effect], price=price, power=power, spill=spill, reach=reach,
            model=quote(model), model_size=size, color=color(col), weight=weight)
    for i, (script, title, text, power, weight, col, picture, more) in enumerate(EVENTS):
        put("e", i, "events/" + script, title=quote(title), line=quote(text), icon=icon[picture], color=color(col), power=power, weight=weight, **more)
    spots = [i for i, t in enumerate(tiles) if t["kind"] == KIND["s"]]
    assert len(spots) == len(SHOPS), "a stall for every shop tile"
    for i, (title, text, offset, yaw, model, col, stock) in enumerate(SHOPS):
        put("s", i, "shop_definition", title=quote(title), line=quote(text), tile=spots[i], offset=f'Vector3({", ".join(map(str, offset))})', yaw=yaw, model=quote(model), color=color(col),
            stock=f'PackedInt32Array({", ".join(map(str, stock))})')
    many = lambda kind, script, count: f'Array[{ext[script]}]([{", ".join(f"SubResource({chr(34)}{kind}{i}{chr(34)})" for i in range(count))}])'
    s.append(f'\n[resource]\nscript = {ext["board_data"]}\ntheme = SubResource("theme")\ntiles = {many("t", "tile_node_data", len(tiles))}\nitems = {many("i", "item_definition", len(ITEMS))}\n'
             f'events = {many("e", "event_definition", len(EVENTS))}\nshops = {many("s", "shop_definition", len(SHOPS))}\nstart = {first["rug"]}')
    s += [f"{key} = {value}" for key, value in board.items()] + [""]
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(s))
    print(len(tiles), "tiles,", sum(t["goal"] for t in tiles), "places for the goal")


if __name__ == "__main__":
    main()
