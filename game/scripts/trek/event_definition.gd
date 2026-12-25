class_name EventDefinition
extends Resource
## What a "?" tile can do. Every event is a small script of its own in scripts/trek/events/ that fills in `run`;
## what it is called, how it looks, how much and how often stands in the board's file, so each board can dress it differently.
## A new event: a new script like those, and a line in the board's file (for the bedroom: tools/board/great_bedroom.py).

## The words may hold the board's own: {coins}, {parts}, {hazard} ... (BoardThemeConfig.fill), and {power}.
@export var title: String = ""
@export var line: String = ""
@export var icon: Texture2D
@export var color: Color = Color("ffc93c")
## Marbles, tiles ... whatever counts for this one.
@export_range(0, 30) var power: int = 5
## How often it comes up, next to the others. 0 = never.
@export_range(0.0, 5.0, 0.1) var weight: float = 1.0
## How long everybody sees it. 0 = as long as the board says.
@export_range(0.0, 8.0, 0.1) var seconds: float = 0.0


## Can it happen now? An event without anybody to happen to is left out of the draw.
func able(_board: TrekBoard, _seat: int) -> bool:
	return true


## Only on the host, for the one who landed on the tile. Everything it changes is a value of the board, so friends see it by themselves.
func run(_board: TrekBoard, _seat: int) -> void:
	pass
