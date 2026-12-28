class_name Rollaway
extends Minigame
## Rollaway: everybody sits in a clear toy ball and rolls down one long course, from the top of the shelf to the rug.
## The slope pulls, the stick pushes, the ball has weight. Ramps, a ruler and pencils as short cuts, yo-yos and drawers that
## push you, and a big spiral round the lava lamp. Balls roll right through each other. Fall off, and you are back at the
## last flag. Whoever is down first wins.
##
## The course is a list of pieces (pieces, CUTS, THINGS); RollCourse makes the road out of it. The balls are rolled here, in
## _roll, with the same sum on every machine: a friend's own ball answers at once, and the host puts it right a little.

enum Kind { YOYO, DRAWER, PIN }

const BALL: float = 0.86
const FEET: float = 0.56  # the alien stands this far under the middle of its ball
const START := Vector3(-54.0, 40.7, -34.0)
const HEADING: float = 90.0  # to the right, seen from the front of the room
const LINE: float = 10.5  # where the start line lies
const GOAL: float = 3.0  # the finish line, so far into the last piece
const ROOM := Vector2(64.0, 47.0)  # half the room
const WALL_HIGH: float = 56.0
const FAR_OFF: float = 3.5  # metres wrong: go there at once instead of gliding

const YELLOW: String = "ffd15c"
const TEAL: String = "63cfc3"
const LILAC: String = "b7a2f5"
const CORAL: String = "ff9b86"
const SKY: String = "74bff5"
const MINT: String = "8ddb9b"
const ROSE: String = "f59cc4"
## Short cuts: see RollCourse. Straight on where the road goes round.
const CUTS: Array[Dictionary] = [
	{"from": "round 1", "to": "bend 1", "half": 1.0, "side": -1.7, "look": "ruler"},
	{"from": "fork 1", "to": "u-turn", "half": 1.25, "side": -1.45, "look": "pencils", "gap": Vector2(20.0, 25.5), "rise": 1.3, "strip": 11.0, "kick": 2.6},
]
## What is in the way: kind, piece, metres into it, and then
## YOYO: how far it swings and how long there and back takes. DRAWER: from which side (-1, 1), how far out past the middle, and how long.
## PIN: how far to the side.
const THINGS: Array[Array] = [
	[Kind.YOYO, "yo-yos", 7.0, 3.3, 3.4], [Kind.YOYO, "yo-yos", 16.0, 3.3, 2.9],
	[Kind.DRAWER, "drawers", 5.0, -1.0, 0.5, 3.6], [Kind.DRAWER, "drawers", 11.0, 1.0, 0.5, 3.6], [Kind.DRAWER, "drawers", 17.0, -1.0, 0.7, 3.1],
	[Kind.PIN, "u-turn", 7.0, 1.0], [Kind.PIN, "u-turn", 14.5, -1.0], [Kind.PIN, "u-turn", 22.0, 1.0],
]
const YOYO_SIZE: float = 1.1
const DRAWER_LONG: float = 1.35  # half of it, along the road
const PIN_SIZE: float = 0.55

@export_group("Rolling")
## How hard a slope pulls (metres per second, every second).
@export_range(8.0, 40.0, 0.5) var gravity: float = 22.0
## What the stick gives: forward, to the side, and backward to brake.
@export_range(0.0, 15.0, 0.1) var push_ahead: float = 4.6
@export_range(0.0, 25.0, 0.1) var push_aside: float = 11.0
@export_range(0.0, 15.0, 0.1) var push_brake: float = 7.0
## How much of that is left in the air.
@export_range(0.0, 1.0, 0.05) var push_in_air: float = 0.4
## What slows a ball down: grows with the square of its speed. This decides the top speed.
@export_range(0.01, 0.3, 0.005) var drag: float = 0.088
## How fast a ball stops sliding sideways when nobody steers, and while you do. 0 is ice.
@export_range(0.0, 5.0, 0.1) var road_help: float = 1.6
@export_range(0.0, 5.0, 0.1) var road_help_steering: float = 0.8
@export_range(8.0, 30.0, 0.5) var fastest: float = 17.0
@export_group("Dash and hop")
## Metres per second on top, and the seconds until the next one.
@export_range(1.0, 12.0, 0.1) var dash_push: float = 5.0
@export_range(0.5, 10.0, 0.1) var dash_every: float = 3.5
## Speed up of a hop: 6.2 is 0.9 m high.
@export_range(0.0, 12.0, 0.1) var hop_speed: float = 6.2
@export_group("Bumps")
## How much of the speed into a wall comes back, and the least of it.
@export_range(0.0, 1.5, 0.05) var wall_bounce: float = 0.45
@export_range(0.0, 6.0, 0.1) var wall_least: float = 1.2
## The least speed a yo-yo, a drawer and a pin throw you off with.
@export_range(0.0, 12.0, 0.1) var yoyo_hits: float = 5.0
@export_range(0.0, 12.0, 0.1) var drawer_hits: float = 2.5
@export_range(0.0, 12.0, 0.1) var pin_hits: float = 3.0
@export_group("Falling")
## Seconds from dropping off the road to being back at the last flag, and how fast you roll on from there.
@export_range(0.2, 3.0, 0.05) var fall_seconds: float = 0.95
@export_range(0.0, 10.0, 0.25) var back_speed: float = 5.0
## Hardly moved for this long: also back to the flag.
@export_range(2.0, 15.0, 0.5) var stuck_seconds: float = 4.5
@export_group("Race")
## So much more push for whoever is 40 m or more behind the first one: 0.15 is 15%.
@export_range(0.0, 0.6, 0.01) var catch_up: float = 0.16
## Seconds the others get after the first one is in, and for the whole game.
@export_range(3.0, 40.0, 1.0) var last_call_seconds: float = 15.0
@export_range(60.0, 300.0, 5.0) var most_seconds: float = 150.0
@export_group("Camera")
@export_range(3.0, 14.0, 0.1) var camera_back: float = 6.8
@export_range(1.0, 10.0, 0.1) var camera_high: float = 3.7
@export_range(0.0, 15.0, 0.1) var camera_ahead: float = 6.0
@export_range(40.0, 90.0, 1.0) var camera_wide: float = 62.0
## So much wider at top speed.
@export_range(0.0, 25.0, 0.5) var camera_fast: float = 11.0
@export_group("")


class Ball extends RefCounted:
	var seat: int = 0
	var at: Vector3 = Vector3.ZERO  # its middle
	var speed: Vector3 = Vector3.ZERO
	var stick: Vector2 = Vector2.ZERO
	var road: int = 0  # 0 is the main road, then the cuts
	var along: float = 0.0  # metres along that road
	var way: float = 0.0  # metres along the main road: how far we are in the race
	var side: float = 0.0
	var grounded: bool = true
	var above: Vector3 = Vector3.UP
	var air: float = 0.0
	var drop: float = 0.0  # the fastest it fell in this jump
	var lost: float = 0.0
	var still: float = 0.0
	var still_at: float = 0.0
	var dash: float = 0.0
	var dash_wait: float = 0.0
	var hop_wish: float = 0.0
	var backs: int = 0  # how often it was put back at a flag
	var back_since: int = -100000
	var flag: int = 0
	var finish: float = -1.0
	var place: int = 1
	var hits: int = 0
	# Online, on a friend's screen: where it was here, so we can compare that with what the host says a trip later.
	var past_when := PackedInt32Array()
	var past_at := PackedVector3Array()
	var past_speed := PackedVector3Array()
	var past_backs := PackedByteArray()
	# Computer player.
	var lane: float = 0.0
	var lane_left: float = 0.0
	var pace: float = 1.0
	var dares: float = -1.0
	# The picture.
	var shell: MeshInstance3D
	var glass: ShaderMaterial
	var bands: MeshInstance3D
	var drawn_at: Vector3 = Vector3.INF
	var clear: float = 1.0
	var seen_hits: int = 0
	var seen_flag: int = 0
	var seen_backs: int = 0
	var seen_finish: bool = false
	var seen_road: int = 0
	var seen_ground: bool = true
	var seen_dash: bool = false


class Thing extends RefCounted:
	var kind: Kind
	var way: float = 0.0
	var side: float = 0.0
	var swing: float = 0.0  # metres to both sides, or how far out
	var every: float = 3.0
	var turn: float = 0.0
	var half: float = 3.0
	var clear: float = 0.0
	var node: Node3D
	var parts: Array[GeometryInstance3D] = []  # what it is made of, found once


var course: RollCourse
var balls: Dictionary[int, Ball] = {}
var things: Array[Thing] = []
var elapsed: float = 0.0
var goal: float = 0.0
var _last_call: float = -1.0
var _look_from := Glide.new()
var _look_to := Glide.new()
var _wide := Spring.new(62.0)
var _aside := Spring.new()
var _swing := Spring.new()
var _shown_phase: Phase = Phase.GUIDE
var _bar: Control
var _pennants: MultiMesh


## The course from top to bottom. The numbers of a piece are explained in RollCourse.
static func pieces() -> Array[Dictionary]:
	var list: Array[Dictionary] = [
		{"name": "start", "long": 13.0, "turn": 0.0, "down": 2.0, "half": 3.8, "color": YELLOW, "flag": true},
		{"name": "chute", "long": 15.0, "turn": 0.0, "down": 13.0, "half": 3.1, "color": YELLOW},
		{"name": "ramp 1", "long": 7.0, "turn": 0.0, "down": -10.0, "half": 2.8, "color": YELLOW, "strip": 10.0},
		{"name": "gap 1", "long": 4.5, "turn": 0.0, "down": 40.0, "half": 2.8, "color": YELLOW, "gap": true, "kick": 2.2},
		{"name": "landing 1", "long": 14.0, "turn": 0.0, "down": 9.0, "half": 3.0, "color": TEAL, "flag": true},
		{"name": "round 1", "long": 9.5, "turn": 60.0, "down": 6.0, "half": 2.8, "color": TEAL},
		{"name": "round 2", "long": 19.0, "turn": -120.0, "down": 6.0, "half": 2.8, "color": TEAL, "bank": 10.0},
		{"name": "round 3", "long": 9.5, "turn": 60.0, "down": 6.0, "half": 2.8, "color": TEAL},
		{"name": "bend 1", "long": 20.0, "turn": 90.0, "down": 7.0, "half": 2.8, "color": LILAC, "bank": 13.0, "open": "r", "flag": true},
		{"name": "yo-yos", "long": 20.0, "turn": 0.0, "down": 5.0, "half": 2.9, "color": LILAC, "flag": true},
		{"name": "drawers", "long": 20.0, "turn": 0.0, "down": 6.0, "half": 2.9, "color": LILAC, "open": "lr", "flag": true},
		{"name": "bend 2", "long": 20.0, "turn": 90.0, "down": 6.0, "half": 2.8, "color": CORAL, "bank": 13.0, "flag": true},
		{"name": "ramp 2", "long": 8.0, "turn": 0.0, "down": -12.0, "half": 2.6, "color": CORAL, "strip": 11.0},
		{"name": "gap 2", "long": 6.0, "turn": 0.0, "down": 45.0, "half": 2.6, "color": CORAL, "gap": true, "kick": 2.8},
		{"name": "landing 2", "long": 14.0, "turn": 0.0, "down": 8.0, "half": 2.9, "color": SKY, "flag": true},
	]
	# The spiral: nine quarters, each a little tighter than the one before, so the outside is free all the way down.
	for quarter: int in 9:
		var round_piece: Dictionary = {"name": "spiral %d" % (quarter + 1), "long": snappedf((12.0 - 0.45 * float(quarter)) * PI / 2.0, 0.5), "turn": 90.0,
				"down": 11.0, "half": 2.7, "color": SKY if quarter % 2 == 0 else "9ad4fb", "bank": 10.0, "open": "l"}
		if quarter % 2 == 1:
			round_piece["flag"] = true
		list.append(round_piece)
	list.append_array([
		{"name": "way out", "long": 5.0, "turn": 0.0, "down": 5.0, "half": 2.7, "color": MINT, "flag": true},
		{"name": "fork 1", "long": 14.0, "turn": 80.0, "down": 5.0, "half": 2.7, "color": MINT},
		{"name": "fork 2", "long": 28.0, "turn": -160.0, "down": 5.0, "half": 2.8, "color": MINT, "bank": 11.0},
		{"name": "fork 3", "long": 14.0, "turn": 80.0, "down": 5.0, "half": 2.8, "color": MINT},
		{"name": "u-turn", "long": 29.0, "turn": -180.0, "down": 4.5, "half": 3.4, "color": ROSE, "bank": 6.0, "flag": true},
		{"name": "last run", "long": 13.0, "turn": 0.0, "down": 10.0, "half": 3.0, "color": YELLOW, "flag": true},
		{"name": "ramp 3", "long": 9.0, "turn": 0.0, "down": -13.0, "half": 2.8, "color": YELLOW, "strip": 12.5},
		{"name": "gap 3", "long": 8.0, "turn": 0.0, "down": 50.0, "half": 2.8, "color": YELLOW, "gap": true, "kick": 3.4},
		{"name": "landing 3", "long": 12.0, "turn": 0.0, "down": 7.0, "half": 3.4, "color": YELLOW, "flag": true},
		{"name": "finish", "long": 18.0, "turn": 0.0, "down": 1.0, "half": 4.4, "color": "fff0cf"},
	] as Array[Dictionary])
	return list


func allows_block() -> bool:
	return false


func marks_you() -> bool:
	return false


func team_ring() -> float:
	return 0.0


func title() -> String:
	return "ROLLAWAY"


func rules() -> String:
	return "First ball down to the rug wins!\nSteer well: fall off and you are back at your last flag.\nFeeling brave? Take a shortcut over the ruler or the pencils."


func controls() -> Array:
	return [["move", "Roll, pull back to brake"], ["lunge", "Dash"], ["jump", "Hop"]]


func duration() -> float:
	return most_seconds


func mood() -> String:
	return "race"


func last_call_left() -> float:
	return _last_call


func clock_text() -> String:
	var ball: Ball = _watched_ball()
	if ball == null:
		return super()
	if ball.finish >= 0.0:
		return "%s  %.1f s" % [ORDINALS[clampi(ball.place - 1, 0, 7)], ball.finish]
	if _last_call >= 0.0:  # the seconds stand under it (last_call_left)
		return ORDINALS[clampi(ball.place - 1, 0, 7)]
	return "%s   %d m" % [ORDINALS[clampi(ball.place - 1, 0, 7)], maxi(ceili(goal - ball.way), 0)]


func spawn_points() -> Array[Vector3]:
	_measure()
	var spots: Array[Vector3] = []
	for slot: int in crowd:
		var grid: Vector2 = _grid_of(slot)
		spots.append(course.spot_at(0, grid.x, grid.y, BALL) - Vector3.UP * FEET)
	return spots


func _measure() -> void:
	if course != null:
		return
	course = RollCourse.new(pieces(), CUTS, START, HEADING)
	goal = course.starts["finish"] + GOAL
	for row: Array in THINGS:
		var thing := Thing.new()
		thing.kind = row[0] as Kind
		thing.way = course.starts[row[1]] + (row[2] as float)
		course.main.aim(thing.way)
		thing.half = course.main.wide()
		thing.turn = float(things.size()) * 0.37
		match thing.kind:
			Kind.YOYO:
				thing.swing = row[3] as float
				thing.every = row[4] as float
			Kind.DRAWER:
				thing.side = row[3] as float
				thing.swing = row[4] as float
				thing.every = row[5] as float
			Kind.PIN:
				thing.side = row[3] as float
		things.append(thing)


## Metres along the road and to the side: up to four next to each other.
func _grid_of(slot: int) -> Vector2:
	var row: int = slot / 4
	var many: int = mini(crowd - row * 4, 4)
	return Vector2(LINE - 1.9 - 2.4 * float(row), (float(slot % 4) - float(many - 1) / 2.0) * 1.75)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var ball := Ball.new()
		var grid: Vector2 = _grid_of(slot_of(seat))
		ball.seat = seat
		ball.along = grid.x
		ball.way = grid.x
		ball.still_at = grid.x
		ball.at = course.spot_at(0, grid.x, grid.y, BALL)
		ball.side = grid.y
		balls[seat] = ball
		alien.steered = true
		alien.led = true
		alien.respawn_on_fall = false
		alien.name_size *= 0.8
		alien.pressed.connect(_on_pressed)
		alien.set_facing(course.way_at(0, grid.x))
		_make_shell(ball)
	_place_aliens()


# ---- Rolling (every machine) -----------------------------------------------------------------

func _on_pressed(alien: Alien, action: String) -> void:
	var ball: Ball = balls.get(alien.player_index)
	if ball != null and is_authority() and phase == Phase.PLAYING and ball.finish < 0.0:
		_press(ball, action)


func _press(ball: Ball, action: String) -> void:
	if action == "jump":
		ball.hop_wish = 0.14
	elif action == "lunge" and ball.dash_wait <= 0.0 and ball.lost <= 0.0:
		ball.dash_wait = dash_every
		ball.dash = 0.45
		var road: RollCourse.Road = course.roads[ball.road]
		road.aim(ball.along)
		var way: Vector3 = road.ahead
		if ball.stick.length() > 0.3:
			way = (road.aside * ball.stick.x - road.ahead * ball.stick.y).normalized()
		ball.speed += way * dash_push


## Somebody behind the first one is pushed a little more.
func _extra(ball: Ball) -> float:
	var first: float = ball.way
	for seat: int in balls:
		first = maxf(first, balls[seat].way)
	return 1.0 + catch_up * clampf((first - ball.way) / 40.0, 0.0, 1.0)


## One step of one ball. `when` is the clock the yo-yos and drawers go by.
func _roll(ball: Ball, delta: float, when: float) -> void:
	ball.dash = maxf(ball.dash - delta, 0.0)
	ball.dash_wait = maxf(ball.dash_wait - delta, 0.0)
	ball.hop_wish = maxf(ball.hop_wish - delta, 0.0)
	var road: RollCourse.Road = course.roads[ball.road]
	road.aim(ball.along)
	var ahead: Vector3 = road.ahead
	var aside: Vector3 = road.aside
	var speed: Vector3 = ball.speed
	speed.y -= gravity * delta
	if ball.lost <= 0.0:
		var hold: float = (1.0 if ball.grounded else push_in_air) * delta
		var stick: Vector2 = ball.stick if ball.finish < 0.0 else _parking_stick(ball)
		if ball.grounded:
			aside = (aside - ball.above * aside.dot(ball.above)).normalized()
		speed += ahead * (-stick.y * (push_ahead * _extra(ball) if stick.y < 0.0 else push_brake)) * hold + aside * stick.x * push_aside * hold
		if ball.grounded:
			var slide: float = speed.dot(aside)
			speed -= aside * slide * (1.0 - exp(-lerpf(road_help, road_help_steering, minf(absf(stick.x), 1.0)) * delta))
			var fast: float = road.strip[road.index]
			if fast > 0.0 and speed.dot(ahead) < fast and ball.finish < 0.0:
				speed += ahead * minf(26.0 * delta, fast - speed.dot(ahead))
	speed -= speed * minf(speed.length() * drag * (1.0 if ball.grounded else 0.35) * delta, 0.5)
	if ball.finish >= 0.0 or phase == Phase.FINISHED:
		speed -= speed * minf(2.2 * delta, 1.0)
	speed = speed.limit_length(maxf(fastest, absf(speed.y)))
	if ball.hop_wish > 0.0 and (ball.grounded or ball.air < 0.1) and ball.lost <= 0.0 and ball.finish < 0.0:
		ball.hop_wish = 0.0
		ball.grounded = false
		ball.air = 0.1
		speed += ball.above * (hop_speed - minf(speed.dot(ball.above), 0.0))
	ball.speed = speed
	ball.at += speed * delta
	_touch(ball, delta)
	_bump_things(ball, when)
	if ball.lost > fall_seconds:
		_put_back(ball)


## The road under a ball: what it stands on, what walls hold it, and whether it has dropped off.
func _touch(ball: Ball, delta: float) -> void:
	var was: float = ball.along
	var was_road: int = ball.road
	var best: int = -1
	var lowest: float = INF
	var over_road: bool = false
	for index: int in course.roads.size():
		var road: RollCourse.Road = course.roads[index]
		if index == ball.road:
			road.look(ball.at, ball.along)
		elif index == 0:
			var mine: RollCourse.Road = course.roads[ball.road]
			if ball.along > 14.0 and ball.along < mine.long - 14.0:
				continue
			road.look(ball.at, mine.to_main(ball.along) if ball.along < 0.5 or ball.along > mine.long - 0.5 else (mine.from + ball.along if ball.along <= 14.0 else mine.to + ball.along - mine.long), 4)
		elif ball.way > road.from - 1.0 and ball.way < road.from + 14.0:
			road.look(ball.at, ball.way - road.from, 4)
		elif ball.way > road.to - 14.0 and ball.way < road.to + 1.0:
			road.look(ball.at, road.long - road.to + ball.way, 4)
		else:
			continue
		if absf(road.past) > 0.3:
			continue
		var off: float = absf(road.side) - road.wide()
		over_road = over_road or off < 1.2 and road.high > -1.2
		var keep: float = 0.16 if ball.grounded and index == ball.road and road.gap[road.index] == 0 else 0.0
		if road.gap[road.index] == 0 and off < RollCourse.EDGE and road.high < BALL + keep and road.high > -0.95 and road.high < lowest:
			lowest = road.high
			best = index
	if best >= 0:
		ball.road = best
	var here: RollCourse.Road = course.roads[ball.road]
	ball.along = here.along
	if ball.road > 0 and best < 0 and absf(here.past) > 0.3:  # rolled or flown past an end of the cut
		ball.road = 0
		ball.along = (here.to if here.past > 0.0 else here.from) + here.past
		here = course.main
		here.look(ball.at, ball.along, 4)
		ball.along = here.along
	ball.side = here.side
	ball.way = here.to_main(ball.along) if ball.road > 0 else ball.along
	var rests: bool = best >= 0
	if rests:
		var into: float = ball.speed.dot(here.above)
		# Going up faster than the road does: it has just hopped.
		if into > 2.5 and here.high > BALL * 0.9:
			rests = false
		else:
			ball.at += here.above * (BALL - here.high)
			var back: float = 0.22 if into < -5.0 else 0.0
			ball.speed -= here.above * into * (1.0 + back)
			ball.above = here.above
	if not rests:
		ball.drop = minf(ball.drop, ball.speed.y)
	ball.air = 0.0 if rests else ball.air + delta
	ball.grounded = rests
	_hold_back(ball, here)
	# Off the lip of a ramp.
	for lip: Vector3 in course.lips:
		if int(lip.x) == ball.road and was_road == ball.road and was <= lip.y and ball.along > lip.y and ball.along - was < 2.0 and here.high < BALL + 0.5:
			ball.speed.y += lip.z
	if rests:
		ball.lost = 0.0
		if ball.road == 0:
			while ball.flag < course.flags.size() - 1 and ball.way >= course.flags[ball.flag + 1]:
				ball.flag += 1
	elif ball.lost > 0.0 or not over_road:
		ball.lost += delta
	if ball.at.y < BALL:  # the floor of the room
		ball.at.y = BALL
		ball.speed.y = absf(ball.speed.y) * 0.5


## The walls along the road. A hop does not get you over them.
func _hold_back(ball: Ball, road: RollCourse.Road) -> void:
	if road.high > BALL + 1.3 or road.high < -0.5:
		return
	var limit: float = road.wide() - 0.7
	var off: float = absf(road.side)
	if off > limit and off < road.wide() + 0.9:
		var walls: PackedByteArray = road.right_wall if road.side > 0.0 else road.left_wall
		if walls[road.index] == 1:
			var out: Vector3 = road.aside * signf(road.side)
			ball.at -= out * (off - limit)
			ball.side = limit * signf(road.side)
			var into: float = ball.speed.dot(out)
			if into > 0.0:
				ball.speed -= out * (into + maxf(into * wall_bounce, wall_least * minf(into, 1.0)))
				if into > 2.2:
					ball.hits += 1
	if ball.road == 0 and ball.along > road.long - 1.3 and ball.speed.dot(road.ahead) > 0.0:  # the pillow at the very end
		ball.at -= road.ahead * (ball.along - road.long + 1.3)
		ball.speed -= road.ahead * ball.speed.dot(road.ahead) * 1.3


func _put_back(ball: Ball) -> void:
	var here: float = course.flags[ball.flag] + 0.6
	ball.road = 0
	ball.along = here
	ball.way = here
	ball.side = 0.0
	ball.at = course.spot_at(0, here, 0.0, BALL + 0.05)
	ball.speed = course.main.ahead * back_speed
	ball.above = course.main.above
	ball.grounded = true
	ball.air = 0.0
	ball.lost = 0.0
	ball.still = 0.0
	ball.still_at = here
	ball.dash = 0.0
	ball.backs = (ball.backs + 1) & 255
	ball.back_since = Time.get_ticks_msec()


## Where a yo-yo hangs (metres to the side), or how far out a drawer is (its front, metres right of the middle).
func thing_at(thing: Thing, when: float) -> float:
	var turn: float = TAU * (when / thing.every + thing.turn)
	if thing.kind == Kind.YOYO:
		return thing.swing * sin(turn)
	if thing.kind == Kind.PIN:
		return thing.side
	# In, out quickly, a moment out there, and in again.
	var out: float = smoothstep(-0.35, 0.55, sin(turn))
	return thing.side * lerpf(thing.half + 0.3, -thing.swing, out)


func _bump_things(ball: Ball, when: float) -> void:
	if ball.road != 0 or ball.lost > 0.0 or ball.finish >= 0.0:
		return
	for thing: Thing in things:
		if absf(thing.way - ball.along) > 3.5:
			continue
		var side: float = thing_at(thing, when)
		var its_speed: float = (side - thing_at(thing, when - 0.02)) / 0.02
		var road: RollCourse.Road = course.main
		road.look(ball.at, ball.along)
		var gap := Vector2(road.along - thing.way, road.side - side)
		var size: float = YOYO_SIZE if thing.kind == Kind.YOYO else PIN_SIZE
		var least: float = yoyo_hits if thing.kind == Kind.YOYO else pin_hits
		if thing.kind == Kind.DRAWER:
			least = drawer_hits
			size = 0.0
			gap.x -= clampf(gap.x, -DRAWER_LONG, DRAWER_LONG)
			if gap.y * thing.side > 0.0:  # beside it, not in front of it
				gap.y = 0.0
				if gap.x == 0.0:
					gap.y = (road.side - side)
					size = absf(gap.y) * 2.0  # deep inside: out at the front
					gap.y = -gap.y
		if road.high > BALL + (2.0 if thing.kind == Kind.YOYO else 1.0) or gap.length() >= BALL + size:
			continue
		var out: Vector2 = gap.normalized() if gap.length() > 0.001 else Vector2(-1.0, 0.0)
		var normal: Vector3 = road.ahead * out.x + road.aside * out.y
		ball.at += normal * minf(BALL + size - gap.length(), 1.2)
		var into: float = ball.speed.dot(normal) - its_speed * out.y
		if into < 0.0:
			ball.speed -= normal * (into + minf(into * 0.5, -least))
			if thing.kind == Kind.PIN:  # and past it: nobody lies in front of a pin
				ball.speed += road.aside * (2.2 if gap.y >= 0.0 else -2.2)
			if into < -1.0 or thing.kind == Kind.YOYO:
				ball.hits += 1


## After the finish: to its place on the rug, first one in the middle.
func _parking_stick(ball: Ball) -> Vector2:
	var slot: int = clampi(ball.place - 1, 0, 7)
	var spot := Vector2(goal + (9.5 if slot < 4 else 6.8), [0.0, -1.9, 1.9, -3.5, 0.95, -0.95, 2.8, -2.8][slot] as float)
	return Vector2(clampf((spot.y - ball.side) * 0.5, -1.0, 1.0), clampf((ball.along - spot.x) * 0.8, -1.0, 1.0))


# ---- Rules (host) ------------------------------------------------------------------------------

func tick_host(delta: float) -> void:
	elapsed += delta
	if _last_call >= 0.0:  # stops at 0: below 0 means nobody is in yet
		_last_call = maxf(_last_call - delta, 0.0)
	for seat: int in balls.keys():
		var alien: Alien = alien_of(seat)
		if alien == null:
			_forget(seat)
			continue
		var ball: Ball = balls[seat]
		ball.stick = alien.stick()
		_roll(ball, delta, elapsed)
		if ball.finish >= 0.0:
			continue
		if ball.way >= goal and ball.lost <= 0.0:
			ball.finish = elapsed
			if _last_call < 0.0:
				_last_call = last_call_seconds
		# Never stuck.
		if absf(ball.way - ball.still_at) > 1.5 or ball.lost > 0.0:
			ball.still = 0.0
			ball.still_at = ball.way
		ball.still += delta
		if ball.still > stuck_seconds:
			_put_back(ball)
	var points: Dictionary = scores()
	for row: Array in Minigame.rank(points):
		balls[row[0] as int].place = row[2]


func _forget(seat: int) -> void:
	balls[seat].shell.queue_free()
	balls.erase(seat)


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in balls:
		var ball: Ball = balls[seat]
		result[seat] = 2000.0 - ball.finish if ball.finish >= 0.0 else ball.way
	return result


func is_over() -> bool:
	if _last_call < 0.0:
		return false
	return _last_call <= 0.0 or balls.values().all(func(ball: Ball) -> bool: return ball.finish >= 0.0)


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_inside_tree():
		return
	if phase == Phase.FINISHED:  # it is over: everybody rolls to a stop
		for seat: int in balls:
			var ball: Ball = balls[seat]
			ball.stick = Vector2(0.0, 1.0) if ball.speed.dot(course.way_at(ball.road, ball.along)) > 0.6 else Vector2.ZERO
			if is_authority():
				_roll(ball, delta, elapsed)
	if not is_authority() and phase in [Phase.PLAYING, Phase.FINISHED]:
		elapsed += delta
		_roll_ahead(delta)
	elif phase == Phase.FINISHED:
		elapsed += delta
	_place_aliens()


func _place_aliens() -> void:
	for seat: int in balls:
		var alien: Alien = alien_of(seat)
		if alien == null:
			continue
		var ball: Ball = balls[seat]
		var before: Vector3 = alien.global_position
		alien.global_position = ball.at - Vector3.UP * FEET
		if before.distance_to(alien.global_position) > 2.5:
			alien.reset_physics_interpolation()
		var flat := Vector3(ball.speed.x, 0.0, ball.speed.z)
		if phase == Phase.FINISHED:
			alien.set_facing(_camera.global_position - ball.at)
		elif flat.length() > 0.8:
			alien.set_facing(flat)


# ---- Online ----------------------------------------------------------------------------------------

## 23 bytes for a ball.
func collect_state() -> Dictionary:
	var bytes := PackedByteArray()
	bytes.resize(balls.size() * 23)
	var at: int = 0
	for seat: int in balls:
		var ball: Ball = balls[seat]
		bytes.encode_u8(at, seat)
		bytes.encode_u8(at + 1, (ball.place - 1) | ball.road << 3 | int(ball.dash > 0.0) << 5 | int(ball.lost > 0.0) << 6 | int(ball.grounded) << 7)
		bytes.encode_u8(at + 2, ball.backs)
		for axis: int in 3:
			bytes.encode_s16(at + 3 + axis * 2, clampi(roundi(ball.at[axis] * 200.0), -32000, 32000))
			bytes.encode_s16(at + 9 + axis * 2, clampi(roundi(ball.speed[axis] * 500.0), -32000, 32000))
		bytes.encode_s8(at + 15, roundi(ball.stick.x * 100.0))
		bytes.encode_s8(at + 16, roundi(ball.stick.y * 100.0))
		bytes.encode_u16(at + 17, clampi(roundi(ball.along * 50.0), 0, 65535))
		bytes.encode_u16(at + 19, clampi(roundi((ball.finish + 1.0) * 100.0), 0, 65535))
		bytes.encode_u8(at + 21, clampi(roundi(ball.dash_wait * 20.0), 0, 255))
		bytes.encode_u8(at + 22, ball.flag)
		at += 23
	return {"b": bytes, "e": elapsed, "l": _last_call}


func apply_state(game_state: Dictionary) -> void:
	_last_call = game_state.get("l", _last_call) as float
	var trip: float = minf(float(Net.stats.trip_ms()) / 1000.0, 0.4)
	# Our own ball is a trip ahead of what we hear, so the yo-yos have to be as well.
	var clock: float = (game_state.get("e", elapsed) as float) + trip
	elapsed = clock if absf(clock - elapsed) > 0.25 else lerpf(elapsed, clock, 0.08)
	var bytes: PackedByteArray = game_state.get("b", PackedByteArray())
	var known: Array[int] = []
	for at: int in range(0, bytes.size() - 22, 23):
		var ball: Ball = balls.get(bytes.decode_u8(at))
		if ball == null:
			continue
		known.append(ball.seat)
		var flags: int = bytes.decode_u8(at + 1)
		ball.place = (flags & 7) + 1
		ball.finish = float(bytes.decode_u16(at + 19)) / 100.0 - 1.0
		var place := Vector3(bytes.decode_s16(at + 3), bytes.decode_s16(at + 5), bytes.decode_s16(at + 7)) / 200.0
		var speed := Vector3(bytes.decode_s16(at + 9), bytes.decode_s16(at + 11), bytes.decode_s16(at + 13)) / 500.0
		var mine: bool = _is_own(ball)
		if not mine and phase == Phase.PLAYING:
			ball.stick = Vector2(bytes.decode_s8(at + 15), bytes.decode_s8(at + 16)) / 100.0
			ball.dash = maxf(ball.dash, 0.1) if flags & 32 else 0.0
			ball.dash_wait = float(bytes.decode_u8(at + 21)) / 20.0
		ball.flag = maxi(ball.flag, mini(bytes.decode_u8(at + 22), course.flags.size() - 1))
		_heard(ball, place, speed, mini((flags >> 3) & 3, course.roads.size() - 1), float(bytes.decode_u16(at + 17)) / 50.0, bytes.decode_u8(at + 2), 0.12 if mine else 0.25, trip)
	if not bytes.is_empty():
		for seat: int in balls.keys():
			if not known.has(seat):
				_forget(seat)


func _is_own(ball: Ball) -> bool:
	return ball.seat == Net.local_seat() and not is_authority()


## The host says where this ball was a moment ago. Compare it with where we had it then, and put the difference right.
func _heard(ball: Ball, place: Vector3, speed: Vector3, road: int, along: float, backs: int, share: float, trip: float) -> void:
	var now: int = Time.get_ticks_msec()
	if phase not in [Phase.PLAYING, Phase.FINISHED]:
		_go_to(ball, place, speed, road, along, backs, 0.0)
		return
	if backs != ball.backs:
		# We put it back at the flag a moment before the host did: it will say so too.
		if ball.backs == (backs + 1) & 255 and now - ball.back_since < roundi(trip * 1000.0) + 400:
			return
		_go_to(ball, place, speed, road, along, backs, trip)
		return
	var then: int = now - roundi(trip * 1000.0)
	if ball.past_when.is_empty() or then < ball.past_when[0]:
		return
	var index: int = clampi(ball.past_when.bsearch(then), 0, ball.past_when.size() - 1)
	if ball.past_backs[index] != backs:
		return
	var off: Vector3 = place - ball.past_at[index]
	if index > 0:
		var part: float = clampf(float(then - ball.past_when[index - 1]) / float(maxi(ball.past_when[index] - ball.past_when[index - 1], 1)), 0.0, 1.0)
		if ball.past_backs[index - 1] == backs:
			off = place - ball.past_at[index - 1].lerp(ball.past_at[index], part)
	if off.length() > FAR_OFF:
		_go_to(ball, place, speed, road, along, backs, trip)
		return
	var fine: float = 0.05 + 0.012 * speed.length()  # no trip takes exactly as long as the last one
	var fix: Vector3 = off * maxf(1.0 - fine / maxf(off.length(), 0.001), 0.0) * share
	var fix_speed: Vector3 = (speed - ball.past_speed[index]) * share
	ball.at += fix
	ball.speed += fix_speed
	for step: int in ball.past_at.size():
		ball.past_at[step] += fix
		ball.past_speed[step] += fix_speed


## Straight there, and on from there for as long as the message was under way.
func _go_to(ball: Ball, place: Vector3, speed: Vector3, road: int, along: float, backs: int, trip: float) -> void:
	ball.at = place
	ball.speed = speed
	ball.road = road
	ball.along = along
	ball.way = course.roads[road].to_main(along) if road > 0 else along
	ball.backs = backs
	ball.lost = 0.0
	ball.past_when.clear()
	ball.past_at.clear()
	ball.past_speed.clear()
	ball.past_backs.clear()
	var steps: int = ceili(trip / 0.05)
	for step: int in steps:
		_roll(ball, trip / float(steps), elapsed - trip + trip * float(step + 1) / float(steps))


## A friend's screen rolls every ball itself, a trip ahead of what the host has told.
func _roll_ahead(delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	for seat: int in balls:
		var ball: Ball = balls[seat]
		if phase == Phase.PLAYING and _is_own(ball) and ball.finish < 0.0:
			ball.stick = net_world.my_move()
			if PlayerInput.can_press():
				for action: String in ["jump", "lunge"] as Array[String]:
					if Input.is_action_just_pressed(PlayerInput.action_name(0, action)):
						_press(ball, action)
		_roll(ball, delta, elapsed)
		ball.past_when.append(now)
		ball.past_at.append(ball.at)
		ball.past_speed.append(ball.speed)
		ball.past_backs.append(ball.backs)
		if ball.past_when.size() > 40:
			ball.past_when.remove_at(0)
			ball.past_at.remove_at(0)
			ball.past_speed.remove_at(0)
			ball.past_backs.remove_at(0)


# ---- Computer player -----------------------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	var ball: Ball = balls.get(alien.player_index)
	if phase != Phase.PLAYING or ball == null or ball.finish >= 0.0:
		return
	bot.effort = 1.0
	if ball.dares < 0.0:
		ball.dares = randf()
		ball.pace = bot.by_level(0.62, 0.85, 1.0)
	var road: RollCourse.Road = course.roads[ball.road]
	var wide: float = road.half[int(ball.along / RollCourse.STEP)] - 1.1
	ball.lane_left -= delta
	if ball.lane_left <= 0.0:  # nobody holds a perfect line
		ball.lane_left = randf_range(0.8, 1.8)
		ball.lane = randf_range(-1.0, 1.0) * bot.by_level(1.0, 0.7, 0.4) * maxf(wide, 0.2)
	var fast: float = ball.speed.length()
	var reach: float = 2.2 + fast * 0.32
	var on: int = ball.road
	var from: float = ball.along
	var lane: float = ball.lane if on == 0 else ball.lane * 0.3
	# A short cut? The better they are, the more often they dare.
	for index: int in range(1, course.roads.size()):
		var cut: RollCourse.Road = course.roads[index]
		var brave: bool = fposmod(ball.dares + 0.43 * float(index), 1.0) < bot.by_level(0.12, 0.45, 0.8)
		if on == 0 and ball.way > cut.from - 9.0 and ball.way < cut.from + 3.0:
			if brave:
				on = index
				from = ball.way - cut.from
				lane = 0.0 if ball.way > cut.from - 2.0 else (CUTS[index - 1].get("side", 0.0) as float)
			else:
				lane = 1.2
		elif on == index and not brave and ball.along < 7.0:  # rolled onto it by accident: off again
			on = 0
			from = cut.from + ball.along
			lane = 1.2
	if on == 0:
		if absf(road.bend[int(ball.along / RollCourse.STEP)]) > 0.05:  # a little to the inside
			lane += signf(road.bend[int(ball.along / RollCourse.STEP)]) * 0.5
		for thing: Thing in things:
			var to_it: float = thing.way - ball.along
			if to_it > -0.6 and to_it < bot.by_level(5.0, 9.0, 13.0):
				var there: float = thing_at(thing, elapsed + maxf(to_it, 0.0) / maxf(fast, 2.0))
				if thing.kind == Kind.DRAWER:
					if absf(there) < thing.half or signf(there) != thing.side:
						lane = -thing.side * wide
				elif thing.kind == Kind.PIN:
					if absf(there - lane) < 1.7:
						lane = there - signf(there) * 1.9
				elif absf(there - lane) < 2.4:
					lane = there + (2.5 if there < 0.0 else -2.5)
				break
	lane = clampf(lane, -wide, wide) if on == 0 else lane
	var goal_spot: Vector3 = course.spot_at(on, from + reach, lane, BALL)
	course.roads[ball.road].aim(ball.along)
	var way: Vector3 = goal_spot - ball.at
	var aside: float = way.dot(road.aside)
	var ahead: float = maxf(way.dot(road.ahead), 0.5)
	var wanted: float = aside / ahead * maxf(fast, 3.0)
	var stick := Vector2(clampf((wanted - ball.speed.dot(road.aside)) * bot.by_level(0.45, 0.6, 0.75), -1.0, 1.0), -ball.pace)
	if on > 0 and absf(aside) > 1.0 and fast > 7.0:
		stick.y = 0.4  # line up first
	bot.steer(stick)
	var calm: bool = absf(road.bend[int(ball.along / RollCourse.STEP)]) < 0.03 and absf(stick.x) < 0.4 and on == 0 and ball.grounded
	if calm and elapsed > 0.6 + 0.2 * float(ball.seat % 5) and course.to_gap(course.main, ball.along) > 4.0:
		bot.press("lunge", bot.by_level(9.0, 3.0, 0.4))


# ---- The picture ---------------------------------------------------------------------------------------

func build_world() -> void:
	_measure()
	course.build(self)
	_build_room()
	_build_shelf()
	_build_lamp()
	_build_things()
	_build_flags()
	_build_gates()
	_build_bar()
	if Look._environment != null:
		Look._environment.fog_depth_begin = 60.0
		Look._environment.fog_depth_end = 260.0
	var attributes: CameraAttributesPractical = Look._camera_attributes
	if attributes != null:
		attributes.dof_blur_far_distance = 130.0
		attributes.dof_blur_far_transition = 60.0
		attributes.dof_blur_near_distance = 0.4
		attributes.dof_blur_near_transition = 0.3


## The bedroom again, twice as large, so the course fits under its ceiling.
func _build_room() -> void:
	var room := Node3D.new()
	room.scale = Vector3.ONE * 2.0
	add_child(room)
	var half: Vector2 = ROOM / 2.0
	var high: float = WALL_HIGH / 2.0
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = half * 2.0
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	ground.material_override = Look.floor_material(Color("c49a7c"), Color("b98f72"), 3.2, 1)
	room.add_child(ground)
	var walls: Node3D = RoomKit.four_walls(room, half, high, 2.2, 13.0, Color("7fa6a3"), Color("8ab1ad"), Color("f3e2b4"))
	RoomKit.window_box(walls, Vector3(12.0, 18.6, -half.y + 0.1), Vector3(15.0, 9.0, 0.2), Look.glow_material(Color("fff3cf"), 0.75))
	for poster: Array in [["one_putt", Vector3(-6.0, 18.0, -half.y + 0.25), 0.0], ["toy_traffic", Vector3(half.x - 0.25, 19.0, 8.0), -90.0], ["lava_carpet", Vector3(half.x - 0.25, 19.0, -8.0), -90.0],
			["paper_pilots", Vector3(-half.x + 0.25, 17.0, 6.0), 90.0], ["slipper_derby", Vector3(10.0, 18.0, half.y - 0.25), 180.0], ["snack_stack", Vector3(-11.0, 18.0, half.y - 0.25), 180.0]]:
		RoomKit.game_poster(walls, poster[0] as String, poster[1] as Vector3, poster[2] as float)
	for toy: Array in [["bed", Vector3(24.0, 0.0, -3.0), -90.0, 2.4], ["chair", Vector3(11.8, 0.0, -9.6), 150.0, 2.0], ["guitar", Vector3(27.5, 0.0, 19.0), -130.0, 3.2],
			["plant", Vector3(-27.0, 0.0, 18.4), 30.0, 2.8], ["backpack", Vector3(-26.0, 0.0, 6.0), 80.0, 2.0], ["basketball", Vector3(-21.0, 0.0, 14.0), 0.0, 1.8],
			["skateboard", Vector3(13.4, 0.0, 19.2), 12.0, 2.0], ["robot", Vector3(-4.6, 0.0, 19.4), 190.0, 1.9], ["speaker", Vector3(-29.4, 0.0, -11.0), 70.0, 1.9],
			["gamepad", Vector3(-6.4, 0.0, 1.0), 40.0, 1.6], ["mug", Vector3(-19.2, 0.0, -5.0), 0.0, 2.2], ["pencil", Vector3(-6.6, 0.0, 10.6), 60.0, 1.6], ["crate", Vector3(29.0, 0.0, -20.6), 12.0, 2.2],
			["tape", Vector3(12.0, 0.0, 2.6), 0.0, 1.7]]:
		RoomKit.prop(room, toy[0] as String, toy[1] as Vector3, toy[2] as float, toy[3] as float, 0.08)
	var end: Vector3 = course.spot_at(0, goal + 8.0) / 2.0
	RoomKit.rug(room, Vector3(end.x, -0.05, end.z), 7.0, Color("d9776b"), Color("f3dfc6"))
	for node: Node in room.find_children("*", "MeshInstance3D", true, false):
		var paint := (node as MeshInstance3D).material_override as ShaderMaterial
		if paint != null and paint.shader in [Look.FLOOR_SHADER, RoomKit.WALL_SHADER]:
			paint.set_shader_parameter("grown", 2.0)
			paint.set_shader_parameter("grown_at", Vector3.ZERO)
	# The window light comes from the window, and reaches across the whole room.
	for node: Node in get_children():
		if node is SpotLight3D:
			var light := node as SpotLight3D
			light.spot_range = 150.0
			light.spot_angle = 40.0
			light.look_at_from_position(Vector3(34.0, 52.0, -44.0), Vector3(-6.0, 6.0, 6.0))
		elif node is FogVolume:
			node.queue_free()


## Under the start: a bookcase as high as a house.
func _build_shelf() -> void:
	const FROM := Vector3(-63.5, 0.0, -46.5)
	const TO := Vector3(-41.5, START.y - 0.9, -29.4)
	var size: Vector3 = TO - FROM
	var middle: Vector3 = (FROM + TO) / 2.0
	var wood := Color("d9a56c")
	var holder := Node3D.new()
	add_child(holder)
	var part := func(big: Vector3, at: Vector3, color: Color) -> void:
		RoomKit.flat_box(holder, big, at, color)
	part.call(Vector3(size.x, size.y - 0.4, 0.8), Vector3(middle.x, middle.y, FROM.z + 0.4), wood.darkened(0.25))
	for x: float in [FROM.x + 0.6, TO.x - 0.6]:
		part.call(Vector3(1.2, size.y - 0.4, size.z), Vector3(x, middle.y - 0.2, middle.z), wood)
	var levels: int = 4
	for level: int in levels + 1:
		part.call(Vector3(size.x + (0.8 if level == levels else 0.0), 1.2, size.z + (0.8 if level == levels else 0.0)), Vector3(middle.x, TO.y - 0.6 - float(level) * (size.y - 1.2) / float(levels) if level > 0 else TO.y - 0.6, middle.z), wood.lightened(0.08))
	var colors: Array[Color] = [Color("d8695a"), Color("4f8fc0"), Color("5fae7a"), Color("e0a33f"), Color("8f7bd0"), Color("f0e6d2")]
	var books: Array[Transform3D] = []
	var each: float = (size.y - 1.2) / float(levels)
	for level: int in levels:
		var x: float = FROM.x + 1.6
		var number: int = level * 3
		while x < TO.x - 3.6:
			var thick: float = 1.5 + 0.5 * float(number * 7 % 4)
			var tall: float = each * (0.62 + 0.07 * float(number * 5 % 4))
			books.append(Transform3D(Basis.from_scale(Vector3(thick - 0.08, tall, size.z - 4.0)), Vector3(x + thick / 2.0, float(level) * each + 0.6 + tall / 2.0, middle.z + 0.6)))
			x += thick
			number += 1
	_many(Look.rounded_box(Vector3.ONE, 0.06), books, colors)
	for toy: Array in [["trophy", Vector3(-44.5, TO.y, -43.4), 25.0, 1.5], ["die", Vector3(-51.5, TO.y, -41.6), 30.0, 3.0], ["crate", Vector3(-59.0, TO.y, -42.0), 8.0, 2.4]]:
		RoomKit.prop(self, toy[0] as String, toy[1] as Vector3, toy[2] as float, toy[3] as float, 0.08)


## The same mesh many times, each in the next colour.
func _many(mesh: Mesh, places: Array[Transform3D], colors: Array[Color]) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = places.size()
	for index: int in places.size():
		many.set_instance_transform(index, places[index])
		many.set_instance_color(index, colors[index % colors.size()])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = RollCourse.paint_for_all()
	add_child(node)
	return many


## The middle of the spiral, on the floor.
func _spiral_middle() -> Vector3:
	var sum := Vector3.ZERO
	var from: int = int(course.starts["spiral 1"] / RollCourse.STEP)
	var to: int = int(course.starts["spiral 9"] / RollCourse.STEP)
	for index: int in range(from, to):
		sum += course.main.at[index]
	return Vector3(sum.x, 0.0, sum.z) / Vector3(to - from, 1.0, to - from)


func _build_lamp() -> void:
	var middle: Vector3 = _spiral_middle()
	var low: float = course.spot_at(0, course.starts["way out"]).y - 3.5
	var stand := Node3D.new()
	stand.position = middle
	add_child(stand)
	var colors: Array[Color] = [Color("d8695a"), Color("4f8fc0"), Color("e0a33f")]
	for index: int in 3:  # on a pile of books
		var thick: float = low / 3.0
		var book: Node3D = Node3D.new()
		book.position.y = thick * (float(index) + 0.5)
		book.rotation.y = [0.3, -0.25, 0.1][index]
		stand.add_child(book)
		RoomKit.flat_box(book, Vector3(8.4, thick - 0.05, 7.0), Vector3.ZERO, colors[index])
		RoomKit.flat_box(book, Vector3(8.0, thick * 0.66, 7.1), Vector3(0.3, 0.0, 0.0), Color("fbf3e0"))
	var tall := Node3D.new()  # slim, so you see past it
	tall.position.y = low
	tall.scale.y = 1.45
	stand.add_child(tall)
	RoomKit.lamp(tall, "lava_lamp", Vector3.ZERO, 20.0, 4.3, Color("ffa866"), 5.0, 30.0, 0.55)


func _build_things() -> void:
	for thing: Thing in things:
		thing.node = Node3D.new()
		thing.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(thing.node)
		_stand_on_road(thing.node, thing.way, thing.side if thing.kind == Kind.PIN else 0.0)
		match thing.kind:
			Kind.YOYO:
				for side: float in [-1.0, 1.0]:
					_drum(thing.node, YOYO_SIZE, 0.42, Vector3(0.0, 0.0, side * 0.33), Color("f2554a"), true)
					_drum(thing.node, YOYO_SIZE * 0.62, 0.1, Vector3(0.0, 0.0, side * 0.58), Color("ffe08a"), true)
				_drum(thing.node, 0.4, 0.4, Vector3.ZERO, Color("fff6e6"), true)
				_drum(thing.node, 0.05, 40.0, Vector3(0.0, 20.0, 0.0), Color("fff6e6"))
			Kind.DRAWER:
				# The chest it slides out of stands still, on a leg of its own.
				var chest := Node3D.new()
				add_child(chest)
				_stand_on_road(chest, thing.way, thing.side * (thing.half + 3.1))
				RoomKit.flat_box(chest, Vector3(4.6, 0.4, 3.5), Vector3(0.0, 1.85, 0.0), Color("8f7bd0"))
				RoomKit.flat_box(chest, Vector3(4.6, 0.4, 3.5), Vector3(0.0, -0.3, 0.0), Color("8f7bd0"))
				for side: float in [-1.0, 1.0]:
					RoomKit.flat_box(chest, Vector3(4.6, 2.2, 0.35), Vector3(0.0, 0.75, side * 1.58), Color("a895e6"))
				var leg: float = chest.position.y - 0.4
				_drum(self, 0.5, leg, Vector3(chest.position.x, leg / 2.0, chest.position.z), Color("a895e6"))
				RoomKit.flat_box(thing.node, Vector3(0.35, 1.6, DRAWER_LONG * 2.0), Vector3(thing.side * 0.18, 0.85, 0.0), Color("ff9d5c"))
				RoomKit.flat_box(thing.node, Vector3(4.4, 1.2, DRAWER_LONG * 2.0 - 0.3), Vector3(thing.side * 2.4, 0.75, 0.0), Color("fbe6c4"))
				var knob := SphereMesh.new()
				knob.radius = 0.26
				knob.height = 0.52
				var ball := MeshInstance3D.new()
				ball.mesh = knob
				ball.material_override = Look.toy_material(Color("fff6e6"), 0.3)
				ball.position = Vector3(-thing.side * 0.2, 0.95, 0.0)
				thing.node.add_child(ball)
			Kind.PIN:
				_drum(thing.node, PIN_SIZE * 0.8, 1.0, Vector3(0.0, 0.5, 0.0), Color("fff6e6"))
				_drum(thing.node, PIN_SIZE + 0.1, 0.28, Vector3(0.0, 0.55, 0.0), Color("f2554a"))
				_drum(thing.node, PIN_SIZE + 0.18, 0.24, Vector3(0.0, 1.05, 0.0), Color("ffc93c"))


## On the road, looking along it.
func _stand_on_road(node: Node3D, way: float, side: float) -> void:
	node.position = course.spot_at(0, way, side)
	node.basis = Basis(course.main.aside, course.main.above, -course.main.ahead).orthonormalized()


func _drum(parent: Node3D, radius: float, high: float, at: Vector3, color: Color, lies: bool = false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = high
	mesh.radial_segments = 28
	mesh.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Look.toy_material(color, 0.45)
	node.position = at
	if lies:
		node.rotation.x = PI / 2.0
	parent.add_child(node)
	return node


## Two poles and a line at every checkpoint. They turn gold when you have passed.
func _build_flags() -> void:
	var poles: Array[Transform3D] = []
	var cloths: Array[Transform3D] = []
	var weld := RollCourse.Weld.new()
	for index: int in range(1, course.flags.size()):
		var s: float = course.flags[index]
		for side: float in [-1.0, 1.0]:
			var foot: Vector3 = course.spot_at(0, s, side * (course.main.wide() + 0.2), RollCourse.WALL - 0.3)
			poles.append(Transform3D(Basis.from_scale(Vector3(1.0, 2.6, 1.0)), foot + Vector3.UP * 1.3))
			var out: Vector3 = course.main.aside * side
			cloths.append(Transform3D(Basis(out, Vector3.UP, course.main.ahead).orthonormalized(), foot + Vector3.UP * 2.2 + out * 0.05))
		course.main.aim(s)
		var road: RollCourse.Road = course.main
		var wide: float = road.wide() - 0.4
		var up: Vector3 = road.above
		for step: int in 8:
			var a: Vector3 = road.spot + road.aside * lerpf(-wide, wide, float(step) / 8.0 + 0.012) + up * 0.02
			var b: Vector3 = road.spot + road.aside * lerpf(-wide, wide, float(step + 1) / 8.0 - 0.012) + up * 0.02
			weld.quad(a, a + road.ahead * 0.35, b, b + road.ahead * 0.35, up, up, RollCourse.CREAM)
	# The start line and, further down, the finish are chequered.
	course.main.aim(LINE)
	for column: int in 12:
		for row: int in 2:
			var road: RollCourse.Road = course.main
			var each: float = (road.wide() - 0.4) / 6.0
			var a: Vector3 = road.spot + road.aside * (float(column) - 6.0) * each + road.ahead * float(row) * each + road.above * 0.02
			weld.quad(a, a + road.ahead * each, a + road.aside * each, a + (road.ahead + road.aside) * each, road.above, road.above, RollCourse.DARK if (column + row) % 2 == 0 else Color.WHITE)
	var lines: MeshInstance3D = weld.node()
	lines.material_override = RollCourse.paint_for_all()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.06
	pole.height = 1.0
	pole.radial_segments = 8
	pole.rings = 1
	_many(pole, poles, [Color("fff6e6")] as Array[Color])
	var cloth := RollCourse.Weld.new()
	cloth.triangle(Vector3(0.0, 0.36, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, -0.36, 0.0), Vector3.BACK, Vector3.BACK, Vector3.BACK, Color.WHITE)
	var found: MeshInstance3D = cloth.node()
	_pennants = _many(found.mesh, cloths, [Color("f4f0ff")] as Array[Color])
	found.free()


func _build_gates() -> void:
	# The start: two posts and a beam.
	var start := Node3D.new()
	add_child(start)
	_stand_on_road(start, LINE + 0.6, 0.0)
	for side: float in [-1.0, 1.0]:
		RoomKit.flat_box(start, Vector3(0.6, 5.6, 0.6), Vector3(side * 4.5, 2.3, 0.0), Color("ff914f"))
	for index: int in 12:
		RoomKit.flat_box(start, Vector3(0.78, 0.8, 0.4), Vector3((float(index) - 5.5) * 0.8, 5.2, 0.0), Color("fff6e6") if index % 2 == 0 else Color("56b9f7"))
	# The finish.
	var end := Node3D.new()
	add_child(end)
	end.position = course.spot_at(0, goal)
	var way: Vector3 = course.main.ahead
	end.rotation.y = atan2(-way.z, way.x)
	RoomKit.finish_arch(end, 0.0, 0.0, course.main.wide() + 0.4)
	var pillow: MeshInstance3D = RoomKit.prop(self, "pillow", course.spot_at(0, course.main.long, 0.0, 0.4) + way * 0.9, rad_to_deg(atan2(way.x, way.z)), 2.9)
	pillow.rotation.x = -0.9
	# The hoop over the last gap, on two strings.
	var lip: float = course.starts["gap 3"]
	var from: Vector3 = course.spot_at(0, lip - 0.6)
	way = Vector3(course.main.ahead.x, 0.0, course.main.ahead.z).normalized()
	var hanging := Node3D.new()
	hanging.position = from + way * 4.6 + Vector3.UP * 1.9
	hanging.rotation.y = atan2(way.x, way.z)
	add_child(hanging)
	var ring := TorusMesh.new()
	ring.inner_radius = 2.9
	ring.outer_radius = 3.45
	ring.rings = 40
	ring.ring_segments = 10
	var hoop := MeshInstance3D.new()
	hoop.mesh = ring
	hoop.material_override = Look.glow_material(Color("ffc93c"), 0.55)
	hoop.rotation.x = PI / 2.0
	hanging.add_child(hoop)
	for side: float in [-1.0, 1.0]:
		_drum(hanging, 0.05, 50.0, Vector3(side * 2.2, 27.2, 0.0), Color("fff6e6"))


## A clear ball with two bands, so you see it roll.
func _make_shell(ball: Ball) -> void:
	var color: Color = seat_color(ball.seat)
	var sphere := SphereMesh.new()
	sphere.radius = BALL
	sphere.height = BALL * 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	ball.glass = ShaderMaterial.new()
	ball.glass.shader = load("res://shaders/block_bubble.gdshader")
	ball.glass.set_shader_parameter("main_color", color.lightened(0.25))
	ball.glass.set_shader_parameter("power", 1.0)
	ball.shell = MeshInstance3D.new()
	ball.shell.mesh = sphere
	ball.shell.material_override = ball.glass
	ball.shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball.shell.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(ball.shell)
	var tool := SurfaceTool.new()
	for turn: int in 2:
		var hoop := TorusMesh.new()
		hoop.inner_radius = BALL - 0.035
		hoop.outer_radius = BALL + 0.035
		hoop.rings = 36
		hoop.ring_segments = 6
		tool.append_from(hoop, 0, Transform3D(Basis.from_euler(Vector3(PI / 2.0 * float(turn), 0.0, 0.44)), Vector3.ZERO))
	ball.bands = MeshInstance3D.new()
	ball.bands.mesh = tool.commit()
	ball.bands.material_override = Look.toy_material(color.lightened(0.2), 0.35)
	ball.shell.add_child(ball.bands)


## Whom this screen looks at: whoever plays here, or the leader.
func _watched_ball() -> Ball:
	if star >= 0 and balls.has(star):
		return balls[star]
	if not Session.demo:
		var best: Ball = null
		for seat: int in balls:  # with several people at one screen: the first of them
			var alien: Alien = alien_of(seat)
			if alien != null and is_me(alien) and (best == null or balls[seat].place < best.place):
				best = balls[seat]
		if best != null:
			return best
	for seat: int in balls:
		if balls[seat].place == 1:
			return balls[seat]
	return null


func _process(delta: float) -> void:
	var watched: Ball = _watched_ball()
	for thing: Thing in things:
		_draw_thing(thing)
	_move_camera(watched, delta)
	for thing: Thing in things:
		_clear_view(thing, watched, delta)
	for seat: int in balls:
		var alien: Alien = alien_of(seat)
		if alien != null:
			_draw_ball(alien, balls[seat], watched, delta)
	_bar.visible = phase == Phase.PLAYING
	_bar.queue_redraw()


func _draw_thing(thing: Thing) -> void:
	if thing.kind == Kind.PIN:
		return
	var late: float = (1.0 - Engine.get_physics_interpolation_fraction()) * get_physics_process_delta_time()
	var side: float = thing_at(thing, elapsed - late)
	if thing.kind == Kind.DRAWER:
		thing.node.position = course.spot_at(0, thing.way, side)
		return
	thing.node.position = course.spot_at(0, thing.way, side, YOYO_SIZE + 0.12 + 0.02 * side * side)
	var way: Vector3 = course.main.ahead
	thing.node.rotation = Vector3(0.0, atan2(-way.x, -way.z), atan(side / 26.0))


## What you have just passed must not hang between your camera and you.
func _clear_view(thing: Thing, watched: Ball, delta: float) -> void:
	if thing.kind == Kind.PIN:
		return
	var in_front: bool = watched != null and phase == Phase.PLAYING and watched.way > thing.way + 0.6 and watched.way < thing.way + 11.0
	var was: float = thing.clear
	thing.clear = move_toward(thing.clear, 1.0 if in_front else 0.0, 6.0 * delta)
	if thing.clear != was:
		if thing.parts.is_empty():
			for node: Node in thing.node.get_children():
				thing.parts.append(node as GeometryInstance3D)
		for part: GeometryInstance3D in thing.parts:
			part.transparency = thing.clear * 0.85
	thing.node.visible = not (in_front and thing.clear >= 1.0)


func _draw_ball(alien: Alien, ball: Ball, watched: Ball, delta: float) -> void:
	var at: Vector3 = alien.picture_position() + Vector3.UP * FEET
	var mine: bool = ball == watched
	var moved: Vector3 = at - ball.drawn_at if ball.drawn_at.is_finite() else Vector3.ZERO
	ball.drawn_at = at
	if moved.length() > 0.0005 and moved.length() < 1.5:
		var axis: Vector3 = ball.above.cross(moved)
		if axis.length() > 0.0001:
			ball.shell.global_basis = (Basis(axis.normalized(), moved.length() / BALL) * ball.shell.global_basis).orthonormalized()
	ball.shell.global_position = at
	# Right through each other: whoever is in our ball, or between us and our camera, is only a hint of a ball.
	var clear: float = 1.0
	var near: bool = false
	if not mine and watched != null:
		var eye: Vector3 = _camera.global_position
		var own: Vector3 = alien_of(watched.seat).picture_position() + Vector3.UP * FEET if alien_of(watched.seat) != null else watched.at
		var gap: float = at.distance_to(own)
		var part: float = clampf((at - eye).dot(own - eye) / maxf(eye.distance_squared_to(own), 0.01), 0.0, 1.0)
		var off: float = at.distance_to(eye.lerp(own, part))
		near = off < 1.5 and part < 0.98 or at.distance_to(eye) < 3.2
		clear = 0.22 if near else clampf(remap(gap, 1.0, 2.6, 0.3, 1.0), 0.3, 1.0)
	ball.clear = move_toward(ball.clear, clear, 5.0 * delta)
	ball.glass.set_shader_parameter("power", ball.clear)
	ball.bands.visible = ball.clear > 0.45
	alien.picture().visible = ball.clear > 0.45
	alien.nameless = mine or near or (watched != null and _camera.global_position.distance_to(at) < 6.0)
	var place: String = ORDINALS[clampi(ball.place - 1, 0, 7)]
	alien.set_tag(place if not alien.nameless and phase == Phase.PLAYING else "", seat_color(ball.seat).lightened(0.35), 1.7)
	_react_to(alien, ball, mine, at)


## Sounds and sparks. Only what is seen to change, so every machine makes its own.
func _react_to(alien: Alien, ball: Ball, mine: bool, at: Vector3) -> void:
	var quiet: float = 0.0 if mine else -13.0
	if ball.hits != ball.seen_hits:
		ball.seen_hits = ball.hits
		Sfx.play("bump", -3.0 + quiet, 1.1)
		if mine:
			add_shake(0.35)
			alien.rumble(0.5, 0.4, 0.14)
	if ball.grounded != ball.seen_ground:
		ball.seen_ground = ball.grounded
		if ball.grounded and ball.drop < -6.0:
			Fx.dust(self, at - Vector3.UP * BALL * 0.8, Color(1.0, 0.98, 0.92, 0.55), 10)
			Sfx.play("land", -4.0 + quiet, 0.8)
			if mine:
				add_shake(clampf(-ball.drop * 0.035, 0.0, 0.5))
				alien.rumble(0.3, 0.5, 0.12)
		if ball.grounded:
			ball.drop = 0.0
	if (ball.dash > 0.0) != ball.seen_dash:
		ball.seen_dash = ball.dash > 0.0
		if ball.seen_dash:
			Sfx.play("dive", -4.0 + quiet, 0.85)
			Fx.burst(self, at, seat_color(ball.seat).lightened(0.4), 14, 6.0, -ball.speed.normalized())
			alien.rumble(0.4, 0.2, 0.15)
	if ball.road != ball.seen_road:
		ball.seen_road = ball.road
		if mine and ball.road > 0 and phase == Phase.PLAYING:
			Fx.popup(self, at + ball.speed.normalized() * 7.0 + Vector3.UP * 1.6, "SHORT CUT!", Brand.TITLE, 120)
			Sfx.play("pick", -5.0)
	if ball.backs != ball.seen_backs:
		ball.seen_backs = ball.backs
		Fx.burst(self, at, seat_color(ball.seat).lightened(0.3), 16, 5.0)
		Sfx.play("pop", -4.0 + quiet)
	if ball.flag != ball.seen_flag:
		ball.seen_flag = ball.flag
		if mine and phase == Phase.PLAYING:
			Sfx.play("tick", -4.0, 1.3)
		if mine:
			for index: int in _pennants.instance_count:
				_pennants.set_instance_color(index, Color("ffc93c") if index / 2 < ball.flag else Color("f4f0ff"))
	if ball.finish >= 0.0 and not ball.seen_finish:
		ball.seen_finish = true
		Fx.burst(self, at + Vector3.UP * 0.6, Color("ffc93c"), 26, 8.0)
		Fx.popup(self, at + Vector3.UP * 2.0, "FIRST!" if ball.place == 1 else ORDINALS[clampi(ball.place - 1, 0, 7)] + "!", Brand.TITLE, 130)
		Sfx.play("score", -2.0 + quiet * 0.5)


## Behind your own ball, on the road as well: so it comes along through every bend and is never inside a toy.
func _move_camera(ball: Ball, delta: float) -> void:
	if ball == null or alien_of(ball.seat) == null:
		return
	var at: Vector3 = alien_of(ball.seat).picture_position() + Vector3.UP * FEET
	var road: RollCourse.Road = course.roads[ball.road]
	road.look(at, ball.along)
	var along: float = road.along
	var side: float = _aside.smooth(clampf(road.side, -3.4, 3.4), 0.1, delta)
	var high: float = clampf(road.high - BALL, 0.0, 5.0)
	var fast: float = clampf((ball.speed.length() - 7.0) / 8.0, 0.0, 1.0)
	# In a bend to the outside a little: you see more of the road, and nothing that stands in the middle of the spiral.
	var out: float = _swing.smooth(clampf(road.bend[road.index] * -16.0, -1.8, 1.8), 0.35, delta)
	var from: Vector3
	var to: Vector3
	var wide: float = camera_wide + camera_fast * fast
	if phase == Phase.FINISHED or ball.finish >= 0.0:
		# From the front, to see the dance.
		from = course.spot_at(ball.road, along + 6.4, side * 0.5) + Vector3.UP * 3.0
		to = at + Vector3.UP * 0.3
		wide = 55.0
	else:
		from = course.spot_at(ball.road, along - camera_back - 0.8 * fast, side * 0.72 + out) + Vector3.UP * (camera_high + high * 0.55)
		to = at.lerp(course.spot_at(ball.road, along + camera_ahead, side * 0.35, BALL), 0.55) + Vector3.UP * 0.5
		if ball.lost > 0.0:  # look after it as it drops
			to = at
	if phase == Phase.FINISHED and _shown_phase != Phase.FINISHED:
		_look_from.fresh = true
		_look_to.fresh = true
	_shown_phase = phase
	_look_from.follow(from, 0.09, delta, 18.0)
	_look_to.follow(to, 0.06, delta, 18.0)
	_camera.fov = _wide.smooth(wide, 0.17, delta)
	var strength: float = _trauma * _trauma * Options.shake * 0.35
	var t: float = Time.get_ticks_msec() * 0.06
	_camera_home = _look_from.at
	_camera.look_at_from_position(_look_from.at + Vector3(_noise.get_noise_1d(t), _noise.get_noise_1d(t + 100.0), 0.0) * strength, _look_to.at)
	_confetti.position = _look_from.at.lerp(_look_to.at, 0.9) + Vector3.UP * 4.0


## At the top, under your place: the whole course as a line, with everybody on it.
func _build_bar() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_bar = Control.new()
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_bar.offset_left = -230.0
	_bar.offset_right = 230.0
	_bar.offset_top = 124.0
	_bar.offset_bottom = 146.0
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	layer.add_child(_bar)


func _draw_bar() -> void:
	var wide: float = _bar.size.x
	var middle: float = _bar.size.y / 2.0
	var back := StyleBoxFlat.new()
	back.bg_color = Brand.PLATE
	back.set_corner_radius_all(8)
	_bar.draw_style_box(back, Rect2(-10.0, middle - 7.0, wide + 20.0, 14.0))
	var watched: Ball = _watched_ball()
	if watched != null:
		_bar.draw_line(Vector2(0.0, middle), Vector2(wide * clampf(watched.way / goal, 0.0, 1.0), middle), Brand.GOLD, 4.0)
	for index: int in range(1, course.flags.size()):
		_bar.draw_circle(Vector2(wide * course.flags[index] / goal, middle), 2.2, Color(1.0, 1.0, 1.0, 0.5))
	for seat: int in balls:
		var ball: Ball = balls[seat]
		if ball != watched:
			_bar.draw_circle(Vector2(wide * clampf(ball.way / goal, 0.0, 1.0), middle), 6.0, Brand.INK)
			_bar.draw_circle(Vector2(wide * clampf(ball.way / goal, 0.0, 1.0), middle), 4.6, seat_color(seat))
	if watched != null:
		var spot := Vector2(wide * clampf(watched.way / goal, 0.0, 1.0), middle)
		_bar.draw_circle(spot, 10.0, Color.WHITE)
		_bar.draw_circle(spot, 7.4, seat_color(watched.seat))
