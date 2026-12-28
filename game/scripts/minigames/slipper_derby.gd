class_name SlipperDerby
extends Minigame
## Slipper Derby: three laps round the bedroom floor on goofy rides that go forward by themselves. You only steer, left
## and right, and slide through the bends. The road has rows of bumps, hills and two ramps to jump off. Turbo on the dive
## button, zig-zag strips give a free boost, spilled milk is slippery (hop over it), and shoving works. Soft bumpers
## along both sides throw you back onto the track, and strips and milk lie somewhere else in every lap.

const LAPS: int = 3
const GAME_SECONDS: float = 170.0
const LAST_CALL: float = 10.0  # seconds the others get after the first one is in
const SPACING: float = 0.5
const LOST_AT: float = 5.0  # further than this from our stretch of track is lost
const LOST_SECONDS: float = 0.9
## Half the room, before it grows with the track.
const ROOM := Vector2(31.5, 30.0)
const WALL_HIGH: float = 17.0
## About 210 m, twice as long as before 0.15.0. No bend is tighter than 7 m, so you can always hold your speed.
const POINTS: Array[Vector2] = [
	Vector2(-5.9, 15.7), Vector2(3.5, 15.5), Vector2(11.6, 17.6), Vector2(21.0, 17.7), Vector2(25.7, 10.7), Vector2(22.9, 3.5), Vector2(17.0, 1.3),
	Vector2(9.8, 1.7), Vector2(2.4, 5.4), Vector2(-5.0, 3.1), Vector2(-7.4, -4.1), Vector2(-2.9, -10.4), Vector2(7.4, -10.9), Vector2(14.1, -8.3),
	Vector2(21.3, -8.6), Vector2(25.7, -14.5), Vector2(23.3, -22.1), Vector2(14.1, -24.4), Vector2(-0.2, -19.8), Vector2(-10.6, -20.2),
	Vector2(-13.4, -20.3), Vector2(-20.9, -16.9), Vector2(-23.0, -9.7), Vector2(-20.2, -0.9), Vector2(-19.5, 0.4), Vector2(-17.0, 6.3), Vector2(-13.4, 11.0),
]
const RIDES: Array[String] = ["slipper", "duck", "rocket", "train"]
const LIFT: float = 0.14  # the road lies this high on the floor
## For every lap: where along it (0 to 1) and how far to the side. The leader starts the next set.
## In every lap there is one just before each ramp. Milk never lies on bumps or behind a ramp.
const STRIPS: Array[Array] = [
	[Vector2(0.125, -0.4), Vector2(0.212, 0.7), Vector2(0.5, 0.0), Vector2(0.655, -0.7), Vector2(0.86, -0.6)],
	[Vector2(0.02, -0.8), Vector2(0.212, -0.7), Vector2(0.42, 0.5), Vector2(0.655, 0.6), Vector2(0.845, 0.0)],
	[Vector2(0.212, 0.0), Vector2(0.335, 0.6), Vector2(0.52, -0.6), Vector2(0.655, 0.0), Vector2(0.955, 0.3)],
]
const PUDDLES: Array[Array] = [
	[Vector2(0.322, 0.9), Vector2(0.958, -0.9), Vector2(0.635, -0.2), Vector2(0.145, 0.8), Vector2(0.812, 0.9), Vector2(0.521, -0.2), Vector2(0.417, -0.2), Vector2(0.748, -0.8), Vector2(0.577, -0.8), Vector2(0.196, -1), Vector2(0.37, 0.9), Vector2(0.839, -1), Vector2(0.603, 0.8), Vector2(0.344, -1), Vector2(0.551, 1), Vector2(0.175, 1)],
	[Vector2(0.627, -0.9), Vector2(0.123, 0.8), Vector2(0.957, 0.2), Vector2(0.375, 0.9), Vector2(0.812, 0.9), Vector2(0.5, -0.8), Vector2(0.19, -0.9), Vector2(0.565, 0.9), Vector2(0.748, -1), Vector2(0.315, -1), Vector2(0.871, -1), Vector2(0.16, 1), Vector2(0.535, -0.8), Vector2(0.6, 0.9), Vector2(0.34, 0.9), Vector2(0.397, -1)],
	[Vector2(0.585, -0.8), Vector2(0.123, -1), Vector2(0.871, -0.9), Vector2(0.355, -0.9), Vector2(0.748, 1), Vector2(0.497, 1), Vector2(0.191, 0.9), Vector2(0.417, 0.2), Vector2(0.813, -0.9), Vector2(0.634, 0.2), Vector2(0.543, 0.9), Vector2(0.315, 0.9), Vector2(0.153, 1), Vector2(0.843, 1), Vector2(0.384, 0.9), Vector2(0.171, -1)],
]
const PUDDLE_RADIUS: float = 0.95


@export_group("Track")
## How large the whole track is for 2, 3, 4 and 8 players, and half its width.
@export var track_sizes: Vector4 = Vector4(1.0, 1.08, 1.16, 1.32)
@export var half_widths: Vector4 = Vector4(2.3, 2.5, 2.7, 3.1)
## Rows of bumps: x where it begins (0 to 1 round the lap), y how many.
@export var bump_rows: Array[Vector2] = [Vector2(0.045, 4.0), Vector2(0.77, 2.0)]
@export_range(0.0, 0.6, 0.01) var bump_high: float = 0.3
@export_range(1.5, 6.0, 0.1) var bump_long: float = 3.4
## Wide hills: from where to where (0 to 1), and how high.
@export var hills: Array[Vector3] = [Vector3(0.43, 0.487, 0.9), Vector3(0.88, 0.935, 0.7)]
@export_group("Ramps")
## Where round the lap they end (0 to 1), how long they climb, and how high they are at the end.
@export var ramps: Array[float] = [0.255, 0.70]
@export_range(2.0, 12.0, 0.25) var ramp_long: float = 6.0
@export_range(0.0, 2.5, 0.05) var ramp_high: float = 1.2
## It throws you up a little more than its slope would.
@export_range(0.0, 8.0, 0.25) var ramp_kick: float = 2.75
@export_group("Bumpers")
## How much of the speed into a bumper comes back, and the least it throws you back with.
@export_range(0.0, 2.0, 0.05) var bumper_bounce: float = 0.75
@export_range(0.0, 10.0, 0.25) var bumper_least: float = 3.0
@export_group("Rides")
@export_range(4.0, 16.0, 0.1) var top_speed: float = 9.6
## How fast full stick turns the nose (radians a second), and how much sideways sliding the wheels stop.
@export_range(0.5, 6.0, 0.1) var steering: float = 2.5
@export_range(0.5, 12.0, 0.25) var grip: float = 5.0
## How much the nose follows the road when you do not steer. 0: not at all, 3: nearly drives itself.
@export_range(0.0, 3.0, 0.1) var road_help: float = 0.9
## So much faster is whoever is last, and everybody in between a part of it: 0.1 is 10%.
@export_range(0.0, 0.5, 0.01) var last_boost: float = 0.1
@export_group("Camera")
@export_range(3.0, 14.0, 0.1) var camera_back: float = 6.4
@export_range(1.0, 10.0, 0.1) var camera_high: float = 3.5
## How far ahead of you it looks, and its field of view. A turbo makes it wider.
@export_range(0.0, 12.0, 0.1) var camera_ahead: float = 4.5
@export_range(40.0, 90.0, 1.0) var camera_wide: float = 62.0
@export_range(0.0, 25.0, 0.5) var camera_turbo: float = 9.0
@export_group("")


class Racer extends RefCounted:
	var bumps: int = 0
	var seen_bumps: int = 0
	var progress: float = 0.0  # metres since the start line, all laps together
	var index: int = 0  # nearest point of the track
	var along: float = 0.0  # metres round this lap
	var before: float = 0.0  # the same, one step ago
	var side: float = 0.0  # metres right of the middle
	var pace: float = 1.0  # computer players: how fast they dare
	var wish: float = 0.0
	var lost: float = 0.0
	var milk: float = 0.0
	var finish: float = -1.0
	var place: int = 1


var length: float = 0.0
var half_width: float = 2.1
var size: float = 1.0
## Which set of strips and milk lies there now.
var layout: int = 0
var _layouts: Array[Node3D] = []
var _shown_layout: int = -1
var _line: PackedVector2Array = []
var _elapsed: float = 0.0
var _racers: Dictionary[int, Racer] = {}
var _last_call: float = -1.0
var _seen_finish: Dictionary = {}
var _said_in: String = ""  # who just finished, over the last call
var _said_left: float = 0.0
var _rows: PackedFloat32Array = []
var _look_from := Glide.new()
var _look_to := Glide.new()
var _ground := Spring.new()
var _aside := Spring.new()
var _wide := Spring.new(62.0)
var _seen_laps: Dictionary = {}
var _seen_boost: Dictionary = {}


func allows_block() -> bool:
	return false


func team_ring() -> float:
	return 1.7


func title() -> String:
	return "SLIPPER DERBY"


func rules() -> String:
	return "Three laps, and your ride never stops!\nYou only steer. Orange arrows speed you up. Hop over milk or you will slide."


func controls() -> Array:
	return [["move", "Steer"], ["lunge", "Turbo"], ["jump", "Hop"], ["shove", "Shove"]]


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "race"


## The place in the race and the lap, for whoever this screen looks at.
func clock_text() -> String:
	var alien: Alien = _watched()
	if alien == null:
		return super()
	var racer: Racer = _racers[alien.player_index]
	if racer.finish >= 0.0:
		return "%s  %.1f s" % [ORDINALS[racer.place - 1], racer.finish]
	return "%s   LAP %d / %d" % [ORDINALS[clampi(racer.place - 1, 0, 7)], clampi(floori(racer.progress / length) + 1, 1, LAPS), LAPS]


func spawn_points() -> Array[Vector3]:
	if _line.is_empty():
		# The whole track grows with them.
		half_width = by_crowd(half_widths.x, half_widths.y, half_widths.z, half_widths.w)
		size = by_crowd(track_sizes.x, track_sizes.y, track_sizes.z, track_sizes.w)
		_line = make_line(size)
		length = float(_line.size()) * SPACING
	var spots: Array[Vector3] = []
	for slot: int in crowd:
		var grid: Vector2 = _grid_of(slot)
		var at: Vector2 = point_at(grid.x, grid.y)
		spots.append(Vector3(at.x, height_at(grid.x) + 0.02, at.y))
	return spots


## Metres along the track (behind the line) and to the side. Two wide, or three with more than four players.
func _grid_of(slot: int) -> Vector2:
	if crowd > 4:
		return Vector2(-1.8 - 0.95 * float(slot), float(slot % 3 - 1) * 1.35)
	return Vector2(-1.8 - 1.5 * float(slot), 0.9 if slot % 2 == 0 else -0.9)


## A smooth closed line through POINTS, one point every SPACING metres.
static func make_line(scale_by: float = 1.0, points: Array[Vector2] = POINTS) -> PackedVector2Array:
	var rough := PackedVector2Array()
	var count: int = points.size()
	for index: int in count:
		for step: int in 20:
			rough.append(scale_by * points[index].cubic_interpolate(points[(index + 1) % count], points[(index - 1 + count) % count], points[(index + 2) % count], float(step) / 20.0))
	for turn: int in 90:
		var before: PackedVector2Array = rough.duplicate()
		for index: int in rough.size():
			rough[index] = before[index] * 0.5 + (before[index - 1] + before[(index + 1) % before.size()]) * 0.25
	rough.append(rough[0])
	var total: float = 0.0
	for index: int in rough.size() - 1:
		total += rough[index].distance_to(rough[index + 1])
	var steps: int = roundi(total / SPACING)
	var line := PackedVector2Array()
	var walked: float = 0.0
	var at: int = 0
	for step: int in steps:
		var goal: float = total * float(step) / float(steps)
		while walked + rough[at].distance_to(rough[at + 1]) < goal:
			walked += rough[at].distance_to(rough[at + 1])
			at += 1
		line.append(rough[at].move_toward(rough[at + 1], goal - walked))
	return line


func point_at(along: float, side: float = 0.0) -> Vector2:
	var way: Vector2 = way_at(along)
	var at: float = fposmod(along / SPACING, float(_line.size()))
	var index: int = int(at) % _line.size()
	return _line[index].lerp(_line[(index + 1) % _line.size()], at - floorf(at)) + Vector2(-way.y, way.x) * side


func way_at(along: float) -> Vector2:
	var at: float = fposmod(along / SPACING, float(_line.size()))
	var index: int = int(at) % _line.size()
	return _way_of(index).lerp(_way_of((index + 1) % _line.size()), at - floorf(at)).normalized()


func _way_of(index: int) -> Vector2:
	return (_line[(index + 2) % _line.size()] - _line[index - 1]).normalized()


## How high the road is there: bumps, the hill and the ramp.
func height_at(along: float) -> float:
	var at: float = fposmod(along, length)
	var high: float = LIFT
	for row: Vector2 in bump_rows:
		var into: float = at - row.x * length
		if into > 0.0 and into < row.y * bump_long:
			high += bump_high * (0.5 - 0.5 * cos(TAU * into / bump_long))
	for hill: Vector3 in hills:
		if at > hill.x * length and at < hill.y * length:
			high += hill.z * (0.5 - 0.5 * cos(TAU * (at - hill.x * length) / ((hill.y - hill.x) * length)))
	for ramp: float in ramps:
		var climbed: float = 1.0 - (ramp * length - at) / ramp_long
		if climbed > 0.0 and climbed <= 1.0:
			high += ramp_high * pow(climbed, 1.4)
	return high


func slope_at(along: float) -> float:
	return (height_at(along) - height_at(along - 0.1)) / 0.1


## On the road, there and so far to the side.
func spot_at(along: float, side: float = 0.0, above: float = 0.0) -> Vector3:
	var flat: Vector2 = point_at(along, side)
	return Vector3(flat.x, height_at(along) + above, flat.y)


func build_world() -> void:
	_build_room()
	_build_track()
	_build_ground()
	_build_roadside()
	if Look._environment != null:
		Look._environment.fog_depth_begin = 34.0
		Look._environment.fog_depth_end = 150.0
	var attributes: CameraAttributesPractical = Look._camera_attributes
	if attributes != null:
		attributes.dof_blur_far_distance = 42.0
		attributes.dof_blur_far_transition = 40.0
		attributes.dof_blur_near_distance = 0.4


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var racer := Racer.new()
		racer.progress = _grid_of(slot_of(seat)).x
		racer.index = posmod(roundi(racer.progress / SPACING), _line.size())
		racer.along = fposmod(racer.progress, length)
		racer.before = racer.along
		_racers[seat] = racer
		_seen_laps[seat] = 1
		alien.hit_scale = 0.75
		alien.name_size *= 0.75
		alien.safe_after_hit = 1.4
		alien.ride_speed = top_speed
		alien.ride_turn = steering
		alien.ride_grip = grip
		alien.ride_help = road_help
		alien.floor_snap_length = 0.25  # the wheels stay on the bumps
		var way: Vector2 = way_at(racer.progress)
		alien.ride_way = Vector3(way.x, 0.0, way.y)
		alien.set_facing(alien.ride_way)
		alien.mount(_make_ride(RIDES[seat % RIDES.size()], seat_color(seat)), 0.52)
		alien.set_trail(Color(1.0, 0.98, 0.9, 0.55))


# ---- Rules (host) ----------------------------------------------------------------------

func tick_host(delta: float) -> void:
	_elapsed += delta
	if _last_call >= 0.0:  # stops at 0: below 0 means nobody is in yet
		_last_call = maxf(_last_call - delta, 0.0)
	for alien: Alien in net_world.alien_list():
		_follow(alien, _racers[alien.player_index], delta)
	_rank_racers()
	for seat: int in _racers:
		layout = maxi(layout, clampi(floori(_racers[seat].progress / length), 0, LAPS - 1))


## A friend's screen drives their own ride ahead of the host, so the road has to work there too.
func _physics_process(delta: float) -> void:
	super(delta)
	if not is_inside_tree() or is_authority() or phase != Phase.PLAYING:
		return
	for alien: Alien in net_world.alien_list():
		var racer: Racer = _racers.get(alien.player_index)
		if racer == null:
			continue
		if _locate(alien, racer, 8) > LOST_AT:
			_locate(alien, racer, _line.size() / 2)
		if alien.is_mine() and racer.finish < 0.0 and alien.may_drive_here():
			_drive(alien, racer, delta)


## Where is this racer along the track? Only the stretch near where it was counts, so cutting across the middle gains
## nothing. Gives how far from the middle of the road it is, and moves its progress along.
func _locate(alien: Alien, racer: Racer, reach: int) -> float:
	var me := Vector2(alien.global_position.x, alien.global_position.z)
	var best: int = racer.index
	var best_distance: float = INF
	for offset: int in range(-reach, reach + 1):
		var index: int = posmod(racer.index + offset, _line.size())
		var distance: float = me.distance_to(_line[index])
		if distance < best_distance:
			best_distance = distance
			best = index
	if is_authority():
		if best_distance > LOST_AT:  # not on our stretch any more: nothing counts until we are back
			return best_distance
		racer.progress += float(posmod(best - racer.index + 30, _line.size()) - 30) * SPACING
	racer.index = best
	var way: Vector2 = _way_of(best)
	racer.side = (me - _line[best]).dot(Vector2(-way.y, way.x))
	racer.before = racer.along
	racer.along = fposmod(float(best) * SPACING + clampf((me - _line[best]).dot(way), -SPACING, SPACING), length)
	return best_distance


func _follow(alien: Alien, racer: Racer, delta: float) -> void:
	var off: float = _locate(alien, racer, 8)
	# Lost? Back onto the road, pointing the right way.
	racer.lost = racer.lost + delta if off > LOST_AT else 0.0
	if racer.lost > LOST_SECONDS or alien.global_position.y < -2.0:
		racer.lost = 0.0
		alien.global_position = spot_at(racer.along, 0.0, 0.2)
		alien.reset_physics_interpolation()
		alien.velocity = Vector3.ZERO
		var way: Vector2 = way_at(racer.along)
		alien.set_facing(Vector3(way.x, 0.0, way.y))
	_drive(alien, racer, delta)
	# Whoever is behind rolls a little faster, whoever is last the most, so the pack stays together. Somebody who has
	# left does not count, or the real last one would not get all of it.
	var ahead: int = 0
	var others: int = 0
	for seat: int in _racers:
		if seat != alien.player_index and alien_of(seat) != null:
			others += 1
			ahead += int(_racers[seat].place < racer.place)
	alien.speed_scale = (1.0 + last_boost * float(ahead) / float(maxi(others, 1))) * racer.pace * (0.8 if racer.milk > 0.0 else 1.0)
	if racer.finish >= 0.0:
		alien.speed_scale = 0.62
	elif racer.progress >= length * float(LAPS):
		racer.finish = _elapsed
		alien.ride_auto = true  # rolls on by itself, out of the way of the others
		if _last_call < 0.0:
			_last_call = LAST_CALL


## What the road does to a ride: on the host, and on a friend's screen for their own.
func _drive(alien: Alien, racer: Racer, delta: float) -> void:
	var way: Vector2 = way_at(racer.along + 1.5)
	if alien.ride_auto:
		way = point_at(racer.along + 4.0, clampf(racer.side, -half_width + 1.0, half_width - 1.0)) - Vector2(alien.global_position.x, alien.global_position.z)
	alien.ride_way = Vector3(way.x, 0.0, way.y).normalized()
	if absf(racer.side) < half_width + 2.0:
		_bounce_back(alien, racer, way_at(racer.along))
	racer.milk = maxf(racer.milk - delta, 0.0)
	var rolls: bool = alien.is_on_floor() and not alien.is_stunned()
	if rolls:
		for strip: Vector2 in STRIPS[layout]:
			if absf(racer.along - strip.x * length) < 0.9 and absf(racer.side - strip.y) < 1.0 and not alien.is_boosting():
				alien.boost(0.8)
		var me := Vector2(alien.global_position.x, alien.global_position.z)
		for puddle: Vector2 in _puddles():
			if me.distance_to(point_at(puddle.x * length, puddle.y * _spread())) < PUDDLE_RADIUS:
				racer.milk = 0.55
	alien.ride_grip = 0.5 if racer.milk > 0.0 else grip
	alien.ride_turn = steering * (0.35 if racer.milk > 0.0 else 1.0)
	# Off the end of a ramp.
	for ramp: float in ramps:
		var lip: float = ramp * length
		if racer.before <= lip and racer.along > lip and racer.along - lip < 2.0 and not alien.is_stunned() \
				and alien.global_position.y < LIFT + ramp_high + 0.35:
			var fast: float = Vector2(alien.velocity.x, alien.velocity.z).length()
			alien.velocity.y = maxf(alien.velocity.y, slope_at(lip) * fast + ramp_kick * clampf(fast / top_speed, 0.0, 1.2))


## The bumpers: past them there is no way, whoever drives, hops or is shoved into one flies back.
func _bounce_back(alien: Alien, racer: Racer, way: Vector2) -> void:
	var limit: float = half_width - 0.35
	if absf(racer.side) <= limit:
		return
	var flat: Vector2 = Vector2(-way.y, way.x) * signf(racer.side)
	var out := Vector3(flat.x, 0.0, flat.y)
	alien.global_position -= out * (absf(racer.side) - limit)
	var into: float = alien.velocity.dot(out)
	if into > 0.3:
		alien.velocity -= out * (into + maxf(into * bumper_bounce, bumper_least))
		if into > 1.5:
			racer.bumps = (racer.bumps + 1) & 255
	if alien.facing().dot(out) > 0.2 and not alien.is_stunned():  # and the nose turns along the track
		alien.set_facing(alien.facing().lerp(Vector3(way.x, 0.0, way.y) * signf(alien.facing().dot(Vector3(way.x, 0.0, way.y)) + 0.3), 0.22))


func _rank_racers() -> void:
	var points: Dictionary = scores()
	for row: Array in Minigame.rank(points):
		_racers[row[0] as int].place = row[2]


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in _racers:
		var racer: Racer = _racers[seat]
		result[seat] = 2000.0 - racer.finish if racer.finish >= 0.0 else racer.progress
	return result


func is_over() -> bool:
	if _last_call < 0.0:
		return false
	for seat: int in _racers:
		if _racers[seat].finish < 0.0 and alien_of(seat) != null and _last_call > 0.0:
			return false
	return true


func collect_state() -> Dictionary:
	var rows := PackedFloat32Array()
	for seat: int in _racers:
		var racer: Racer = _racers[seat]
		rows.append_array([float(seat), racer.progress, racer.finish, float(racer.place), float(racer.bumps)])
	return {"r": rows, "l": layout, "lc": _last_call}


func apply_state(game_state: Dictionary) -> void:
	var rows: PackedFloat32Array = game_state.get("r", PackedFloat32Array())
	layout = clampi(game_state.get("l", layout) as int, 0, LAPS - 1)
	_last_call = game_state.get("lc", _last_call) as float
	for at: int in range(0, rows.size() - 4, 5):
		var racer: Racer = _racers.get(int(rows[at]))
		if racer != null:
			racer.progress = rows[at + 1]
			racer.finish = rows[at + 2]
			racer.place = int(rows[at + 3])
			racer.bumps = int(rows[at + 4])


func last_call_left() -> float:
	return _last_call


func last_call_note() -> String:
	return _said_in if _said_left > 0.0 else ""


## A sound and a word when somebody is in.
func _hail(alien: Alien, racer: Racer) -> void:
	var seat: int = alien.player_index
	if racer.finish < 0.0 or _seen_finish.has(seat):
		return
	_seen_finish[seat] = true
	var who: String = Session.seat_name(seat)
	_said_in = "%s %s in!" % [who, "are" if who == "You" else "is"]
	_said_left = 2.5
	Fx.popup(self, alien.picture_position() + Vector3(0.0, 2.6, 0.0), "IN!", Brand.TITLE, 100)
	Sfx.play("score", -3.0 if alien.is_mine() else -10.0, 1.25)


## Computer player: aim a little ahead in its own lane, turbo on the straights, hop the milk.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING or not _racers.has(alien.player_index):
		return
	var seat: int = alien.player_index
	var racer: Racer = _racers[seat]
	if racer.wish == 0.0:
		racer.wish = randf_range(0.01, 1.0)
		racer.pace = bot.by_level(0.84, 0.92, 0.975) + randf_range(-0.015, 0.015)
	bot.effort = 1.0
	var speed: float = Vector2(alien.velocity.x, alien.velocity.z).length()
	var lane: float = (float(slot_of(seat)) / float(crowd - 1) - 0.5) * 2.0 * (half_width - 1.0)
	for index: int in STRIPS[layout].size():  # worth a small way round
		var strip: Vector2 = STRIPS[layout][index]
		var to_strip: float = strip.x * length - racer.along
		if to_strip > 0.0 and to_strip < 9.0 and fposmod(racer.wish + 0.37 * float(index + 3 * layout), 1.0) < bot.by_level(0.25, 0.5, 0.85):
			lane = strip.y
	var goal: Vector2 = point_at(racer.along + 2.4 + speed * 0.3, lane) - Vector2(alien.global_position.x, alien.global_position.z)
	var off: float = alien.facing().signed_angle_to(Vector3(goal.x, 0.0, goal.y).normalized(), Vector3.UP)
	bot.steer(Vector2(clampf(-off * bot.by_level(1.9, 2.4, 3.0), -1.0, 1.0), 0.0))
	var bend: float = absf(way_at(racer.along + 1.0).angle_to(way_at(racer.along + 7.0)))
	if bend < 0.45 and _elapsed > 1.0 + float(seat) * 0.7:
		bot.press("lunge", bot.by_level(9.0, 2.5, 0.5))
	for puddle: Vector2 in _puddles():
		var to_milk: Vector2 = point_at(puddle.x * length, puddle.y * _spread()) - Vector2(alien.global_position.x, alien.global_position.z)
		if to_milk.length() < 2.6 and to_milk.normalized().dot(Vector2(alien.facing().x, alien.facing().z)) > 0.75:
			if bot.is_ready("milk"):
				bot._cooldowns["milk"] = 1.5
				if randf() < bot.by_level(0.3, 0.65, 0.95):
					bot.press("jump", 0.8)
	for other: Alien in net_world.alien_list():
		var offset: Vector3 = (other.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if other != alien and offset.length() < 1.6 and offset.normalized().dot(alien.facing()) > 0.5:
			bot.press("shove", 3.0)


# ---- The picture -----------------------------------------------------------------------

func _process(delta: float) -> void:
	var watched: Alien = _watched()
	_move_camera(watched, delta)
	_show_layout(delta)
	_said_left -= delta
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var racer: Racer = _racers.get(seat)
		if racer == null:
			continue
		_hail(alien, racer)
		var lap: int = clampi(floori(racer.progress / length) + 1, 1, LAPS)
		var text: String = ORDINALS[clampi(racer.place - 1, 0, ORDINALS.size() - 1)]
		if racer.finish >= 0.0:
			text = "%s  %.1f s" % [text, racer.finish]
		# Your own place stands at the top: over your head it would hide the road. And no giant letters next to the camera.
		var hidden: bool = watched != null and (alien == watched or _camera.global_position.distance_to(alien.picture_position()) < 7.0)
		alien.nameless = hidden
		# Somebody driving into the camera does not fill the screen.
		alien.picture().visible = watched == null or alien == watched or _camera.global_position.distance_to(alien.picture_position()) > 2.9
		alien.set_tag("" if hidden or phase == Phase.INTRO or phase == Phase.GUIDE else text, seat_color(seat).lightened(0.35), 2.3)
		if lap > (_seen_laps[seat] as int):
			_seen_laps[seat] = lap
			if alien.is_mine():
				Sfx.play("score", -3.0)
				Fx.popup(self, alien.picture_position() + Vector3(0.0, 2.6, 0.0), "LAST LAP!" if lap == LAPS else "LAP %d" % lap, Brand.TITLE, 120)
		if racer.bumps != racer.seen_bumps:
			racer.seen_bumps = racer.bumps
			Sfx.play("pop", -3.0 if alien.is_mine() else -14.0, 0.75)
			Fx.dust(self, alien.picture_position())
			alien.rumble(0.5, 0.2, 0.12)
			if alien.is_mine():
				add_shake(0.2)
		var boosting: bool = alien.is_boosting()
		if boosting and not (_seen_boost.get(seat, false) as bool):
			Sfx.play("dive", -3.0 if alien.is_mine() else -14.0, 0.8)
			Fx.burst(self, alien.picture_position() + Vector3(0.0, 0.3, 0.0), Color("ffb03a"), 16, 6.0, -alien.facing())
			alien.rumble(0.5, 0.3, 0.2)
		_seen_boost[seat] = boosting


## New lap for the leader: the old strips and milk sink away, the new ones come up.
func _show_layout(delta: float) -> void:
	if layout != _shown_layout:
		if _shown_layout >= 0:
			Sfx.play("whoosh", -5.0, 0.9)
		_shown_layout = layout
	for index: int in _layouts.size():
		var group: Node3D = _layouts[index]
		group.position.y = move_toward(group.position.y, 0.0 if index == layout else -0.2, delta * 0.4)
		group.visible = group.position.y > -0.12


## Whom this screen looks at: whoever plays here, or the leader. Nobody when several people share it.
func _watched() -> Alien:
	if star >= 0 and _racers.has(star):
		return alien_of(star)
	if Net.mode == Net.Mode.LOCAL and Session.human_count() > 1:
		return null
	var mine: Alien = my_alien()
	if mine != null and _racers.has(mine.player_index) and not Session.demo:
		return mine
	for seat: int in _racers:
		if _racers[seat].place == 1 and alien_of(seat) != null:
			return alien_of(seat)
	return null


## Behind your own ride. It stands on the road as well, so it swings through the bends with you and never through a toy.
func _move_camera(watched: Alien, delta: float) -> void:
	var from: Vector3
	var to: Vector3
	var wide: float = camera_wide
	if watched != null:
		var racer: Racer = _racers[watched.player_index]
		var at: Vector3 = watched.picture_position()
		var place: Vector2 = _place_of(at, racer.index)
		var along: float = place.x
		var side: float = _aside.smooth(clampf(place.y, -half_width, half_width), 0.1, delta)
		var ground: float = _ground.smooth(height_at(along), 0.16, delta)
		var fast: bool = watched.is_boosting()
		var behind: Vector2 = point_at(along - camera_back - (0.9 if fast else 0.0), side * 0.75)
		var ahead: Vector2 = point_at(along + camera_ahead, side * 0.35)
		from = Vector3(behind.x, ground + camera_high, behind.y)
		to = Vector3(lerpf(at.x, ahead.x, 0.6), lerpf(ground, at.y, 0.35) + 0.9, lerpf(at.z, ahead.y, 0.6))
		wide += camera_turbo if fast else 0.0
	else:
		var low := Vector2(INF, INF)
		var most := Vector2(-INF, -INF)
		for alien: Alien in net_world.alien_list():
			if alien.is_mine():
				var spot := Vector2(alien.picture_position().x, alien.picture_position().z)
				low = low.min(spot)
				most = most.max(spot)
		if not low.is_finite():
			return
		var middle: Vector2 = (low + most) / 2.0
		var away: float = clampf(maxf(most.x - low.x, (most.y - low.y) * 1.5) * 0.75 + 9.0, 13.0, 36.0)
		to = Vector3(middle.x, 0.0, middle.y)
		from = to + Vector3(0.0, away, away * 0.8)
		wide = 45.0
	_look_from.follow(from, 0.07 if watched != null else 0.3, delta, 16.0)
	_look_to.follow(to, 0.055 if watched != null else 0.3, delta, 16.0)
	_camera.fov = _wide.smooth(wide, 0.14, delta)
	var strength: float = _trauma * _trauma * Options.shake * 0.35
	var t: float = Time.get_ticks_msec() * 0.06
	_camera_home = _look_from.at
	_camera.look_at_from_position(_look_from.at + Vector3(_noise.get_noise_1d(t), _noise.get_noise_1d(t + 100.0), 0.0) * strength, _look_to.at)
	_confetti.position = _look_from.at.lerp(_look_to.at, 0.8) + Vector3.UP * 4.0


## Metres round the lap and to the side of a drawn place: that moves in every picture, racer.along only 60 times a second.
func _place_of(at: Vector3, near: int) -> Vector2:
	var here := Vector2(at.x, at.z)
	var best := Vector2.ZERO
	var least: float = INF
	for offset: int in range(-6, 7):
		var index: int = posmod(near + offset, _line.size())
		var from: Vector2 = _line[index]
		var step: Vector2 = _line[(index + 1) % _line.size()] - from
		var part: float = clampf((here - from).dot(step) / step.length_squared(), 0.0, 1.0)
		var off: Vector2 = here - from - step * part
		if off.length() < least:
			least = off.length()
			best = Vector2((float(index) + part) * SPACING, signf(step.cross(off)) * least)
	return best


func _make_ride(toy: String, color: Color) -> Node3D:
	var holder := Node3D.new()
	match toy:
		"slipper":
			RoomKit.prop(holder, toy, Vector3(0.0, 0.05, 0.0), 180.0, 0.62)
		"duck":
			RoomKit.prop(holder, toy, Vector3(0.0, 0.05, -0.15), 180.0, 0.55)
		"rocket":
			RoomKit.prop(holder, toy, Vector3(0.0, 0.45, 0.95), 0.0, 0.5, 0.0, Vector3(-90.0, 0.0, 0.0))
		_:
			RoomKit.prop(holder, toy, Vector3(0.0, 0.05, 0.0), 90.0, 0.55)
	# A coloured ring under it, so you find yourself at a glance.
	var ring := TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.08
	var node := MeshInstance3D.new()
	node.mesh = ring
	node.scale.y = 0.2
	node.position.y = 0.06
	node.material_override = Look.glow_material(color, 0.8)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(node)
	return holder


func _build_track() -> void:
	_rows.clear()
	for step: int in _line.size():
		var here: float = float(step) * SPACING
		_rows.append(here)
		for ramp: float in ramps:  # the end of a ramp is a sharp edge
			for part: float in [ramp * length, ramp * length + 0.03]:
				if part > here and part < here + SPACING:
					_rows.append(part)
	_rows.append(length)
	_road_mesh()
	for side: float in [-1.0, 1.0]:
		_bumper_mesh(side * (half_width + 0.18), 0.36, [Color("e2574c"), Color("fbf4e6")] as Array[Color], 3)
		_side_mesh(side * (half_width + 0.42))
	for step: int in range(0, _line.size(), 6):
		var here: float = float(step) * SPACING
		if ramps.all(func(ramp: float) -> bool: return absf(here + 0.5 - ramp * length) > 0.8):
			_decal(here, 0.0, Vector3(0.1, 0.02, 1.1), Look.toy_material(Color("fbf4e6"), 0.9), 0.006)
	# Checkered start line.
	for column: int in 8:
		for row: int in 2:
			var dark: bool = (column + row) % 2 == 0
			_decal((float(row) - 0.5) * 0.5, (float(column) - 3.5) * half_width * 0.25, Vector3(half_width * 0.25, 0.02, 0.5), Look.toy_material(Color("3a3350") if dark else Color("ffffff"), 0.7), 0.014)
	# Arrows up the ramp: hold on.
	var arrow_paint: StandardMaterial3D = Look.glow_material(Color("fff3cf"), 0.35)
	for ramp: float in ramps:
		for index: int in 3:
			for side: float in [-1.0, 1.0]:
				_decal(ramp * length - 1.0 - 1.5 * float(index), side * 0.5, Vector3(0.24, 0.03, 1.35), arrow_paint, 0.03).rotate_object_local(Vector3.UP, side * 0.85)
	for index: int in LAPS:
		var group := Node3D.new()
		group.position.y = 0.0 if index == 0 else -0.2
		add_child(group)
		_layouts.append(group)
		_build_layout(group, index)


## Milk lies further out on a wider road.
func _spread() -> float:
	return half_width / 2.3


func _build_layout(group: Node3D, number: int) -> void:
	for strip: Vector2 in STRIPS[number]:
		var glow: StandardMaterial3D = Look.glow_material(Color("ff9d2e"), 0.9)
		for index: int in 3:
			for side: float in [-1.0, 1.0]:
				var arrow: MeshInstance3D = _decal(strip.x * length + (float(index) - 1.0) * 0.6, strip.y + side * 0.36, Vector3(0.22, 0.03, 0.95), glow, 0.02, group)
				arrow.rotate_object_local(Vector3.UP, side * 0.9)
		var pulse: Tween = create_tween().set_loops()
		pulse.tween_property(glow, "emission_energy_multiplier", 0.3, 0.35)
		pulse.tween_property(glow, "emission_energy_multiplier", 1.2, 0.35)
	var milk: StandardMaterial3D = Look.toy_material(Color("fdfcff"), 0.12)
	for puddle: Vector2 in PUDDLES[number].slice(0, crowd * 2):
		for blob: Vector3 in [Vector3(0.0, 0.0, 0.85), Vector3(0.6, 0.35, 0.5), Vector3(-0.5, 0.5, 0.42), Vector3(-0.35, -0.6, 0.38)]:
			var disc := CylinderMesh.new()
			disc.top_radius = blob.z
			disc.bottom_radius = blob.z + 0.05
			disc.height = 0.05
			var node := MeshInstance3D.new()
			node.mesh = disc
			node.material_override = milk
			node.position = spot_at(puddle.x * length, puddle.y * _spread(), 0.02) + Vector3(blob.x, 0.0, blob.y)
			node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			group.add_child(node)


## Something flat on the road, `above` it, tilted with the slope.
func _decal(along: float, side: float, box_size: Vector3, paint: Material, above: float, parent: Node3D = self) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = box_size
	var node := MeshInstance3D.new()
	node.mesh = box
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var way: Vector2 = way_at(along)
	node.position = spot_at(along, side, above)
	node.rotation = Vector3(atan((height_at(along + 0.2) - height_at(along - 0.2)) / 0.4), atan2(-way.x, -way.y), 0.0)
	parent.add_child(node)
	return node


## A mesh out of coloured quads with smooth light on them.
func _mesh_from(tool: SurfaceTool, roughness: float, shadow: bool = true) -> MeshInstance3D:
	var paint: StandardMaterial3D = Look.toy_material(Color.WHITE, roughness)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = paint
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## What colour the road is there. Bumps and the ramp stand out, so you see them coming.
func _road_color(along: float) -> Color:
	for row: Vector2 in bump_rows:
		var into: float = along - row.x * length
		if into >= 0.0 and into < row.y * bump_long:
			return Color("7fc4c4") if fposmod(into / bump_long, 1.0) > 0.25 and fposmod(into / bump_long, 1.0) < 0.75 else Color("d8ecdf")
	for ramp: float in ramps:
		var before_lip: float = ramp * length - along
		if before_lip > 0.0 and before_lip <= ramp_long:
			return Color("f08a3c") if int(before_lip / 1.0) % 2 == 0 else Color("f6a04c")
	return Color("e9d9b6")


## The road, wall to wall, with a pale line along both edges.
func _road_mesh() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns: Array[float] = [-half_width - 0.5, -half_width + 0.12, -half_width + 0.28, half_width - 0.28, half_width - 0.12, half_width + 0.5]
	var faces := PackedVector3Array()
	for index: int in _rows.size() - 1:
		var from: float = _rows[index]
		var to: float = _rows[index + 1]
		var paint: Color = _road_color((from + to) / 2.0)
		var steep: bool = to - from < 0.1 and height_at(from) - height_at(to) > 0.3
		for column: int in columns.size() - 1:
			tool.set_color(Color("c9652a") if steep else (Color("fbf4e6") if column == 1 or column == 3 else paint))
			for corner: Array in [[from, 0], [to, 0], [from, 1], [from, 1], [to, 0], [to, 1]]:
				var along: float = corner[0]
				var way: Vector2 = way_at(along)
				var rise: float = (height_at(along + 0.15) - height_at(along - 0.15)) / 0.3
				for ramp: float in ramps:
					if absf(along - ramp * length) < 0.05:
						rise = slope_at(along) if absf(along - ramp * length) < 0.02 else 0.0
				tool.set_normal(Vector3(-way.x * rise, 1.0, -way.y * rise).normalized())
				var spot: Vector3 = spot_at(along, columns[column + (corner[1] as int)])
				tool.add_vertex(spot)
				faces.append(spot)
	_mesh_from(tool, 0.8)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var solid := CollisionShape3D.new()
	solid.shape = shape
	var body := StaticBody3D.new()
	body.add_child(solid)
	add_child(body)


## From the edge of the road down to the floor.
func _side_mesh(side: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in _rows.size() - 1:
		for corner: Array in [[index, 1.0], [index + 1, 1.0], [index, 0.0], [index, 0.0], [index + 1, 1.0], [index + 1, 0.0]]:
			var along: float = _rows[corner[0] as int]
			var way: Vector2 = way_at(along)
			var at: Vector2 = point_at(along, side)
			tool.set_color(Color("b98a5e").lerp(Color("94684a"), 1.0 - (corner[1] as float)))
			tool.set_normal(Vector3(-way.y, 0.0, way.x) * signf(side))
			tool.add_vertex(Vector3(at.x, height_at(along) * (corner[1] as float), at.y))
	_mesh_from(tool, 0.75, false)


## An air-filled tube along one side of the track.
func _bumper_mesh(side: float, thick: float, colors: Array[Color], every: int) -> void:
	const AROUND: int = 12
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in _rows.size() - 1:
		tool.set_color(colors[floori(_rows[index] / SPACING / float(every)) % colors.size()])
		for step: int in AROUND:
			for pair: Array in [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]]:
				var angle: float = PI * 1.1 * float(step + (pair[1] as int)) / float(AROUND) - PI * 0.05
				var along: float = _rows[index + (pair[0] as int)]
				var way: Vector2 = way_at(along)
				var out := Vector3(-way.y * cos(angle), sin(angle), way.x * cos(angle))
				tool.set_normal(out)
				tool.add_vertex(spot_at(along, side, 0.1) + out * thick)
	_mesh_from(tool, 0.35)


## Toys close to the track that you race past, and an arch over the start.
func _build_roadside() -> void:
	const TOYS: Array[String] = ["block_star", "crayon", "duck", "block_dot", "die", "rocket", "block_moon", "button", "robot", "block_plus"]
	var number: int = 0
	var along: float = 5.0
	while along < length - 4.0:
		for side: float in [-1.0, 1.0]:
			var at: Vector2 = point_at(along, side * (half_width + 2.0 + 0.6 * float(number % 3)))
			if _is_free(at, 1.5):
				RoomKit.deco(self, TOYS[number % TOYS.size()], Vector3(at.x, 0.0, at.y), float(number * 67 % 360), 0.75 + 0.2 * float(number % 3), 0.05)
			number += 1
		along += 5.5
	var way: Vector2 = way_at(0.0)
	var arch := Node3D.new()
	arch.position = Vector3(point_at(0.0).x, 0.0, point_at(0.0).y)
	arch.rotation.y = atan2(-way.x, -way.y)
	add_child(arch)
	for side: float in [-1.0, 1.0]:
		for level: int in 3:
			RoomKit.deco(arch, ["block_dot", "block_star", "block_moon"][level] as String, Vector3(side * (half_width + 1.4), 1.66 * float(level), 0.0), 0.0, 1.0)
	for index: int in 11:
		var wide: float = (half_width * 2.0 + 4.4) / 11.0
		for row: int in 2:
			RoomKit.flat_box(arch, Vector3(wide, 0.5, 0.22), Vector3((float(index) - 5.0) * wide, 5.2 + 0.5 * float(row), 0.0), Color("fbf4e6") if (index + row) % 2 == 0 else Color("3a3350"))


## Room for something this big, beside the road and inside the walls?
func _is_free(at: Vector2, radius: float) -> bool:
	if absf(at.x) > ROOM.x * size - radius or absf(at.y) > ROOM.y * size - radius:
		return false
	for index: int in range(0, _line.size(), 2):
		if at.distance_to(_line[index]) < half_width + 0.4 + radius:
			return false
	return true


## Our bedroom, all the way round: the camera sees every side of it.
func _build_room() -> void:
	Look.add_wood_floor(self, 0.0)
	var half: Vector2 = ROOM * size
	var walls: Node3D = RoomKit.four_walls(self, half, WALL_HIGH, 1.5, 9.0, Color("5f93a6"), Color("6a9fb1"), Color("f6e3a8"))
	var pane: StandardMaterial3D = Look.glow_material(Color("fff3cf"), 0.75)
	RoomKit.window_box(walls, Vector3(6.0, 9.6, -half.y + 0.1), Vector3(9.0, 6.0, 0.2), pane)
	for poster: Array in [["paper_pilots", Vector3(-10.0, 9.0, -half.y + 0.3), 0.0], ["bedroom_dash", Vector3(half.x - 0.3, 9.0, 2.0), -90.0],
			["laser_hop", Vector3(-half.x + 0.3, 9.0, -4.0), 90.0], ["snack_stack", Vector3(9.0, 9.0, half.y - 0.3), 180.0], ["toy_traffic", Vector3(-9.0, 9.0, half.y - 0.3), 180.0]]:
		RoomKit.game_poster(walls, poster[0] as String, poster[1] as Vector3, poster[2] as float, 0.72)
	# Large and calm along the walls and in the corners.
	for toy: Array in [["bed", Vector2(-24.0, 21.0), 90.0, 1.6, 4.0], ["toy_box", Vector2(-27.0, -24.5), 40.0, 1.8, 2.2], ["bunny", Vector2(27.6, 25.0), -40.0, 2.0, 2.0],
			["books", Vector2(-26.4, 6.0), 80.0, 1.8, 2.0], ["robot", Vector2(28.6, -2.8), -80.0, 1.8, 1.8], ["pillow", Vector2(0.0, 25.4), 10.0, 1.7, 2.2], ["crate", Vector2(28.4, -26.4), -30.0, 1.6, 2.0],
			# And on the rugs in the middle.
			["train", Vector2(12.0, 9.6), 20.0, 1.7, 2.0], ["ball", Vector2(18.6, 10.4), 0.0, 1.6, 1.6], ["rings", Vector2(-14.6, -8.6), 0.0, 1.8, 1.8], ["block_plus", Vector2(-13.0, -2.0), 25.0, 1.6, 1.5],
			["crayon", Vector2(4.0, -3.0), 40.0, 1.7, 1.6], ["die", Vector2(10.0, -4.6), 20.0, 1.5, 1.3], ["gear", Vector2(-12.6, 3.6), 0.0, 1.5, 1.3], ["tape", Vector2(-9.0, -13.4), 0.0, 1.5, 1.5],
			["duck", Vector2(15.6, -16.0), -60.0, 1.8, 1.6], ["guitar", Vector2(5.6, 10.6), 60.0, 1.3, 1.6], ["rocket", Vector2(0.4, -3.6), 0.0, 1.5, 1.4]]:
		var at: Vector2 = (toy[1] as Vector2) * size
		if _is_free(at, toy[4] as float * 0.6):
			RoomKit.deco(self, toy[0] as String, Vector3(at.x, 0.0, at.y), toy[2] as float, (toy[3] as float), 0.1)
	RoomKit.rug(self, Vector3(12.0, 0.0, 9.6) * size, 5.0, Color("5f9a6a"), Color("8fc28a"))
	RoomKit.rug(self, Vector3(-13.6, 0.0, -5.4) * size, 5.2, Color("d98f86"), Color("f3dfc6"))
	RoomKit.lamp(self, "mushroom_lamp", Vector3(1.6, 0.0, -1.4) * size, 0.0, 2.4, Color("ffb27a"), 4.0, 14.0)


## The milk that lies there now. A small field needs less of it.
func _puddles() -> Array:
	return PUDDLES[layout].slice(0, crowd * 2)


## Under the road and all round it, for whoever flies off.
func _build_ground() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 120.0)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = -0.5
	var body := StaticBody3D.new()
	body.add_child(shape)
	add_child(body)
