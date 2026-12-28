class_name BlasterCoaster
extends Minigame
## Blaster Coaster: everybody rides the same toy train through a giant bedroom and shoots foam darts at the pests along the track.
##
## The ride is a sum of the seconds since the start (CoasterRide), so every machine knows where the train and every target is.
## Whoever shoots decides on their own screen what they hit; the host checks whether that can be true and hands out the points.
## So a slow connection never makes you miss, and nobody has to wait to see what their dart did.

const Kind := CoasterRide.Kind
const FONT: String = "res://assets/fonts/fredoka_bold.tres"
const MODELS: PackedStringArray = ["target_board", "dust_bunny", "windup_mouse", "alarm_clock", "zed", "gold_star", "sock_monster"]
const PUFFS: Array[Color] = [Color("ff5a4f"), Color("c9bce2"), Color("ff7a5c"), Color("2fb7a6"), Color("8fb4ff"), Color("ffc531"), Color("8f74f0")]
const ROW: float = 2.5  # metres from one row of the train to the next
const ASIDE: float = 0.88
const DARTS: int = 28
const NOBODY: int = 65535
const CLAIM_SHOT: int = 1
const CLAIM_DUCK: int = 2
const CLOCKWORK: float = 400.0  # a second is this many steps in a claim
const AIM_STEPS: float = 20000.0
const AIM_TOP: float = 0.52
const AIM_LOW: float = -0.46

@export_group("Blaster")
## Darts a second while you hold the button.
@export_range(1.0, 10.0, 0.5) var shots_per_second: float = 5.0
## Darts in the blaster.
@export_range(3, 30, 1) var magazine: int = 10
## Seconds without a shot before it starts to refill by itself.
@export_range(0.05, 2.0, 0.05) var refill_after: float = 0.35
## Darts a second that come back then.
@export_range(1.0, 40.0, 1.0) var refill_speed: float = 14.0
## Shot empty: this many seconds nothing, then it is full again.
@export_range(0.2, 3.0, 0.1) var reload_seconds: float = 1.1
## How generous a hit is: 1 = the dart has to touch it.
@export_range(0.5, 2.0, 0.05) var hit_ease: float = 1.15
@export_group("Aiming")
## How fast the crosshair goes right after you push the stick, and after holding it for a moment (1 = middle to the edge in a second).
@export_range(0.2, 3.0, 0.05) var aim_start_speed: float = 0.75
@export_range(0.5, 5.0, 0.05) var aim_full_speed: float = 1.9
## Help: this much slower over a target (0 = no help).
@export_range(0.0, 0.9, 0.05) var aim_stick: float = 0.5
## Help: the crosshair goes along with the target it is on (1 = all the way).
@export_range(0.0, 1.0, 0.05) var aim_follow: float = 0.8
@export_group("Points")
## Bullseye, dust bunny, mouse, alarm clock (each of three darts), Z, golden star, sock monster (each dart).
@export var worth: Array[int] = [10, 10, 20, 10, 10, 50, 5]
## So many hits in a row for double, and for triple.
@export_range(2, 20, 1) var chain_double: int = 5
@export_range(4, 40, 1) var chain_triple: int = 12
@export_group("Ducking")
## Seconds you stay down.
@export_range(0.3, 1.5, 0.05) var duck_seconds: float = 0.7
## Seconds before it that the warning comes.
@export_range(0.5, 3.0, 0.1) var warn_seconds: float = 1.6
## Points you lose when you did not duck.
@export_range(0, 50, 5) var bonk_points: int = 10
@export_group("Ride")
@export_range(3.0, 10.0, 0.1) var climb_speed: float = 5.6
@export_range(6.0, 20.0, 0.1) var top_speed: float = 12.4
@export_range(3.0, 12.0, 0.1) var slow_speed: float = 6.4
## How many targets there are with 2, 3, 4 and 8 players (1 = as written in CoasterRide).
@export var targets_by_crowd: Vector4 = Vector4(0.75, 0.9, 1.05, 1.9)
## Darts the sock monster takes for every player.
@export_range(5, 60, 1) var boss_darts_each: int = 15
@export_group("Camera")
@export_range(50.0, 85.0, 1.0) var camera_fov: float = 66.0
## Share of the rails' lean that the picture leans, and the most it does (degrees).
@export_range(0.0, 1.0, 0.05) var camera_lean: float = 0.35
@export_range(0.0, 25.0, 1.0) var camera_lean_most: float = 10.0
@export_group("")


class Rider extends RefCounted:
	var row: float = 0.0
	var side: float = 0.0
	var points: int = 0
	var chain: int = 0
	var aim: Vector2 = Vector2.ZERO
	var aim_goal: Vector2 = Vector2.ZERO  # what the host said, for somebody else's blaster
	var held: float = 0.0  # seconds the stick has been pushed
	var speed: Vector2 = Vector2.ZERO
	var on: int = -1  # the target under the crosshair
	var on_aim: Vector2 = Vector2.ZERO
	var firing: bool = false  # a computer player holds the button
	var tap: bool = false
	var wait: float = 0.0
	var idle: float = 0.0
	var darts: float = 10.0
	var reload: float = 0.0
	var duck_from: float = -9.0
	var dizzy_from: float = -9.0
	var next_bar: int = 0
	var shots: int = 0
	var last_target: int = NOBODY
	var last_shot: float = -9.0
	var claims: PackedFloat32Array = []  # when a friend's last shots were, to see that nobody shoots faster than the blaster can
	# Counted for the tests and for tuning.
	var hits: int = 0
	var bonks: int = 0
	# The picture.
	var body: Node3D
	var gun: Node3D
	var kick: float = 0.0
	var crouch := Spring.new()
	var seen_shots: int = 0
	var seen_duck: float = -9.0
	var seen_dizzy: float = -9.0
	# Computer player.
	var goal: int = -1
	var react: float = 0.0
	var miss: Vector2 = Vector2.ZERO
	var plan_bar: int = -1
	var plan_duck: float = 0.0


class Dart extends RefCounted:
	var node: MeshInstance3D
	var from: Vector3
	var way: Vector3
	var target: int = -1
	var age: float = 9.0
	var flight: float = 0.1
	var text: String = ""
	var color: Color
	var mine: bool = false


var ride: CoasterRide
var elapsed: float = 0.0
var riders: Dictionary[int, Rider] = {}
## By target: the second it was finished (-1 = still there), and the darts it has taken.
var dead: PackedFloat32Array = []
var taken: PackedInt32Array = []
var boss_left: int = 1
var boss_all: int = 1
var _guess: PackedFloat32Array = []  # a friend's own screen: finished here, but the host has not said so yet
var _open: Array[int] = []  # what can be hit about now
var _places: Dictionary[int, Vector3] = {}
# The picture.
var _nodes: Array[Node3D] = []
var _labels: Array[Label3D] = []
var _gone: PackedByteArray = []
var _wobble: PackedFloat32Array = []
var _bars: Array[Node3D] = []
var _shelves: Array[Node3D] = []
var _shelf_left: PackedInt32Array = []
var _shelf_up: PackedFloat32Array = []
var _heard: int = 0  # joints of the rails we have rattled over
var _was_climbing: bool = true
var _darts: Array[Dart] = []
var _hud: CoasterHud
var _dip := Spring.new()
var _wide := Spring.new(62.0)
var _lean := Spring.new()
var _seen_drowsy: float = -9.0
var _warned: int = -1
var _parade: float = 0.0  # how much the camera is in front of the train instead of behind us


func title() -> String:
	return "BLASTER COASTER"


func rules() -> String:
	return "Shoot the bedroom pests from a roller coaster!\nHits in a row count double, then triple, until you miss.\nDuck when the sign says so.\nThe last stretch pays double."


func controls() -> Array:
	return [["move", "Aim"], ["shove", "Shoot: hold it"], ["lunge", "Duck"]]


func duration() -> float:
	return _ride().seconds


func mood() -> String:
	return "day"


func allows_block() -> bool:
	return false


func marks_you() -> bool:
	return false  # the camera sits behind you


func team_ring() -> float:
	return 0.0


func room_size() -> float:
	return 1.0


func intro_seconds(_after_guide: bool) -> float:
	return 4.0


func camera_from() -> Vector3:
	return Vector3(16.0, 8.0, 26.0)


func camera_target() -> Vector3:
	return Vector3(30.0, 4.0, 32.0)


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for slot: int in crowd:
		var place: Vector2 = _place_in_train(slot)
		spots.append(_ride().seat(_ride().start_along - place.x, place.y).origin)
	return spots


## Row (metres behind the middle of the train) and side of the car of the one with this number. Two next to each other.
func _place_in_train(slot: int) -> Vector2:
	var rows: int = ceili(float(crowd) / 2.0)
	var row: int = slot / 2
	var alone: bool = row == rows - 1 and crowd % 2 == 1
	return Vector2((float(row) - float(rows - 1) / 2.0) * ROW, 0.0 if alone else (ASIDE if slot % 2 == 1 else -ASIDE))


## Everybody needs it before the map is there: the aliens for their places, the clock for its seconds.
func _ride() -> CoasterRide:
	if ride == null:
		ride = CoasterRide.bedroom()
		ride.climb_speed = climb_speed
		ride.top_speed = top_speed
		ride.slow_speed = slow_speed
		ride.build(by_crowd(targets_by_crowd.x, targets_by_crowd.y, targets_by_crowd.z, targets_by_crowd.w))
		dead.resize(ride.targets.size())
		dead.fill(-1.0)
		_guess = dead.duplicate()
		taken.resize(ride.targets.size())
		boss_all = boss_darts_each * crowd
		boss_left = boss_all
	return ride


# ---- Shooting (whoever sits at this machine, and the computer players) -------------------------------------

## Is it this machine that aims and shoots for this one?
func _drives(alien: Alien) -> bool:
	return alien.is_mine() if not is_authority() else alien.controller == Alien.Controller.LOCAL or Session.is_bot(alien.player_index)


## Everybody sees and shoots as if their own car were the middle one, and every screen draws the train round its own car
## (_seen_row). So a car in front does not get to a target first: the place in the train does not matter.
func eye_of(rider: Rider, time: float) -> Transform3D:
	return _ride().eye(_ride().along_at(time), rider.side * 0.5)


## Metres behind the middle where this car is drawn on this screen.
func _seen_row(rider: Rider) -> float:
	var mine: Rider = watched_rider()
	return rider.row - (mine.row if mine != null else 0.0)


func alive(index: int, time: float) -> bool:
	var target: CoasterRide.Target = ride.targets[index]
	if dead[index] >= 0.0 or _guess[index] >= 0.0 or time < target.from or time > target.till:
		return false
	if target.kind == Kind.ZED:  # it never left when its clock was finished before
		var clock: int = target.parent
		return dead[clock] < 0.0 and _guess[clock] < 0.0 or maxf(dead[clock], _guess[clock]) > target.from
	return target.kind != Kind.BOSS or boss_left > 0


## How far off the aim may be (as a tangent) and still hit this one.
func reach_of(index: int, away: float) -> float:
	return CoasterRide.SIZE[ride.targets[index].kind] * hit_ease / maxf(away, 4.0) + 0.006


func _look_what_is_open() -> void:
	_open.clear()
	for index: int in ride.targets.size():
		if alive(index, elapsed):
			_open.append(index)
			_places[index] = ride.place_of(index, elapsed)


## The target this aim hits, -1 = none. `ease`: a little more than 1 looks for what is almost hit.
func aimed_at(rider: Rider, ease: float = 1.0) -> int:
	var now: Transform3D = eye_of(rider, elapsed)
	var best: int = -1
	var closest: float = ease
	for index: int in _open:
		var off: float = CoasterRide.aim_at(now, _places[index]).distance_to(rider.aim) / reach_of(index, now.origin.distance_to(_places[index]))
		if off < closest:
			closest = off
			best = index
	return best


func is_ducking(rider: Rider, time: float) -> bool:
	return time >= rider.duck_from and time < rider.duck_from + duck_seconds


func _drive_rider(alien: Alien, rider: Rider, delta: float) -> void:
	var person: bool = not Session.is_bot(alien.player_index)
	rider.wait = maxf(rider.wait - delta, 0.0)
	rider.idle += delta
	if rider.reload > 0.0:
		rider.reload -= delta
		if rider.reload <= 0.0:
			rider.darts = float(magazine)
			if is_me(alien):
				Sfx.play("clack", -8.0, 1.2)
	elif rider.idle > refill_after:
		rider.darts = minf(rider.darts + refill_speed * delta, float(magazine))
	var wants: bool = rider.firing or rider.tap
	if person and PlayerInput.can_press():
		wants = wants or Input.is_action_pressed(PlayerInput.action_name(alien.input_player, "shove"))
		if not is_authority() and (Input.is_action_just_pressed(PlayerInput.action_name(0, "lunge")) or Input.is_action_just_pressed(PlayerInput.action_name(0, "jump"))):
			duck(alien.player_index)
	if wants and rider.wait <= 0.0 and rider.reload <= 0.0 and not is_ducking(rider, elapsed):
		rider.tap = false
		_shoot(alien.player_index, rider)
	_meet_bars(rider, elapsed)


func _shoot(seat: int, rider: Rider) -> void:
	var target: int = aimed_at(rider)
	rider.wait = 1.0 / shots_per_second
	rider.idle = 0.0
	rider.darts -= 1.0
	if rider.darts < 1.0:
		rider.reload = reload_seconds
	rider.shots = (rider.shots + 1) & 255
	rider.last_target = target if target >= 0 else NOBODY
	rider.last_shot = elapsed
	if is_authority():
		_settle(rider, elapsed, target)
		return
	var data := PackedByteArray()
	data.resize(9)
	data.encode_u8(0, CLAIM_SHOT)
	data.encode_u16(1, clampi(roundi(elapsed * CLOCKWORK), 0, 65535))
	data.encode_u16(3, rider.last_target)
	data.encode_s16(5, roundi(rider.aim.x * AIM_STEPS))
	data.encode_s16(7, roundi(rider.aim.y * AIM_STEPS))
	net_world.send_claim(data)
	# Here it has happened already; the host only says how many points we have.
	if target < 0:
		rider.chain = 0
		return
	rider.chain += 1
	taken[target] += 1
	if ride.targets[target].kind != Kind.BOSS and taken[target] >= CoasterRide.hits_of(ride.targets[target].kind):
		_guess[target] = elapsed


func duck(seat: int) -> void:
	var rider: Rider = riders.get(seat)
	if rider == null or phase != Phase.PLAYING or elapsed < rider.duck_from + duck_seconds + 0.12:
		return
	rider.duck_from = elapsed
	if not is_authority():
		var data := PackedByteArray([CLAIM_DUCK, 0, 0])
		data.encode_u16(1, clampi(roundi(elapsed * CLOCKWORK), 0, 65535))
		net_world.send_claim(data)


# ---- Rules (host) --------------------------------------------------------------------------------------------

func multiplier(rider: Rider) -> int:
	return 3 if rider.chain >= chain_triple else (2 if rider.chain >= chain_double else 1)


func is_double(time: float) -> bool:
	return time >= ride.boss_from


## What one dart is worth to this rider now.
func worth_of(index: int, rider: Rider, time: float) -> int:
	return worth[ride.targets[index].kind] * multiplier(rider) * (2 if is_double(time) else 1)


## A shot that really happened: at this second of the ride, at this target (-1 = nothing).
func _settle(rider: Rider, time: float, index: int) -> void:
	if index < 0:
		rider.chain = 0
		return
	var kind: Kind = ride.targets[index].kind
	if kind == Kind.BOSS:
		if boss_left <= 0:
			return
		boss_left -= 1
		if boss_left == 0:
			dead[index] = time
	else:
		if dead[index] >= 0.0 and time > dead[index]:
			return  # somebody was faster: no points, but the chain stays
		taken[index] += 1
		if taken[index] >= CoasterRide.hits_of(kind) and dead[index] < 0.0:
			dead[index] = time
	rider.chain += 1
	rider.hits += 1
	rider.points = mini(rider.points + worth_of(index, rider, time), 65000)


## Host: a friend's screen says "I shot" or "I ducked". Believed when it can be true.
func _on_claimed(alien: Alien, data: PackedByteArray) -> void:
	var rider: Rider = riders.get(alien.player_index)
	if rider == null or phase != Phase.PLAYING or data.size() < 3 or _drives(alien):
		return
	var time: float = float(data.decode_u16(1)) / CLOCKWORK
	if time < elapsed - 1.2 or time > elapsed + 0.3:
		return
	if data.decode_u8(0) == CLAIM_DUCK:
		if time >= rider.duck_from + duck_seconds:
			rider.duck_from = time
		return
	if data.decode_u8(0) != CLAIM_SHOT or data.size() < 9 or not _can_have_shot(rider, time):
		return
	var index: int = data.decode_u16(3)
	rider.aim_goal = Vector2(data.decode_s16(5), data.decode_s16(7)) / AIM_STEPS
	rider.shots = (rider.shots + 1) & 255
	rider.last_target = index if index < ride.targets.size() else NOBODY
	if index == NOBODY:
		_settle(rider, time, -1)
	elif index < ride.targets.size() and _can_have_hit(rider, time, index, rider.aim_goal):
		_settle(rider, time, index)


## Not faster than the blaster shoots, and not more darts than it holds.
func _can_have_shot(rider: Rider, time: float) -> bool:
	var count: int = rider.claims.size()
	if count > 0 and time < rider.claims[count - 1] + 0.75 / shots_per_second:
		return false
	var most: int = magazine + 4
	if count >= most and time < rider.claims[count - most] + float(magazine) / shots_per_second + refill_after:
		return false
	if time >= rider.duck_from + 0.05 and time < rider.duck_from + duck_seconds - 0.05:
		return false
	rider.claims.append(time)
	if count > most:
		rider.claims.remove_at(0)
	return true


func _can_have_hit(rider: Rider, time: float, index: int, aim: Vector2) -> bool:
	var target: CoasterRide.Target = ride.targets[index]
	if time < target.from - 0.1 or time > target.till + 0.1 or absf(aim.x) > 1.6 or absf(aim.y) > 0.8:
		return false
	if target.kind == Kind.ZED and dead[target.parent] >= 0.0 and dead[target.parent] < target.from - 0.3:
		return false
	var now: Transform3D = eye_of(rider, time)
	var place: Vector3 = ride.place_of(index, time)
	return CoasterRide.aim_at(now, place).distance_to(aim) < reach_of(index, now.origin.distance_to(place)) * 1.3 + 0.02


## `time`: up to when we know what this rider did.
func _meet_bars(rider: Rider, time: float) -> void:
	while rider.next_bar < ride.bridges.size() and time >= bar_time(rider.next_bar) + 0.02:
		var when: float = bar_time(rider.next_bar)
		rider.next_bar += 1
		if when >= rider.duck_from - 0.02 and when <= rider.duck_from + duck_seconds + 0.02:
			continue
		rider.dizzy_from = when
		rider.chain = 0
		rider.bonks += 1
		if is_authority():
			rider.points = maxi(rider.points - bonk_points, 0)


func bar_time(index: int) -> float:
	return ride.time_at(ride.bridges[index].along)


func on_aliens_ready() -> void:
	net_world.claimed.connect(_on_claimed)
	for alien: Alien in net_world.alien_list():
		var place: Vector2 = _place_in_train(slot_of(alien.player_index))
		var rider := Rider.new()
		rider.row = place.x
		rider.side = place.y
		rider.darts = float(magazine)
		riders[alien.player_index] = rider
		alien.steered = true
		alien.led = true
		alien.respawn_on_fall = false
		alien.riding = true
		alien.pressed.connect(_on_pressed)
		_make_car(alien, rider)
	_place_aliens()


func _on_pressed(alien: Alien, action: String) -> void:
	var rider: Rider = riders.get(alien.player_index)
	if rider == null or phase != Phase.PLAYING or not _drives(alien):
		return
	if action == "shove":
		rider.tap = true
	elif action == "lunge" or action == "jump":
		duck(alien.player_index)


func tick_host(delta: float) -> void:
	elapsed = minf(elapsed + delta, ride.seconds)
	_look_what_is_open()
	for seat: int in riders.keys():
		var alien: Alien = alien_of(seat)
		if alien == null:
			riders.erase(seat)
			continue
		if _drives(alien):
			_drive_rider(alien, riders[seat], delta)
		else:
			_meet_bars(riders[seat], elapsed - 0.45)  # their word about it may still be on its way


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in riders:
		result[seat] = float(riders[seat].points)
	return result


# ---- Online ------------------------------------------------------------------------------------------------------

## Ten bytes for a rider, a bit for every target.
func collect_state() -> Dictionary:
	var bytes := PackedByteArray()
	bytes.resize(riders.size() * 10)
	var at: int = 0
	for seat: int in riders:
		var rider: Rider = riders[seat]
		bytes.encode_u8(at, seat)
		bytes.encode_u8(at + 1, rider.shots)
		bytes.encode_s8(at + 3, clampi(roundi(rider.aim.x * 100.0), -127, 127))
		bytes.encode_s8(at + 4, clampi(roundi(rider.aim.y * 100.0), -127, 127))
		bytes.encode_u16(at + 5, rider.points)
		bytes.encode_u8(at + 7, mini(rider.chain, 255))
		bytes.encode_u16(at + 8, rider.last_target)
		bytes.encode_u8(at + 2, int(is_ducking(rider, elapsed)) | int(elapsed < rider.dizzy_from + 1.0) << 1)
		at += 10
	var bits := PackedByteArray()
	bits.resize(ceili(float(dead.size()) / 8.0))
	var clocks := PackedByteArray()
	for index: int in dead.size():
		if dead[index] >= 0.0:
			bits[index / 8] |= 1 << (index % 8)
		if ride.targets[index].kind == Kind.CLOCK:
			clocks.append(mini(taken[index], 3))
	return {"r": bytes, "d": bits, "c": clocks, "b": boss_left, "e": elapsed}


func apply_state(game_state: Dictionary) -> void:
	_ride()
	var trip: float = minf(float(Net.stats.trip_ms()) / 1000.0, 0.6)
	var goal: float = (game_state.get("e", elapsed) as float) + (trip / 2.0 if phase == Phase.PLAYING else 0.0)
	# Our own clock runs by itself; it is only pulled along, gently, so that the ride never stutters.
	elapsed = goal if absf(goal - elapsed) > 0.5 or phase != Phase.PLAYING else elapsed + (goal - elapsed) * 0.04
	boss_left = game_state.get("b", boss_left) as int
	var bits: PackedByteArray = game_state.get("d", PackedByteArray())
	var clocks: PackedByteArray = game_state.get("c", PackedByteArray())
	var clock: int = 0
	for index: int in mini(dead.size(), bits.size() * 8):
		if bits[index / 8] >> (index % 8) & 1 and dead[index] < 0.0:
			dead[index] = _guess[index] if _guess[index] >= 0.0 else elapsed
		if _guess[index] >= 0.0 and dead[index] < 0.0 and elapsed > _guess[index] + trip + 0.6:
			_guess[index] = -1.0  # the host did not believe us: it is still there
			taken[index] = 0
			_gone[index] = 0
		if ride.targets[index].kind == Kind.CLOCK:
			if clock < clocks.size():
				taken[index] = maxi(taken[index], clocks[clock])
			clock += 1
	var bytes: PackedByteArray = game_state.get("r", PackedByteArray())
	var known: Array[int] = []
	for at: int in range(0, bytes.size() - 9, 10):
		var seat: int = bytes.decode_u8(at)
		var rider: Rider = riders.get(seat)
		if rider == null:
			continue
		known.append(seat)
		rider.points = bytes.decode_u16(at + 5)
		if alien_of(seat) == my_alien():
			if elapsed > rider.last_shot + trip + 0.4:
				rider.chain = bytes.decode_u8(at + 7)
			continue
		rider.shots = bytes.decode_u8(at + 1)
		rider.last_target = bytes.decode_u16(at + 8)
		rider.aim_goal = Vector2(bytes.decode_s8(at + 3), bytes.decode_s8(at + 4)) / 100.0
		rider.chain = bytes.decode_u8(at + 7)
		var flags: int = bytes.decode_u8(at + 2)
		if flags & 1 and not is_ducking(rider, elapsed):
			rider.duck_from = elapsed
		if flags & 2 and elapsed > rider.dizzy_from + 1.2:
			rider.dizzy_from = elapsed
	if not bytes.is_empty():
		for seat: int in riders.keys():
			if not known.has(seat):
				riders.erase(seat)


# ---- Computer player ------------------------------------------------------------------------------------------------

## Looks for something, needs a moment to see it, aims a little off, and shoots. Better ones are quicker and less off.
func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	var rider: Rider = riders.get(alien.player_index)
	if rider == null or phase != Phase.PLAYING:
		return
	rider.firing = false
	_plan_duck(bot, alien, rider)
	if rider.goal >= 0 and not alive(rider.goal, elapsed):
		rider.goal = -1
	if rider.goal < 0:
		rider.goal = _choose(rider)
		rider.react = bot.by_level(0.42, 0.30, 0.22) * randf_range(0.7, 1.4)
		_miss_a_little(bot, rider)
	rider.react -= delta
	if rider.goal < 0 or not _places.has(rider.goal):
		rider.aim = rider.aim.move_toward(Vector2(0.0, 0.08), 0.3 * delta)
		return
	var now: Transform3D = eye_of(rider, elapsed)
	var place: Vector3 = _places[rider.goal]
	var reach: float = reach_of(rider.goal, now.origin.distance_to(place))
	var goal: Vector2 = CoasterRide.aim_at(now, place) + rider.miss * reach
	if rider.react < 0.2:
		rider.aim = _in_frame(rider.aim.move_toward(goal, bot.by_level(1.3, 1.7, 2.3) * delta))
	if rider.react <= 0.0 and rider.aim.distance_to(goal) < 0.35 * reach and rider.wait <= 0.0:
		rider.firing = true
		rider.react = bot.by_level(0.36, 0.29, 0.24) * randf_range(0.7, 1.3)
		_miss_a_little.call_deferred(bot, rider)


func _miss_a_little(bot: Bot, rider: Rider) -> void:
	if not is_instance_valid(bot):
		return
	var off: float = bot.by_level(0.58, 0.50, 0.42) * (1.6 if drowsy(elapsed) > 0.0 or elapsed < rider.dizzy_from + 1.0 else 1.0)
	rider.miss = Vector2(randfn(0.0, off), randfn(0.0, off))


## Near the crosshair, worth much, and not everybody the same one.
func _choose(rider: Rider) -> int:
	var now: Transform3D = eye_of(rider, elapsed)
	var best: int = -1
	var most: float = 0.0
	for index: int in _open:
		var aim: Vector2 = CoasterRide.aim_at(now, _places[index])
		if absf(aim.x) > 0.9 or aim.y > AIM_TOP or aim.y < AIM_LOW:
			continue
		var good: float = (8.0 + float(worth[ride.targets[index].kind]) + (18.0 if index == ride.boss else 0.0)) / (0.25 + aim.distance_to(rider.aim)) * randf_range(0.6, 1.4)
		if good > most:
			most = good
			best = index
	return best


func _plan_duck(bot: Bot, alien: Alien, rider: Rider) -> void:
	if rider.next_bar >= ride.bridges.size():
		return
	if rider.plan_bar != rider.next_bar:
		rider.plan_bar = rider.next_bar
		var sees: bool = randf() < bot.by_level(0.55, 0.82, 0.96)
		rider.plan_duck = bar_time(rider.next_bar) - randf_range(0.15, 0.55) if sees else INF
	if elapsed >= rider.plan_duck:
		rider.plan_duck = INF
		alien.queue_action("lunge")


# ---- Everything that moves (every machine) --------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	super(delta)
	if not is_inside_tree():
		return
	if not is_authority() and phase == Phase.PLAYING and _state_known:
		elapsed = minf(elapsed + delta, ride.seconds)
		_look_what_is_open()
		for seat: int in riders:
			var alien: Alien = alien_of(seat)
			if alien != null and _drives(alien):
				_drive_rider(alien, riders[seat], delta)
	_place_aliens()


func _place_aliens() -> void:
	var along: float = ride.along_at(_final_time())
	for seat: int in riders:
		var alien: Alien = alien_of(seat)
		if alien == null:
			continue
		var place: Transform3D = ride.seat(along - _seen_row(riders[seat]), riders[seat].side)
		alien.global_position = place.origin
		alien.set_facing(-place.basis.z)


## Where a car really is in the train, the same on every screen (tests compare this).
func true_place(seat: int) -> Vector3:
	var rider: Rider = riders[seat]
	return ride.seat(ride.along_at(_final_time()) - rider.row, rider.side).origin


## Seconds of the ride, also before the start and when the game is over.
func _final_time() -> float:
	return ride.seconds if phase == Phase.FINISHED else elapsed


## The second to draw: between two steps of the physics.
func now() -> float:
	if phase != Phase.PLAYING:
		return _final_time()
	return maxf(elapsed - (1.0 - Engine.get_physics_interpolation_fraction()) * get_physics_process_delta_time(), 0.0)


## Whose eyes we look through: our own, or in a film or a game of CPUs the first one's.
func watched() -> Alien:
	if star >= 0 and riders.has(star):
		return alien_of(star)
	var mine: Alien = my_alien()
	if mine != null and riders.has(mine.player_index):
		return mine
	return alien_of(riders.keys()[0] as int) if not riders.is_empty() else null


func watched_rider() -> Rider:
	var alien: Alien = watched()
	return riders.get(alien.player_index) if alien != null else null


func _in_frame(aim: Vector2) -> Vector2:
	var size: Vector2 = get_viewport().get_visible_rect().size
	var wide: float = minf(tan(deg_to_rad(camera_fov) / 2.0) * size.x / maxf(size.y, 1.0) - 0.08, 0.98)
	return Vector2(clampf(aim.x, -wide, wide), clampf(aim.y, AIM_LOW, AIM_TOP))


## The stick moves the crosshair over the screen: a tap a little, holding it far. Over a target it goes slower, and along with it.
func _aim(alien: Alien, rider: Rider, delta: float) -> void:
	var stick: Vector2 = net_world.my_move() if not is_authority() else alien.stick()
	stick = (stick * Vector2(1.0, -1.0)).limit_length(1.0)
	rider.held = rider.held + delta if stick.length() > 0.1 else 0.0
	var pace: float = lerpf(aim_start_speed, aim_full_speed, smoothstep(0.05, 0.45, rider.held))
	var under: int = aimed_at(rider, 1.7)
	if under >= 0 and not is_ducking(rider, elapsed):
		var aim: Vector2 = CoasterRide.aim_at(eye_of(rider, now()), ride.place_of(under, now()))
		if under == rider.on:
			rider.aim += (aim - rider.on_aim).limit_length(1.2 * delta) * aim_follow
		rider.on_aim = aim
		pace *= 1.0 - aim_stick
	rider.on = under
	rider.speed = rider.speed.lerp(stick * pace, 1.0 - exp(-22.0 * delta))
	rider.aim = _in_frame(rider.aim + rider.speed * delta)


func _process(delta: float) -> void:
	if _hud == null or riders.is_empty() or not is_inside_tree():
		return
	var time: float = now()
	for seat: int in riders:
		var alien: Alien = alien_of(seat)
		if alien == null:
			continue
		var rider: Rider = riders[seat]
		if phase == Phase.PLAYING and _drives(alien) and not Session.is_bot(seat):
			_aim(alien, rider, delta)
		elif not _drives(alien):
			rider.aim = rider.aim.lerp(rider.aim_goal, 1.0 - exp(-18.0 * delta))
		_draw_rider(alien, rider, time, delta)
	_draw_targets(time, delta)
	_draw_darts(delta)
	_draw_bars(time)
	_warn(time)
	_rattle(time)
	_hud.visible = phase in [Phase.INTRO, Phase.PLAYING, Phase.FINISHED]
	_hud.queue_redraw()


# ---- The picture -------------------------------------------------------------------------------------------------------------

func build_world() -> void:
	_ride()
	var world := Node3D.new()
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(world)
	CoasterRoom.build(world, ride)
	_shelves = CoasterRoom.shelves(world, ride)
	_shelf_left.resize(_shelves.size())
	_shelf_up.resize(_shelves.size())
	for bridge: CoasterRide.Bridge in ride.bridges:
		_bars.append(CoasterRoom.bar(world, ride, bridge))
	if Look._environment != null:
		Look._environment.fog_depth_begin = 60.0
		Look._environment.fog_depth_end = 320.0
	var attributes: CameraAttributesPractical = Look._camera_attributes
	if attributes != null:
		attributes.dof_blur_far_distance = 150.0
		attributes.dof_blur_far_transition = 60.0
		attributes.dof_blur_near_distance = 0.4
		attributes.dof_blur_near_transition = 0.3
	_make_targets(world)
	var foam: Mesh = RoomKit._mesh_of("foam_dart")
	var foam_paint: ShaderMaterial = RoomKit._toy_paint(0.0, 0.25)
	for index: int in DARTS:
		var dart := Dart.new()
		dart.node = MeshInstance3D.new()
		dart.node.mesh = foam
		dart.node.material_override = foam_paint
		dart.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dart.node.visible = false
		world.add_child(dart.node)
		_darts.append(dart)
	_hud = CoasterHud.new()
	_hud.setup(self)
	add_child(_hud.layer)


func _make_targets(world: Node3D) -> void:
	var paints: Array[ShaderMaterial] = []
	for kind: int in MODELS.size():
		paints.append(RoomKit._toy_paint(0.0, 0.35 if kind == Kind.GOLD or kind == Kind.ZED else 0.06))
	for index: int in ride.targets.size():
		var kind: Kind = ride.targets[index].kind
		var node := MeshInstance3D.new()
		node.mesh = RoomKit._mesh_of(MODELS[kind])
		node.material_override = paints[kind]
		node.visible = false
		if Look.simple:  # browser and phones: half the work for each of them
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(node)
		_nodes.append(node)
		var label := Label3D.new()
		label.font = load(FONT)
		label.font_size = 64
		label.outline_size = 20
		label.pixel_size = 0.0165
		label.outline_modulate = Brand.OUTLINE
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Brand.TITLE if kind == Kind.GOLD else Color.WHITE
		label.visible = false
		world.add_child(label)
		_labels.append(label)
	_gone.resize(_nodes.size())
	_wobble.resize(_nodes.size())


## The car in the colour of whoever sits in it, the alien in the car, and the blaster in its hands.
func _make_car(alien: Alien, rider: Rider) -> void:
	rider.body = Node3D.new()
	rider.body.top_level = true
	rider.body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	alien.picture().add_child(rider.body)
	var color: Color = seat_color(alien.player_index)
	var tub := MeshInstance3D.new()
	tub.mesh = RoomKit._mesh_of("coaster_car")
	tub.material_override = Look.toy_material(color, 0.35)
	var frame := MeshInstance3D.new()
	frame.mesh = RoomKit._mesh_of("coaster_frame")
	frame.material_override = RoomKit._toy_paint(0.0, 0.0)
	for part: MeshInstance3D in [tub, frame] as Array[MeshInstance3D]:
		part.rotation.y = PI
		part.scale = Vector3(1.22, 1.15, 1.22)
		part.position.y = 0.30
		rider.body.add_child(part)
	alien.rig.reparent(rider.body, false)
	alien.rig.position = Vector3(0.0, 0.72, 0.12)
	rider.gun = Node3D.new()
	rider.body.add_child(rider.gun)
	var blaster := MeshInstance3D.new()
	blaster.mesh = RoomKit._mesh_of("foam_blaster")
	blaster.material_override = RoomKit._toy_paint(0.0, 0.0)
	blaster.rotation.y = PI
	blaster.scale = Vector3.ONE * 0.84
	rider.gun.add_child(blaster)


func _draw_rider(alien: Alien, rider: Rider, time: float, delta: float) -> void:
	var me: bool = alien == watched()
	var playing: bool = phase == Phase.PLAYING
	rider.body.global_transform = ride.seat(ride.along_at(time) - _seen_row(rider), rider.side)
	var down: float = rider.crouch.smooth(1.0 if is_ducking(rider, time) and playing else 0.0, 0.035, delta)
	rider.kick = maxf(rider.kick - 9.0 * delta, 0.0)
	alien.rig.position = Vector3(0.0, 0.72 - 0.75 * down, 0.12)
	alien.rig.rotation.x = 0.35 * down
	if playing or phase == Phase.INTRO:
		alien.rig._grab_time = AlienRig.GRAB_TIME / 2.0  # both hands forward, round the blaster
	rider.gun.visible = phase != Phase.FINISHED
	rider.gun.position = Vector3(0.0, 1.38 - 0.75 * down, -0.66 + 0.16 * rider.kick)
	rider.gun.rotation = Vector3(atan(rider.aim.y) * 0.9 + 0.14 * rider.kick, -atan(rider.aim.x), 0.0)
	# Whoever sits behind us would sit in the camera.
	var mine: Rider = watched_rider()
	rider.body.visible = _parade > 0.12 or mine == null or _seen_row(rider) < 0.1
	alien.nameless = playing or me or phase == Phase.INTRO and _parade < 0.8
	if rider.shots != rider.seen_shots:
		rider.seen_shots = rider.shots
		if playing:
			_throw_dart(alien, rider, me)
	if rider.duck_from > rider.seen_duck:
		rider.seen_duck = rider.duck_from
		if me:
			Sfx.play("whoosh", -8.0, 0.8)
	if rider.dizzy_from > rider.seen_dizzy:
		rider.seen_dizzy = rider.dizzy_from
		alien.rig.kick(-6.0)
		Fx.burst(self, rider.body.global_position + Vector3(0.0, 2.2, 0.0), Brand.GOLD, 10, 5.0)
		Sfx.play("hit", -2.0 if me else -14.0)
		if me:
			add_shake(0.55)
			alien.rumble(0.7, 0.6, 0.25)


func _throw_dart(alien: Alien, rider: Rider, me: bool) -> void:
	rider.kick = 1.0
	var dart: Dart = _darts[0]
	for other: Dart in _darts:
		if other.age > other.flight:
			dart = other
			break
	var time: float = now()
	dart.from = rider.gun.global_transform * Vector3(0.0, 0.03, -0.66)
	dart.target = rider.last_target if rider.last_target < ride.targets.size() else -1
	var eye_now: Transform3D = eye_of(rider, time)
	dart.way = eye_now.origin + CoasterRide.way_of(eye_now, rider.aim) * 42.0 - dart.from
	dart.age = 0.0
	dart.flight = clampf(dart.from.distance_to(ride.place_of(dart.target, time)) / 130.0, 0.06, 0.22) if dart.target >= 0 else 0.34
	dart.mine = me
	dart.color = seat_color(alien.player_index)
	dart.text = "+%d" % worth_of(dart.target, rider, time) if dart.target >= 0 else ""
	if me:
		Sfx.play("throw", -13.0, 1.55)
		alien.rumble(0.18, 0.0, 0.05)
		if rider.reload > 0.0:
			Sfx.play("tick", -8.0, 0.7)


func _draw_darts(delta: float) -> void:
	for dart: Dart in _darts:
		if dart.age > dart.flight:
			dart.node.visible = false
			continue
		dart.age += delta
		var to: Vector3 = ride.place_of(dart.target, now()) if dart.target >= 0 else dart.from + dart.way
		var part: float = minf(dart.age / dart.flight, 1.0)
		var at: Vector3 = dart.from.lerp(to, part)
		var way: Vector3 = to - dart.from
		if way.length() > 0.5:
			var up: Vector3 = Vector3.UP if absf(way.normalized().y) < 0.98 else Vector3.RIGHT
			dart.node.global_transform = Transform3D(Basis.looking_at(-way, up).scaled(Vector3.ONE * lerpf(1.3, 2.6, part)), at)
		dart.node.visible = true
		if dart.age > dart.flight and dart.target >= 0:
			_dart_lands(dart, at)


func _dart_lands(dart: Dart, at: Vector3) -> void:
	var index: int = dart.target
	var kind: Kind = ride.targets[index].kind
	_wobble[index] = 1.0
	var finished: bool = (dead[index] >= 0.0 or _guess[index] >= 0.0) and _gone[index] == 0
	if finished:
		_pop(index, at)
	else:
		Fx.burst(self, at, PUFFS[kind], 5 if kind == Kind.BOSS else 8, 5.0)
	if dart.mine:
		Fx.popup(self, at + Vector3(randf_range(-0.6, 0.6), 1.3, 0.0), dart.text, Brand.TITLE, 250 if kind != Kind.GOLD else 420)
		Sfx.play("score" if kind == Kind.GOLD else ("clack" if kind == Kind.CLOCK else ("bump" if kind == Kind.BOSS else "pop")), -6.0, 1.0 + 0.03 * float(mini(watched_rider().chain, 15)))


func _pop(index: int, at: Vector3) -> void:
	_gone[index] = 1
	var kind: Kind = ride.targets[index].kind
	Fx.burst(self, at, PUFFS[kind], 40 if kind == Kind.BOSS else 16, 12.0 if kind == Kind.BOSS else 7.0)
	Fx.dust(self, at, Color(PUFFS[kind].lightened(0.35), 0.7), 26 if kind == Kind.BOSS else 9)
	if kind == Kind.BOSS:
		for color: Color in [Brand.PINK, Brand.GOLD, Brand.GREEN, Brand.BLUE] as Array[Color]:
			Fx.burst(self, at + Vector3(randf_range(-2.0, 2.0), randf_range(-1.0, 2.0), 0.0), color, 22, 14.0)
		Fx.popup(self, at + Vector3(0.0, 3.0, 0.0), "SOCKED!", Brand.TITLE, 620)
		Sfx.play("smash", -1.0, 0.7)
		add_shake(0.5)


func _draw_targets(time: float, delta: float) -> void:
	var mine: Rider = watched_rider()
	var from: Vector3 = ride.eye(ride.along_at(time), 0.0).origin
	_shelf_left.fill(0)
	for index: int in _nodes.size():
		var on: int = ride.targets[index].shelf
		if on != CoasterRide.STANDS and _gone[index] == 0:
			_shelf_left[on] += 1
	for index: int in _shelves.size():
		if _shelf_left[index] == 0:  # shot empty: up it goes, out of the way
			_shelf_up[index] += (4.0 + 1.6 * _shelf_up[index]) * delta
		var up: float = ride.lifted(index, time) + maxf(_shelf_up[index] - 1.5, 0.0)
		_shelves[index].visible = up < 33.0
		_shelves[index].position.y = ride.shelves[index].at.y + up
	for index: int in _nodes.size():
		var target: CoasterRide.Target = ride.targets[index]
		# Only what is near in time: the rest of the ride is neither drawn nor worked out.
		if time < target.from - 4.0 or time > target.till + 1.5:
			if _nodes[index].visible:
				_nodes[index].visible = false
				_labels[index].visible = false
			_wobble[index] = 0.0
			continue
		var kind: Kind = target.kind
		_wobble[index] = maxf(_wobble[index] - 3.5 * delta, 0.0)
		var flies: bool = kind == Kind.ZED or kind == Kind.GOLD
		var here: bool = _gone[index] == 0 and time > target.from - (0.0 if flies else 4.0) and time < target.till + (0.0 if flies else 1.5) and phase != Phase.GUIDE
		if here and kind == Kind.ZED and dead[target.parent] >= 0.0 and dead[target.parent] < target.from:
			here = false
		if here and dead[index] >= 0.0 and time > dead[index] + 0.45:  # somebody else's, and we never saw the dart
			_pop(index, ride.place_of(index, time))
			here = false
		var node: Node3D = _nodes[index]
		node.visible = here
		var label: Label3D = _labels[index]
		var counts: bool = here and time > target.from - 0.3 and time < target.till and mine != null and phase == Phase.PLAYING
		label.visible = counts
		if not here:
			continue
		var place: Vector3 = ride.place_of(index, time)
		var to: Vector3 = from - place
		var yaw: float = atan2(to.x, to.z)
		var lean: float = 0.0
		var size: float = CoasterRide.GROWN[kind]
		match kind:
			Kind.MOUSE:
				var way: Vector3 = target.run * cos(time * 1.55 + target.shift)
				yaw = atan2(way.x, way.z)
				lean = 0.05 * sin(time * 30.0)
			Kind.CLOCK:
				lean = 0.13 * sin(time * 38.0) * (1.0 if fmod(time + target.shift, 1.1) < 0.6 else 0.15)
			Kind.GOLD, Kind.ZED:
				lean = 0.22 * sin(time * 5.0)
				size *= clampf((time - target.from) * 4.0, 0.05, 1.0)
			Kind.BOSS:
				lean = 0.06 * sin(time * 5.0)
		var stretch: float = 1.0 + 0.22 * _wobble[index] * sin(_wobble[index] * 16.0)
		if kind == Kind.BUNNY:
			stretch *= 1.0 + 0.14 * cos((time * 4.6 + target.shift) * 2.0) * -1.0
		var basis := Basis.from_euler(Vector3(-0.5 * _wobble[index] if kind == Kind.BOARD else 0.0, yaw, lean))
		node.transform = Transform3D(basis.scaled_local(Vector3(size / sqrt(stretch), size * stretch, size / sqrt(stretch))), place + Vector3(0.0, ride.lifted(target.shelf, time) - CoasterRide.MIDDLE[kind], 0.0))
		if counts:
			var text: String = str(worth[kind] * (2 if is_double(time) else 1))
			if label.text != text:
				label.text = text
			label.position = place + Vector3(0.0, [2.0, 2.0, 1.75, 2.3, 1.4, 1.9, 4.2][kind] as float, 0.0)


func _draw_bars(time: float) -> void:
	for index: int in _bars.size():
		var bar: Node3D = _bars[index]
		var left: float = bar_time(index) - time
		bar.visible = left > -0.12 or left < -1.2  # we are through: it must not fill the picture
		var swing := bar.get_meta("swing") as Node3D
		swing.rotation.z = 0.045 * sin(time * 1.9 + float(index))
		var plate := bar.get_meta("plate") as Node3D
		plate.visible = left > warn_seconds or left < -1.0  # the big sign on the screen takes over


## The Z that got through: everybody is sleepy for a moment. 0 = awake.
func drowsy(time: float) -> float:
	var most: float = 0.0
	for index: int in ride.targets.size():
		var target: CoasterRide.Target = ride.targets[index]
		if target.kind != Kind.ZED or time < target.till or time > target.till + 1.2:
			continue
		var clock: int = target.parent
		if dead[index] < 0.0 and _guess[index] < 0.0 and (dead[clock] < 0.0 or dead[clock] > target.from):
			most = maxf(most, sin(clampf((time - target.till) / 1.2, 0.0, 1.0) * PI))
	return most


## Seconds until we have to be down, or -1 when there is nothing to warn about.
func duck_warning(time: float) -> float:
	var mine: Rider = watched_rider()
	if mine == null or phase != Phase.PLAYING or mine.next_bar >= ride.bridges.size():
		return -1.0
	var left: float = bar_time(mine.next_bar) - time
	return left if left <= warn_seconds else -1.0


## The chain that pulls us up, the joints of the rails, and the wind when it goes down.
func _rattle(time: float) -> void:
	if phase != Phase.PLAYING:
		return
	var along: float = ride.along_at(time)
	var climbs: bool = ride.spot(along + 2.0).y > ride.spot(along - 2.0).y + 0.9
	var falls: bool = ride.spot(along + 2.0).y < ride.spot(along - 2.0).y - 1.3
	var joint: int = int(along / (1.5 if climbs else 6.0))
	if joint != _heard:
		_heard = joint
		Sfx.play("tick" if climbs else "clack", -19.0 if climbs else -24.0, 0.55 if climbs else 0.6)
	if falls and _was_climbing:
		_was_climbing = false
		Sfx.play("whoosh", -5.0, 0.55)
	elif climbs:
		_was_climbing = true


func _warn(time: float) -> void:
	var mine: Rider = watched_rider()
	if mine != null and duck_warning(time) >= 0.0 and _warned != mine.next_bar:
		_warned = mine.next_bar
		Sfx.play("select", -2.0, 0.7)
	if drowsy(time) > 0.0 and time > _seen_drowsy + 1.3:
		_seen_drowsy = time
		Sfx.play("steal", -8.0, 0.5)


# ---- The camera ------------------------------------------------------------------------------------------------------------------

## Behind our own car, as smooth as the rails (CoasterRide.eye). Before the start and after the ride: in front of the train.
func place_camera(delta: float) -> void:
	var mine: Rider = watched_rider()
	if mine == null or ride == null:
		super(delta)
		return
	_trauma = maxf(_trauma - 1.5 * delta, 0.0)
	var time: float = now()
	var along: float = ride.along_at(time)
	var heart: float = along + mine.row  # the middle of the train, as it is drawn here
	_parade = 0.0
	if phase == Phase.INTRO:
		_parade = smoothstep(0.7, 3.0, time_left)
	elif phase != Phase.PLAYING:
		_parade = 1.0
	var behind: Transform3D = eye_of(mine, time)
	var down: float = _dip.smooth(1.0 if is_ducking(mine, time) and phase == Phase.PLAYING else 0.0, 0.05, delta)
	var place: Vector3 = behind.origin - Vector3.UP * 0.55 * down
	var basis: Basis = behind.basis
	if _parade > 0.0:
		# Round the train on a wide bow, from its nose to our back.
		var middle: Vector3 = ride.spot(heart) + Vector3(0.0, 1.5, 0.0)
		var flat := Basis(Vector3.UP, ride.yaw(heart))
		var long: float = float(ceili(float(crowd) / 2.0) - 1) * ROW / 2.0
		var angle: float = lerpf(0.0, PI * 0.90, _parade)
		var away: float = 6.2 + long
		var bow: Vector3 = middle + flat * Vector3(sin(angle) * away * 0.95, 1.9 + 1.2 * sin(angle), cos(angle) * away)
		var look: Vector3 = middle + Vector3(0.0, -0.1 if phase == Phase.FINISHED else 0.4, 0.0)
		var part: float = smoothstep(0.0, 0.45, _parade)
		place = place.lerp(bow, part)
		var there: Basis = Basis.looking_at((look - place).normalized())
		basis = Basis(basis.get_rotation_quaternion().slerp(there.get_rotation_quaternion(), part))
	var shake: float = _trauma * _trauma * Options.shake * 0.35
	var tick: float = Time.get_ticks_msec() * 0.06
	_noise.frequency = 0.25
	var dizzy: float = clampf(1.0 - (time - mine.dizzy_from), 0.0, 1.0) * Options.shake if time >= mine.dizzy_from and phase == Phase.PLAYING else 0.0
	var most: float = deg_to_rad(camera_lean_most)
	var lean: float = _lean.smooth(clampf(ride._value(ride.banks, along) * camera_lean, -most, most) * (1.0 - _parade), 0.05, delta)
	basis = basis * Basis(Vector3.BACK, lean + 0.09 * dizzy * sin(time * 11.0))
	_camera.global_transform = Transform3D(basis, place + basis * Vector3(_noise.get_noise_1d(tick), _noise.get_noise_1d(tick + 100.0), 0.0) * shake)
	_camera.fov = _wide.smooth(lerpf(camera_fov + clampf((ride.speed_at(time) - 8.0) * 0.7, -1.5, 3.0), 52.0, _parade), 0.15, delta)
	_confetti.position = ride.spot(along) + Vector3(0.0, 8.0, 0.0)


## Where on the screen this rider aims.
func crosshair(rider: Rider) -> Vector2:
	var way: Vector3 = CoasterRide.way_of(eye_of(rider, now()), rider.aim)
	return _camera.unproject_position(_camera.global_position + way * 30.0)


func on_screen(place: Vector3) -> Vector2:
	return _camera.unproject_position(place) if not _camera.is_position_behind(place) else Vector2(-1000.0, -1000.0)
