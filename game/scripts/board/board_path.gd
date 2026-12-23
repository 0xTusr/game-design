class_name BoardPath
extends RefCounted
## The loop of square tiles round a board. Tile 0 is in the middle of the row nearest the camera,
## the numbers go up to the right and round. Every board is one of these; only the size and the place differ.

const PITCH: float = 2.0  # from the middle of one tile to the next
const HALF: float = PITCH / 2.0
## One lap of this is ten tiles: g marbles, p gadget, r ouch, y surprise, b duel. Never two the same next to each other.
const PATTERN: String = "gpgrygpgrb"

var columns: int
var rows: int
var colors: String = ""
## The two tiles, left and right, where the robot vacuum stops.
var docks: PackedInt32Array = []
var _middles: Array[Vector3] = []


## `columns` has to be odd, so that there is a middle.
func _init(wide: int, deep: int) -> void:
	columns = wide
	rows = deep
	var side: int = wide / 2
	for x: int in range(0, side + 1):
		_add(x, deep - 1)
	for z: int in range(deep - 2, -1, -1):
		_add(side, z)
	for x: int in range(side - 1, -side - 1, -1):
		_add(x, 0)
	for z: int in range(1, deep):
		_add(-side, z)
	for x: int in range(-side + 1, 0):
		_add(x, deep - 1)
	for index: int in size():
		colors += PATTERN[index % PATTERN.length()]
	if colors[-1] == colors[0]:
		colors[-1] = "b"
	docks = [side + 1, size() - side - 1]


func _add(x: int, z: int) -> void:
	_middles.append(Vector3(float(x), 0.0, float(z) - float(rows - 1) / 2.0) * PITCH)


func size() -> int:
	return _middles.size()


func on_loop(tile: int) -> int:
	return posmod(tile, size())


func middle(tile: int) -> Vector3:
	return _middles[on_loop(tile)]


func other_dock(tile: int) -> int:
	return docks[0] if tile == docks[1] else docks[1]


## The direction to the next tile (way 1) or the one before (way -1).
func toward(tile: int, way: int) -> Vector3:
	return (middle(tile + way) - middle(tile)).normalized()


## Away from the middle of the board: where the flags stand.
func outward(tile: int) -> Vector3:
	var at: Vector3 = middle(tile)
	var side := Vector3.ZERO
	if absf(at.x) > half_x() - 0.1:
		side.x = signf(at.x)
	if absf(at.z) > half_z() - 0.1:
		side.z = signf(at.z)
	return side


## How many tiles apart, the short way round.
func gap(a: int, b: int) -> int:
	var around: int = on_loop(a - b)
	return mini(around, size() - around)


## From the middle of the board to the middle of the outer tiles.
func half_x() -> float:
	return float(columns - 1) / 2.0 * PITCH


func half_z() -> float:
	return float(rows - 1) / 2.0 * PITCH
