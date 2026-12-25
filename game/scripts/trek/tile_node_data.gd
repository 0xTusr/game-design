class_name TileNodeData
extends Resource
## One tile of a big board: where it lies, what it does and where you can go from it.

enum Kind { PLAIN, GAIN, LOSS, EVENT, DUEL, ITEM, SHOP }

@export var at: Vector3 = Vector3.ZERO
@export var kind: Kind = Kind.PLAIN
## The tiles that follow. More than one: a fork, whoever walks here chooses.
## Written out in full: with "= []" an exported game forgets what stands in the file.
@export var next: PackedInt32Array = PackedInt32Array()
## What it costs to step onto this tile (a gate). Whoever cannot pay cannot go this way. 0 = free.
@export var toll: int = 0
## Gain and loss count this many times.
@export var times: int = 1
## The goal can be sold here.
@export var goal_spot: bool = false
## Part of the way the board's sweeper rolls along (an event).
@export var swept: bool = false
## What this way is called at a fork. Empty = the tile has no name.
@export var way_name: String = ""
