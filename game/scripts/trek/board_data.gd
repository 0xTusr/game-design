class_name BoardData
extends Resource
## A whole big board: the map, the look, what is for sale and what can happen. A new board is a new one of these
## (tools/board/great_bedroom.py writes the first) and a small script for the furniture.

@export var theme: BoardThemeConfig
@export var tiles: Array[TileNodeData] = []
@export var items: Array[ItemDefinition] = []
@export var events: Array[EventDefinition] = []
## The tile everybody begins on, and where the sweeper brings you.
@export var start: int = 0

var _far: Dictionary[int, PackedInt32Array] = {}

@export_group("Coins")
@export_range(0, 50) var start_coins: int = 10
@export_range(5, 60) var goal_price: int = 20
## How many everybody may buy at the very end, wherever they are.
@export_range(0, 5) var last_sale: int = 2
## Places that sell it at the same time, for 2, 3, 4 and 8 players.
@export var goals_for: Vector4 = Vector4(1.0, 2.0, 2.0, 4.0)
@export_range(0, 20) var gain: int = 3
@export_range(0, 20) var loss: int = 3
@export_range(0, 30) var duel_stake: int = 8
@export_range(0, 20) var hazard_bite: int = 8
@export_range(0, 5) var good_guess: int = 1
@export_range(0, 30) var award: int = 8
## Whoever walks past somebody takes this much from them.
@export_range(0, 5) var pass_by: int = 1

@export_group("Turn")
@export_range(2, 20) var die: int = 10
@export_range(1, 6) var pockets: int = 3
## Seconds to think about anything before it goes on by itself.
@export_range(3.0, 30.0, 0.5) var think_seconds: float = 10.0
@export_range(0.08, 0.6, 0.01) var step_seconds: float = 0.21
## How many rounds at the end count double.
@export_range(0, 5) var hot_rounds: int = 3
## A new goal is at least this many steps away from whoever just bought.
@export_range(0, 40) var goal_apart: int = 9


## Steps from every tile to `goal`, the shortest way. -1 = cannot get there.
func steps_to(goal: int) -> PackedInt32Array:
	if _far.has(goal):  # a map does not change while we play
		return _far[goal]
	var far := PackedInt32Array()
	far.resize(tiles.size())
	far.fill(-1)
	far[goal] = 0
	var border: Array[int] = [goal]
	while not border.is_empty():
		var here: int = border.pop_front()
		for tile: int in tiles.size():
			if far[tile] < 0 and tiles[tile].next.has(here):
				far[tile] = far[here] + 1
				border.append(tile)
	_far[goal] = far
	return far


## Which tiles lead here.
func before(tile: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for index: int in tiles.size():
		if tiles[index].next.has(tile):
			found.append(index)
	return found


func goal_spots() -> PackedInt32Array:
	var found := PackedInt32Array()
	for index: int in tiles.size():
		if tiles[index].goal_spot:
			found.append(index)
	return found


## What is wrong with this board; empty = nothing. The smoke test asks.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	for index: int in tiles.size():
		if tiles[index].next.is_empty():
			found.append("tile %d leads nowhere" % index)
		for next: int in tiles[index].next:
			if next < 0 or next >= tiles.size():
				found.append("tile %d leads to a tile that is not there" % index)
	if not found.is_empty():
		return found
	if goal_spots().size() < 3:
		found.append("fewer than three places for the goal")
	var home: PackedInt32Array = steps_to(start)
	for index: int in tiles.size():
		if home[index] < 0:
			found.append("no way home from tile %d" % index)
	for spot: int in goal_spots():
		if steps_to(spot)[start] < 0:
			found.append("the goal on tile %d cannot be reached" % spot)
	return found
