class_name HighTide
extends Minigame
## High Tide: the bath ran over and the whole bedroom is under water. Three laps on toy boats, through a desk, up a canal,
## through the tub and down its waterfall.
##
## A boat has momentum: it slides in bends, rides up and down on the waves and takes a while to get fast. Ramps and the dash belong
## together: dash in the last metres of a ramp and you fly far, land faster, and reach the short cut. Every ring makes you 1%
## faster for the rest of the race. With every lap of the leader the waves get higher.
##
## The course is a description (TideCourse.COURSE). Nothing here needs the physics engine, so every machine runs the same steps
## (_steer) for every boat, one trip to the host ahead of what the host said last, and puts itself right from there.

const LAPS: int = 3
const ROOM := Vector2(67.0, 57.0)  # half of it
const TUB_AT := Vector2(-42.0, -35.0)
const TUB_HALF := Vector2(19.5, 16.0)
const BODY: float = 0.9  # half as wide as a boat, for banks and things
const WAKE_STEP: float = 0.07
const LOST_SECONDS: float = 0.9
const FONT: String = "res://assets/fonts/fredoka_bold.tres"

@export_group("Boats")
## Metres a second on a straight, without rings, dash or anything else.
@export_range(8.0, 24.0, 0.1) var top_speed: float = 13.6
## How fast a boat picks up speed, and how slowly it loses what a dash gave it. Lower = more momentum.
@export_range(0.2, 4.0, 0.05) var pick_up: float = 1.15
@export_range(0.1, 3.0, 0.05) var slow_down: float = 0.75
## Radians a second with the stick all the way over, and how quickly the nose follows the stick.
@export_range(0.5, 4.0, 0.05) var turning: float = 1.75
@export_range(1.0, 15.0, 0.5) var turn_response: float = 5.5
## How fast sideways sliding stops. Lower = longer drifts.
@export_range(0.5, 8.0, 0.1) var grip: float = 2.3
## How much of what sliding costs comes back as speed: 1 = bends cost nothing.
@export_range(0.0, 1.0, 0.05) var grip_gives_back: float = 0.75
## How much the nose follows the course while nobody steers. 0: not at all.
@export_range(0.0, 3.0, 0.1) var course_help: float = 1.0
## Pulling the stick back: so much slower, and so much tighter bends.
@export_range(0.0, 0.8, 0.05) var brake_slows: float = 0.45
@export_range(0.0, 1.5, 0.05) var brake_turns: float = 0.45
@export_group("Water")
## How high the waves are in the first, second and last lap of the leader, in metres.
@export var swell_by_lap: Vector3 = Vector3(0.30, 0.44, 0.58)
## How much a wave pulls you down its slope: surfing.
@export_range(0.0, 20.0, 0.5) var wave_pull: float = 6.0
## Metres a second the canal carries you.
@export_range(0.0, 12.0, 0.25) var current_speed: float = 4.5
@export_range(5.0, 30.0, 0.5) var gravity: float = 15.0
@export_group("Ramps and dash")
@export_range(0.5, 8.0, 0.1) var dash_every: float = 3.2
@export_range(0.1, 2.0, 0.05) var dash_seconds: float = 0.7
## Metres a second on top while it lasts.
@export_range(1.0, 20.0, 0.5) var dash_boost: float = 8.0
## This close before the end of a ramp a dash is PERFECT. Anywhere else on the ramp it counts `good_leap` of it.
@export_range(1.0, 8.0, 0.1) var perfect_metres: float = 4.0
@export_range(0.1, 1.0, 0.05) var good_leap: float = 0.7
## How much of the steering turns a flight, and how much a flight follows the bends by itself.
@export_range(0.0, 1.0, 0.05) var air_steering: float = 0.4
@export_range(0.0, 1.0, 0.05) var air_follows: float = 0.95
## A ramp throws you up at most this fast by itself (metres a second).
@export_range(1.0, 12.0, 0.1) var ramp_most: float = 5.0
## What a ramp gives everybody, and what a PERFECT dash gives on top (metres a second, upwards).
@export_range(0.0, 8.0, 0.1) var ramp_kick: float = 0.6
@export_range(0.0, 12.0, 0.1) var leap_kick: float = 3.6
## Seconds of extra speed after a PERFECT landing.
@export_range(0.0, 3.0, 0.1) var landing_seconds: float = 1.1
@export_group("Rings")
## A ring pushes you for this long, this many metres a second faster.
@export_range(0.0, 3.0, 0.05) var ring_seconds: float = 0.6
@export_range(0.0, 15.0, 0.5) var ring_boost: float = 5.0
## And each makes you faster for the whole race: 0.01 is 1%, until ring_bonus_most.
@export_range(0.0, 0.1, 0.005) var ring_bonus: float = 0.01
@export_range(0.0, 1.0, 0.01) var ring_bonus_most: float = 0.2
@export_group("Race")
## Right behind another boat you go this much faster, for as many metres behind it.
@export_range(0.0, 0.3, 0.01) var wake_help: float = 0.07
@export_range(2.0, 25.0, 0.5) var wake_metres: float = 11.0
## Whoever is 60 m behind goes this much faster, everybody in between a part of it.
@export_range(0.0, 0.4, 0.01) var catch_up: float = 0.09
## Shove: how hard, how near, and how long until the next one.
@export_range(0.0, 20.0, 0.5) var shove_power: float = 8.0
@export_range(1.0, 6.0, 0.1) var shove_reach: float = 3.4
@export_range(0.2, 5.0, 0.1) var shove_every: float = 1.4
## Seconds the others get after the first one is in.
@export_range(3.0, 30.0, 1.0) var last_call_seconds: float = 12.0
@export_group("Camera")
@export_range(3.0, 16.0, 0.1) var camera_back: float = 7.4
@export_range(1.0, 10.0, 0.1) var camera_high: float = 3.5
@export_range(40.0, 90.0, 1.0) var camera_wide: float = 62.0
## How much wider it looks at full speed, and in the air.
@export_range(0.0, 30.0, 0.5) var camera_fast: float = 12.0
@export_range(0.0, 20.0, 0.5) var camera_air: float = 5.0
@export_group("")


class Boat extends RefCounted:
	var at: Vector2 = Vector2.ZERO
	var go: Vector2 = Vector2.ZERO  # metres a second
	var high: float = 0.0
	var climb: float = 0.0
	var yaw: float = 0.0  # where the nose points: 0 = +x, more = to the right
	var turn: float = 0.0
	var stick: Vector2 = Vector2.ZERO
	var line: int = 0  # 0: the course, 1: the first short cut
	var along: float = 0.0  # on that line
	var side: float = 0.0
	var progress: float = 0.0  # metres since the start line, all laps together
	var water: float = 0.0  # how high the water stands under it
	var wet: bool = true
	var on_ramp: int = -1
	var dash: float = 0.0
	var dash_wait: float = 0.0
	var push: float = 0.0  # seconds of extra speed left, from rings and landings
	var leap: float = 0.0  # 0 to 1: how well the dash for the next ramp was timed
	var flying: float = 0.0  # the same, while in the air
	var shove_wait: float = 0.0
	var lost: float = 0.0
	var safe: float = 0.0
	var rings: int = 0
	var bumps: int = 0
	var draft: bool = false
	var finish: float = -1.0
	var place: int = 1
	# Only on a friend's screen: where we thought it was, to compare with what the host says one trip later.
	var past: Array[Vector4] = []
	var past_go: Array[Vector4] = []  # speed x, z, nose, line
	var pressed_at: int = -10000
	var astray: float = 0.0
	# What this machine draws.
	var pivot: Node3D
	var craft: Node3D
	var wheels: Node3D
	var wake: ShaderMaterial
	var wake_node: MeshInstance3D
	var trail_spots: PackedVector4Array = []
	var trail_clock: float = 0.0
	var spray: GPUParticles3D
	var lean: Spring = Spring.new()
	var nose: Spring = Spring.new()
	var bob: Spring = Spring.new()
	var seen_rings: int = 0
	var seen_lap: int = 1
	var seen_dash: bool = false
	var seen_bumps: int = 0
	var seen_wet: bool = true
	var seen_climb: float = 0.0
	# Computer player.
	var miss: float = 0.0
	var miss_left: float = 0.0
	var aim: float = -1.0
	var aim_for: int = -1
	var wants_cut: bool = false


var course: TideCourse
var length: float = 0.0
var elapsed: float = 0.0
var tide: float = 0.0  # the clock of the waves
var swell: float = 0.3
var boats: Dictionary[int, Boat] = {}
var _last_call: float = -1.0
var _things: Array[Dictionary] = []  # toys in the way, from TideWorld
var _good_way: Array[Vector2] = []  # along, side: a good way round
# The picture.
var world: TideWorld
var _boat_waters: Array[ShaderMaterial] = []
var _from_glide := Glide.new()
var _to_glide := Glide.new()
var _look_from: Vector3
var _look_at: Vector3
var _look_yaw: float = 0.0
var _seen_boat: Boat
var _wide := Spring.new(62.0)
var _tall := Spring.new()
var _meter: Control
var _meter_joy: float = 0.0
var _word: String = ""
var _word_left: float = 0.0


func team_ring() -> float:
	return 0.0


func title() -> String:
	return "HIGH TIDE"


func rules() -> String:
	return "Three laps by toy boat through a flooded bedroom!\nDash at the very end of a ramp to fly far and land faster.\nEach ring gives a push and makes you 1% faster until the race ends.\nThe waves get higher every lap."


func controls() -> Array:
	return [["move", "Steer, pull back to brake"], ["lunge", "Dash"], ["shove", "Shove"]]


func duration() -> float:
	return 200.0


func mood() -> String:
	return "day"


func allows_block() -> bool:
	return false


func marks_you() -> bool:
	return false  # no ring under a boat; the camera rides behind yours


func room_size() -> float:
	return 1.0


## Your place and lap, like on the board of a real race; with the first one in, how long you still have.
func clock_text() -> String:
	var boat: Boat = _own_boat()
	if boat == null:
		return ""
	if boat.finish >= 0.0:
		return "%s  %.1f s" % [ORDINALS[clampi(boat.place - 1, 0, 7)], boat.finish]
	return "%s   LAP %d / %d" % [ORDINALS[clampi(boat.place - 1, 0, 7)], _lap_of(boat), LAPS]


func last_call_left() -> float:
	return _last_call


func shout() -> String:
	return _word


func camera_from() -> Vector3:
	return Vector3(-30.0, 14.0, 52.0)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.0, 30.0)


func _lap_of(boat: Boat) -> int:
	return clampi(floori(boat.progress / length) + 1, 1, LAPS)


# ---- Water and ground ------------------------------------------------------------------------

## How high the water stands there, waves and all.
func water_at(line: int, along: float, at: Vector2) -> float:
	var way: TideCourse.Line = course.line_of(line)
	return way.level_at(along) + swell * way.calm_at(along) * TideCourse.wave(at, tide)


## The ramp a boat is over: [its number, how high it is there, how steep]. Number -1: none.
func _ramp_under(boat: Boat) -> Vector3:
	if boat.line > 0:
		return Vector3(-1.0, 0.0, 0.0)
	var number: int = course.ramp_near(boat.along, 9.0)
	if number < 0:
		return Vector3(-1.0, 0.0, 0.0)
	var ramp: Dictionary = course.ramps[number]
	var back: float = fposmod((ramp["lip"] as float) - boat.along, length)
	var high: float = TideCourse.ramp_high(ramp, back)
	if high == -INF or absf(boat.side - (ramp["side"] as float)) > (ramp["half"] as float) + 0.35:
		return Vector3(-1.0, 0.0, 0.0)
	var level: float = course.main.level_at(ramp["lip"] as float)
	var steep: float = (TideCourse.ramp_high(ramp, back) - TideCourse.ramp_high(ramp, minf(back + 0.25, ramp["long"] as float))) / 0.25
	return Vector3(float(number), level + high, maxf(steep, 0.0))


# ---- Riding (every machine) --------------------------------------------------------------------

func _bonus(boat: Boat) -> float:
	return 1.0 + minf(float(boat.rings) * ring_bonus, ring_bonus_most)


func _first_progress() -> float:
	var first: float = -INF
	for seat: int in boats:
		first = maxf(first, boats[seat].progress)
	return first


func _steer(boat: Boat, delta: float) -> void:
	boat.dash = maxf(boat.dash - delta, 0.0)
	boat.dash_wait = maxf(boat.dash_wait - delta, 0.0)
	boat.push = maxf(boat.push - delta, 0.0)
	boat.shove_wait = maxf(boat.shove_wait - delta, 0.0)
	boat.safe = maxf(boat.safe - delta, 0.0)
	if boat.lost > 0.0:
		boat.lost += delta
		boat.go *= exp(-2.5 * delta)
		boat.high += (boat.water - 0.35 - boat.high) * (1.0 - exp(-6.0 * delta))
		if boat.lost > LOST_SECONDS:
			_put_back(boat)
		return
	var line: TideCourse.Line = course.line_of(boat.line)
	var nose := Vector2.from_angle(boat.yaw)
	var back: float = clampf(boat.stick.y, 0.0, 1.0)
	# The nose.
	var turn: float = boat.stick.x * turning * (1.0 + brake_turns * back)
	var way: Vector2 = line.way_at(boat.along + 3.0)
	var off: float = nose.angle_to(way)
	if boat.wet:
		turn += clampf(off, -0.6, 0.6) * course_help * (1.0 - absf(boat.stick.x))
	boat.turn += (turn - boat.turn) * (1.0 - exp(-turn_response * delta))
	boat.yaw = wrapf(boat.yaw + boat.turn * delta, -PI, PI)
	nose = Vector2.from_angle(boat.yaw)
	off = nose.angle_to(way)
	if absf(off) > 1.25:  # nobody ends up going back
		boat.yaw = wrapf(boat.yaw + (off - signf(off) * 1.25) * (1.0 - exp(-10.0 * delta)), -PI, PI)
		nose = Vector2.from_angle(boat.yaw)
	# The speed: forward it comes slowly and goes slowly, sideways the water stops it.
	var right := Vector2(-nose.y, nose.x)
	var fast: float = boat.go.dot(nose)
	var slide: float = boat.go.dot(right)
	if boat.wet:
		var goal: float = top_speed * _bonus(boat) * (1.0 + catch_up * clampf((_first_progress() - boat.progress) / 60.0, 0.0, 1.0)) * (1.0 + (wake_help if boat.draft else 0.0))
		goal *= 1.0 - brake_slows * back
		if boat.finish >= 0.0:
			goal = top_speed * 0.62
		if boat.push > 0.0:
			goal += ring_boost
		if boat.dash > 0.0:
			goal += dash_boost
		var quick: float = (4.5 if boat.dash > 0.0 or boat.push > 0.0 else pick_up) if goal > fast else slow_down * (1.0 + 2.0 * back)
		fast += (goal - fast) * (1.0 - exp(-quick * delta))
		var kept: float = slide * exp(-grip * delta)
		fast += (absf(slide) - absf(kept)) * grip_gives_back
		slide = kept
		boat.go = nose * fast + right * slide - TideCourse.wave_slope(boat.at, tide) * (swell * line.calm_at(boat.along) * wave_pull * delta)
	elif boat.dash > 0.0 and boat.flying > 0.0:
		boat.go = nose * maxf(fast, fast + (top_speed + dash_boost - fast) * (1.0 - exp(-4.0 * delta))) + right * slide
	if not boat.wet:  # a flight follows the course, and what you steer turns it a little
		var bent: float = boat.turn * air_steering + line.bend_at(boat.along) * boat.go.dot(line.way_at(boat.along)) * air_follows
		var over: float = absf(boat.side) - line.half_at(boat.along) + 1.8
		if over > 0.0 and boat.go.angle_to(way) * boat.side < 0.0:  # and comes back over the water
			bent += clampf(boat.go.angle_to(way), -0.5, 0.5) * minf(over, 2.0) * 2.0
		boat.go = boat.go.rotated(bent * delta)
		boat.yaw = wrapf(boat.yaw + (bent - boat.turn * air_steering) * delta, -PI, PI)
	var before := Vector2(boat.along, boat.side)
	boat.at += boat.go * delta
	if boat.line == 0 and course.in_current(boat.along) and boat.wet:
		boat.at += line.way_at(boat.along) * current_speed * delta
	_find(boat)
	_rise_and_fall(boat, before, delta)
	_banks(boat, delta)
	_things_in_the_way(boat)
	_through_rings(boat, before.x)


## Where it is on its line now.
func _find(boat: Boat, reach: int = 8) -> void:
	var line: TideCourse.Line = course.line_of(boat.line)
	var found: Vector2 = line.find(boat.at, boat.along, reach)
	if boat.line == 0:
		boat.progress += found.x - boat.along
	else:
		boat.progress = floorf((boat.progress - line.from + 20.0) / length) * length + course.on_main(boat.line, found.x)
	boat.along = found.x
	boat.side = found.y


## Off the short cut and onto the course again.
func _to_main(boat: Boat) -> void:
	var line: TideCourse.Line = course.line_of(boat.line)
	var lap: float = floorf((boat.progress - line.from + 20.0) / length) * length
	boat.along = lap + course.on_main(boat.line, boat.along)
	boat.line = 0
	boat.progress = boat.along
	_find(boat, 50)


func _rise_and_fall(boat: Boat, before: Vector2, delta: float) -> void:
	var water: float = water_at(boat.line, boat.along, boat.at)
	var rising: float = clampf((water - boat.water) / delta, -6.0, 6.0) if absf(water - boat.water) < 0.6 else 0.0
	boat.water = water
	var ramp: Vector3 = _ramp_under(boat)
	boat.on_ramp = -1
	# Off the end of a ramp, or over the edge of the waterfall.
	if boat.line == 0:
		var next: int = course.ramp_near(before.x, 1.0)
		if next >= 0:
			var lip: Dictionary = course.ramps[next]
			var to_lip: float = fposmod((lip["lip"] as float) - before.x, length)
			if to_lip < boat.along - before.x and absf(boat.side - (lip["side"] as float)) < (lip["half"] as float) + 0.35:
				_take_off(boat, next)
				ramp.x = -1.0
	if ramp.x >= 0.0 and ramp.y - boat.high > 0.75:  # against the side of it
		var out: float = signf(boat.side - (course.ramps[int(ramp.x)]["side"] as float))
		var way: Vector2 = course.main.way_at(boat.along)
		boat.at += Vector2(-way.y, way.x) * out * 0.3
		_bounce(boat, Vector2(-way.y, way.x) * -out, 0.4)
		ramp.x = -1.0
	if ramp.x >= 0.0 and boat.high <= ramp.y + 0.12:
		boat.on_ramp = int(ramp.x)
		boat.high = ramp.y
		boat.climb = ramp.z * maxf(boat.go.dot(course.main.way_at(boat.along)), 0.0)
		boat.wet = true
		return
	boat.climb -= gravity * (0.80 if boat.flying > 0.0 else 1.0) * delta
	var deep: float = water - boat.high
	if deep > 0.0:
		boat.climb += deep * 130.0 * delta
		boat.climb += (rising - boat.climb) * (1.0 - exp(-13.0 * delta))
	boat.high = maxf(boat.high + boat.climb * delta, water - 0.6)
	var was_wet: bool = boat.wet
	boat.wet = boat.high < water + 0.28
	if boat.wet and not was_wet:  # splash down: a good flight lands fast
		boat.push = maxf(boat.push, boat.flying * landing_seconds)
		boat.flying = 0.0
	if boat.wet and boat.leap > 0.0 and course.ramp_near(boat.along, 13.0) < 0:
		boat.leap = 0.0
	# On a short cut: too short a jump, or at the end of it.
	if boat.line > 0:
		var line: TideCourse.Line = course.line_of(boat.line)
		if boat.along < line.shelf.x and boat.wet:
			_to_main(boat)
		elif before.x < line.shelf.x and boat.along >= line.shelf.x and boat.high < line.shelf.z - 0.5:
			boat.at -= boat.go * delta * 2.0
			_bounce(boat, line.way_at(boat.along), 0.3)
			_to_main(boat)
		elif boat.along > line.length - 1.0:
			_to_main(boat)


## The dash, timed on a ramp, is the whole trick of this game.
func _take_off(boat: Boat, number: int) -> void:
	var ramp: Dictionary = course.ramps[number]
	if boat.high > course.main.level_at(ramp["lip"] as float) + (ramp["high"] as float) + 0.8:
		return  # flying over it
	boat.climb = clampf(boat.climb, 0.0, ramp_most) + ramp_kick + leap_kick * boat.leap
	boat.high = maxf(boat.high, course.main.level_at(ramp["lip"] as float) + (ramp["high"] as float))
	boat.wet = false
	boat.flying = boat.leap
	if boat.leap > 0.0 and (ramp["cut"] as int) >= 0:
		_to_cut(boat, (ramp["cut"] as int) + 1)
	boat.leap = 0.0


func _to_cut(boat: Boat, number: int) -> void:
	var cut: TideCourse.Line = course.line_of(number)
	boat.line = number
	boat.along = cut.find(boat.at, cut.length / 2.0, cut.spots.size()).x
	_find(boat)


## Dash. On a ramp, or just before one, it says how well it was timed: 1 is perfect, 0 an ordinary dash. Below 0: not yet.
func _dash(boat: Boat) -> float:
	if boat.dash_wait > 0.0 or boat.lost > 0.0 or boat.finish >= 0.0:
		return -1.0
	return _dash_with(boat, _timing_of(boat))


func _timing_of(boat: Boat) -> float:
	if boat.line > 0:
		return 0.0
	var number: int = course.ramp_near(boat.along, 12.0)
	if number >= 0:
		var ramp: Dictionary = course.ramps[number]
		var back: float = fposmod((ramp["lip"] as float) - boat.along, length)
		if back <= (ramp["long"] as float) + 0.5 and absf(boat.side - (ramp["side"] as float)) < (ramp["half"] as float) + 0.35:
			return 1.0 if back <= perfect_metres else good_leap
	return 0.0


## `timed`: as the player's own screen saw it. The host's boat can be a little before or behind that place.
func _dash_with(boat: Boat, timed: float) -> float:
	boat.dash = dash_seconds
	boat.dash_wait = dash_every
	if timed > 0.0:
		var passed: int = course.ramp_near(boat.along - 9.0, 9.0)
		if boat.line == 0 and not boat.wet and passed >= 0 and boat.flying <= 0.0:  # it is over the edge already
			boat.climb += leap_kick * timed
			boat.flying = timed
			if (course.ramps[passed]["cut"] as int) >= 0:
				_to_cut(boat, (course.ramps[passed]["cut"] as int) + 1)
		elif course.ramp_near(boat.along, 14.0) >= 0:
			boat.leap = timed
	return timed


## Off a wall: `into` points into it.
func _bounce(boat: Boat, into: Vector2, back: float) -> void:
	var hard: float = boat.go.dot(into)
	if hard <= 0.0:
		return
	boat.go -= into * (hard + maxf(hard * back, 1.2))
	boat.go *= clampf(1.0 - hard * 0.012, 0.8, 1.0)
	if hard > 2.2:
		boat.bumps = (boat.bumps + 1) & 7


## The ropes along the course hold whoever is on the water; whoever flies may fly over them, but comes back.
func _banks(boat: Boat, delta: float) -> void:
	var line: TideCourse.Line = course.line_of(boat.line)
	var solid: bool = boat.line > 0 or course.in_walls(boat.along)
	var limit: float = line.half_at(boat.along) - BODY
	var over: float = absf(boat.side) - limit
	if over <= 0.0 or (not boat.wet and not solid and over < 14.0):
		return
	if over > 3.6 and not solid:
		boat.lost = 0.01
		return
	var way: Vector2 = line.way_at(boat.along)
	var out: Vector2 = Vector2(-way.y, way.x) * signf(boat.side)
	boat.at -= out * (over if solid or over < 0.8 else minf(over, 9.0 * delta))
	_bounce(boat, out, 0.35)
	var nose := Vector2.from_angle(boat.yaw)
	if nose.dot(out) > 0.1:  # and the nose turns along
		boat.yaw = wrapf(boat.yaw + nose.angle_to(way) * (1.0 - exp(-5.0 * delta)), -PI, PI)
	_find(boat)


func _things_in_the_way(boat: Boat) -> void:
	if boat.line > 0 or boat.safe > 0.0:
		return
	for thing: Dictionary in _things:
		var off: Vector2 = boat.at - (thing["at"] as Vector2)
		var near: float = (thing["round"] as float) + BODY
		if off.length_squared() < near * near and boat.high < boat.water + (thing["top"] as float):
			var out: Vector2 = off.normalized()
			boat.at = (thing["at"] as Vector2) + out * near
			_bounce(boat, -out, 0.45)
			_find(boat)


func _through_rings(boat: Boat, before: float) -> void:
	if boat.finish >= 0.0 or boat.along <= before:
		return
	if boat.line == 0:
		for ring: Vector4 in course.plan["rings"] as Array:
			var to_ring: float = fposmod(ring.x - before, length)
			if to_ring <= boat.along - before and boat.progress > 0.0:
				_try_ring(boat, ring.y, course.main.level_at(ring.x) + ring.z, ring.w)
	else:
		for ring: Vector4 in course.plan["cut_rings"] as Array:
			if int(ring.x) == boat.line - 1 and before < ring.y and boat.along >= ring.y:
				_try_ring(boat, ring.z, ring.w, 1.9)


func _try_ring(boat: Boat, side: float, high: float, size: float) -> void:
	if absf(boat.side - side) < size + 0.35 and absf(boat.high + 0.8 - high) < size + 0.5:
		boat.push = maxf(boat.push, ring_seconds)
		if is_authority():
			boat.rings += 1


## Into the water beyond the ropes: a moment later you are on the course again.
func _put_back(boat: Boat) -> void:
	put_on(boat, boat.progress, 0.0, top_speed * 0.55)
	boat.high += 0.6
	boat.safe = 1.4


## Puts a boat somewhere on the course (`progress`: metres since the start), going along it this fast.
func put_on(boat: Boat, progress: float, side: float, fast: float) -> void:
	boat.line = 0
	boat.progress = progress
	boat.along = progress
	boat.side = side
	boat.at = course.main.point_at(progress, side)
	boat.yaw = course.main.way_at(progress).angle()
	boat.turn = 0.0
	boat.go = Vector2.from_angle(boat.yaw) * fast
	boat.water = water_at(0, progress, boat.at)
	boat.high = boat.water
	boat.climb = 0.0
	boat.wet = true
	boat.on_ramp = -1
	for clock: String in ["dash", "dash_wait", "push", "leap", "flying", "lost", "safe", "shove_wait"]:
		boat.set(clock, 0.0)


# ---- Rules (host) ----------------------------------------------------------------------------

func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var slot: int = slot_of(seat)
		var row: int = slot / 4
		var in_row: int = mini(crowd - row * 4, 4)
		var boat := Boat.new()
		boat.progress = -4.0 - 4.4 * float(row)
		boat.along = boat.progress
		boat.side = (float(slot % 4) - float(in_row - 1) / 2.0) * 2.9
		boat.at = course.main.point_at(boat.along, boat.side)
		boat.yaw = course.main.way_at(boat.along).angle()
		boat.water = water_at(0, boat.along, boat.at)
		boat.high = boat.water
		boats[seat] = boat
		alien.steered = true
		alien.led = true
		alien.respawn_on_fall = false
		alien.riding = true
		alien.pressed.connect(_on_pressed)
		alien.answered.connect(_on_answer)
		_make_boat(alien, boat)
	_place_everything()


func _on_pressed(alien: Alien, action: String) -> void:
	var boat: Boat = boats.get(alien.player_index)
	if boat == null or not is_authority() or phase != Phase.PLAYING or boat.finish >= 0.0:
		return
	if action == "lunge" and alien.peer_id <= 1:  # a friend's dash comes with its timing (_on_answer)
		_cheer(alien, _dash(boat))
	elif action == "shove":
		_shove(alien, boat)


## A friend dashed. How well it was timed was measured on their own screen, so a slow connection never spoils a jump.
func _on_answer(alien: Alien, value: float) -> void:
	var boat: Boat = boats.get(alien.player_index)
	if boat != null and is_authority() and phase == Phase.PLAYING and boat.finish < 0.0 and boat.lost <= 0.0 and boat.dash_wait < 0.4:
		_dash_with(boat, value)


## The words for a well timed jump, only for whoever did it.
func _cheer(alien: Alien, timed: float) -> void:
	if timed <= 0.0 or not (is_me(alien) or alien == _watched() and Session.demo):
		return
	# Above the boat, never over it: this is the moment you steer.
	var boat: Boat = boats[alien.player_index]
	Fx.popup(boat.pivot, Vector3(0.0, 3.2, 0.0), "PERFECT!" if timed >= 1.0 else "GOOD!", Brand.GO if timed >= 1.0 else Color.WHITE)
	Sfx.play("score", -3.0, 1.35 if timed >= 1.0 else 1.1)
	alien.rumble(0.6, 0.4, 0.2)


## Bumps whoever is next to you aside.
func _shove(alien: Alien, boat: Boat) -> void:
	if boat.shove_wait > 0.0 or boat.lost > 0.0:
		return
	boat.shove_wait = shove_every
	alien.rig.play_shove()
	for seat: int in boats:
		var other: Boat = boats[seat]
		if other == boat or other.lost > 0.0 or other.safe > 0.0 or Teams.together(alien.player_index, seat):
			continue
		var gap: Vector2 = other.at - boat.at
		if gap.length() < shove_reach and absf(other.high - boat.high) < 1.5:
			var way: Vector2 = gap.normalized()
			var nose: Vector2 = course.line_of(boat.line).way_at(boat.along)
			var aside := Vector2(-nose.y, nose.x)
			aside *= signf(aside.dot(way) + 0.001)
			other.go += (aside * 0.85 + way * 0.25) * shove_power
			boat.go -= aside * shove_power * 0.25
			other.bumps = (other.bumps + 1) & 7
			var hit: Alien = alien_of(seat)
			if hit != null:
				hit.rumble(0.7, 0.5, 0.2)


func tick_host(delta: float) -> void:
	elapsed += delta
	if _last_call >= 0.0:
		_last_call = maxf(_last_call - delta, 0.0)
	for seat: int in boats.keys():
		var alien: Alien = alien_of(seat)
		if alien == null:
			boats.erase(seat)
			continue
		var boat: Boat = boats[seat]
		boat.stick = alien.stick() if boat.finish < 0.0 else _auto_stick(boat, 0.0)
		_steer(boat, delta)
		if boat.finish < 0.0 and boat.progress >= length * LAPS:
			boat.finish = elapsed
			if _last_call < 0.0:
				_last_call = last_call_seconds
	_meet_each_other()
	_find_drafts()
	for row: Array in Minigame.rank(scores()):
		boats[row[0] as int].place = row[2]


## Two boats never lie in the same water.
func _meet_each_other() -> void:
	var list: Array = boats.values()
	for one: int in list.size():
		for two: int in range(one + 1, list.size()):
			var a: Boat = list[one]
			var b: Boat = list[two]
			var gap: Vector2 = a.at - b.at
			if gap.length_squared() > 4.0 or absf(a.high - b.high) > 1.1 or a.lost > 0.0 or b.lost > 0.0:
				continue
			# Longer than wide: next to each other they may be closer.
			var nose := Vector2.from_angle(a.yaw)
			var near := Vector2(gap.dot(nose) / 1.95, gap.dot(Vector2(-nose.y, nose.x)) / 1.45)
			if near.length() >= 1.0:
				continue
			var out: Vector2 = gap.normalized() if gap.length() > 0.05 else Vector2(-nose.y, nose.x)
			var push: float = (1.0 - near.length()) * 0.5
			a.at += out * push * 0.5
			b.at -= out * push * 0.5
			var closing: float = (b.go - a.go).dot(out)
			if closing > 0.0:
				a.go += out * closing * 0.6
				b.go -= out * closing * 0.6
				if closing > 3.0:
					a.bumps = (a.bumps + 1) & 7


func _find_drafts() -> void:
	for seat: int in boats:
		var boat: Boat = boats[seat]
		boat.draft = false
		for other_seat: int in boats:
			var other: Boat = boats[other_seat]
			var ahead: float = other.progress - boat.progress
			if other != boat and other.line == boat.line and ahead > 1.5 and ahead < wake_metres and absf(other.side - boat.side) < 1.3 and boat.wet:
				boat.draft = true


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in boats:
		var boat: Boat = boats[seat]
		result[seat] = 5000.0 - boat.finish if boat.finish >= 0.0 else boat.progress
	return result


func is_over() -> bool:
	if _last_call < 0.0:
		return false
	return _last_call <= 0.0 or boats.values().all(func(boat: Boat) -> bool: return boat.finish >= 0.0)


# ---- Online ------------------------------------------------------------------------------------

const STRIDE: int = 27


## 27 bytes for a boat.
func collect_state() -> Dictionary:
	var bytes := PackedByteArray()
	bytes.resize(boats.size() * STRIDE)
	var at: int = 0
	for seat: int in boats:
		var boat: Boat = boats[seat]
		bytes.encode_u8(at, seat)
		bytes.encode_u8(at + 1, int(boat.dash > 0.0) | int(boat.push > 0.0) << 1 | int(boat.draft) << 2 | int(boat.lost > 0.0) << 3 | int(boat.safe > 0.0) << 4 | mini(boat.line, 7) << 5)
		bytes.encode_u8(at + 2, boat.place & 15 | boat.bumps << 4)
		bytes.encode_u8(at + 3, mini(boat.rings, 255))
		bytes.encode_u8(at + 4, clampi(roundi(boat.dash_wait * 20.0), 0, 255))
		bytes.encode_s8(at + 5, clampi(roundi(boat.stick.x * 100.0), -100, 100))
		bytes.encode_s8(at + 6, clampi(roundi(boat.stick.y * 100.0), -100, 100))
		bytes.encode_s8(at + 7, clampi(roundi(boat.turn * 30.0), -127, 127))
		bytes.encode_u8(at + 8, clampi(roundi(maxf(boat.flying, boat.leap) * 100.0), 0, 100))
		for pair: Array in [[9, boat.at.x * 200.0], [11, boat.at.y * 200.0], [13, boat.high * 500.0], [15, boat.go.x * 500.0], [17, boat.go.y * 500.0], [19, boat.climb * 500.0],
				[21, boat.yaw / PI * 32000.0]]:
			bytes.encode_s16(at + (pair[0] as int), clampi(roundi(pair[1] as float), -32767, 32767))
		bytes.encode_u16(at + 23, clampi(roundi((boat.progress + 50.0) * 20.0), 0, 65535))
		bytes.encode_u16(at + 25, clampi(roundi((boat.finish + 1.0) * 100.0), 0, 65535))
		at += STRIDE
	return {"b": bytes, "e": elapsed, "w": Vector2(tide, swell), "lc": _last_call}


func _trip() -> float:
	return minf(float(Net.stats.trip_ms()) / 1000.0, 0.4)


func apply_state(game_state: Dictionary) -> void:
	elapsed = game_state.get("e", elapsed) as float
	_last_call = game_state.get("lc", _last_call) as float
	var waves: Vector2 = game_state.get("w", Vector2(tide, swell))
	# Our waves run one trip ahead, like the boats on them.
	var off: float = waves.x + _trip() - tide
	tide += off if absf(off) > 0.8 else off * 0.06
	swell = waves.y
	var bytes: PackedByteArray = game_state.get("b", PackedByteArray())
	var known: Array[int] = []
	for at: int in range(0, bytes.size() - STRIDE + 1, STRIDE):
		var seat: int = bytes.decode_u8(at)
		var boat: Boat = boats.get(seat)
		if boat == null:
			continue
		known.append(seat)
		var mine: bool = alien_of(seat) == my_alien()
		var flags: int = bytes.decode_u8(at + 1)
		boat.draft = flags & 4 != 0
		boat.place = bytes.decode_u8(at + 2) & 15
		boat.bumps = bytes.decode_u8(at + 2) >> 4
		boat.rings = bytes.decode_u8(at + 3)
		boat.finish = float(bytes.decode_u16(at + 25)) / 100.0 - 1.0
		# What we pressed ourselves the host hears later.
		if not mine or Time.get_ticks_msec() - boat.pressed_at > Net.stats.trip_ms() + 250:
			boat.dash_wait = float(bytes.decode_u8(at + 4)) / 20.0
			boat.dash = maxf(boat.dash, 0.1) if flags & 1 else 0.0
		if not mine:
			boat.stick = Vector2(float(bytes.decode_s8(at + 5)), float(bytes.decode_s8(at + 6))) / 100.0
			boat.turn = lerpf(boat.turn, float(bytes.decode_s8(at + 7)) / 30.0, 0.4)
			if boat.wet and boat.leap <= 0.0:
				boat.leap = float(bytes.decode_u8(at + 8)) / 100.0
			boat.push = maxf(boat.push, 0.1) if flags & 2 else boat.push
		var place := Vector3(float(bytes.decode_s16(at + 9)) / 200.0, float(bytes.decode_s16(at + 13)) / 500.0, float(bytes.decode_s16(at + 11)) / 200.0)
		var go := Vector2(float(bytes.decode_s16(at + 15)), float(bytes.decode_s16(at + 17))) / 500.0
		_hear(boat, mine, place, go, float(bytes.decode_s16(at + 19)) / 500.0, float(bytes.decode_s16(at + 21)) / 32000.0 * PI, flags >> 5,
				float(bytes.decode_u16(at + 23)) / 20.0 - 50.0, flags & 8 != 0)
	if not bytes.is_empty():
		for seat: int in boats.keys():
			if not known.has(seat):
				boats.erase(seat)


## The host said where a boat was one trip ago. We compare that with where we had it then, and put a part of the difference right.
func _hear(boat: Boat, mine: bool, place: Vector3, go: Vector2, climb: float, yaw: float, line: int, progress: float, lost: bool) -> void:
	var then: float = float(Time.get_ticks_msec() - Net.stats.trip_ms())
	while boat.past.size() > 2 and boat.past[1].w <= then:
		boat.past.pop_front()
		boat.past_go.pop_front()
	var known: bool = not boat.past.is_empty() and boat.past[0].w <= then + 40.0 and phase == Phase.PLAYING
	var share: float = 0.12 if mine else 0.25
	if known:
		var was: Vector4 = boat.past[0]
		var was_go: Vector4 = boat.past_go[0]
		if boat.past.size() > 1:
			var part: float = clampf((then - was.w) / maxf(boat.past[1].w - was.w, 1.0), 0.0, 1.0)
			was = was.lerp(boat.past[1], part)
			was_go = Vector4(lerpf(was_go.x, boat.past_go[1].x, part), lerpf(was_go.y, boat.past_go[1].y, part), lerp_angle(was_go.z, boat.past_go[1].z, part), was_go.w)
		var off: Vector3 = place - Vector3(was.x, was.y, was.z)
		boat.astray = boat.astray + STATE_INTERVAL if int(was_go.w) != line or off.length() > 3.0 else 0.0
		if off.length() < 7.0 and boat.astray < 0.35 and lost == (boat.lost > 0.0):
			var fine: float = 0.04 + 0.01 * go.length()  # no trip takes exactly as long as the last one
			var fix: Vector3 = off * (maxf(off.length() - fine, 0.0) / maxf(off.length(), 0.001) * share)
			fix.y *= 0.5
			var faster: Vector2 = (go - Vector2(was_go.x, was_go.y)) * share
			var turned: float = angle_difference(was_go.z, yaw) * share
			boat.at += Vector2(fix.x, fix.z)
			boat.high += fix.y
			boat.go += faster
			boat.yaw = wrapf(boat.yaw + turned, -PI, PI)
			for index: int in boat.past.size():
				boat.past[index] += Vector4(fix.x, fix.y, fix.z, 0.0)
				boat.past_go[index] += Vector4(faster.x, faster.y, turned, 0.0)
			return
	# Somewhere else altogether (put back on the course, or a long silence): go there, and on by one trip.
	var away: bool = boat.at.distance_to(Vector2(place.x, place.z)) > 0.02 or absf(boat.high - place.y) > 0.02
	if not known and not away and phase != Phase.PLAYING:
		return
	boat.at = Vector2(place.x, place.z)
	boat.high = place.y
	boat.go = go
	boat.climb = climb
	boat.yaw = yaw
	boat.line = mini(line, course.cuts.size())
	boat.progress = progress
	boat.along = progress if line == 0 else course.line_of(boat.line).find(boat.at, course.line_of(boat.line).length / 2.0, 400).x
	boat.astray = 0.0
	boat.lost = 0.01 if lost else 0.0
	_find(boat)
	boat.water = water_at(boat.line, boat.along, boat.at)
	boat.wet = boat.high < boat.water + 0.28
	boat.past.clear()
	boat.past_go.clear()
	if phase == Phase.PLAYING and not lost:
		for step: int in roundi(_trip() * 60.0):
			_steer(boat, 1.0 / 60.0)


func _remember(boat: Boat) -> void:
	boat.past.append(Vector4(boat.at.x, boat.high, boat.at.y, float(Time.get_ticks_msec())))
	boat.past_go.append(Vector4(boat.go.x, boat.go.y, boat.yaw, float(boat.line)))
	if boat.past.size() > 60:
		boat.past.pop_front()
		boat.past_go.pop_front()


## How far the fastest boat is drawn past the place the host told us, in metres (tests).
func drawn_ahead() -> float:
	var fastest: float = 0.0
	for seat: int in boats:
		fastest = maxf(fastest, boats[seat].go.length())
	return fastest * _trip()


## Our own dash, right away and with our own timing.
func _press_here() -> void:
	var alien: Alien = my_alien()
	var boat: Boat = boats.get(alien.player_index) if alien != null else null
	if boat == null or not PlayerInput.can_press() or not Input.is_action_just_pressed(PlayerInput.action_name(0, "lunge")):
		return
	var timed: float = _dash(boat)
	if timed >= 0.0:
		boat.pressed_at = Time.get_ticks_msec()
		net_world.send_answer(timed)
		_cheer(alien, timed)


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_inside_tree() or course == null:
		return
	tide += delta
	var lap: int = clampi(floori(_first_progress() / length), 0, LAPS - 1) if not boats.is_empty() else 0
	if is_authority():
		swell = move_toward(swell, swell_by_lap[lap], 0.04 * delta)
	if phase != Phase.PLAYING and phase != Phase.FINISHED:
		for seat: int in boats:  # waiting for GO on the waves
			var boat: Boat = boats[seat]
			boat.water = water_at(boat.line, boat.along, boat.at)
			boat.high = boat.water
	elif not is_authority() or phase == Phase.FINISHED:
		if not is_authority() and phase == Phase.PLAYING:
			elapsed += delta
			_press_here()
		for seat: int in boats:
			var boat: Boat = boats[seat]
			if boat.finish >= 0.0 or phase == Phase.FINISHED:
				boat.stick = _auto_stick(boat, 0.0)
			elif alien_of(seat) == my_alien():
				boat.stick = net_world.my_move()
			_steer(boat, delta)
			_remember(boat)
	_place_everything()


func _place_everything() -> void:
	for seat: int in boats:
		var alien: Alien = alien_of(seat)
		if alien == null:
			continue
		var boat: Boat = boats[seat]
		var from: Vector3 = alien.global_position
		alien.global_position = Vector3(boat.at.x, boat.high, boat.at.y)
		if from.distance_to(alien.global_position) > 4.0:
			alien.reset_physics_interpolation()
		var nose := Vector2.from_angle(boat.yaw)
		alien.set_facing(Vector3(nose.x, 0.0, nose.y))


# ---- Computer player -----------------------------------------------------------------------------

## The good way round: through the low rings and over the ramps.
func _draw_guide() -> void:
	for ring: Vector4 in course.plan["rings"] as Array:
		_good_way.append(Vector2(ring.x, ring.y))
	for ramp: Dictionary in course.ramps:
		if (ramp["high"] as float) > 0.0:
			_good_way.append(Vector2((ramp["lip"] as float) - 8.0, ramp["side"] as float))
			_good_way.append(Vector2(ramp["lip"] as float, ramp["side"] as float))
	_good_way.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)


func guide_at(along: float) -> float:
	var here: float = fposmod(along, length)
	var count: int = _good_way.size()
	for index: int in count + 1:
		var to: Vector2 = _good_way[index % count] + Vector2(length if index == count else 0.0, 0.0)
		if here <= to.x:
			var from: Vector2 = _good_way[index - 1] if index > 0 else _good_way[count - 1] - Vector2(length, 0.0)
			return lerpf(from.y, to.y, smoothstep(0.0, 1.0, (here - from.x) / maxf(to.x - from.x, 0.01)))
	return 0.0


func _auto_stick(boat: Boat, miss: float, side: float = INF) -> Vector2:
	var line: TideCourse.Line = course.line_of(boat.line)
	var ahead: float = 4.0 + 0.42 * boat.go.length()
	var goal: float = side if side < INF else (guide_at(boat.along + ahead) + miss if boat.line == 0 else 0.0)
	if boat.line == 0:
		for thing: Dictionary in _things:  # round whatever is in the way
			var to_it: float = fposmod((thing["along"] as float) - boat.along, length)
			var room: float = (thing["round"] as float) + BODY + 0.7
			if to_it < 20.0 and absf(goal - (thing["side"] as float)) < room:
				goal = (thing["side"] as float) + room * (signf(goal - (thing["side"] as float)) if absf(goal - (thing["side"] as float)) > 0.2 else -signf((thing["side"] as float) + 0.01))
	var half: float = line.half_at(boat.along + ahead) - 1.3
	var way: Vector2 = line.point_at(boat.along + ahead, clampf(goal, -half, half)) - boat.at
	return Vector2(clampf(Vector2.from_angle(boat.yaw).angle_to(way) * 2.4, -1.0, 1.0), 0.0)


func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	var boat: Boat = boats.get(alien.player_index)
	if phase != Phase.PLAYING or boat == null:
		return
	boat.miss_left -= delta
	if boat.miss_left <= 0.0:
		boat.miss_left = randf_range(0.8, 2.2)
		var wide: float = bot.by_level(2.6, 1.5, 0.7)
		boat.miss = randf_range(-wide, wide)
	var side: float = INF
	var next: int = course.ramp_near(boat.along, 34.0) if boat.line == 0 else -1
	if next >= 0:
		var ramp: Dictionary = course.ramps[next]
		var back: float = fposmod((ramp["lip"] as float) - boat.along, length)
		if boat.aim_for != next:  # what it means to do here, and how exactly
			boat.aim_for = next
			boat.aim = maxf(perfect_metres * 0.5 + randfn(0.0, bot.by_level(3.6, 2.2, 1.1)), 0.4)
			if randf() < bot.by_level(0.45, 0.15, 0.03):
				boat.aim = -1.0  # forgets it
			boat.wants_cut = randf() < bot.by_level(0.15, 0.5, 0.85) and boat.dash_wait < 1.0
		if (ramp["cut"] as int) >= 0:
			side = (ramp["side"] as float) + clampf(boat.miss, -0.8, 0.8) if boat.wants_cut else -2.6
		elif (ramp["high"] as float) > 0.0:
			side = (ramp["side"] as float) + clampf(boat.miss, -1.2, 1.2)
		if back < boat.aim and boat.aim > 0.0 and absf(boat.side - (ramp["side"] as float)) < (ramp["half"] as float):
			boat.aim = -1.0
			bot.press("lunge", 0.2)
	else:
		boat.aim_for = -1
		# Nothing to jump off for a while: dash along the straight.
		var clear: float = dash_every * boat.go.length() + 10.0
		if boat.line == 0 and course.ramp_near(boat.along, clear) < 0 and absf(course.main.bend_at(boat.along + 9.0)) < 0.045 and elapsed > 1.0 and boat.dash_wait <= 0.0:
			bot.press("lunge", bot.by_level(4.0, 1.5, 0.3))
	bot.steer(_auto_stick(boat, boat.miss, side) + Vector2(0.0, bot.by_level(0.26, 0.10, 0.0)))  # the easy ones hold back a little
	for seat: int in boats:
		var other: Boat = boats[seat]
		if other != boat and not Teams.together(alien.player_index, seat) and other.at.distance_to(boat.at) < shove_reach * 0.8 and absf(other.progress - boat.progress) < 1.8:
			bot.press("shove", bot.by_level(5.0, 3.0, 2.0))


# ---- The picture -----------------------------------------------------------------------------------

func build_world() -> void:
	course = TideCourse.new()
	length = course.length
	_draw_guide()
	world = TideWorld.new(course, ROOM, TUB_AT, TUB_HALF, perfect_metres)
	add_child(world)
	world.build()
	_things = world.things
	swell = swell_by_lap.x
	for node: Node in world.find_children("*", "MeshInstance3D", true, false):
		var paint := (node as MeshInstance3D).material_override as ShaderMaterial
		if paint != null and paint.shader == RoomKit.WALL_SHADER:
			paint.set_shader_parameter("grown", 2.0)
			paint.set_shader_parameter("grown_at", Vector3.ZERO)
	if Look._environment != null:
		Look._environment.fog_depth_begin = 55.0
		Look._environment.fog_depth_end = 260.0
	var attributes: CameraAttributesPractical = Look._camera_attributes
	if attributes != null:
		attributes.dof_blur_far_distance = 170.0
		attributes.dof_blur_far_transition = 60.0
		attributes.dof_blur_near_distance = 0.4
		attributes.dof_blur_near_transition = 0.3
	_wide.x = camera_wide
	_build_meter()


func _make_boat(alien: Alien, boat: Boat) -> void:
	var slot: int = slot_of(alien.player_index)
	var color: Color = seat_color(alien.player_index)
	var craft: TideKit.Craft = (slot % 4) as TideKit.Craft
	boat.pivot = Node3D.new()
	alien.picture().add_child(boat.pivot)
	boat.craft = TideKit.boat(craft, color)
	boat.pivot.add_child(boat.craft)
	boat.wheels = boat.craft.get_node_or_null("Wheels")
	alien.rig.reparent(boat.pivot, false)
	alien.rig.position = Vector3(0.0, TideKit.SEATS[craft].x, TideKit.SEATS[craft].y)
	boat.wake = ShaderMaterial.new()
	boat.wake.shader = TideKit.WAKE
	boat.wake.render_priority = 1
	_boat_waters.append(boat.wake)
	boat.wake_node = TideKit.show_mesh(self, TideKit.wake_mesh(), boat.wake, false)
	boat.wake_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	boat.wake_node.custom_aabb = AABB(Vector3(-ROOM.x, -2.0, -ROOM.y), Vector3(ROOM.x * 2.0, 12.0, ROOM.y * 2.0))
	boat.trail_spots.resize(TideKit.WAKE_ROWS)
	boat.trail_spots.fill(Vector4(boat.at.x, 0.0, boat.at.y, 0.0))
	boat.spray = Fx.trail(Color(1.0, 1.0, 1.0, 0.85))
	boat.spray.amount = 10 if Look.simple else 18
	boat.spray.lifetime = 0.5
	var process := boat.spray.process_material as ParticleProcessMaterial
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(0.5, 0.05, 0.3)
	process.initial_velocity_min = 1.6
	process.initial_velocity_max = 3.6
	process.spread = 38.0
	process.gravity = Vector3(0.0, -11.0, 0.0)
	boat.spray.position = Vector3(0.0, 0.1, 1.6)
	boat.pivot.add_child(boat.spray)


func _build_meter() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_meter = Control.new()
	_meter.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT if Touch.on else Control.PRESET_BOTTOM_RIGHT)
	_meter.offset_left = -290.0
	_meter.offset_right = -22.0
	_meter.offset_top = 96.0 if Touch.on else -196.0
	_meter.offset_bottom = 180.0 if Touch.on else -112.0
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.draw.connect(_draw_meter)
	layer.add_child(_meter)
	Phone.keep_clear(_meter)


## Rings and what they give, and under it the dash filling up again.
func _draw_meter() -> void:
	var boat: Boat = _own_boat()
	if boat == null:
		return
	var font: Font = load(FONT)
	var back := StyleBoxFlat.new()
	back.bg_color = Brand.PLATE
	back.set_corner_radius_all(16)
	_meter.draw_style_box(back, Rect2(Vector2.ZERO, _meter.size))
	if _meter_joy > 0.0:
		var rise := Vector2(150.0, -10.0 - 26.0 * (1.0 - _meter_joy))
		_meter.draw_string_outline(font, rise, "+%d%%" % roundi(ring_bonus * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 28, 8, Color(Brand.OUTLINE, _meter_joy))
		_meter.draw_string(font, rise, "+%d%%" % roundi(ring_bonus * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 28, Color(Brand.TITLE, _meter_joy))
	_meter.draw_arc(Vector2(28.0, 27.0), 12.0 + 3.0 * _meter_joy, 0.0, TAU, 28, Brand.PINK, 7.0, true)
	_meter.draw_string(font, Vector2(50.0, 36.0), "%d" % boat.rings, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 27, Brand.TEXT)
	var gain: float = _bonus(boat) - 1.0
	_meter.draw_string(font, Vector2(94.0, 35.0), "+%d%% speed%s" % [roundi(gain * 100.0), "  MAX" if gain >= ring_bonus_most - 0.0001 else ""], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 21, Brand.TITLE)
	var charged: float = 1.0 - clampf(boat.dash_wait / dash_every, 0.0, 1.0)
	_meter.draw_string(font, Vector2(16.0, 70.0), "DASH", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Brand.TEXT if charged >= 1.0 else Brand.SOFT)
	var bar := StyleBoxFlat.new()
	bar.set_corner_radius_all(6)
	bar.bg_color = Color(1.0, 1.0, 1.0, 0.18)
	_meter.draw_style_box(bar, Rect2(76.0, 57.0, _meter.size.x - 94.0, 12.0))
	if charged > 0.05:
		var full: StyleBoxFlat = bar.duplicate()
		full.bg_color = Brand.GOLD if charged >= 1.0 else Brand.BLUE.darkened(0.25)
		_meter.draw_style_box(full, Rect2(76.0, 57.0, (_meter.size.x - 94.0) * charged, 12.0))


func _own_boat() -> Boat:
	var mine: Alien = _watched()
	return boats.get(mine.player_index) if mine != null else null


## Whose wake the camera follows: ours, or in a film or a game of CPUs the first one's.
func _watched() -> Alien:
	if star >= 0 and boats.has(star):
		return alien_of(star)
	var mine: Alien = my_alien()
	if mine != null and boats.has(mine.player_index) and not Session.demo:
		return mine
	for seat: int in boats:
		if boats[seat].place == 1 and alien_of(seat) != null:
			return alien_of(seat)
	return null


func _process(delta: float) -> void:
	if world == null:
		return
	var late: float = (1.0 - Engine.get_physics_interpolation_fraction()) * get_physics_process_delta_time()
	var clock: float = tide - late
	world.move(clock, swell)
	for paint: ShaderMaterial in _boat_waters:
		paint.set_shader_parameter("clock", clock)
		paint.set_shader_parameter("swell", swell)
	for seat: int in boats:
		var alien: Alien = alien_of(seat)
		if alien != null:
			_draw_boat(alien, boats[seat], delta)
	var own: Boat = _own_boat()
	if own != null:
		world.draw_hoops(clock, swell, own.line, own.along, delta)
	_move_camera(delta, late)
	_word_left -= delta
	if _word_left <= 0.0:
		_word = ""
	_meter.visible = phase == Phase.PLAYING
	_meter_joy = maxf(_meter_joy - 1.4 * delta, 0.0)
	_meter.queue_redraw()


func _draw_boat(alien: Alien, boat: Boat, delta: float) -> void:
	var mine: bool = alien == _watched()
	var at: Vector3 = alien.picture_position()
	var loud: float = 0.0 if mine else -13.0
	var fast: float = boat.go.length()
	_hear_boat(alien, boat, mine, at, loud)
	# How it lies: along the water, along a ramp, along its flight; into the bend; and a bob after every splash.
	var line: TideCourse.Line = course.line_of(boat.line)
	var nose := Vector2.from_angle(boat.yaw)
	var slope: Vector2 = TideCourse.wave_slope(boat.at, tide) * swell * line.calm_at(boat.along) * 1.25
	var pitch: float = clampf(boat.go.length() - 9.0, 0.0, 9.0) * 0.012
	if boat.on_ramp >= 0:
		pitch = atan(_ramp_under(boat).z)
	elif not boat.wet:
		pitch = clampf(atan2(boat.climb, maxf(fast, 6.0)) * 0.8, -0.5, 0.6)
	else:
		pitch += slope.dot(nose) + (0.10 if boat.dash > 0.0 else 0.0)
	var roll: float = -clampf(boat.turn * 0.24, -0.5, 0.5)
	if boat.wet:
		roll += slope.dot(Vector2(-nose.y, nose.x)) * -1.0
	boat.pivot.rotation = Vector3(boat.nose.wobble(pitch, 2.2, 0.55, delta), 0.0, boat.lean.wobble(roll, 2.0, 0.6, delta))
	boat.pivot.position.y = boat.bob.wobble(0.0, 2.6, 0.35, delta)
	if boat.wheels != null:
		boat.wheels.rotation.x -= fast * 1.1 * delta
	alien.rig.set_flash(0.5 if boat.safe > 0.0 and fmod(elapsed * 5.0, 1.0) < 0.5 else 0.0)
	boat.spray.emitting = boat.wet and boat.on_ramp < 0 and fast > 8.0 and phase != Phase.INTRO and phase != Phase.GUIDE
	_draw_wake(boat, at, nose, delta)
	# Its tag; and nobody right in front of the camera.
	var place: String = ORDINALS[clampi(boat.place - 1, 0, 7)]
	var text: String = ""
	if (phase == Phase.PLAYING or phase == Phase.FINISHED) and not mine:
		text = "%s  %.1f s" % [place, boat.finish] if boat.finish >= 0.0 else place
	var gap: float = _camera.global_position.distance_to(at)
	alien.nameless = mine or gap < 6.0
	alien.set_tag("" if gap < 6.0 else text, seat_color(alien.player_index).lightened(0.4), 2.5)
	var hidden: bool = false
	if not mine:
		var own: Alien = _watched()
		var to_own: Vector3 = own.picture_position() - _camera.global_position if own != null else Vector3.FORWARD
		var to_it: Vector3 = at - _camera.global_position
		hidden = gap < 4.2 or gap < to_own.length() - 1.2 and to_own.angle_to(to_it) < 0.24
	boat.pivot.visible = not hidden


## Sounds and splashes, whenever something about a boat changed.
func _hear_boat(alien: Alien, boat: Boat, mine: bool, at: Vector3, loud: float) -> void:
	if (boat.dash > 0.0) != boat.seen_dash:
		boat.seen_dash = boat.dash > 0.0
		if boat.seen_dash:
			Sfx.play("dive", -4.0 + loud, 0.8)
			Fx.burst(self, at - alien.facing() * 1.5, Color("e9fbff"), 16, 7.0, -alien.facing())
			alien.rumble(0.4, 0.2, 0.15)
	if boat.rings > boat.seen_rings:
		if mine:
			Sfx.play("score", -5.0, 1.0 + 0.02 * float(mini(boat.rings, 25)))
			_meter_joy = 1.0
			alien.rumble(0.2, 0.0, 0.08)
		Fx.burst(self, at + Vector3.UP, Color("ffc531"), 10 if mine else 5, 5.0)
	boat.seen_rings = boat.rings
	if boat.bumps != boat.seen_bumps:
		boat.seen_bumps = boat.bumps
		Sfx.play("bump", -5.0 + loud, 1.1)
		Fx.burst(self, at + Vector3(0.0, 0.4, 0.0), Color("e9fbff"), 12, 5.0)
		if mine:
			add_shake(0.3)
			alien.rumble(0.5, 0.3, 0.12)
	if boat.wet != boat.seen_wet:
		boat.seen_wet = boat.wet
		if boat.wet and boat.seen_climb < -3.5:
			var hard: float = clampf(-boat.seen_climb / 12.0, 0.3, 1.0)
			boat.bob.v -= 2.4 * hard
			boat.nose.v += 1.2 * hard
			Sfx.play("land", -4.0 + loud, 0.75)
			Sfx.play("splash", -5.0 + loud)
			Fx.burst(self, at, Color("e9fbff"), int(26.0 * hard), 8.0 * hard + 2.0)
			Fx.ring(self, Vector3(at.x, boat.water + 0.1, at.z), Color(1.0, 1.0, 1.0, 0.8), 3.4 * hard, 0.5)
			if mine:
				add_shake(0.35 * hard)
				alien.rumble(0.4 * hard, 0.6 * hard, 0.15)
		elif not boat.wet and mine and boat.climb > 3.0:
			Sfx.play("jump", -5.0, 0.8)
	boat.seen_climb = boat.climb
	var lap: int = _lap_of(boat)
	if lap > boat.seen_lap:
		boat.seen_lap = lap
		if mine and phase == Phase.PLAYING:
			_word = "LAST LAP!" if lap == LAPS else "LAP %d" % lap
			_word_left = 1.4
			Sfx.play("score", -3.0, 0.8)


func _draw_wake(boat: Boat, at: Vector3, nose: Vector2, delta: float) -> void:
	var stern := Vector2(at.x, at.z) - nose * 1.1
	var strong: float = clampf((boat.go.length() - 3.0) / 9.0, 0.0, 1.0) * (1.0 if boat.wet and boat.on_ramp < 0 and boat.lost <= 0.0 else 0.0)
	var line: TideCourse.Line = course.line_of(boat.line)
	var now := Vector4(stern.x, line.level_at(boat.along), stern.y, strong)
	boat.trail_clock += delta
	if Vector2(boat.trail_spots[1].x, boat.trail_spots[1].z).distance_to(stern) > 9.0:
		boat.trail_spots.fill(Vector4(stern.x, now.y, stern.y, 0.0))
	while boat.trail_clock >= WAKE_STEP:
		boat.trail_clock -= WAKE_STEP
		boat.trail_spots.insert(1, now)
		boat.trail_spots.resize(TideKit.WAKE_ROWS)
	boat.trail_spots[0] = now
	boat.wake.set_shader_parameter("path", boat.trail_spots)
	boat.wake.set_shader_parameter("part", boat.trail_clock / WAKE_STEP)
	boat.wake.set_shader_parameter("calm", line.calm_at(boat.along))


## Behind your own boat and a little above it: between the way the course goes and the way you slide.
func _move_camera(delta: float, late: float) -> void:
	var alien: Alien = _watched()
	if alien == null:
		return
	var boat: Boat = boats[alien.player_index]
	var line: TideCourse.Line = course.line_of(boat.line)
	var at: Vector3 = alien.picture_position()
	var along: float = boat.along - boat.go.dot(line.way_at(boat.along)) * late
	var fast: float = clampf((boat.go.length() - top_speed * 0.7) / (top_speed * 0.8), 0.0, 1.0)
	var going: float = boat.go.angle() if boat.go.length() > 4.0 else boat.yaw
	var goal: float = lerp_angle(line.way_at(along - 1.0).angle(), going, 0.45)
	if _seen_boat != boat:
		_look_yaw = goal
		_seen_boat = boat
		_from_glide.fresh = true
		_to_glide.fresh = true
		_tall.x = at.y
	_look_yaw = lerp_angle(_look_yaw, goal, 1.0 - exp(-6.0 * delta))
	var way := Vector2.from_angle(_look_yaw)
	# Waiting for the start it comes down from high above.
	var waiting: float = clampf((time_left - 0.6) / 3.0, 0.0, 1.0) if phase == Phase.INTRO else 1.0 if phase == Phase.GUIDE else 0.0
	waiting = smoothstep(0.0, 1.0, waiting)
	var back: float = camera_back + 1.1 * fast + 7.0 * waiting
	var place: Vector2 = Vector2(at.x, at.z) - way * back
	# Never through a bank, so never through anything that stands beside the water.
	var found: Vector2 = line.find(place, along - back, 14)
	var room: float = line.half_at(found.x) - 0.6
	if absf(found.y) > room and (boat.line > 0 or course.in_walls(found.x) or absf(found.y) > room + 3.0):
		place = line.point_at(found.x, clampf(found.y, -room, room))
	# The waves lift the boat, not the camera; over the edge of the waterfall it comes down slowly.
	var tall: float = _tall.smooth(at.y, 0.16 if boat.wet else 0.10, delta)
	var under: float = maxf(line.level_at(found.x) if boat.line == 0 else 0.0, 0.0)
	var high: float = maxf(tall + camera_high + 5.0 * waiting, under + 1.9)
	var from := Vector3(place.x, high, place.y)
	from.x = clampf(from.x, -ROOM.x + 1.0, ROOM.x - 1.0)
	from.z = clampf(from.z, -ROOM.y + 1.0, ROOM.y - 1.0)
	var ahead: Vector2 = line.way_at(along + 6.0).lerp(way, 0.4).normalized()
	var to: Vector3 = Vector3(at.x + ahead.x * 7.5, tall + 0.9, at.z + ahead.y * 7.5)
	_look_from = _from_glide.follow(from, 0.05, delta, 16.0)
	_look_at = _to_glide.follow(to, 0.06, delta, 22.0)
	_camera.fov = _wide.smooth(camera_wide + camera_fast * fast + (camera_air if not boat.wet else 0.0), 0.16, delta)
	var strength: float = _trauma * _trauma * Options.shake * 0.35
	var t: float = Time.get_ticks_msec() * 0.06
	_camera_home = _look_from
	_camera.look_at_from_position(_look_from + Vector3(_noise.get_noise_1d(t), _noise.get_noise_1d(t + 100.0), 0.0) * strength, _look_at)
	_confetti.position = _look_from + Vector3(way.x, 0.0, way.y) * 8.0 + Vector3.UP * 5.0
