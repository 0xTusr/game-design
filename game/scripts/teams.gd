class_name Teams
extends RefCounted
## Two or three teams for one minigame. Any game that ranks everybody can be played this way: you play as always, and the team whose
## players did better on average wins together. The host draws the teams, friends get them with the state of the game.

const COLORS: Array[Color] = [Brand.ORANGE, Brand.BLUE, Brand.PINK]
const NAMES: PackedStringArray = ["Orange", "Blue", "Pink"]
## Every team also has a shape, so nobody needs the colour.
const SIGNS: PackedStringArray = ["▲", "●", "■"]
## Fewer than this and it is no team.
const FEWEST: int = 4
## Games where helping each other means nothing, or gives it all away (file names).
const NOT_FOR: PackedStringArray = ["clone_audit"]

## Seat -> 0, 1 or 2. Empty = everybody for themselves.
static var sides: Dictionary[int, int] = {}


static func are_on() -> bool:
	return not sides.is_empty()


## How many teams there are. Six or seven people make three of them, any other number two: that is always as even as it goes.
static func count_for(people: int) -> int:
	return 0 if people < FEWEST else 3 if people == 6 or people == 7 else 2


## How many are playing now (0 = everybody for themselves).
static func count() -> int:
	var most: int = 0
	for seat: int in sides:
		most = maxi(most, sides[seat] + 1)
	return most


## By chance, as even as it goes: with five it is three against two, with seven three against two against two.
static func draw(seats: Array[int]) -> void:
	sides.clear()
	if seats.size() < FEWEST:
		return
	var line: Array[int] = seats.duplicate()
	line.shuffle()
	var teams: int = count_for(seats.size())
	var first: int = randi() % teams
	for index: int in line.size():
		sides[line[index]] = (index + first) % teams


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


static func sign_of(seat: int) -> String:
	return SIGNS[sides[seat]] if sides.has(seat) else ""


static func suits(path: String) -> bool:
	return not NOT_FOR.has(path.get_file().get_basename())


## Rows as Minigame.rank makes them. Afterwards a whole team shares a place, and everybody in it gets what that place brings:
## in the team that wins, all of them are first.
static func share(rows: Array) -> Array:
	var sums: Dictionary[int, float] = {}
	var heads: Dictionary[int, int] = {}
	for row: Array in rows:
		if sides.has(row[0]):
			var side: int = sides[row[0]]
			sums[side] = (sums.get(side, 0.0) as float) + float(row[2] as int)
			heads[side] = (heads.get(side, 0) as int) + 1
	if heads.size() < 2:  # everybody else has left
		return rows
	var shared: Array = []
	for row: Array in rows:
		if not sides.has(row[0]):
			continue
		var mine: int = sides[row[0]]
		var mean: float = sums[mine] / float(heads[mine])
		var place: int = 1
		for side: int in heads:
			var theirs: float = sums[side] / float(heads[side])
			if side != mine and theirs < mean and not is_equal_approx(theirs, mean):
				place += 1
		shared.append([row[0], row[1], place, Minigame.points_for(place, rows.size())])
	shared.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2] or a[2] == b[2] and a[1] > b[1])
	return shared
