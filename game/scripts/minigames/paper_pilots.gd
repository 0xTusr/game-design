class_name PaperPilots
extends Minigame
## Paper Pilots: the bedroom of the doll's house on the board grows round you until it is a giant hall, and everybody
## races three laps through it on a folded paper plane.
##
## Height is fuel: a plane always flies on by itself, diving makes it faster and climbing slower. Rings add 1% of speed
## each, for the rest of the race. Hit something and you are a ball of paper for a moment; nobody is ever out.
##
## Where a plane is, is counted along the course: `along` from the start line, `side` to the right of the middle, `high`
## above the floor. One of those steps is `map_size` metres: everything below is drawn for size 1 and the whole room grows. So nothing here needs physics, and a friend's own plane can answer their stick
## at once (_steer runs on every machine) while the host stays the judge (_rules).

const LAPS: int = 3
const SPACING: float = 0.5
const HALL := Vector2(38.0, 24.0)  # half the room, once it has grown
const WALL: float = 27.0
const POINTS: Array[Vector2] = [
	Vector2(-31.0, 1.0), Vector2(-31.0, -8.0), Vector2(-26.5, -14.5), Vector2(-17.0, -16.2), Vector2(-5.0, -15.4), Vector2(6.0, -16.2),
	Vector2(15.5, -15.2), Vector2(22.5, -8.5), Vector2(22.0, 3.0), Vector2(17.5, 12.0), Vector2(6.0, 15.8), Vector2(-6.0, 14.6), Vector2(-15.0, 11.4), Vector2(-24.0, 11.6),
]
const HALF: float = 4.6  # the course is this wide to both sides
const LOW: float = 0.9
const TOP: float = 11.5
const RING_SIZE: float = 1.75
## Rings: [share of the lap, side, high].
const RINGS: Array[Vector3] = [
	Vector3(0.075, 0.0, 3.2), Vector3(0.145, -1.8, 6.9), Vector3(0.265, 1.8, 7.7), Vector3(0.375, -1.6, 2.8), Vector3(0.455, 0.6, 5.2),
	Vector3(0.555, 0.0, 4.2), Vector3(0.625, 2.2, 6.4), Vector3(0.72, 0.0, 3.0), Vector3(0.845, 0.0, 4.9), Vector3(0.915, 1.6, 7.6),
]
## Things that stand on the floor and that you fly over: [from, to, how high].
const BED := Vector3(0.0, 0.0, 6.2)  # where it stands follows from the room, see _measure
const BOOKS := Vector3(0.935, 0.985, 5.6)
const HURDLE := Vector3(0.838, 0.852, 2.7)
## A cardboard tube to fly through. Inside the air is quick.
const TUBE := Vector2(0.505, 0.605)
const TUBE_HIGH: float = 4.2
const TUBE_IN: float = 2.5
const TUBE_OUT: float = 3.8
## A gate of blocks: [share, half of the opening, how high the opening is, how high the whole thing is].
const GATE := Vector4(0.695, 2.5, 5.6, 7.9)
## The lamp warms the air: [from, to, side].
const WARM := Vector3(0.872, 0.925, 1.2)
const PAW_AT: float = 0.79
const PAW_EVERY: float = 2.7
const PAW_WARNS: float = 1.15
const PAW_STAYS: float = 0.75
const PAW_SIZE: float = 1.75
## Toys on strings: [share, side, high], what and how large. They hang still in the first lap.
const HANGING: Array[Array] = [
	[Vector3(0.392, 2.4, 4.8), "star_light", 1.15], [Vector3(0.43, -2.4, 4.6), "block_moon", 1.35], [Vector3(0.48, 2.6, 6.2), "rocket", 0.8],
	[Vector3(0.655, -2.6, 5.4), "duck", 1.05], [Vector3(0.75, 2.2, 5.8), "star_light", 1.15],
]
const HANG_SIZE: float = 1.45
const SWING: float = 2.6
const CRASH_SECONDS: float = 0.95
const FONT: String = "res://assets/fonts/fredoka_bold.tres"

@export_group("Map")
## How large the room and everything in it is, next to the pilots. Speeds stay the same, so a larger map is a longer lap.
@export_range(0.8, 2.5, 0.05) var map_size: float = 1.4
@export_group("Flying")
## Metres per second of a plane that flies level.
@export_range(5.0, 20.0, 0.1) var cruise_speed: float = 9.4
@export_range(3.0, 12.0, 0.5) var slowest_speed: float = 6.5
@export_range(12.0, 35.0, 0.5) var fastest_speed: float = 24.0
## How much speed height is worth. 0 = diving gives nothing.
@export_range(0.0, 20.0, 0.5) var height_is_fuel: float = 11.0
@export_range(3.0, 16.0, 0.5) var steer_speed: float = 11.5
@export_range(3.0, 16.0, 0.5) var climb_speed: float = 9.5
@export_group("Dash")
@export_range(0.5, 8.0, 0.1) var dash_every: float = 3.0
@export_range(0.1, 2.0, 0.05) var dash_seconds: float = 0.6
## Metres per second on top while it lasts.
@export_range(1.0, 15.0, 0.5) var dash_boost: float = 8.0
@export_group("Barrel roll")
@export_range(0.2, 6.0, 0.1) var roll_every: float = 1.6
@export_range(0.2, 1.5, 0.05) var roll_seconds: float = 0.65
## Metres per second to the side.
@export_range(0.0, 20.0, 0.5) var roll_push: float = 12.0
@export_group("Rings")
## Speed for every ring: 0.01 = 1%. They add up until ring_bonus_most, and stay for the whole race.
@export_range(0.0, 0.1, 0.005) var ring_bonus: float = 0.01
@export_range(0.0, 1.0, 0.01) var ring_bonus_most: float = 0.25
@export_group("Race")
## Whoever is far behind flies up to this much faster.
@export_range(0.0, 0.4, 0.01) var catch_up: float = 0.1
## Seconds the others get after the first one is in.
@export_range(3.0, 30.0, 1.0) var last_call_seconds: float = 12.0
@export_group("")


class Flyer extends RefCounted:
	var along: float = 0.0
	var side: float = 0.0
	var high: float = 6.0
	var speed: float = 9.0
	var side_speed: float = 0.0
	var climb: float = 0.0
	var dash: float = 0.0
	var dash_wait: float = 0.0
	var roll: float = 0.0
	var roll_wait: float = 0.0
	var roll_way: float = 1.0
	var crash: float = 0.0
	var go_on: float = 0.0  # where the plane unfolds again after a crash
	var safe: float = 0.0
	var rings: int = 0
	var next_ring: int = 0  # counted over all laps
	var finish: float = -1.0
	var place: int = 1
	var stick: Vector2 = Vector2.ZERO
	# What this machine draws.
	var pivot: Node3D
	var plane: Node3D
	var ball: Node3D
	var trail: GPUParticles3D
	var bank: float = 0.0
	var spin: float = 0.0
	var seen_rings: int = 0
	var seen_lap: int = 1
	var seen_dash: bool = false
	var seen_roll: bool = false
	var seen_crash: bool = false
	# Computer player.
	var miss: Vector2 = Vector2.ZERO
	var miss_left: float = 0.0


var length: float = 0.0
var bed: Vector3 = BED
var elapsed: float = 0.0
var swing_since: float = -1.0
var cat_since: float = -1.0
var flyers: Dictionary[int, Flyer] = {}
var _line: PackedVector2Array = []
var _bends: PackedFloat32Array = []
var _guide_line: Array[Vector3] = []  # along, side, high: a good way round, for the CPUs and after the finish
var _last_call: float = -1.0
var _tiles: Dictionary = {}  # seat -> its tile on the board
var _flags: PackedInt32Array = []
var _flags_shown: bool = false
# The picture.
var _path: BoardPath
var _grow: float = 14.0  # the bedroom on the board becomes this many times as large
var _middle: Vector3  # of the bedroom, on the board
var _world: Node3D
var _house: Node3D
var _walls_up: Node3D
var _grown: Array[ShaderMaterial] = []
var _arrived: float = -1.0
var _hoops: Array[MeshInstance3D] = []
var _hoop_paints: Array[StandardMaterial3D] = []
var _hanging: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
var _paw: Node3D
var _paw_mark: MeshInstance3D
var _seen_paw: bool = false
var _cat_asleep: Node3D
var _cat_awake: Node3D
var _look_from: Vector3
var _look_at: Vector3
var _meter: Control
var _meter_joy: float = 0.0  # just flew through a ring


func title() -> String:
	return "PAPER PILOTS"


func rules() -> String:
	return "Three laps on a paper plane! Dive to go fast, climbing slows you.\nEvery ring makes you 1% faster for the whole race."


func controls() -> Array:
	return [["move", "Fly up, down, left, right"], ["lunge", "Dash"], ["shove", "Barrel roll: nothing hanging hits you"]]


func duration() -> float:
	return 120.0


func mood() -> String:
	return "day"  # the light of the board, that is where we come from


func allows_block() -> bool:
	return false


func marks_you() -> bool:
	return false  # no ring under a plane; the camera flies behind yours


func intro_seconds(_after_guide: bool) -> float:
	return 7.0


func intro_text() -> String:
	return str(maxi(ceili(time_left), 1)) if time_left <= 3.0 else ""


func clock_text() -> String:
	return "%d" % ceili(maxf(_last_call, 0.0)) if _last_call >= 0.0 else ""


func camera_from() -> Vector3:
	return BoardGame.view_of(BoardGame.size_for(crowd).x)[0]


func camera_target() -> Vector3:
	return BoardGame.view_of(BoardGame.size_for(crowd).x)[1]


func room_size() -> float:
	return BoardGame.room_for(BoardGame.size_for(crowd).x)


# ---- The course -------------------------------------------------------------------------

func _measure() -> void:
	_line = SlipperDerby.make_line(1.0, POINTS)
	length = float(_line.size()) * SPACING
	for index: int in _line.size():
		var here: float = float(index) * SPACING
		_bends.append(way_at(here - 2.0).angle_to(way_at(here + 2.0)) / 4.0)
	bed = Vector3(along_of(Vector2(-15.4, -16.0)) / length, along_of(Vector2(5.4, -16.0)) / length, BED.z)
	for ring: Vector3 in RINGS:
		_guide_line.append(Vector3(ring.x * length, ring.y, ring.z))
	for spot: Vector3 in [Vector3(bed.x - 0.02, 0.0, 7.6), Vector3(bed.y, 0.0, 7.2), Vector3(TUBE.x - 0.005, 0.0, 4.2), Vector3(TUBE.y, 0.0, 4.4),
			Vector3(GATE.x, 0.0, 3.2), Vector3(WARM.x + 0.01, WARM.z, 6.4), Vector3(BOOKS.y, 0.0, 6.9)]:
		_guide_line.append(Vector3(spot.x * length, spot.y, spot.z))
	_guide_line.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)


func along_of(at: Vector2) -> float:
	var best: int = 0
	for index: int in _line.size():
		if at.distance_squared_to(_line[index]) < at.distance_squared_to(_line[best]):
			best = index
	return float(best) * SPACING


func way_at(along: float) -> Vector2:
	var index: int = int(fposmod(along / SPACING, float(_line.size()))) % _line.size()
	return (_line[(index + 2) % _line.size()] - _line[index - 1]).normalized()


## Smoother than way_at: turns between two points of the line as well.
func ahead_at(along: float) -> Vector3:
	var part: float = fposmod(along / SPACING, 1.0)
	var way: Vector2 = way_at(along).lerp(way_at(along + SPACING), part).normalized()
	return Vector3(way.x, 0.0, way.y)


func bend_at(along: float) -> float:
	return _bends[int(fposmod(along / SPACING, float(_line.size()))) % _line.size()]


func spot_at(along: float, side: float, high: float) -> Vector3:
	var at: float = fposmod(along / SPACING, float(_line.size()))
	var index: int = int(at) % _line.size()
	var flat: Vector2 = _line[index].lerp(_line[(index + 1) % _line.size()], at - floorf(at))
	var way: Vector3 = ahead_at(along)
	return Vector3(flat.x - way.z * side, high, flat.y + way.x * side)


## The lowest you can fly here: the floor, or the bed, or a pile of books.
func ground_at(along: float) -> float:
	var share: float = fposmod(along, length) / length
	for thing: Vector3 in [bed, BOOKS, HURDLE]:
		if share >= thing.x and share <= thing.y:
			return thing.z + LOW
	return LOW


func in_tube(along: float) -> bool:
	var share: float = fposmod(along, length) / length
	return share >= TUBE.x and share <= TUBE.y


## A good way to fly: side and height, this far along.
func guide_at(along: float) -> Vector2:
	var here: float = fposmod(along, length)
	var count: int = _guide_line.size()
	for index: int in count + 1:
		var to: Vector3 = _guide_line[index % count] + Vector3(length if index == count else 0.0, 0.0, 0.0)
		if here <= to.x:
			var from: Vector3 = _guide_line[index - 1] if index > 0 else _guide_line[count - 1] - Vector3(length, 0.0, 0.0)
			var part: float = clampf((here - from.x) / maxf(to.x - from.x, 0.01), 0.0, 1.0)
			return Vector2(lerpf(from.y, to.y, part), lerpf(from.z, to.z, part))
	return Vector2(0.0, 5.0)


func hanging_at(index: int, time: float) -> Vector3:
	var home: Vector3 = HANGING[index][0]
	var wide: float = SWING * clampf((time - swing_since) / 2.0, 0.0, 1.0) if swing_since >= 0.0 else 0.0
	return Vector3(home.x * length, home.y - signf(home.y) * wide * 0.7 + wide * sin(time * 1.7 + float(index) * 1.9), home.z + 0.25 * sin(time * 1.1 + float(index)))


## Which way the paw comes down now, and how far it is: 0 to PAW_WARNS is the warning. x = side, y = seconds.
func paw_at(time: float) -> Vector2:
	if cat_since < 0.0 or time < cat_since:
		return Vector2(0.0, -1.0)
	var turn: int = int((time - cat_since) / PAW_EVERY)
	return Vector2([-2.4, 1.6, 0.0, 2.6, -1.2][turn % 5] as float, fmod(time - cat_since, PAW_EVERY))


func paw_is_down(time: float) -> bool:
	var paw: Vector2 = paw_at(time)
	return paw.y >= PAW_WARNS and paw.y < PAW_WARNS + PAW_STAYS


# ---- Flying (every machine) ----------------------------------------------------------------

func _bonus(flyer: Flyer) -> float:
	return 1.0 + minf(float(flyer.rings) * ring_bonus, ring_bonus_most)


func _steer(flyer: Flyer, delta: float) -> void:
	for clock: String in ["dash", "dash_wait", "roll", "roll_wait", "safe"]:
		flyer.set(clock, maxf((flyer.get(clock) as float) - delta, 0.0))
	if flyer.crash > 0.0:
		flyer.crash = maxf(flyer.crash - delta, 0.0)
		flyer.speed = move_toward(flyer.speed, 0.0, 16.0 * delta)
		flyer.climb -= 18.0 * delta
		flyer.high += flyer.climb * delta
		var floor_here: float = ground_at(flyer.along) - 0.25
		if flyer.high < floor_here:
			flyer.high = floor_here
			flyer.climb = absf(flyer.climb) * 0.45
		if flyer.crash <= 0.0 and is_authority():
			_unfold(flyer)
		return
	var part: float = clampf(flyer.along / (length * LAPS), 0.0, 1.0)
	var behind: float = clampf((_first_along() - flyer.along) / 45.0, 0.0, 1.0)
	var slowest: float = slowest_speed / map_size
	var cruise: float = cruise_speed / map_size * _bonus(flyer) * (1.0 + catch_up * behind + 0.06 * part)
	flyer.speed += (cruise - flyer.speed) * (1.0 - exp(-0.55 * delta))
	flyer.speed -= height_is_fuel / map_size * flyer.climb / maxf(flyer.speed, 4.0) * delta
	if flyer.dash > 0.0:
		flyer.speed = maxf(flyer.speed, cruise + dash_boost / map_size)
	if in_tube(flyer.along):
		flyer.speed += 4.0 * delta
	flyer.speed = clampf(flyer.speed, slowest, fastest_speed / map_size)
	var push: float = flyer.stick.x * steer_speed * (1.0 if flyer.roll <= 0.0 else 0.35) + (flyer.roll_way * roll_push if flyer.roll > 0.0 else 0.0)
	flyer.side_speed += (push / map_size - flyer.side_speed) * (1.0 - exp(-7.0 * delta))
	var lift: float = -flyer.stick.y * climb_speed / map_size
	if flyer.speed < slowest + 0.6:
		lift = minf(lift, 1.5)  # too slow to climb
	var share: float = fposmod(flyer.along, length) / length
	if share > WARM.x and share < WARM.y and absf(flyer.side - WARM.z) < 2.6:
		lift += 5.0
		flyer.speed += 3.0 * delta
	flyer.climb += (lift - flyer.climb) * (1.0 - exp(-6.0 * delta))
	flyer.along += _along_speed(flyer) * delta
	flyer.side = clampf(flyer.side + flyer.side_speed * delta, -HALF, HALF)
	flyer.high = clampf(flyer.high + flyer.climb * delta, LOW, TOP)
	if flyer.high <= LOW and flyer.climb < 0.0:
		flyer.climb = 0.0
	# On top of the bed or the books you slide along; the front of them is for _rules.
	var ground: float = ground_at(flyer.along)
	if flyer.high < ground and flyer.high > ground - 0.9:
		flyer.high = ground
		flyer.climb = maxf(flyer.climb, 0.0)
	if in_tube(flyer.along):
		var off := Vector2(flyer.side, flyer.high - TUBE_HIGH)
		if off.length() < TUBE_OUT - 0.5 and off.length() > TUBE_IN:
			off = off.normalized() * TUBE_IN
		elif off.length() >= TUBE_OUT - 0.5 and off.length() < TUBE_OUT:
			off = off.normalized() * TUBE_OUT
		flyer.side = off.x
		flyer.high = maxf(off.y + TUBE_HIGH, LOW)


## In a bend the outside is the longer way, so a plane there gets less far along the course.
func _along_speed(flyer: Flyer) -> float:
	return flyer.speed / clampf(1.0 - flyer.side * bend_at(flyer.along), 0.6, 1.5)


func _first_along() -> float:
	var first: float = -INF
	for seat: int in flyers:
		first = maxf(first, flyers[seat].along)
	return first


func _dash(flyer: Flyer) -> void:
	if flyer.dash_wait > 0.0 or flyer.crash > 0.0:
		return
	flyer.dash = dash_seconds
	flyer.dash_wait = dash_every


func _roll(flyer: Flyer) -> void:
	if flyer.roll_wait > 0.0 or flyer.crash > 0.0:
		return
	flyer.roll = roll_seconds
	flyer.roll_wait = roll_every
	flyer.roll_way = signf(flyer.stick.x) if absf(flyer.stick.x) > 0.2 else (-1.0 if flyer.side > 0.0 else 1.0)


# ---- Rules (host) ----------------------------------------------------------------------------

func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var slot: int = slot_of(seat)
		var flyer := Flyer.new()
		var row: int = slot / 4
		var in_row: int = mini(crowd - row * 4, 4)
		flyer.along = -3.4 - 2.6 * float(row)
		flyer.side = (float(slot % 4) - float(in_row - 1) / 2.0) * 2.2
		flyer.high = BOOKS.z + LOW
		flyers[seat] = flyer
		_tiles[seat] = BoardGame.start_tile(_path, slot)
		alien.steered = true
		alien.led = true
		alien.respawn_on_fall = false
		alien.riding = true
		alien.pressed.connect(_on_pressed)
		_make_plane(alien, flyer)
	if is_authority() and BoardMatch.running and BoardMatch.size == Vector2i(_path.columns, _path.rows):
		var home: Dictionary = BoardMatch.saved.get("tile_of", {})
		for seat: int in flyers:
			_tiles[seat] = home.get(seat, _tiles[seat])
		_flags = BoardMatch.saved.get("flags", PackedInt32Array())
	_place_everything()


func _on_pressed(alien: Alien, action: String) -> void:
	var flyer: Flyer = flyers.get(alien.player_index)
	if flyer == null or not is_authority() or phase != Phase.PLAYING or flyer.finish >= 0.0:
		return
	if action == "lunge":
		_dash(flyer)
	elif action == "shove":
		_roll(flyer)


func tick_host(delta: float) -> void:
	elapsed += delta
	if _last_call >= 0.0:
		_last_call = maxf(_last_call - delta, 0.0)
	for seat: int in flyers.keys():
		var alien: Alien = alien_of(seat)
		if alien == null:
			flyers.erase(seat)
			continue
		var flyer: Flyer = flyers[seat]
		flyer.stick = alien.stick() if flyer.finish < 0.0 else _auto_stick(flyer, Vector2.ZERO)
		var before := Vector3(flyer.along, flyer.side, flyer.high)
		_steer(flyer, delta)
		if flyer.crash <= 0.0:
			_rules(flyer, before)
	_bump_each_other()
	var points: Dictionary = scores()
	for row: Array in Minigame.rank(points):
		flyers[row[0] as int].place = row[2]


## What this plane flew through or into since `before`.
func _rules(flyer: Flyer, before: Vector3) -> void:
	var lap: int = floori(flyer.along / length)
	if flyer.finish < 0.0 and flyer.along >= length * LAPS:
		flyer.finish = elapsed
		if _last_call < 0.0:
			_last_call = last_call_seconds
	if swing_since < 0.0 and flyer.along >= length:
		swing_since = elapsed
	if cat_since < 0.0 and flyer.along >= length * (LAPS - 1):
		cat_since = elapsed + 0.6
	# Rings. A missed one is gone until the next lap.
	while flyer.along >= _ring_along(flyer.next_ring):
		var ring: Vector3 = RINGS[flyer.next_ring % RINGS.size()]
		if before.x <= _ring_along(flyer.next_ring) and Vector2(flyer.side - ring.y, flyer.high - ring.z).length() < RING_SIZE + 0.35 and flyer.finish < 0.0:
			flyer.rings += 1
		flyer.next_ring += 1
	if flyer.safe > 0.0 or flyer.finish >= 0.0:
		return
	var here: float = fposmod(flyer.along, length)
	var start: float = float(lap) * length
	var at := Vector2(flyer.side, flyer.high)
	if flyer.high < ground_at(flyer.along) - 0.05:
		_crumple(flyer, start + _ground_end(here / length))
	elif in_tube(flyer.along) and not in_tube(before.x):
		var off: float = (at - Vector2(0.0, TUBE_HIGH)).length()
		if off > TUBE_IN + 0.15 and off < TUBE_OUT:
			_crumple(flyer, flyer.along + 2.0)
	elif absf(here - GATE.x * length) < 0.9:
		var outside: bool = absf(flyer.side) > GATE.y - 0.3
		if (outside and flyer.high < GATE.w) or (flyer.high > GATE.z - 0.2 and flyer.high < GATE.w):
			_crumple(flyer, start + GATE.x * length + 2.4)
	if flyer.roll > 0.0 or flyer.crash > 0.0:
		return
	for index: int in HANGING.size():
		var toy: Vector3 = hanging_at(index, elapsed)
		if absf(here - toy.x) < 1.2 and at.distance_to(Vector2(toy.y, toy.z)) < HANG_SIZE + 0.35:
			_crumple(flyer, flyer.along + 2.6)
			return
	if paw_is_down(elapsed) and absf(here - PAW_AT * length) < PAW_SIZE + 0.2 and absf(flyer.side - paw_at(elapsed).x) < PAW_SIZE + 0.2:
		_crumple(flyer, start + PAW_AT * length + 3.2)


func _ring_along(number: int) -> float:
	return (RINGS[number % RINGS.size()].x + float(number / RINGS.size())) * length


func _ground_end(share: float) -> float:
	for thing: Vector3 in [bed, BOOKS, HURDLE]:
		if share >= thing.x and share <= thing.y:
			return thing.y * length + 0.8 if thing == HURDLE else (share * length + 1.5)
	return share * length


func _crumple(flyer: Flyer, go_on: float) -> void:
	flyer.crash = CRASH_SECONDS
	flyer.go_on = go_on
	flyer.speed = 3.5
	flyer.climb = 5.0
	flyer.side_speed = 0.0
	flyer.dash = 0.0
	flyer.roll = 0.0
	flyer.along -= 0.8


## A new plane, past the thing we hit, on a good height.
func _unfold(flyer: Flyer) -> void:
	flyer.along = maxf(flyer.along, flyer.go_on)
	flyer.high = maxf(guide_at(flyer.along).y, ground_at(flyer.along) + 0.4)
	flyer.side = clampf(flyer.side, -1.8, 1.8)
	flyer.climb = 0.0
	flyer.speed = cruise_speed / map_size * 0.85
	flyer.safe = 1.6


func _bump_each_other() -> void:
	var list: Array = flyers.values()
	for one: int in list.size():
		for two: int in range(one + 1, list.size()):
			var a: Flyer = list[one]
			var b: Flyer = list[two]
			if a.crash > 0.0 or b.crash > 0.0 or a.finish >= 0.0 or b.finish >= 0.0:
				continue
			var gap := Vector3(a.along - b.along, a.side - b.side, a.high - b.high)
			if absf(gap.z) < 1.3 and absf(gap.y) < 1.3:  # in somebody's slipstream
				if gap.x < -2.0 and gap.x > -9.0:
					a.speed += 0.05
				elif gap.x > 2.0 and gap.x < 9.0:
					b.speed += 0.05
			if absf(gap.x) > 1.8 / map_size or absf(gap.y) > 1.8 / map_size or absf(gap.z) > 1.3 / map_size:
				continue
			var way: float = signf(gap.y) if absf(gap.y) > 0.05 else 1.0
			a.side_speed = way * (3.0 if b.roll <= 0.0 else 0.0 if a.roll > 0.0 else 12.0) if a.roll <= 0.0 else a.side_speed
			b.side_speed = -way * (3.0 if a.roll <= 0.0 else 12.0) if b.roll <= 0.0 else b.side_speed


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in flyers:
		var flyer: Flyer = flyers[seat]
		result[seat] = 1000.0 - flyer.finish if flyer.finish >= 0.0 else flyer.along
	return result


func is_over() -> bool:
	if _last_call < 0.0:
		return false
	return _last_call <= 0.0 or flyers.values().all(func(flyer: Flyer) -> bool: return flyer.finish >= 0.0)


## 20 bytes for a plane.
func collect_state() -> Dictionary:
	var bytes := PackedByteArray()
	bytes.resize(flyers.size() * 20)
	var at: int = 0
	for seat: int in flyers:
		var flyer: Flyer = flyers[seat]
		bytes.encode_u8(at, seat)
		bytes.encode_u8(at + 1, int(flyer.dash > 0.0) | int(flyer.roll > 0.0) << 1 | int(flyer.crash > 0.0) << 2 | int(flyer.safe > 0.0) << 3 | int(flyer.roll_way > 0.0) << 4 | flyer.place << 5 & 0xe0)
		bytes.encode_u8(at + 2, mini(flyer.rings, 255))
		bytes.encode_u8(at + 3, clampi(roundi(flyer.dash_wait * 20.0), 0, 255))
		bytes.encode_u32(at + 4, clampi(roundi((flyer.along + 100.0) * 100.0), 0, 0x7fffffff))
		for pair: Array in [[8, flyer.side], [10, flyer.high], [12, flyer.speed], [14, flyer.side_speed], [16, flyer.climb]]:
			bytes.encode_s16(at + (pair[0] as int), clampi(roundi((pair[1] as float) * 500.0), -32000, 32000))
		bytes.encode_u16(at + 18, clampi(roundi((flyer.finish + 1.0) * 100.0), 0, 65535))
		at += 20
	var homes := PackedInt32Array()
	for seat: int in _tiles:
		homes.append_array([seat, _tiles[seat] as int])
	return {"p": bytes, "e": elapsed, "sw": swing_since, "ct": cat_since, "lc": _last_call, "h": homes, "f": _flags}


func apply_state(game_state: Dictionary) -> void:
	elapsed = game_state.get("e", elapsed) as float
	swing_since = game_state.get("sw", swing_since) as float
	cat_since = game_state.get("ct", cat_since) as float
	_last_call = game_state.get("lc", _last_call) as float
	_flags = game_state.get("f", _flags) as PackedInt32Array
	var homes: PackedInt32Array = game_state.get("h", PackedInt32Array())
	for at: int in range(0, homes.size() - 1, 2):
		_tiles[homes[at]] = homes[at + 1]
	var bytes: PackedByteArray = game_state.get("p", PackedByteArray())
	var known: Array[int] = []
	for at: int in range(0, bytes.size() - 19, 20):
		var flyer: Flyer = flyers.get(bytes.decode_u8(at))
		if flyer == null:
			continue
		known.append(bytes.decode_u8(at))
		var flags: int = bytes.decode_u8(at + 1)
		var was_crash: bool = flyer.crash > 0.0
		flyer.dash = 0.1 if flags & 1 else 0.0
		if flags & 2 and flyer.roll <= 0.0:
			flyer.roll = roll_seconds
		elif not flags & 2:
			flyer.roll = 0.0
		flyer.crash = maxf(flyer.crash, 0.1) if flags & 4 else 0.0
		flyer.safe = 0.1 if flags & 8 else 0.0
		flyer.roll_way = 1.0 if flags & 16 else -1.0
		flyer.place = flags >> 5 if flags >> 5 > 0 else 8
		flyer.rings = bytes.decode_u8(at + 2)
		flyer.dash_wait = float(bytes.decode_u8(at + 3)) / 20.0
		flyer.finish = float(bytes.decode_u16(at + 18)) / 100.0 - 1.0
		var true_along: float = float(bytes.decode_u32(at + 4)) / 100.0 - 100.0
		# What the host says is one trip old. Everybody a trip further on, so we race next to them, not behind them.
		var trip: float = minf(float(Net.stats.trip_ms()) / 1000.0, 0.4)
		if phase == Phase.PLAYING and flyer.crash <= 0.0:
			true_along += _along_speed(flyer) * trip
		var true_side: float = float(bytes.decode_s16(at + 8)) / 500.0
		var true_high: float = float(bytes.decode_s16(at + 10)) / 500.0
		flyer.speed = lerpf(flyer.speed, float(bytes.decode_s16(at + 12)) / 500.0, 0.3)
		var mine: bool = alien_of(bytes.decode_u8(at)) == my_alien() and flyer.finish < 0.0 and flyer.crash <= 0.0
		# Our own plane already does what the host has not heard yet: that is allowed, up to a point.
		var slack: Vector3 = Vector3(0.3, 0.1 + steer_speed / map_size * trip, 0.1 + climb_speed / map_size * trip) if mine else Vector3(0.3, 0.05, 0.05)
		if not mine:
			flyer.side_speed = float(bytes.decode_s16(at + 14)) / 500.0
			flyer.climb = float(bytes.decode_s16(at + 16)) / 500.0
		var far: bool = absf(true_along - flyer.along) > 6.0 or was_crash and flyer.crash <= 0.0 or phase != Phase.PLAYING
		flyer.along = true_along if far else _drawn_to(flyer.along, true_along, slack.x)
		flyer.side = true_side if far else _drawn_to(flyer.side, true_side, slack.y)
		flyer.high = true_high if far else _drawn_to(flyer.high, true_high, slack.z)
	if not bytes.is_empty():
		for seat: int in flyers.keys():
			if not known.has(seat):
				flyers.erase(seat)


## How far the fastest plane is drawn past the place the host told us, in metres (tests).
func drawn_ahead() -> float:
	var fastest: float = 0.0
	for seat: int in flyers:
		fastest = maxf(fastest, flyers[seat].speed)
	return fastest * map_size * minf(float(Net.stats.trip_ms()) / 1000.0, 0.4)


## Only what is more than `slack` off comes back, a quarter at a time.
func _drawn_to(now: float, goal: float, slack: float) -> float:
	var off: float = goal - now
	return now + signf(off) * maxf(absf(off) - slack, 0.0) * 0.25


# ---- Computer player -----------------------------------------------------------------------------

func _auto_stick(flyer: Flyer, miss: Vector2) -> Vector2:
	var goal: Vector2 = guide_at(flyer.along + flyer.speed * 0.42) + miss
	return Vector2(clampf((goal.x - flyer.side) * 0.9, -1.0, 1.0), clampf((flyer.high - goal.y) * 0.8, -1.0, 1.0))


## Follows the good way round, more or less exactly, and looks out for what moves.
func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	var flyer: Flyer = flyers.get(alien.player_index)
	if phase != Phase.PLAYING or flyer == null:
		return
	bot.effort = 1.0
	flyer.miss_left -= delta
	if flyer.miss_left <= 0.0:
		flyer.miss_left = randf_range(0.9, 2.2)
		var wide: float = bot.by_level(2.3, 1.6, 0.9)
		flyer.miss = Vector2(randf_range(-wide, wide), randf_range(-wide, wide) * 0.6)
	var stick: Vector2 = _auto_stick(flyer, flyer.miss)
	var here: float = fposmod(flyer.along, length)
	for index: int in HANGING.size():
		var ahead: float = (HANGING[index][0] as Vector3).x * length - here
		if ahead < 0.0 or ahead > bot.by_level(4.0, 7.0, 10.0):
			continue
		var toy: Vector3 = hanging_at(index, elapsed + ahead / maxf(flyer.speed, 1.0))
		var off: Vector2 = Vector2(flyer.side, flyer.high) - Vector2(toy.y, toy.z)
		if off.length() < HANG_SIZE + 0.9:
			stick.x = signf(off.x) if absf(off.x) > 0.1 else 1.0
			if ahead < 3.5 and bot.is_ready("dodge"):
				bot._cooldowns["dodge"] = 1.5
				if randf() < bot.by_level(0.15, 0.4, 0.8):
					bot.press("shove", 0.5)
	var to_paw: float = PAW_AT * length - here
	var paw: Vector2 = paw_at(elapsed + maxf(to_paw, 0.0) / maxf(flyer.speed, 1.0))
	if to_paw > 0.0 and to_paw < bot.by_level(5.0, 9.0, 13.0) and paw.y > PAW_WARNS - 0.5 and absf(flyer.side - paw.x) < PAW_SIZE + 0.8:
		stick.x = 1.0 if paw.x < 0.0 else -1.0
	bot.steer(stick)
	if absf(bend_at(flyer.along + 5.0)) < 0.06 and flyer.dash_wait <= 0.0 and elapsed > 0.8 and ground_at(flyer.along + 8.0) <= flyer.high:
		bot.press("lunge", bot.by_level(5.0, 1.8, 0.4))


# ---- The way in: from the board into its bedroom ---------------------------------------------------

## 0 = still on the board, 1 = on the start line.
func _way_in() -> float:
	if phase == Phase.GUIDE:
		return 0.0
	if phase != Phase.INTRO:
		return 1.0
	var whole: float = intro_seconds(false)
	return clampf((whole - 0.7 - time_left) / (whole - 0.7 - 2.3), 0.0, 1.0)


func _ease(part: float) -> float:
	return smoothstep(0.0, 1.0, clampf(part, 0.0, 1.0))


## From the course to where it is now: the room is small and in its place on the board, or large round the middle.
func _now(at: Vector3, part: float) -> Vector3:
	return at * _scale_of(part) + _place_of(part)


func _scale_of(part: float) -> float:
	return map_size * pow(_grow * map_size, _ease(part) - 1.0)


func _place_of(part: float) -> Vector3:
	return _middle * (1.0 - _ease(part))


func _place_everything() -> void:
	var part: float = _way_in()
	if not is_equal_approx(part, _arrived):
		_arrived = part
		var size: float = _scale_of(part)
		_world.scale = Vector3.ONE * size
		_world.position = _place_of(part)
		_walls_up.scale.y = maxf(_ease((part - 0.25) / 0.6), 0.01)
		_walls_up.visible = part > 0.25
		_house.visible = part < 0.98
		for light: OmniLight3D in _lights:
			light.omni_range = 18.0 * size
			light.light_energy = 5.0 * size
		for paint: ShaderMaterial in _grown:
			var of_house: bool = paint.get_meta("house", false) as bool
			paint.set_shader_parameter("grown", size * (_grow if of_house else 1.0))
			paint.set_shader_parameter("grown_at", _now(-_grow * _middle if of_house else Vector3.ZERO, part))
		var far: float = _ease(part)
		if Look._environment != null:
			Look._environment.fog_depth_begin = lerpf(16.0, 45.0 * map_size, far)
			Look._environment.fog_depth_end = lerpf(60.0, 230.0 * map_size, far)
		var attributes: CameraAttributesPractical = Look._camera_attributes
		if attributes != null:
			var focus: float = camera_from().distance_to(camera_target())
			attributes.dof_blur_far_distance = lerpf(focus + 9.0, 160.0 * map_size, far)
			attributes.dof_blur_far_transition = lerpf(9.0, 60.0, far)
			attributes.dof_blur_near_distance = lerpf(focus - 8.0, 0.4, far)
			attributes.dof_blur_near_transition = lerpf(4.0, 0.3, far)
	for seat: int in flyers:
		var alien: Alien = alien_of(seat)
		if alien == null:
			continue
		var flyer: Flyer = flyers[seat]
		var spot: Vector3 = spot_at(flyer.along, flyer.side, flyer.high)
		var way: Vector3 = ahead_at(flyer.along)
		if part >= 1.0:
			spot *= map_size
		else:
			var fly: float = _ease((part - 0.12) / 0.8)
			var tile: Vector3 = _path.middle(_tiles[seat] as int) + Vector3(0.0, 0.06, 0.0)
			spot = _now((tile - _middle) * _grow, part).lerp(_now(spot, part), fly)
			spot.y += sin(fly * PI) * 1.6
			way = Vector3.BACK.slerp(way, _ease((part - 0.1) / 0.5))
		alien.global_position = spot
		alien.set_facing(way)


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_inside_tree():
		return
	if not is_authority() and phase == Phase.PLAYING:
		elapsed += delta
		for seat: int in flyers:
			var flyer: Flyer = flyers[seat]
			if alien_of(seat) == my_alien() and flyer.finish < 0.0:
				flyer.stick = net_world.my_move()
				_steer(flyer, delta)
			elif flyer.crash <= 0.0:  # goes on the way it went
				flyer.along += _along_speed(flyer) * delta
				flyer.side = clampf(flyer.side + flyer.side_speed * delta, -HALF, HALF)
				flyer.high = clampf(flyer.high + flyer.climb * delta, LOW, TOP)
				flyer.roll = maxf(flyer.roll - delta, 0.0)
	elif is_authority() and phase == Phase.FINISHED:
		for seat: int in flyers:
			flyers[seat].stick = _auto_stick(flyers[seat], Vector2.ZERO)
			_steer(flyers[seat], delta)
	_place_everything()


# ---- The picture -----------------------------------------------------------------------------------

func build_world() -> void:
	_measure()
	var size: Vector2i = BoardGame.size_for(crowd)
	_path = BoardPath.new(size.x, size.y)
	var bedroom: Rect2 = BigLittleHouse.rooms_of(_path)[0]
	_middle = Vector3(bedroom.get_center().x, -0.04, bedroom.get_center().y)
	_grow = maxf(HALL.x * 2.0 / bedroom.size.x, HALL.y * 2.0 / bedroom.size.y)
	_world = Node3D.new()
	_world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_world)
	_house = Node3D.new()
	_house.scale = Vector3.ONE * _grow
	_house.position = -_middle * _grow
	_world.add_child(_house)
	BigLittleHouse.build_house(_house, _path, false)
	for tile: int in _path.size():
		BoardShow.build_tile(_house, _path, tile)
	RoomKit.room_size = 1.0
	_build_hall()
	_build_course()
	_build_moving()
	for node: Node in _world.find_children("*", "MeshInstance3D", true, false):
		var paint := (node as MeshInstance3D).material_override as ShaderMaterial
		if paint != null and paint.shader in [Look.FLOOR_SHADER, RoomKit.WALL_SHADER] and not _grown.has(paint):
			paint.set_meta("house", _house.is_ancestor_of(node))
			_grown.append(paint)
	for node: Node in _world.find_children("*", "OmniLight3D", true, false):
		if not _house.is_ancestor_of(node):
			_lights.append(node as OmniLight3D)
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_look_from = camera_from()
	_look_at = camera_target()
	_build_meter()


## Floor, four walls that grow up round you, a ceiling (planes you only see from inside), and the furniture.
func _build_hall() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = HALL * 2.0
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	ground.material_override = Look.floor_material(Color("c9a5a0"), Color("bd9793"), 3.2, 1)
	ground.position.y = 0.08
	_world.add_child(ground)
	_walls_up = Node3D.new()
	_world.add_child(_walls_up)
	for side: int in 4:
		var wide: float = HALL.x if side % 2 == 0 else HALL.y
		var away: float = HALL.y if side % 2 == 0 else HALL.x
		var plane := PlaneMesh.new()
		plane.orientation = PlaneMesh.FACE_Z
		plane.size = Vector2(wide * 2.0, WALL)
		var paper := ShaderMaterial.new()
		paper.shader = RoomKit.WALL_SHADER
		paper.set_shader_parameter("color_a", Color("93a0da"))
		paper.set_shader_parameter("color_b", Color("9eabe2"))
		paper.set_shader_parameter("mark_color", Color("f6e3ae"))
		paper.set_shader_parameter("sideways", side % 2 == 1)
		var holder := Node3D.new()
		holder.rotation.y = -PI / 2.0 * float(side)
		_walls_up.add_child(holder)
		var wall := MeshInstance3D.new()
		wall.mesh = plane
		wall.material_override = paper
		wall.position = Vector3(0.0, WALL / 2.0, -away)
		holder.add_child(wall)
		_flat_box(holder, Vector3(wide * 2.0, 2.2, 0.5), Vector3(0.0, 1.1, -away + 0.2), Color("efe6da"))
		_flat_box(holder, Vector3(wide * 2.0, 0.5, 0.35), Vector3(0.0, 13.0, -away + 0.12), Color("efe6da"))
	var above := PlaneMesh.new()
	above.size = HALL * 2.0
	above.flip_faces = true
	var ceiling := MeshInstance3D.new()
	ceiling.mesh = above
	ceiling.material_override = Look.toy_material(Color("dfe6f7"), 0.95)
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ceiling.position.y = WALL
	_walls_up.add_child(ceiling)
	# A bright window over the bed, posters of our own games, and shelves.
	var pane: StandardMaterial3D = Look.glow_material(Color("fff3cf"), 0.75)
	_window_box(Vector3(0.0, 17.0, -HALL.y + 0.1), Vector3(13.0, 9.0, 0.2), pane)
	for poster: Array in [["slick_rink", Vector3(-22.0, 17.0, -HALL.y + 0.25), 0.0], ["toy_traffic", Vector3(22.0, 17.0, -HALL.y + 0.25), 0.0],
			["sock_bop", Vector3(HALL.x - 0.25, 17.5, -4.0), -90.0], ["slipper_derby", Vector3(-HALL.x + 0.25, 17.5, -2.0), 90.0],
			["tumble_room", Vector3(12.0, 17.5, HALL.y - 0.25), 180.0], ["card_flip", Vector3(-12.0, 17.5, HALL.y - 0.25), 180.0]]:
		_poster(poster[0] as String, poster[1] as Vector3, poster[2] as float)
	var bed_middle: float = (bed.x + bed.y) / 2.0 * length
	var bed_at: Vector3 = spot_at(bed_middle, 0.0, 0.0)
	RoomKit.prop(_world, "bed", Vector3(bed_at.x, 0.0, -18.3), 0.0, 2.05, 0.05)
	# Far from the course: large and calm.
	for toy: Array in [["bunny", Vector3(-20.0, 0.0, -4.0), 60.0, 2.1], ["toy_box", Vector3(7.0, 0.0, -5.0), 160.0, 2.3], ["train", Vector3(-6.0, 0.0, -6.4), 20.0, 1.9],
			["ball", Vector3(14.0, 0.0, 2.0), 0.0, 2.0], ["rings", Vector3(-14.0, 0.0, 4.4), 0.0, 1.9], ["robot", Vector3(33.0, 0.0, -3.0), -90.0, 2.5],
			["snow_globe", Vector3(32.5, 0.0, 9.0), 0.0, 2.2], ["books", Vector3(33.0, 0.0, 17.0), 70.0, 2.4], ["pillow", Vector3(-33.0, 0.0, 19.0), 20.0, 2.2],
			["block_plus", Vector3(30.5, 0.0, -18.0), 25.0, 3.0], ["block_dot", Vector3(26.0, 0.0, -20.0), -12.0, 2.6], ["crayon", Vector3(0.0, 0.0, -1.0), 40.0, 2.2],
			["die", Vector3(3.0, 0.0, 1.5), 20.0, 2.0], ["slipper", Vector3(20.0, 0.0, 20.5), 80.0, 1.7], ["gear", Vector3(-8.0, 0.0, 21.0), 0.0, 1.8]]:
		RoomKit.prop(_world, toy[0] as String, toy[1] as Vector3, toy[2] as float, (toy[3] as float) * 0.93, 0.12)
	RoomKit.rug(_world, Vector3(2.0, 0.1, 0.0), 9.0, Color("d98f86"), Color("f3dfc6"))


func _flat_box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var node := MeshInstance3D.new()
	node.mesh = box
	node.material_override = Look.toy_material(color, 0.7)
	node.position = at
	parent.add_child(node)
	return node


func _window_box(at: Vector3, size: Vector3, pane: StandardMaterial3D) -> void:
	_flat_box(_walls_up, size, at, Color.WHITE).material_override = pane
	for bar: Array in [[Vector3(size.x + 1.4, 0.9, 0.7), Vector3(0.0, size.y / 2.0, 0.2)], [Vector3(size.x + 2.2, 0.9, 1.6), Vector3(0.0, -size.y / 2.0, 0.6)],
			[Vector3(0.9, size.y, 0.7), Vector3(size.x / 2.0, 0.0, 0.2)], [Vector3(0.9, size.y, 0.7), Vector3(-size.x / 2.0, 0.0, 0.2)],
			[Vector3(0.45, size.y, 0.5), Vector3(0.0, 0.0, 0.2)], [Vector3(size.x, 0.45, 0.5), Vector3(0.0, 0.0, 0.2)]]:
		_flat_box(_walls_up, bar[0] as Vector3, at + (bar[1] as Vector3), Color("fbf5ea"))


func _poster(game: String, at: Vector3, yaw: float) -> void:
	var picture: Texture2D = GamePicker.picture_of("res://scenes/minigames/%s.tscn" % game)
	if picture == null:
		return
	var holder := Node3D.new()
	holder.position = at
	holder.rotation_degrees.y = yaw
	_walls_up.add_child(holder)
	_flat_box(holder, Vector3(9.2, 5.6, 0.3), Vector3.ZERO, Color("fbf5ea"))
	var plane := QuadMesh.new()
	plane.size = Vector2(8.4, 4.75)
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = picture
	paint.roughness = 0.9
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.material_override = paint
	node.position.z = 0.17
	holder.add_child(node)


func _build_course() -> void:
	# Two lines of tape on the floor and a dashed one between them: where the course goes, seen from above.
	for side: float in [-HALF, HALF]:
		_ribbon(side - 0.16, side + 0.16, Color("fff6e0"), 1, 0)
	_ribbon(-0.12, 0.12, Color("ffd35a"), 3, 3)
	for index: int in RINGS.size():
		var ring := TorusMesh.new()
		ring.inner_radius = RING_SIZE - 0.16
		ring.outer_radius = RING_SIZE + 0.16
		ring.rings = 36
		ring.ring_segments = 12
		var paint: StandardMaterial3D = Look.glow_material(Color("ffc531"), 0.7)
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var hoop := MeshInstance3D.new()
		hoop.mesh = ring
		hoop.material_override = paint
		_put_across(hoop, RINGS[index].x * length, RINGS[index].y, RINGS[index].z)
		hoop.rotate_object_local(Vector3.RIGHT, PI / 2.0)
		_hoops.append(hoop)
		_hoop_paints.append(paint)
	# Books to start from, and to climb over at the end of every lap.
	var from: float = BOOKS.x * length
	var to: float = BOOKS.y * length
	var pile := Node3D.new()
	_put_across(pile, (from + to) / 2.0, 0.0, 0.0)
	var colors: Array[Color] = [Color("d8695a"), Color("4f8fc0"), Color("5fae7a"), Color("e0a33f")]
	for index: int in 4:
		var thick: float = BOOKS.z / 4.0
		var node: Node3D = Node3D.new()
		node.position.y = thick * (float(index) + 0.5)
		node.rotation.y = [0.05, -0.04, 0.03, 0.0][index]
		pile.add_child(node)
		Look.add_box(node, Vector3(HALF * 2.0 + 1.4, thick * 0.99, to - from), Vector3.ZERO, colors[index], false)
		Look.add_box(node, Vector3(HALF * 2.0 + 1.0, thick * 0.66, to - from + 0.12), Vector3(0.3, 0.0, 0.0), Color("fbf3e0"), false)
	# The finish: a cloth over the course, on two pencils.
	for side: float in [-1.0, 1.0]:
		var pencil: MeshInstance3D = RoomKit.prop(_world, "pencil", Vector3.ZERO, 0.0, 3.2, 0.0, Vector3(0.0, 0.0, 90.0))
		pencil.position = spot_at(0.8, side * (HALF + 0.9), 6.0)
	for column: int in 14:
		for row: int in 2:
			var cloth := _flat_box(_world, Vector3(0.75, 0.75, 0.1), Vector3.ZERO, Color("3a3350") if (column + row) % 2 == 0 else Color.WHITE)
			_world.remove_child(cloth)
			_put_across(cloth, 0.8, (float(column) - 6.5) * 0.75, 11.0 + float(row) * 0.75)
	# The tube.
	var tube := MeshInstance3D.new()
	tube.mesh = _tube_mesh()
	var card: StandardMaterial3D = Look.toy_material(Color("c99f6e"), 0.9)
	card.cull_mode = BaseMaterial3D.CULL_DISABLED
	card.vertex_color_use_as_albedo = true
	card.vertex_color_is_srgb = true
	card.albedo_color = Color.WHITE
	tube.material_override = card
	_world.add_child(tube)
	# The gate: blocks.
	for side: float in [-1.0, 1.0]:
		for index: int in 3:
			var block := RoomKit.prop(_world, ["block_star", "block_dot", "block_moon"][(index + int(side > 0.0)) % 3] as String, Vector3.ZERO, 0.0, 1.13)
			_world.remove_child(block)
			_put_across(block, GATE.x * length, side * (GATE.y + 1.0), float(index) * 1.88)
	var beam := Look.add_box(_world, Vector3((GATE.y + 2.1) * 2.0, GATE.w - GATE.z - 0.4, 1.7), Vector3.ZERO, Color("5aa9d8"), false)
	_world.remove_child(beam)
	_put_across(beam, GATE.x * length, 0.0, (GATE.z + GATE.w) / 2.0 - 0.1)
	# A row of small blocks to hop over.
	for index: int in 7:
		var block := RoomKit.prop(_world, ["block_dot", "block_plus", "block_star", "block_moon"][index % 4] as String, Vector3.ZERO, 0.0, 0.82)
		_world.remove_child(block)
		_put_across(block, (HURDLE.x + HURDLE.y) / 2.0 * length, (float(index) - 3.0) * 1.45, 0.0)
	for index: int in 4:
		var top := RoomKit.prop(_world, ["block_star", "block_moon"][index % 2] as String, Vector3.ZERO, 0.0, 0.82)
		_world.remove_child(top)
		_put_across(top, (HURDLE.x + HURDLE.y) / 2.0 * length, (float(index) - 1.5) * 2.6, 1.38)
	# The lamp under the warm air.
	var warm: float = (WARM.x + WARM.y) / 2.0 * length
	RoomKit.lamp(_world, "mushroom_lamp", spot_at(warm, -HALF - 3.0, 0.0), 0.0, 2.2, Color("ffb27a"), 5.0, 18.0, 0.5)
	for index: int in 3:
		var column := CylinderMesh.new()
		column.top_radius = 2.3 - 0.5 * float(index)
		column.bottom_radius = 1.8 - 0.5 * float(index)
		column.height = 9.0
		var air := MeshInstance3D.new()
		air.mesh = column
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color = Color(1.0, 0.72, 0.38, 0.1)
		air.material_override = glow
		air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		air.position = spot_at(warm, WARM.z, 4.6)
		_world.add_child(air)
	var sparks: GPUParticles3D = Look.motes(40, Vector3(1.8, 4.0, 1.8), 0.22, Color(1.0, 0.82, 0.5, 0.9))
	(sparks.process_material as ParticleProcessMaterial).gravity = Vector3(0.0, 0.5, 0.0)
	sparks.lifetime = 4.0
	sparks.position = spot_at(warm, WARM.z, 4.0)
	_world.add_child(sparks)


## Puts it on the course, facing the way we come from.
func _put_across(node: Node3D, along: float, side: float, high: float) -> void:
	_world.add_child(node)
	var way: Vector3 = ahead_at(along)
	node.position = spot_at(along, side, high)
	node.rotation = Vector3(0.0, atan2(-way.x, -way.z), 0.0)


## A strip of tape along the course. `on` steps drawn, `off` steps left out.
func _ribbon(from: float, to: float, color: Color, on: int, off: int) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for index: int in _line.size():
		if index % (on + off) >= on:
			continue
		var here: float = float(index) * SPACING
		var corners: Array[Vector3] = [spot_at(here, from, 0.11), spot_at(here, to, 0.11), spot_at(here + SPACING, from, 0.11), spot_at(here + SPACING, to, 0.11)]
		for corner: int in [0, 2, 1, 1, 2, 3]:
			tool.add_vertex(corners[corner])
	var paint: StandardMaterial3D = Look.toy_material(color, 0.85)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(node)


## Cardboard, bent along the course, with brighter rims so you see where to go in.
func _tube_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from: float = TUBE.x * length
	var steps: int = 14
	var step: float = (TUBE.y - TUBE.x) * length / float(steps)
	const AROUND: int = 28
	for index: int in steps:
		for turn: int in AROUND:
			for pair: Array in [[0, 0], [1, 0], [0, 1], [0, 1], [1, 0], [1, 1]]:
				var angle: float = TAU * float(turn + (pair[1] as int)) / float(AROUND)
				var along: float = from + step * float(index + (pair[0] as int))
				var out := Vector2(cos(angle), sin(angle)) * (TUBE_OUT - 0.55)
				var middle: Vector3 = spot_at(along, 0.0, TUBE_HIGH)
				var at: Vector3 = spot_at(along, out.x, TUBE_HIGH + out.y)
				var edge: bool = index == 0 or index == steps - 1
				tool.set_color(Color("ff9d3c") if edge else Color("c99f6e").darkened(0.1 * float((turn + index) % 2)))
				tool.set_normal((at - middle).normalized())
				tool.add_vertex(at)
	return tool.commit()


func _build_moving() -> void:
	for toy: Array in HANGING:
		var holder := Node3D.new()
		_world.add_child(holder)
		var thread := CylinderMesh.new()
		thread.top_radius = 0.05
		thread.bottom_radius = 0.05
		thread.height = WALL
		var string_node := MeshInstance3D.new()
		string_node.mesh = thread
		string_node.material_override = Look.toy_material(Color("f4ecda"), 0.9)
		string_node.position.y = WALL / 2.0 + 0.6
		holder.add_child(string_node)
		var size: float = toy[2]
		RoomKit.prop(holder, toy[1] as String, Vector3(0.0, -1.35, 0.0), 0.0, size, 0.0, Vector3.ZERO, 0.12)
		_hanging.append(holder)
	_paw = Node3D.new()
	_world.add_child(_paw)
	RoomKit.prop(_paw, "cat_paw", Vector3.ZERO, 0.0, 1.9)
	_paw.visible = false
	var disc := CylinderMesh.new()
	disc.top_radius = PAW_SIZE
	disc.bottom_radius = PAW_SIZE
	disc.height = TOP
	_paw_mark = MeshInstance3D.new()
	_paw_mark.mesh = disc
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red.albedo_color = Color(1.0, 0.2, 0.15, 0.3)
	_paw_mark.material_override = red
	_paw_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paw_mark.visible = false
	_world.add_child(_paw_mark)
	var cat_spot: Vector3 = spot_at(PAW_AT * length, -HALF - 5.5, 0.0)
	var to_course: Vector3 = spot_at(PAW_AT * length, 0.0, 0.0) - cat_spot
	var yaw: float = rad_to_deg(atan2(to_course.x, to_course.z))
	_cat_asleep = RoomKit.prop(_world, "cat_sleep", cat_spot, yaw, 2.2, 0.0)
	_cat_awake = RoomKit.prop(_world, "cat_awake", cat_spot, yaw, 2.2, 0.0)
	_cat_awake.visible = false


func _make_plane(alien: Alien, flyer: Flyer) -> void:
	flyer.pivot = Node3D.new()
	flyer.pivot.position.y = 0.45
	alien.picture().add_child(flyer.pivot)
	alien.rig.reparent(flyer.pivot, false)
	alien.rig.position = Vector3(0.0, -0.3, 0.1)
	var color: Color = seat_color(alien.player_index)
	flyer.plane = Node3D.new()
	flyer.plane.position.y = -0.3
	flyer.pivot.add_child(flyer.plane)
	var node := MeshInstance3D.new()
	node.mesh = _dart_mesh(color)
	var paper: StandardMaterial3D = Look.toy_material(Color.WHITE, 0.75)
	paper.vertex_color_use_as_albedo = true
	paper.vertex_color_is_srgb = true
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = paper
	flyer.plane.add_child(node)
	flyer.ball = MeshInstance3D.new()
	(flyer.ball as MeshInstance3D).mesh = _ball_mesh(color)
	(flyer.ball as MeshInstance3D).material_override = paper
	flyer.ball.visible = false
	flyer.pivot.add_child(flyer.ball)
	flyer.trail = Fx.trail(Color(1.0, 1.0, 1.0, 0.4))
	flyer.trail.amount = 12
	flyer.trail.lifetime = 0.5
	flyer.trail.position = Vector3(0.0, 0.0, 1.3)
	flyer.plane.add_child(flyer.trail)


## The dart everybody has folded: two wings, a keel, the nose forward (-z).
static func _dart_mesh(color: Color) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose := Vector3(0.0, 0.02, -1.9)
	var keel := Vector3(0.0, -0.55, 1.1)
	for side: float in [-1.0, 1.0]:
		var ridge := Vector3(0.10 * side, 0.02, 1.2)
		var middle := Vector3(0.78 * side, 0.10, 1.15)
		var tip := Vector3(1.38 * side, 0.20, 0.95)
		for face: Array in [[nose, ridge, middle, color.lightened(0.12)], [nose, middle, tip, color.darkened(0.12)], [nose, keel, ridge, Color("fbf7ee")]]:
			var normal: Vector3 = ((face[1] as Vector3) - (face[0] as Vector3)).cross((face[2] as Vector3) - (face[0] as Vector3)).normalized()
			if normal.y < 0.0:
				normal = -normal
			for corner: int in 3:
				tool.set_color(face[3] as Color)
				tool.set_normal(normal)
				tool.add_vertex(face[corner] as Vector3)
	return tool.commit()


## The same sheet after a crash.
static func _ball_mesh(color: Color) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.78
	sphere.height = 1.56
	sphere.radial_segments = 9
	sphere.rings = 6
	var rough := FastNoiseLite.new()
	rough.frequency = 1.4
	var faces: PackedVector3Array = sphere.get_faces()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in range(0, faces.size(), 3):
		var corners: Array[Vector3] = []
		for corner: int in 3:
			corners.append(faces[index + corner] * (1.0 + 0.35 * rough.get_noise_3dv(faces[index + corner])))
		var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
		for corner: int in 3:
			tool.set_color(color.lightened(0.15) if index % 9 != 0 else Color("fbf7ee"))
			tool.set_normal(normal)
			tool.add_vertex(corners[corner])
	return tool.commit()


## Bottom right: how many rings, and what they are worth.
func _build_meter() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_meter = Control.new()
	_meter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_meter.offset_left = -290.0
	_meter.offset_top = -196.0
	_meter.offset_right = -22.0
	_meter.offset_bottom = -112.0
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.draw.connect(_draw_meter)
	layer.add_child(_meter)


func _draw_meter() -> void:
	var flyer: Flyer = _own_flyer()
	if flyer == null:
		return
	var font: Font = load(FONT)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.16, 0.11, 0.30, 0.82)
	back.set_corner_radius_all(16)
	_meter.draw_style_box(back, Rect2(Vector2.ZERO, _meter.size))
	var gold := Color("ffc531")
	if _meter_joy > 0.0:  # the cue for a ring: the counter lights up and "+1%" rises out of it
		_meter.draw_rect(Rect2(Vector2.ZERO, _meter.size), Color(1.0, 0.85, 0.35, 0.25 * _meter_joy))
		_meter.draw_string_outline(font, Vector2(150.0, -10.0 - 26.0 * (1.0 - _meter_joy)), "+1%", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 28, 8, Color(0.16, 0.11, 0.30, _meter_joy))
		_meter.draw_string(font, Vector2(150.0, -10.0 - 26.0 * (1.0 - _meter_joy)), "+1%", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 28, Color(1.0, 0.85, 0.35, _meter_joy))
	_meter.draw_arc(Vector2(27.0, 27.0), 12.0 + 3.0 * _meter_joy, 0.0, TAU, 28, gold, 6.0, true)
	_meter.draw_string(font, Vector2(48.0, 36.0), "%d" % flyer.rings, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 27, Color.WHITE)
	var gain: float = _bonus(flyer) - 1.0
	var full: bool = gain >= ring_bonus_most - 0.0001
	_meter.draw_string(font, Vector2(92.0, 35.0), "+%d%% speed%s" % [roundi(gain * 100.0), "  MAX" if full else ""], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 21, gold)
	var bar := Rect2(16.0, 50.0, _meter.size.x - 32.0, 9.0)
	_meter.draw_rect(bar, Color(1.0, 1.0, 1.0, 0.18))
	_meter.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(gain / maxf(ring_bonus_most, 0.001), 0.0, 1.0), bar.size.y)), gold)
	# Under it the dash, filling up again.
	var dash := Rect2(16.0, 66.0, _meter.size.x - 32.0, 6.0)
	var charged: float = 1.0 - clampf(flyer.dash_wait / dash_every, 0.0, 1.0)
	_meter.draw_rect(dash, Color(1.0, 1.0, 1.0, 0.18))
	_meter.draw_rect(Rect2(dash.position, Vector2(dash.size.x * charged, dash.size.y)), Color("6fd3ff") if charged >= 1.0 else Color("5a86b8"))


func _own_flyer() -> Flyer:
	var mine: Alien = _watched()
	return flyers.get(mine.player_index) if mine != null else null


## Whose tail the camera is on: ours, or in a film or a game of CPUs the first one's.
func _watched() -> Alien:
	if star >= 0 and flyers.has(star):
		return alien_of(star)
	var mine: Alien = my_alien()
	if mine != null and flyers.has(mine.player_index) and not Session.demo:
		return mine
	for seat: int in flyers:
		if flyers[seat].place == 1 and alien_of(seat) != null:
			return alien_of(seat)
	return null


func _process(delta: float) -> void:
	if not _flags_shown and _flags.size() == _path.size():
		_flags_shown = true
		for tile: int in _flags.size():
			if _flags[tile] >= 0:
				BoardShow.build_flag(_house, _path, tile, seat_color(_flags[tile]))
	var part: float = _way_in()
	for seat: int in flyers:
		var alien: Alien = alien_of(seat)
		if alien != null:
			_draw_flyer(alien, flyers[seat], part, delta)
	_draw_moving(delta)
	_draw_hoops(delta)
	_move_camera(part, delta)
	_meter.visible = phase == Phase.PLAYING
	_meter_joy = maxf(_meter_joy - 1.4 * delta, 0.0)
	_meter.queue_redraw()


func _draw_flyer(alien: Alien, flyer: Flyer, part: float, delta: float) -> void:
	var mine: bool = alien == _watched()
	var at: Vector3 = alien.picture_position() + Vector3(0.0, 0.5, 0.0)
	var crashed: bool = flyer.crash > 0.0
	var rolling: bool = flyer.roll > 0.0
	if crashed != flyer.seen_crash:
		flyer.seen_crash = crashed
		Fx.burst(self, at, Color("fffaf0"), 16, 5.0)
		Sfx.play("smash" if crashed else "pop", (-4.0 if mine else -16.0), 1.5 if crashed else 1.2)
		if mine and crashed:
			add_shake(0.6)
			alien.rumble(0.7, 0.4, 0.25)
	if (flyer.dash > 0.0) != flyer.seen_dash:
		flyer.seen_dash = flyer.dash > 0.0
		if flyer.seen_dash:
			Sfx.play("dive", -4.0 if mine else -16.0, 0.85)
			Fx.burst(self, at, Color("bfe8ff"), 14, 6.0, -alien.facing())
			alien.rumble(0.4, 0.2, 0.15)
	if rolling != flyer.seen_roll:
		flyer.seen_roll = rolling
		if rolling:
			flyer.spin = 0.0
			Sfx.play("whoosh", -6.0 if mine else -18.0, 1.35)
	if flyer.rings > flyer.seen_rings:
		if mine:
			Sfx.play("score", -5.0, 1.0 + 0.02 * float(mini(flyer.rings, 25)))
			_meter_joy = 1.0
			alien.rumble(0.2, 0.0, 0.08)
		Fx.burst(self, at, Color("ffc531"), 10 if mine else 5, 5.0)
	flyer.seen_rings = flyer.rings
	var lap: int = clampi(floori(flyer.along / length) + 1, 1, LAPS)
	if lap > flyer.seen_lap:
		flyer.seen_lap = lap
		if mine and phase == Phase.PLAYING:
			Fx.popup(self, at + alien.facing() * 14.0 + Vector3(0.0, 2.5, 0.0), "LAST LAP!" if lap == LAPS else "LAP %d" % lap, Color("ffe08a"), 190)
			Sfx.play("score", -3.0, 0.8)
	# Nose up or down, lean into the turn, and once round for a roll.
	if rolling:
		flyer.spin = minf(flyer.spin + delta / roll_seconds, 1.0)
	var lean: float = clampf(-flyer.side_speed * 0.075, -0.75, 0.75) if part >= 1.0 else 0.0
	flyer.bank = lerpf(flyer.bank, lean, 1.0 - exp(-10.0 * delta))
	var nose: float = clampf(flyer.climb / maxf(flyer.speed, 6.0), -0.7, 0.7) if part >= 1.0 and not crashed else 0.0
	if crashed:
		flyer.pivot.rotation.x -= 11.0 * delta
	else:
		flyer.pivot.rotation = Vector3(lerp_angle(flyer.pivot.rotation.x, nose, 1.0 - exp(-9.0 * delta)), 0.0,
				flyer.bank - (TAU * _ease(flyer.spin) * flyer.roll_way if rolling else 0.0))
	flyer.plane.visible = not crashed and part > 0.06
	flyer.plane.scale = Vector3.ONE * (_ease((part - 0.06) / 0.14) if part < 1.0 else 1.0)
	flyer.ball.visible = crashed
	alien.rig.position.y = lerpf(-0.45, -0.3, _ease((part - 0.06) / 0.14))
	alien.rig.set_flash(0.5 if flyer.safe > 0.0 and fmod(elapsed * 5.0, 1.0) < 0.5 else 0.0)
	flyer.trail.emitting = part >= 1.0 and not crashed and (flyer.dash > 0.0 or flyer.speed * map_size > cruise_speed * 1.12)
	var place: String = ORDINALS[clampi(flyer.place - 1, 0, 7)]
	var text: String = ""
	if phase == Phase.PLAYING or phase == Phase.FINISHED:
		text = "%s  %.1f s" % [place, flyer.finish] if flyer.finish >= 0.0 else "%s   lap %d/%d" % [place, lap, LAPS] if mine else place
	# Somebody right behind us, next to the camera: no giant letters across the screen.
	var close: bool = part >= 1.0 and not mine and _camera.global_position.distance_to(at) < 5.5
	alien.nameless = close
	alien.set_tag("" if close else text, seat_color(alien.player_index).lightened(0.4), 1.95)


func _draw_moving(_delta: float) -> void:
	for index: int in _hanging.size():
		var toy: Vector3 = hanging_at(index, elapsed)
		var way: Vector3 = ahead_at(toy.x)
		_hanging[index].position = spot_at(toy.x, toy.y, toy.z)
		_hanging[index].rotation = Vector3(0.0, atan2(way.x, way.z) + 0.5 * sin(elapsed * 0.9 + float(index)), 0.0)
		# One we have just passed would hang right in front of the camera behind us.
		var own: Flyer = _own_flyer()
		var passed: float = fposmod(own.along - toy.x, length) if own != null else length
		_hanging[index].visible = _arrived > 0.6 and (passed < 0.4 or passed > 9.0)
	var awake: bool = cat_since >= 0.0 and elapsed >= cat_since - 0.6
	if awake and _cat_asleep.visible:
		_cat_asleep.visible = false
		_cat_awake.visible = true
		if phase == Phase.PLAYING:
			Sfx.play("steal", -2.0, 0.6)
	var paw: Vector2 = paw_at(elapsed)
	var on: bool = paw.y >= 0.0 and phase == Phase.PLAYING
	_paw_mark.visible = on and paw.y < PAW_WARNS
	_paw_mark.position = spot_at(PAW_AT * length, paw.x, TOP / 2.0)
	(_paw_mark.material_override as StandardMaterial3D).albedo_color.a = 0.16 + 0.16 * absf(sin(paw.y * 9.0))
	_paw.visible = on and paw.y > PAW_WARNS - 0.16
	var drop: float = clampf((paw.y - PAW_WARNS + 0.16) / 0.16, 0.0, 1.0) - _ease((paw.y - PAW_WARNS - PAW_STAYS) / 0.35)
	_paw.position = spot_at(PAW_AT * length, paw.x, lerpf(16.0, 0.1, clampf(drop, 0.0, 1.0)))
	var down: bool = on and paw_is_down(elapsed)
	if down and not _seen_paw:
		Fx.dust(self, _paw.global_position, Color(1.0, 0.96, 0.9, 0.6), 16)
		Sfx.play("bump", -3.0, 0.6)
		var flyer: Flyer = _own_flyer()
		if flyer != null and absf(fposmod(flyer.along, length) - PAW_AT * length) < 18.0:
			add_shake(0.45)
	_seen_paw = down


## A ring you flew through is gone for you until the next lap; the next one ahead shines.
func _draw_hoops(delta: float) -> void:
	var flyer: Flyer = _own_flyer()
	if flyer == null:
		return
	for index: int in _hoops.size():
		var ahead: float = fposmod(RINGS[index].x * length - flyer.along, length)
		var strong: float = 1.0 if ahead < length * 0.8 else 0.0
		var paint: StandardMaterial3D = _hoop_paints[index]
		paint.albedo_color.a = move_toward(paint.albedo_color.a, strong, 5.0 * delta)
		paint.emission_energy_multiplier = (0.7 + (0.5 * absf(sin(elapsed * 5.0)) if ahead < 22.0 else 0.0)) * paint.albedo_color.a
		_hoops[index].visible = paint.albedo_color.a > 0.02
		_hoops[index].scale = Vector3.ONE * lerpf(1.35, 1.0, paint.albedo_color.a)


## On the board first, then down with everybody, then behind your own plane.
func _move_camera(part: float, delta: float) -> void:
	var alien: Alien = _watched()
	if alien == null:
		return
	var flyer: Flyer = flyers[alien.player_index]
	var at: Vector3 = alien.picture_position()
	var way: Vector3 = ahead_at(flyer.along - 1.5)
	# It stands on the course as well, so it comes along through the bends and the tube.
	var fast: float = flyer.speed * map_size - cruise_speed
	var back: float = (8.3 + 0.12 * fast) / map_size
	var stand := Vector2(flyer.side * 0.85, (at.y + 3.1) / map_size)
	if in_tube(flyer.along) or in_tube(flyer.along - back - 1.0) or in_tube(flyer.along + 3.0):
		stand = Vector2(0.0, TUBE_HIGH) + (Vector2(flyer.side * 0.6, (at.y + 1.6) / map_size) - Vector2(0.0, TUBE_HIGH)).limit_length(2.3)
	var from: Vector3 = spot_at(flyer.along - back, stand.x, stand.y) * map_size
	var to: Vector3 = at + ahead_at(flyer.along + 5.0) * 7.0 + Vector3.UP * 1.1
	from.x = clampf(from.x, (-HALL.x + 1.0) * map_size, (HALL.x - 1.0) * map_size)
	from.z = clampf(from.z, (-HALL.y + 1.0) * map_size, (HALL.y - 1.0) * map_size)
	var fov: float = 62.0 + clampf(fast * 0.8, -2.0, 12.0)
	if part < 1.0:
		var go: float = _ease(part)
		_look_from = camera_from().lerp(from, go)
		_look_at = camera_target().lerp(at, _ease(part / 0.35)).lerp(to, go)
		_camera.fov = lerpf(Look.CAMERA_FOV, 62.0, go)
	else:
		_look_from = _look_from.lerp(from, 1.0 - exp(-9.0 * delta)) if _look_from.distance_to(from) < 14.0 else from
		_look_at = _look_at.lerp(to, 1.0 - exp(-12.0 * delta)) if _look_at.distance_to(to) < 20.0 else to
		_camera.fov = lerpf(_camera.fov, fov, 1.0 - exp(-4.0 * delta))
	var strength: float = _trauma * _trauma * Options.shake * 0.35
	var t: float = Time.get_ticks_msec() * 0.06
	_camera_home = _look_from
	_camera.look_at_from_position(_look_from + Vector3(_noise.get_noise_1d(t), _noise.get_noise_1d(t + 100.0), 0.0) * strength, _look_at)
	_confetti.position = _look_from + way * 8.0 + Vector3.UP * 5.0
