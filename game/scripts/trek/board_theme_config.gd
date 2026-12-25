class_name BoardThemeConfig
extends Resource
## What a big board looks and sounds like. The rules never read anything but the words from here.

@export var title: String = "A BOARD"
@export var coin: String = "coin"
@export var goal: String = "part"
@export var goal_long: String = "rocket part"
@export var hazard: String = "The cat"
## The light and air of the room (Look.add_lighting).
@export var mood: String = "day"
@export var goal_model: String = "rocket"
@export var trap_model: String = "banana"
## Comes down on whoever the hazard goes for.
@export var hazard_model: String = "cat_paw"
## Rolls along the swept tiles.
@export var sweeper_model: String = "skateboard"
## By kind of tile (TileNodeData.Kind).
@export var tile_colors: PackedColorArray = PackedColorArray([Color("f3ead8"), Color("4fc266"), Color("ee5049"), Color("ffc93c"), Color("4aa8f0"), Color("9a62e8"), Color("ff9d4a")])
@export var light: Color = Color("ffd35a")
