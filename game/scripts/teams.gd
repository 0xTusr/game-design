class_name Teams
extends RefCounted
## Two teams for one minigame. Any game that ranks everybody can be played this way: you play as always, and the team whose
## players did better on average wins together. The host draws the teams, friends get them with the state of the game.

const COLORS: Array[Color] = [Brand.ORANGE, Brand.BLUE]
const NAMES: PackedStringArray = ["Orange", "Blue"]
## Fewer than this and it is no team.
const FEWEST: int = 4
## Games where helping each other means nothing, or gives it all away (file names).
const NOT_FOR: PackedStringArray = ["clone_audit"]

## Seat -> 0 or 1. Empty = everybody for themselves.
static var sides: Dictionary[int, int] = {}


static func are_on() -> bool:
	return not sides.is_empty()


## By chance, as even as it goes: with five it is three against two.
static func draw(seats: Array[int]) -> void:
	sides.clear()
	if seats.size() < FEWEST:
		return
	var line: Array[int] = seats.duplicate()
	line.shuffle()
	var first: int = randi() % 2
	for index: int in line.size():
		sides[line[index]] = (index + first) % 2


static func clear() -> void:
	sides.clear()


static func together(one: int, other: int) -> bool:
	return one != other and sides.has(one) and sides.get(one) == sides.get(other)


## Only one team is still in: then it is over.
static func settled(still_in: Array) -> bool:
	return are_on() and not still_in.is_empty() and still_in.all(func(seat: int) -> bool: return seat == still_in[0] or together(seat, still_in[0]))


static func members(side: int) -> PackedInt32Array:
	var found := PackedInt32Array()
	for seat: int in sides:
		if sides[seat] == side:
			found.append(seat)
	found.sort()
	return found


static func color_of(seat: int) -> Color:
	return COLORS[sides[seat]] if sides.has(seat) else Color.WHITE


static func suits(path: String) -> bool:
	return not NOT_FOR.has(path.get_file().get_basename())


## Rows as Minigame.rank makes them. Afterwards a whole team shares a place, and what it brings.
static func share(rows: Array) -> Array:
	var sums: Array[float] = [0.0, 0.0]
	var heads: Array[int] = [0, 0]
	for row: Array in rows:
		if sides.has(row[0]):
			sums[sides[row[0]]] += float(row[2] as int)
			heads[sides[row[0]]] += 1
	if heads[0] == 0 or heads[1] == 0:  # everybody of one team has left
		return rows
	var mean: Array[float] = [sums[0] / float(heads[0]), sums[1] / float(heads[1])]
	var shared: Array = []
	for row: Array in rows:
		if not sides.has(row[0]):
			continue
		var mine: int = sides[row[0]]
		var place: int = 1 if mean[mine] < mean[1 - mine] or is_equal_approx(mean[0], mean[1]) else 2
		shared.append([row[0], row[1], place, Minigame.points_for(place, rows.size())])
	shared.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2] or a[2] == b[2] and a[1] > b[1])
	return shared
