class_name CoasterRide
extends RefCounted
## One roller coaster ride, as a list: the line through the room, what stands along it, and what hangs over it.
## Everything is a sum of the seconds since the start, so every machine sees the same train and the same targets without a word
## over the network. A ride for another theme is another function like `bedroom()`, plus the furniture (BlasterCoaster._build_room).

enum Kind { BOARD, BUNNY, MOUSE, CLOCK, ZED, GOLD, BOSS }
enum Bar { RULER, WASHING, PENCIL }

const STEP: float = 0.5  # metres between two points of the line
const TICK: float = 0.05  # seconds between two entries of the timetable
const SEARCH: float = 9.0  # seconds before and after its moment that a target is looked for
const WIDE: float = 0.86  # how far to the side something may be and still count as in front of us (tangent)
const LOW: float = -0.40
const HIGH: float = 0.52
const NEAR: float = 7.0
const FAR: float = 44.0
## Where the eye is, seen from the middle of a row: behind and above it.
const EYE_BACK: float = 3.5
const EYE_UP: float = 3.05
## By Kind: how big the model is drawn, how high its middle is above its feet then, and how far from that a dart still hits (metres).
const GROWN: Array[float] = [1.6, 1.8, 1.75, 2.0, 1.8, 1.8, 1.85]
const MIDDLE: Array[float] = [2.05, 0.95, 0.75, 1.5, 0.0, 0.0, 5.2]
const SIZE: Array[float] = [1.10, 0.95, 0.90, 1.35, 0.95, 1.25, 3.2]
const STANDS: int = -1  # on the furniture or the floor, not on a shelf
const DECK: float = 5.2  # from a plank to the one above it
const GAPS: Array[float] = [2.9, 2.9, 3.6, 4.0, 0.0, 0.0, 0.0]  # between two in a row, by Kind


class Target extends RefCounted:
	var kind: Kind = Kind.BOARD
	var home: Vector3 = Vector3.ZERO
	var run: Vector3 = Vector3.ZERO  # half of the way it goes to and fro (or across, for gold)
	var shift: float = 0.0  # so that a row does not hop in step
	var from: float = 0.0  # seconds of the ride during which it can be hit
	var till: float = 0.0
	var parent: int = -1  # a Z: which clock sent it
	var shelf: int = STANDS  # what it stands on


## A plank on strings, or on the floor, that holds a row of targets.
class Shelf extends RefCounted:
	var at: Vector3
	var yaw: float
	var wide: float
	var decks: int = 1
	var from: float = INF  # it comes down from the ceiling for its targets, and goes up again after them
	var till: float = 0.0


class Bridge extends RefCounted:
	var kind: Bar
	var along: float
	var string_length: float


var points: Array[Vector3] = []
## Rows of targets on a hanging shelf: [seconds, kind, how many with four players, metres away, right (-1 to 1), up].
## Seen from the middle of the train at that moment. Where there is no room for a shelf it moves a little by itself.
var rows: Array[Array] = []
## Rows on furniture: [about when, kind, how many, middle, half the length of the row, half of the way it runs to and fro].
var stands: Array[Array] = []
## The golden ones: [seconds, metres away, from (right, up), to (right, up)].
var golds: Array[Array] = []
## What you duck under: [seconds, kind, length of its strings].
var bars: Array[Array] = []
## Slower on some stretches: [from share, to share, metres per second].
var brakes: Array[Vector3] = []
## Furniture you cannot see or build through.
var solids: Array[AABB] = []
var start_along: float = 8.0
var climb_speed: float = 5.6
var top_speed: float = 12.4
var slow_speed: float = 6.4
var top: float = 25.0
## The boss drives along ahead of us on the floor: from when, till when, how far ahead and how far to the right of the line.
var boss_from: float = 0.0
var boss_till: float = 0.0
var boss_ahead: float = 17.0
var boss_side: float = 7.5
var zed_after: float = 1.5  # a clock that still rings this long after it came up sends its Z
var zed_flight: float = 1.9

var line: PackedVector3Array = []
var yaws: PackedFloat32Array = []
var pitches: PackedFloat32Array = []
var banks: PackedFloat32Array = []
var seconds: float = 0.0
var length: float = 0.0
var targets: Array[Target] = []
var shelves: Array[Shelf] = []
var bridges: Array[Bridge] = []
var boss: int = -1
var _alongs: PackedFloat32Array = []
var _speeds: PackedFloat32Array = []


## Through the giant bedroom: up along the wall, down past the bookcase, under the bed, over the desk, round the lava lamp.
static func bedroom() -> CoasterRide:
	var ride := CoasterRide.new()
	ride.points.assign([
		Vector3(38, 2.6, 32), Vector3(28, 2.6, 32), Vector3(18, 3.0, 32), Vector3(8, 6.0, 32), Vector3(-20, 18.5, 32), Vector3(-34, 24.0, 32),
		Vector3(-44, 25.2, 28.5), Vector3(-49.0, 25.0, 19.5), Vector3(-50, 21.0, 9), Vector3(-50, 11.5, -2), Vector3(-49, 5.6, -12), Vector3(-45.5, 4.6, -20.5),
		Vector3(-37, 4.6, -27), Vector3(-26, 4.6, -29), Vector3(-14, 4.8, -29.4), Vector3(-4, 7.5, -29.8), Vector3(5, 13, -30.5), Vector3(15, 18.8, -31.5),
		Vector3(27, 19.6, -32), Vector3(38, 19.6, -31), Vector3(46.5, 19.2, -26.5), Vector3(50, 18.4, -18), Vector3(50, 17.3, -8.5),
	])
	for turn: int in range(1, 12):
		var angle: float = deg_to_rad(45.0 * float(turn))
		ride.points.append(Vector3(37.0 + 12.0 * cos(angle), 16.6 - 10.6 * float(turn) / 12.0, -1.0 + 12.0 * sin(angle)))
	ride.points.append_array([
		Vector3(24.6, 5.8, -3), Vector3(21.5, 5.8, -10), Vector3(14, 6.2, -14), Vector3(5, 6.8, -14.6), Vector3(-8, 9.5, -13.5), Vector3(-20, 15, -11.5), Vector3(-30, 18.8, -10),
		Vector3(-38.5, 19.0, -6), Vector3(-42, 15.0, 1), Vector3(-41, 9.0, 8), Vector3(-35, 5.4, 14.5), Vector3(-25, 4.4, 17), Vector3(-12, 4.4, 17), Vector3(2, 4.8, 17), Vector3(16, 4.4, 17),
		Vector3(30, 4.2, 17), Vector3(41, 3.8, 17), Vector3(46.3, 3.5, 19.2), Vector3(48.5, 3.2, 24.5), Vector3(46.3, 2.9, 29.8),
	] as Array[Vector3])
	# Slowly under the bed, where the bunnies live, and past the sock monster.
	ride.brakes.assign([Vector3(0.265, 0.345, 8.5), Vector3(0.49, 0.665, 8.2), Vector3(0.80, 1.0, 7.0)])
	ride.solids.assign([
		AABB(Vector3(-42, 9.4, -40), Vector3(34, 4.8, 23)),  # the bed
		AABB(Vector3(14.5, 14.9, -40), Vector3(36, 1.3, 16)),  # the desk
		AABB(Vector3(-58, 0, -15), Vector3(4.4, 30, 28)),  # the bookcase
	])
	ride.boss_from = 61.4
	ride.boss_till = 71.0
	ride.rows.assign([
		# Up the chain: easy ones to warm up.
		[2.6, Kind.BOARD, 4, 18.0, 0.44, 0.10],
		[4.4, Kind.BOARD, 4, 19.0, -0.46, 0.08],
		[6.6, Kind.BUNNY, 4, 19.0, 0.44, 0.06],
		[8.8, Kind.MOUSE, 3, 19.0, -0.46, 0.06],
		[10.8, Kind.BUNNY, 5, 19.0, 0.42, 0.04],
		# Round the top.
		[13.0, Kind.CLOCK, 2, 21.0, -0.34, 0.06],
		[15.0, Kind.BOARD, 5, 20.0, 0.46, 0.0],
		[17.0, Kind.BUNNY, 4, 21.0, 0.44, 0.02],
		[19.6, Kind.BOARD, 4, 21.0, 0.44, 0.02],
		# After the bed: up to the desk.
		[25.6, Kind.BOARD, 4, 20.0, 0.42, 0.10],
		[27.6, Kind.BUNNY, 5, 19.0, 0.46, 0.08],
		[30.0, Kind.BOARD, 4, 19.0, 0.46, 0.06],
		[32.6, Kind.MOUSE, 3, 20.0, 0.46, 0.06],
		# Round the lava lamp: straight ahead, because everything flies past to the left.
		[35.0, Kind.BOARD, 5, 22.0, 0.10, 0.06],
		[37.2, Kind.CLOCK, 2, 22.0, 0.12, 0.04],
		[39.4, Kind.BUNNY, 5, 22.0, 0.10, 0.06],
		[41.6, Kind.BOARD, 5, 22.0, 0.10, 0.06],
		[43.8, Kind.MOUSE, 3, 22.0, 0.12, 0.06],
		[46.0, Kind.BUNNY, 5, 22.0, 0.10, 0.08],
		[48.0, Kind.BOARD, 5, 19.0, 0.38, 0.08],
		# Along the bed and up.
		[51.4, Kind.BUNNY, 4, 19.0, -0.46, 0.06],
		[53.6, Kind.CLOCK, 2, 20.0, -0.44, 0.04],
		[56.2, Kind.BOARD, 5, 20.0, -0.40, 0.0],
		[58.4, Kind.MOUSE, 3, 20.0, -0.44, 0.02],
		# With the monster, that drives on the right.
		[60.8, Kind.BUNNY, 5, 19.0, -0.46, 0.06],
		[63.2, Kind.BOARD, 5, 19.0, -0.46, 0.06],
		[65.6, Kind.MOUSE, 4, 19.0, -0.46, 0.06],
		[68.2, Kind.BUNNY, 5, 19.0, -0.44, 0.06],
		# Home again: the last chance.
		[74.8, Kind.BOARD, 6, 20.0, 0.42, 0.08],
	])
	ride.stands.assign([
		[17.5, Kind.MOUSE, 3, Vector3(-54.6, 18.5, -3), Vector3(0, 0, 6), Vector3(0, 0, 1.6)],
		[19.5, Kind.MOUSE, 3, Vector3(-54.6, 6.6, -5), Vector3(0, 0, 6), Vector3(0, 0, 1.6)],
		[21.5, Kind.BUNNY, 5, Vector3(-28, 0, -20.5), Vector3(8, 0, 0), Vector3(0.8, 0, 0)],
		[23.5, Kind.BUNNY, 5, Vector3(-17, 0, -36.5), Vector3(7, 0, 0), Vector3(0.8, 0, 0)],
		[25.0, Kind.BOARD, 4, Vector3(-3, 0, -21), Vector3(5, 0, 0), Vector3.ZERO],
		[29.0, Kind.CLOCK, 2, Vector3(40, 16.2, -37), Vector3(3, 0, 0), Vector3.ZERO],
		[52.0, Kind.BUNNY, 4, Vector3(-24, 14.3, -20), Vector3(8, 0, 0), Vector3(0.8, 0, 0)],
	])
	ride.golds.assign([
		[12.4, 18.0, Vector2(-0.7, 0.34), Vector2(0.7, 0.2)],
		[34.2, 18.0, Vector2(0.7, 0.32), Vector2(-0.6, 0.16)],
		[59.2, 19.0, Vector2(0.7, 0.36), Vector2(-0.6, 0.2)],
		[74.2, 18.0, Vector2(-0.5, 0.30), Vector2(0.6, 0.22)],
	])
	ride.bars.assign([
		[8.0, Bar.RULER, 60.0], [24.4, Bar.WASHING, 3.0], [32.2, Bar.PENCIL, 60.0], [49.9, Bar.WASHING, 60.0], [56.4, Bar.RULER, 60.0], [62.4, Bar.PENCIL, 60.0],
	])
	return ride


# ---- Building it --------------------------------------------------------------------------------------

## The line and the timetable, then where everything stands. `share`: how many targets, 1 = as written (four players).
func build(share: float) -> void:
	_draw_line()
	_drive()
	_put_targets(share)


## A smooth closed curve through the points, cut into equal steps.
func _draw_line() -> void:
	var raw := PackedVector3Array()
	var count: int = points.size()
	for index: int in count:
		var p0: Vector3 = points[posmod(index - 1, count)]
		var p1: Vector3 = points[index]
		var p2: Vector3 = points[(index + 1) % count]
		var p3: Vector3 = points[(index + 2) % count]
		var t1: float = sqrt(p0.distance_to(p1))
		var t2: float = t1 + sqrt(p1.distance_to(p2))
		var t3: float = t2 + sqrt(p2.distance_to(p3))
		for part: int in 40:
			var t: float = lerpf(t1, t2, float(part) / 40.0)
			var a1: Vector3 = p0.lerp(p1, t / t1)
			var a2: Vector3 = p1.lerp(p2, (t - t1) / (t2 - t1))
			var a3: Vector3 = p2.lerp(p3, (t - t2) / (t3 - t2))
			raw.append(a1.lerp(a2, t / t2).lerp(a2.lerp(a3, (t - t1) / (t3 - t1)), (t - t1) / (t2 - t1)))
	line = _even(raw)
	for again: int in 34:  # soften it, so nothing jerks
		var soft := line.duplicate()
		for index: int in line.size():
			soft[index] = line[index] * 0.5 + (line[index - 1] + line[(index + 1) % line.size()]) * 0.25
		line = soft
	line = _even(line)
	length = float(line.size()) * STEP
	var turn: float = 0.0
	for index: int in line.size():
		var way: Vector3 = (line[(index + 1) % line.size()] - line[index - 1]).normalized()
		var yaw: float = atan2(-way.x, -way.z)
		turn = yaw if index == 0 else turn + angle_difference(turn, yaw)
		yaws.append(turn)
		pitches.append(asin(way.y))
	for index: int in line.size():
		var before: float = yaws[posmod(index - 4, line.size())]
		banks.append(clampf(angle_difference(before, yaws[(index + 4) % line.size()]) / (8.0 * STEP) * 4.2, -0.6, 0.6))
	banks = _soft(banks, 10, false)
	pitches = _soft(pitches, 4, false)


func _even(raw: PackedVector3Array) -> PackedVector3Array:
	var total: float = 0.0
	for index: int in raw.size():
		total += raw[index].distance_to(raw[(index + 1) % raw.size()])
	var count: int = roundi(total / STEP)
	var step: float = total / float(count)
	var result := PackedVector3Array()
	var gone: float = 0.0
	for index: int in raw.size():
		var next: Vector3 = raw[(index + 1) % raw.size()]
		var long: float = raw[index].distance_to(next)
		while result.size() < count and float(result.size()) * step <= gone + long:
			result.append(raw[index].lerp(next, (float(result.size()) * step - gone) / long))
		gone += long
	return result


func _soft(values: PackedFloat32Array, times: int, _angles: bool) -> PackedFloat32Array:
	for again: int in times:
		var soft: PackedFloat32Array = values.duplicate()
		for index: int in values.size():
			soft[index] = values[index] * 0.5 + (values[posmod(index - 1, values.size())] + values[(index + 1) % values.size()]) * 0.25
		values = soft
	return values


## Slow up the chain, fast below, slow above, and a brake into the station: once round.
func _drive() -> void:
	var peak: int = 0
	for index: int in line.size():
		if line[index].y > line[peak].y:
			peak = index
	var goals := PackedFloat32Array()
	var count: int = line.size()
	for index: int in count:
		var gone: float = float(index) * STEP
		var here: int = int(start_along / STEP) + index
		var deep: float = clampf((top - line[here % count].y) / (top - 3.0), 0.0, 1.0)
		var goal: float = sqrt(lerpf(slow_speed * slow_speed, top_speed * top_speed, deep))
		if here <= peak:
			goal = climb_speed
		for brake: Vector3 in brakes:
			if gone / length >= brake.x and gone / length <= brake.y:
				goal = minf(goal, brake.z)
		goals.append(goal)
	goals = _calm(goals)
	var along: float = 0.0
	var speed: float = 0.0
	while along < length - 0.02 and _alongs.size() < 4000:
		_alongs.append(along)
		_speeds.append(speed)
		var left: float = length - along
		var goal: float = minf(goals[mini(int(along / STEP), count - 1)], sqrt(2.0 * 2.6 * left))
		speed = clampf(goal, maxf(speed - 6.0 * TICK, 0.15), speed + 3.2 * TICK)
		along += speed * TICK
	_alongs.append(length)
	_speeds.append(0.0)
	seconds = float(_alongs.size() - 1) * TICK


func _calm(values: PackedFloat32Array) -> PackedFloat32Array:
	for again: int in 60:
		var soft: PackedFloat32Array = values.duplicate()
		for index: int in range(1, values.size() - 1):
			soft[index] = values[index] * 0.5 + (values[index - 1] + values[index + 1]) * 0.25
		values = soft
	return values


# ---- Where is what, at which second ------------------------------------------------------------------------

## How far along the line the middle of the train is.
func along_at(time: float) -> float:
	var at: float = clampf(time / TICK, 0.0, float(_alongs.size() - 1))
	var index: int = mini(int(at), _alongs.size() - 2)
	var part: float = at - float(index)
	var from: float = _alongs[index]
	var to: float = _alongs[index + 1]
	var v0: float = _speeds[index] * TICK
	var v1: float = _speeds[index + 1] * TICK
	var square: float = part * part
	var cube: float = square * part
	return start_along + from * (2.0 * cube - 3.0 * square + 1.0) + v0 * (cube - 2.0 * square + part) + to * (3.0 * square - 2.0 * cube) + v1 * (cube - square)


func speed_at(time: float) -> float:
	return _speeds[clampi(int(time / TICK), 0, _speeds.size() - 1)]


## When the middle of the train is this far (metres from the start of the line, once round).
func time_at(along: float) -> float:
	var gone: float = along - start_along
	var low: int = 0
	var high: int = _alongs.size() - 1
	while high - low > 1:
		var middle: int = (low + high) / 2
		if _alongs[middle] <= gone:
			low = middle
		else:
			high = middle
	return (float(low) + clampf((gone - _alongs[low]) / maxf(_alongs[high] - _alongs[low], 0.0001), 0.0, 1.0)) * TICK


func spot(along: float) -> Vector3:
	var at: float = fposmod(along / STEP, float(line.size()))
	var index: int = int(at) % line.size()
	return line[index].lerp(line[(index + 1) % line.size()], at - floorf(at))


func _value(list: PackedFloat32Array, along: float) -> float:
	var at: float = fposmod(along / STEP, float(list.size()))
	var index: int = int(at) % list.size()
	return lerpf(list[index], list[(index + 1) % list.size()], at - floorf(at))


func yaw(along: float) -> float:
	var at: float = fposmod(along / STEP, float(yaws.size()))
	var index: int = int(at) % yaws.size()
	return lerp_angle(yaws[index], yaws[(index + 1) % yaws.size()], at - floorf(at))


## A seat of the train: on the rails, leaning with them. Forward is -z.
func seat(along: float, side: float) -> Transform3D:
	var basis := Basis.from_euler(Vector3(_value(pitches, along), yaw(along), _value(banks, along)))
	return Transform3D(basis, spot(along) + basis.x * side)


## Where somebody in this row looks from, and which way: as smooth as the rails, but it never leans or dives as far as they do.
func eye(along: float, side: float) -> Transform3D:
	var turn: float = 0.0
	var here: float = yaw(along)
	for ahead: float in [0.0, 2.5, 5.0, 7.5]:  # into the bend
		turn += angle_difference(here, yaw(along + ahead)) * 0.25
	var slope: float = 0.0
	for off: float in [-3.0, -1.0, 1.0, 3.0, 5.0]:
		slope += _value(pitches, along + off) * 0.2
	var basis := Basis.from_euler(Vector3(slope * 0.62 - 0.05, here + turn, 0.0))
	var flat := Basis(Vector3.UP, here + turn * 0.5)
	return Transform3D(basis, spot(along) + flat.x * side + Vector3.UP * EYE_UP + basis.z * EYE_BACK)


## Which way something is, seen from this eye: right and up as tangents. Behind us = far outside.
static func aim_at(eye_now: Transform3D, place: Vector3) -> Vector2:
	var seen: Vector3 = place * eye_now
	return Vector2(seen.x, seen.y) / -seen.z if seen.z < -0.5 else Vector2(99.0, 99.0)


static func way_of(eye_now: Transform3D, aim: Vector2) -> Vector3:
	return (eye_now.basis * Vector3(aim.x, aim.y, -1.0)).normalized()


## The middle of a target at this second.
func place_of(index: int, time: float) -> Vector3:
	var target: Target = targets[index]
	var up := Vector3(0.0, MIDDLE[target.kind], 0.0)
	match target.kind:
		Kind.BOARD:
			return target.home + up
		Kind.BUNNY:
			var hop: float = absf(sin(time * 4.6 + target.shift))
			return target.home + target.run * sin(time * 1.2 + target.shift) + up + Vector3(0.0, 1.3 * hop, 0.0)
		Kind.MOUSE:
			return target.home + target.run * sin(time * 1.55 + target.shift) + up
		Kind.CLOCK:
			return target.home + up
		Kind.ZED:
			var part: float = clampf((time - target.from) / maxf(target.till - target.from, 0.01), 0.0, 1.0)
			var goal: Vector3 = spot(along_at(target.till)) + Vector3(0.0, 2.6, 0.0)
			return target.home.lerp(goal, part) + Vector3(0.0, 2.4 * sin(part * PI) + 0.25 * sin(time * 6.0), 0.0)
		Kind.GOLD:
			var gone: float = clampf((time - target.from) / maxf(target.till - target.from, 0.01), 0.0, 1.0)
			return target.home + target.run * (gone * 2.0 - 1.0) + Vector3(0.0, 0.9 * sin(time * 3.1), 0.0)
		_:
			return boss_feet(time) + up


## The boss drives on the floor beside the line, ahead of us, and swerves.
func boss_feet(time: float) -> Vector3:
	var ahead: float = along_at(clampf(time, boss_from, boss_till)) + boss_ahead + 2.5 * sin(time * 0.9)
	var turn := Basis(Vector3.UP, yaw(ahead))
	var place: Vector3 = spot(ahead) + turn.x * (boss_side + 1.5 * sin(time * 1.7))
	var late: float = maxf(time - boss_till, 0.0) + maxf(boss_from - time, 0.0)
	return Vector3(place.x, 0.0, place.z) + turn.x * minf(late * late * 3.0, 0.0)


## How many darts it takes.
static func hits_of(kind: Kind) -> int:
	return 3 if kind == Kind.CLOCK else 1


# ---- Targets ---------------------------------------------------------------------------------------------------

func _put_targets(share: float) -> void:
	for row: Array in rows:
		_hang_row(row, maxi(roundi(float(row[2] as int) * share), 1))
	for stand: Array in stands:
		_put_row(stand[1] as Kind, maxi(roundi(float(stand[2] as int) * share), 1), stand[3] as Vector3, stand[4] as Vector3, stand[5] as Vector3, stand[0] as float)
	for gold: Array in golds:
		var time: float = gold[0]
		var now: Transform3D = eye(along_at(time), 0.0)
		var from: Vector2 = gold[2]
		var to: Vector2 = gold[3]
		var a: Vector3 = now * (Vector3(from.x, from.y, -1.0) * (gold[1] as float))
		var b: Vector3 = now * (Vector3(to.x, to.y, -1.0) * (gold[1] as float))
		var target := _new_target(Kind.GOLD, (a + b) / 2.0, (b - a) / 2.0)
		target.from = time - 1.6
		target.till = time + 1.6
	boss = targets.size()
	var big := _new_target(Kind.BOSS, Vector3.ZERO, Vector3.ZERO)
	big.from = boss_from
	big.till = boss_till
	for clock: int in targets.size():  # the ones that send a Z
		if targets[clock].kind != Kind.CLOCK or targets[clock].till - targets[clock].from < zed_after + 0.4:
			continue
		var zed := _new_target(Kind.ZED, place_of(clock, 0.0) + Vector3(0.0, 0.4, 0.0), Vector3.ZERO)
		zed.parent = clock
		zed.from = targets[clock].from + zed_after
		zed.till = zed.from + zed_flight
	for bar: Array in bars:
		var bridge := Bridge.new()
		bridge.along = along_at(bar[0] as float)
		bridge.kind = bar[1]
		bridge.string_length = bar[2]
		bridges.append(bridge)


## A shelf of one plank, or two, with a row on it. It tries the place we asked for first, then others near it.
func _hang_row(row: Array, many: int) -> void:
	var time: float = row[0]
	var kind: Kind = row[1]
	var now: Transform3D = eye(along_at(time), 0.0)
	var shelf := Shelf.new()
	shelf.yaw = now.basis.get_euler().y
	shelf.decks = 2 if many > 3 else 1
	var below: int = (many + 1) / 2 if shelf.decks == 2 else many
	var runs: float = 1.2 if kind == Kind.MOUSE else 0.0
	var side: Vector3 = Basis(Vector3.UP, shelf.yaw).x
	shelf.wide = GAPS[kind] * float(below - 1) + 2.6 + runs * 2.0
	var best: float = -INF
	for away: float in [0.0, -3.0, 3.0, -6.0, 6.0]:
		for right: float in [0.0, 0.1, -0.12, 0.22, -0.24, 0.36, -0.36, -0.92, -1.05]:
			for up: float in [0.0, 0.1, 0.2, 0.3]:
				var aim := Vector2(row[4] as float, (row[5] as float) + up)
				aim.x += right * signf(aim.x)
				var at: Vector3 = now * (Vector3(aim.x, aim.y, -1.0) * ((row[3] as float) + away))
				var cost: float = absf(away) * 0.4 + absf(right) * 14.0 + up * 14.0
				if -cost <= best:
					continue
				var room: float = _room_for(at, side, shelf)
				if room - cost > best:
					best = room - cost
					shelf.at = at
	shelves.append(shelf)
	for deck: int in shelf.decks:
		var here: int = below if deck == 0 else many - below
		var first: int = targets.size()
		_put_row(kind, here, shelf.at + Vector3(0.0, DECK * float(deck), 0.0), side * GAPS[kind] * float(here - 1) / 2.0, side * runs, time, shelves.size() - 1)
		for index: int in range(first, targets.size()):
			shelf.from = minf(shelf.from, targets[index].from)
			shelf.till = maxf(shelf.till, targets[index].till)


## How far a shelf is up in the ceiling at this second: 0 = it hangs where it belongs.
func lifted(index: int, time: float) -> float:
	if index < 0:
		return 0.0
	var shelf: Shelf = shelves[index]
	return 34.0 * (1.0 - smoothstep(shelf.from - 1.6, shelf.from - 0.3, time) + smoothstep(shelf.till + 0.5, shelf.till + 1.8, time))


## 0 = this shelf and its strings hang free of the track, the furniture and the walls. Below: how much too close.
func _room_for(at: Vector3, side: Vector3, shelf: Shelf) -> float:
	var worst: float = 0.0
	for part: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var end: Vector3 = at + side * part * shelf.wide / 2.0
		if absf(end.x) > 56.0 or absf(end.z) > 38.0 or end.y < 1.2 or end.y > 30.0:
			return -100.0
		for solid: AABB in solids:
			if solid.grow(1.0).has_point(end) or solid.grow(1.0).has_point(end + Vector3.UP * 4.0):
				return -100.0
		for index: int in range(0, line.size(), 4):
			var point: Vector3 = line[index]
			if point.y > end.y - 4.8:
				worst = minf(worst, 20.0 * (Vector2(point.x - end.x, point.z - end.z).length() - 3.4))
	return worst


func _put_row(kind: Kind, many: int, middle: Vector3, half: Vector3, runs: Vector3, time: float, shelf: int = STANDS) -> void:
	for index: int in many:
		var part: float = 0.0 if many == 1 else float(index) / float(many - 1) * 2.0 - 1.0
		var target := _new_target(kind, middle + half * part, runs)
		target.shift = float(index) * 1.9 + time
		target.shelf = shelf
		_find_window(targets.size() - 1, time)


func _new_target(kind: Kind, home: Vector3, runs: Vector3) -> Target:
	var target := Target.new()
	target.kind = kind
	target.home = home
	target.run = runs
	targets.append(target)
	return target


## From when to when it can be seen from the middle of the train: the longest stretch round this moment.
func _find_window(index: int, time: float) -> void:
	var longest: float = 0.0
	var since: float = -1.0
	var target: Target = targets[index]
	var round_it: float = SEARCH if target.shelf == STANDS else SEARCH / 2.0
	var from: float = maxf(time - round_it, 0.0)
	var till: float = minf(time + round_it, seconds)
	target.from = time
	target.till = time
	var at: float = from
	while at <= till:
		var seen: bool = in_sight(index, at)
		if seen and since < 0.0:
			since = at
		if since >= 0.0 and (not seen or at + 0.1 > till):
			if at - since > longest:
				longest = at - since
				target.from = since
				target.till = at
			since = -1.0
		at += 0.1


func in_sight(index: int, time: float) -> bool:
	var now: Transform3D = eye(along_at(time), 0.0)
	var place: Vector3 = place_of(index, time)
	var aim: Vector2 = aim_at(now, place)
	var far: float = now.origin.distance_to(place)
	if absf(aim.x) > WIDE or aim.y < LOW or aim.y > HIGH or far < NEAR or far > FAR:
		return false
	for solid: AABB in solids:
		if not solid.grow(0.5).has_point(place) and solid.intersects_segment(now.origin, place):
			return false
	return true
