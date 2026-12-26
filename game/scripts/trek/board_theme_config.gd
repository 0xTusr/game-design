class_name BoardThemeConfig
extends Resource
## What a big board looks, sounds and pays like. The rules never read anything but the words from here, so another board can have
## acorns or gold teeth for money: give it another one of these.

@export var title: String = "A BOARD"

@export_group("Money")
@export var coin: String = "coin"
@export var coins: String = "coins"
@export var coin_icon: Texture2D
## The same thing to put somewhere in the room (RoomKit).
@export var coin_model: String = "marble"

@export_group("What wins")
@export var goal: String = "part"
@export var goals: String = "parts"
@export var goal_long: String = "rocket part"
@export var goal_icon: Texture2D
@export var goal_model: String = "rocket"
@export var light: Color = Color("ffd35a")

@export_group("The room")
@export var hazard: String = "The cat"
## The light and air of the room (Look.add_lighting).
@export var mood: String = "day"
@export var trap_model: String = "banana"
## Comes down on whoever the hazard goes for.
@export var hazard_model: String = "cat_paw"
## Rolls along the swept tiles.
@export var sweeper_model: String = "skateboard"
## Names of the prizes at the end, in the order of TrekBoard.AWARD_KEYS.
@export var awards: PackedStringArray = PackedStringArray(["Minigame hero", "Richest pockets", "Longest walk", "Hole in the pocket"])
## What each of them was for; {much} is how often or how many.
@export var award_lines: PackedStringArray = PackedStringArray(["{much} minigames won", "{much} {coins} earned", "{much} tiles walked", "{much} {coins} lost"])

@export_group("Tiles and path")
## By kind of tile (TileNodeData.Kind): plain, adds, takes, event, duel, item, shop. Green is lighter than red, so they also differ for the colour-blind.
@export var tile_colors: PackedColorArray = PackedColorArray([Color("e9e1f2"), Color("4fd873"), Color("d4333d"), Color("ffc02e"), Color("3f9bf0"), Color("a05ff0"), Color("ff8f3a")])
## The picture lying on it (RoomKit), empty = only the colour.
@export var tile_signs: PackedStringArray = PackedStringArray(["", "", "", "sign_event", "sign_duel", "sign_item", "sign_shop"])
@export var tile_rim: Color = Color("fff6e3")
## The rim of a tile that counts double.
@export var tile_rim_double: Color = Color("ffc93c")
@export var track: Color = Color("7d6fd0")
@export var track_edge: Color = Color("fff1d2")
@export var track_arrow: Color = Color("cfc4ff")


## "3 marbles"
func money(much: int) -> String:
	return "%d %s" % [much, coin if much == 1 else coins]


## The words of a board, with its own money and prizes in them: "{coins}", "{coin}", "{goal}", "{goals}", "{part}", "{parts}", "{hazard}".
func fill(text: String) -> String:
	return text.format({"coin": coin, "coins": coins, "goal": goal, "goals": goals, "part": goal_long, "parts": goal_long + "s", "hazard": hazard})
