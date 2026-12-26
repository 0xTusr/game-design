class_name TideCourse
extends RefCounted
## A race course on water, built from one description: COURSE is a list of points and lists of things. A new theme is a new
## dictionary like this one; High Tide takes everything else (water, banks, ramps, rings, computer players) from it.
##
## Places are counted along the line: `along` in metres from the start, `side` metres to the right of the middle.

const SPACING: float = 0.5
const COURSE: Dictionary[String, Variant] = {
	## x, z, half the width there. The first one is the start line; the way goes from point to point and closes by itself.
	"points": [
		Vector3(-12.0, 45.0, 6.5), Vector3(6.0, 45.0, 6.5), Vector3(24.0, 44.3, 6.5), Vector3(40.0, 40.5, 6.3), Vector3(51.0, 30.5, 6.0),
		Vector3(54.0, 17.0, 6.0), Vector3(49.5, 4.0, 5.6), Vector3(44.0, -8.0, 5.0), Vector3(42.5, -21.0, 5.0), Vector3(38.0, -33.0, 5.0),
		Vector3(28.0, -39.5, 4.5), Vector3(16.0, -40.5, 3.6), Vector3(2.0, -40.5, 3.6), Vector3(-14.0, -40.5, 3.6), Vector3(-26.0, -40.3, 5.0),
		Vector3(-38.0, -39.5, 5.5), Vector3(-48.0, -34.0, 5.5), Vector3(-52.0, -24.0, 5.0), Vector3(-52.0, -12.0, 6.0), Vector3(-51.5, -2.0, 6.2),
		Vector3(-45.0, 6.5, 6.2), Vector3(-35.0, 8.5, 6.2), Vector3(-25.0, 8.0, 6.4), Vector3(-17.0, 3.5, 6.0), Vector3(-11.0, -5.5, 5.8),
		Vector3(-2.0, -12.5, 5.8), Vector3(9.0, -11.5, 5.8), Vector3(16.0, -3.0, 6.6), Vector3(22.5, 6.0, 6.8), Vector3(24.5, 17.0, 6.2),
		Vector3(15.5, 26.0, 5.8), Vector3(2.0, 26.0, 5.8), Vector3(-14.0, 23.8, 5.8), Vector3(-31.0, 22.8, 5.8), Vector3(-43.5, 22.8, 5.8),
		Vector3(-54.0, 28.5, 6.0), Vector3(-54.0, 39.0, 6.0), Vector3(-43.5, 45.0, 6.3), Vector3(-28.0, 45.3, 6.5),
	],
	## How high the water stands: [along, height]. Between two of them it rises or falls evenly, two close together are a waterfall.
	"levels": [Vector2(0.0, 0.0), Vector2(158.0, 0.0), Vector2(197.0, 4.2), Vector2(238.0, 4.2), Vector2(238.4, 0.0)],
	## How much of the waves gets there: [along, 0 to 1].
	"calm": [Vector2(0.0, 1.0), Vector2(144.0, 1.0), Vector2(154.0, 0.18), Vector2(197.0, 0.18), Vector2(203.0, 0.4), Vector2(238.0, 0.4), Vector2(238.4, 1.0)],
	## Running water that carries you: [from, to].
	"currents": [Vector2(155.0, 199.0)],
	## Between solid walls: here nobody flies out: [from, to].
	"walls": [Vector2(154.0, 240.0)],
	## Where you take off. A dash in the last metres before `lip` is a big jump. `high` 0: no ramp, only an edge (the waterfall).
	## `cut` 0 or more: with a dash you land on that short cut.
	"ramps": [
		{"lip": 29.0, "side": -1.0, "half": 2.9, "long": 7.5, "high": 1.7, "cut": -1},
		{"lip": 238.0, "side": 0.0, "half": 5.2, "long": 6.0, "high": 0.0, "cut": -1},
		{"lip": 282.5, "side": 2.7, "half": 2.6, "long": 7.5, "high": 1.9, "cut": 0},
		{"lip": 397.0, "side": 1.6, "half": 2.7, "long": 7.0, "high": 1.6, "cut": -1},
		{"lip": 477.0, "side": 0.0, "half": 3.2, "long": 8.0, "high": 1.9, "cut": -1},
	],
	## Short cuts: a line of their own that begins and ends on the big one. Only who flies gets onto the shelf (`shelf`:
	## from, to, height, half its width, in metres along the short line).
	"cuts": [{
		"points": [Vector3(-42.0, 7.8, 5.0), Vector3(-34.0, 9.3, 4.6), Vector3(-24.0, 10.4, 4.4), Vector3(-10.0, 9.8, 4.4), Vector3(8.0, 7.2, 4.4), Vector3(19.0, 6.2, 6.0), Vector3(25.5, 11.0, 5.0)],
		"shelf": Vector4(33.0, 53.0, 1.9, 4.6),
	}],
	## Rings to ride through: [along, side, height of the middle, size]. High ones are for whoever flies.
	"rings": [
		Vector4(13.0, 3.2, 1.1, 1.75), Vector4(42.0, -0.6, 4.3, 1.9), Vector4(72.0, -3.2, 1.1, 1.75), Vector4(97.0, 2.6, 1.1, 1.75), Vector4(124.0, -2.2, 1.1, 1.75),
		Vector4(178.0, 1.2, 1.1, 1.75), Vector4(214.0, -3.0, 1.1, 1.75), Vector4(251.0, 0.0, 3.6, 1.9), Vector4(303.0, -3.0, 1.1, 1.75), Vector4(331.0, 3.0, 1.1, 1.75),
		Vector4(370.0, 3.2, 1.1, 1.75), Vector4(410.0, 1.4, 4.2, 1.9), Vector4(439.0, -3.0, 1.1, 1.75), Vector4(490.0, 0.0, 4.4, 1.9),
	],
	## The same on the short cuts: [which one, along, side, height].
	"cut_rings": [Vector4(0.0, 31.0, 0.0, 4.9), Vector4(0.0, 45.0, 0.0, 3.0)],
	## Things in the way: [toy, along, side, size, how round the space is it takes, turned by].
	"things": [
		["buoy", 63.0, 1.6, 1.0, 0.9, 0.0], ["buoy", 86.0, -1.4, 1.0, 0.9, 0.0], ["sponge", 110.0, 0.6, 1.0, 1.7, 30.0],
		["duck", 222.0, 3.4, 1.35, 1.9, 200.0], ["buoy", 262.0, 0.0, 1.0, 0.9, 0.0], ["soap", 312.0, 1.4, 1.0, 1.6, -20.0], ["buoy", 341.0, -1.2, 1.0, 0.9, 0.0],
		["buoy", 363.0, -1.0, 1.0, 0.9, 0.0], ["soap", 418.0, -2.4, 1.0, 1.6, 60.0], ["sponge", 428.0, 2.6, 1.0, 1.7, 10.0], ["buoy", 452.0, 1.0, 1.0, 0.9, 0.0],
	],
}


## One line to ride along: the course itself, or a short cut.
class Line extends RefCounted:
	var spots: PackedVector2Array = []
	var half: PackedFloat32Array = []
	var levels: PackedFloat32Array = []
	var calm: PackedFloat32Array = []
	var closed: bool = true
	var length: float = 0.0
	## Only for a short cut: where on the course it begins and ends, and its shelf.
	var from: float = 0.0
	var to: float = 0.0
	var shelf: Vector4 = Vector4.ZERO

	func index_at(along: float) -> int:
		var at: int = floori(along / SPACING)
		return posmod(at, spots.size()) if closed else clampi(at, 0, spots.size() - 1)

	func after(index: int) -> int:
		return (index + 1) % spots.size() if closed else mini(index + 1, spots.size() - 1)

	func _way_of(index: int) -> Vector2:
		var last: int = spots.size() - 1
		if closed:
			return (spots[(index + 2) % spots.size()] - spots[posmod(index - 1, spots.size())]).normalized()
		return (spots[mini(index + 2, last)] - spots[maxi(mini(index, last - 1) - 1, 0)]).normalized()

	func way_at(along: float) -> Vector2:
		var index: int = index_at(along)
		return _way_of(index).lerp(_way_of(after(index)), clampf(along / SPACING - floorf(along / SPACING), 0.0, 1.0)).normalized()

	func point_at(along: float, side: float = 0.0) -> Vector2:
		var index: int = index_at(along)
		var way: Vector2 = way_at(along)
		var spot: Vector2 = spots[index].lerp(spots[after(index)], along / SPACING - floorf(along / SPACING))
		if not closed and along < 0.0:
			spot = spots[0] + way * along
		elif not closed and along > length:
			spot = spots[spots.size() - 1] + way * (along - length)
		return spot + Vector2(-way.y, way.x) * side

	func _read(list: PackedFloat32Array, along: float) -> float:
		var index: int = index_at(along)
		return lerpf(list[index], list[after(index)], along / SPACING - floorf(along / SPACING))

	func half_at(along: float) -> float:
		return _read(half, along)

	func level_at(along: float) -> float:
		return _read(levels, along)

	func calm_at(along: float) -> float:
		return _read(calm, along)

	## How much the way turns there, radians a metre; above 0 to the right.
	func bend_at(along: float) -> float:
		return way_at(along - 2.0).angle_to(way_at(along + 2.0)) / 4.0

	## Where this place is on the line, looked for near `along`: x = along (goes on past the end of a lap), y = side.
	func find(at: Vector2, along: float, reach: int = 8) -> Vector2:
		var middle: int = floori(along / SPACING)
		var best := Vector2(along, 0.0)
		var least: float = INF
		for step: int in range(-reach, reach + 1):
			var number: int = middle + step
			if not closed and (number < 0 or number >= spots.size() - 1):
				continue
			var index: int = posmod(number, spots.size())
			var start: Vector2 = spots[index]
			var piece: Vector2 = spots[after(index)] - start
			var part: float = clampf((at - start).dot(piece) / maxf(piece.length_squared(), 0.0001), 0.0, 1.0)
			var off: Vector2 = at - start - piece * part
			if off.length_squared() < least:
				least = off.length_squared()
				best = Vector2((float(number) + part) * SPACING, signf(piece.cross(off)) * off.length())
		return best


var plan: Dictionary[String, Variant]
var main: Line
var cuts: Array[Line] = []
var length: float = 0.0
var ramps: Array[Dictionary] = []


func _init(course: Dictionary[String, Variant] = COURSE) -> void:
	plan = course
	main = _make(plan["points"] as Array, true)
	length = main.length
	for index: int in main.spots.size():
		main.levels.append(_from_list(plan["levels"] as Array, float(index) * SPACING))
		main.calm.append(_from_list(plan["calm"] as Array, float(index) * SPACING))
	for cut: Dictionary in plan["cuts"] as Array:
		var line: Line = _make(cut["points"] as Array, false)
		line.from = along_of(line.spots[0])
		line.to = along_of(line.spots[line.spots.size() - 1])
		line.shelf = cut["shelf"]
		for index: int in line.spots.size():
			var on: bool = float(index) * SPACING >= line.shelf.x and float(index) * SPACING <= line.shelf.y
			line.levels.append(line.shelf.z if on else 0.0)
			line.calm.append(0.12 if on else 1.0)
		cuts.append(line)
	for ramp: Dictionary in plan["ramps"] as Array:
		ramps.append(ramp)


## A smooth line through the points, one place every SPACING metres, and how wide it is there.
static func _make(points: Array, closed: bool) -> Line:
	var rough: Array[Vector3] = []
	var count: int = points.size()
	for index: int in count if closed else count - 1:
		var before: Vector3 = points[posmod(index - 1, count) if closed else maxi(index - 1, 0)]
		var after: Vector3 = points[(index + 1) % count]
		var later: Vector3 = points[(index + 2) % count if closed else mini(index + 2, count - 1)]
		for step: int in 20:
			rough.append((points[index] as Vector3).cubic_interpolate(after, before, later, float(step) / 20.0))
	if not closed:
		rough.append(points[count - 1])
	for turn: int in 90 if closed else 30:
		var old: Array[Vector3] = rough.duplicate()
		for index: int in range(0 if closed else 1, rough.size() - (0 if closed else 1)):
			rough[index] = old[index] * 0.5 + (old[index - 1] + old[(index + 1) % old.size()]) * 0.25
	if closed:
		rough.append(rough[0])
	var total: float = 0.0
	for index: int in rough.size() - 1:
		total += _flat(rough[index]).distance_to(_flat(rough[index + 1]))
	var steps: int = roundi(total / SPACING)
	var line := Line.new()
	line.closed = closed
	line.length = float(steps) * SPACING
	var walked: float = 0.0
	var at: int = 0
	for step: int in steps if closed else steps + 1:
		var goal: float = total * float(step) / float(steps)
		var next: float = _flat(rough[at]).distance_to(_flat(rough[at + 1]))
		while walked + next < goal and at < rough.size() - 2:
			walked += next
			at += 1
			next = _flat(rough[at]).distance_to(_flat(rough[at + 1]))
		var spot: Vector3 = rough[at].lerp(rough[at + 1], clampf((goal - walked) / maxf(next, 0.0001), 0.0, 1.0))
		line.spots.append(_flat(spot))
		line.half.append(spot.z)
	return line


## Where on the course the nearest place to this is.
func along_of(at: Vector2) -> float:
	var best: int = 0
	for index: int in main.spots.size():
		if at.distance_squared_to(main.spots[index]) < at.distance_squared_to(main.spots[best]):
			best = index
	return float(best) * SPACING


static func _flat(spot: Vector3) -> Vector2:
	return Vector2(spot.x, spot.y)


## A value between the two entries of a list [along, value] that lie round this place. After the last one it stays.
static func _from_list(list: Array, along: float) -> float:
	var before: Vector2 = list[0]
	for entry: Vector2 in list:
		if entry.x >= along:
			return lerpf(before.y, entry.y, clampf((along - before.x) / maxf(entry.x - before.x, 0.001), 0.0, 1.0))
		before = entry
	return before.y


## 0 is the course, 1 the first short cut.
func line_of(number: int) -> Line:
	return main if number <= 0 else cuts[number - 1]


## Metres along a line, as metres along the course.
func on_main(number: int, along: float) -> float:
	if number <= 0:
		return along
	var cut: Line = cuts[number - 1]
	return lerpf(cut.from, cut.to, clampf(along / cut.length, 0.0, 1.0))


func in_current(along: float) -> bool:
	return _is_in(plan["currents"] as Array, along)


func in_walls(along: float) -> bool:
	return _is_in(plan["walls"] as Array, along)


func _is_in(list: Array, along: float) -> bool:
	var here: float = fposmod(along, length)
	return list.any(func(part: Vector2) -> bool: return here >= part.x and here <= part.y)


## The ramp you are on, or heading for within `ahead` metres; -1: none.
func ramp_near(along: float, ahead: float) -> int:
	var here: float = fposmod(along, length)
	for index: int in ramps.size():
		var to_lip: float = fposmod((ramps[index]["lip"] as float) - here, length)
		if to_lip <= ahead:
			return index
	return -1


## How high a ramp stands over the water `back` metres before its lip. It begins a little under water.
static func ramp_high(ramp: Dictionary, back: float) -> float:
	var climbed: float = 1.0 - back / (ramp["long"] as float)
	return -INF if climbed < 0.0 or climbed > 1.0 or (ramp["high"] as float) <= 0.0 else (ramp["high"] as float) * pow(climbed, 1.35) - 0.12 * (1.0 - climbed)


## Three long waves, one sum: the same as in tide_waves.gdshaderinc, so boats, wakes and buoys lie on the water you see.
static func wave(at: Vector2, clock: float) -> float:
	return 0.55 * sin(at.dot(Vector2(0.86, 0.51)) * 0.42 + clock * 1.1) + 0.30 * sin(at.dot(Vector2(-0.53, 0.85)) * 0.71 + clock * 1.6) \
			+ 0.15 * sin(at.dot(Vector2(0.20, -0.98)) * 1.15 + clock * 2.3)


static func wave_slope(at: Vector2, clock: float) -> Vector2:
	return Vector2(0.86, 0.51) * (0.231 * cos(at.dot(Vector2(0.86, 0.51)) * 0.42 + clock * 1.1)) \
			+ Vector2(-0.53, 0.85) * (0.213 * cos(at.dot(Vector2(-0.53, 0.85)) * 0.71 + clock * 1.6)) \
			+ Vector2(0.20, -0.98) * (0.1725 * cos(at.dot(Vector2(0.20, -0.98)) * 1.15 + clock * 2.3))
