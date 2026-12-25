class_name BedroomDash
extends Minigame
## Bedroom Dash: an obstacle course across the whole bedroom. Six parts in a new order every
## time, a checkpoint flag at the start of each. Fall off and you are back at your last flag.
## Everything that moves follows one clock, so every screen shows the same without sending it.

enum Part { SWEEPERS, HURDLES, PILLOWS, RULERS, BALLS, STONES }

const GAME_SECONDS: float = 80.0
const LAST_CALL: float = 12.0
const PART: float = 14.0  # length of one part
const START: float = 5.0  # where the first part begins
const COLUMN: float = 1.6  # the course is four to six of these wide
const COLUMNS: Array[int] = [4, 4, 4, 5, 5, 6, 6]  # for 2 to 8 players
const FLOOR_LIP: float = 2.0  # solid floor at both ends of a part with a hole in it
const ARM_CLEAR: float = 0.42
const PILLOW: float = 0.95
const BALL: float = 0.55
const BALL_SPEED: float = 4.6
const FELL: float = -2.5
const COLORS: Array[Color] = [Color("7fb7d9"), Color("e8a86a"), Color("c79ad6"), Color("8cc48f"), Color("e58f8f"), Color("e6c667")]


class Mover extends RefCounted:
	var part: Part
	var x: float = 0.0
	var z: float = 0.0
	var phase: float = 0.0
	var speed: float = 1.0
	var reach: float = 0.0  # how far it swings to each side, or how long its arm is
	var picture: Node3D
	var body: AnimatableBody3D


var clock: float = 0.0
var finish_x: float = 0.0
var order: Array[int] = []
var _seed: int = 0
var _movers: Array[Mover] = []
var _tall: Array[Rect2] = []  # hurdles you cannot jump (x and z)
var _rows: PackedFloat32Array = []  # x of every hurdle row
var _flags: Dictionary = {}  # seat -> last checkpoint x
var _finish_at: Dictionary = {}
var _hurt_wait: Dictionary = {}
var _call_left: float = -1.0
var _seen_in: Dictionary = {}
var _focus: float = 0.0
var _bot_lane: Dictionary = {}


func allows_catch() -> bool:
	return true


func title() -> String:
	return "BEDROOM DASH"


func rules() -> String:
	return "Race to the finish! Jump, dodge and shove your way over.\nFall off and you go back to your last flag."


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "race"


func camera_from() -> Vector3:
	return Vector3(2.0, 10.0, 15.4) * by_crowd(1.0, 1.0, 1.0, 1.16)


func camera_target() -> Vector3:
	return Vector3(3.0, 0.2, -0.4)


func shout() -> String:
	return "HURRY!" if _call_left > LAST_CALL - 1.5 else ""


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	if crowd <= 4:
		for index: int in crowd:
			spots.append(Vector3(0.0, 0.1, (float(index) - float(crowd - 1) / 2.0) * 1.6))
		return spots
	var front: int = ceili(float(crowd) / 2.0)  # two rows, the second one looks through the gaps
	for index: int in crowd:
		var row: int = 0 if index < front else 1
		var many: int = front if row == 0 else crowd - front
		var place: float = float(index if row == 0 else index - front) - float(many - 1) / 2.0
		if row == 1 and many == front:
			place += 0.4
		spots.append(Vector3(0.6 - 2.0 * float(row), 0.1, place * minf(2.3, (half_z() * 2.0 - 1.4) / float(front - 1))))
	return spots


func columns() -> int:
	return COLUMNS[crowd - 2]


## Half the width of the course.
func half_z() -> float:
	return COLUMN * float(columns()) / 2.0


## The backdrop is a row of rooms that has to fit together exactly.
func room_size() -> float:
	return 1.0


func build_world() -> void:
	for side: int in 2:  # the wall is 90 m wide and the course a little longer
		var holder := Node3D.new()
		holder.position = Vector3(20.0 + 90.0 * float(side), -0.01 * float(side), 0.0)
		add_child(holder)
		RoomKit.corner(holder, -3.4, -15.0, [Color("6f9fb4"), Color("7aabc0"), Color("f6e3a8")], [
				["bed", Vector3(-22.0, 0.0, -10.0), 0.0, 1.5, 0.2], ["bunny", Vector3(-9.0, 0.0, -9.4), 8.0, 1.7, 0.15],
				["books", Vector3(-1.0, 0.0, -8.6), -16.0, 1.6, 0.2], ["robot", Vector3(8.0, 0.0, -9.4), 10.0, 1.6, 0.15],
				["snow_globe", Vector3(16.0, 0.0, -9.0), 0.0, 1.6, 0.15], ["toy_box", Vector3(25.0, 0.0, -9.6), -12.0, 1.7, 0.2],
				["rocket", Vector3(34.0, 0.0, -9.0), 0.0, 1.5, 0.15], ["duck", Vector3(-31.0, 0.0, -8.4), 20.0, 1.6, 0.15],
				["rings", Vector3(41.0, 0.0, -8.6), 0.0, 1.5, 0.15]])
	if is_authority():
		_build_course(randi())


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		alien.respawn_on_fall = false
		alien.stun_scale = 0.75
		alien.hit_scale = 0.8
		alien.safe_after_hit = 0.7
		_flags[alien.player_index] = 0.0


## The same number builds the same course on every machine.
func _build_course(course_seed: int) -> void:
	_seed = course_seed
	var dice := RandomNumberGenerator.new()
	dice.seed = course_seed
	order.assign(range(Part.size()))
	for index: int in range(order.size() - 1, 0, -1):
		var other: int = dice.randi_range(0, index)
		var kept: int = order[index]
		order[index] = order[other]
		order[other] = kept
	_floor(-4.0, START, Color("f0e2c4"))
	for index: int in order.size():
		var x: float = START + PART * float(index)
		_flag(x + 0.6, COLORS[order[index]])
		_build_part(order[index] as Part, x, COLORS[order[index]], dice)
	finish_x = START + PART * float(order.size())
	_floor(finish_x, finish_x + 9.0, Color("f0e2c4"))
	_build_finish()


func _build_part(part: Part, x: float, color: Color, dice: RandomNumberGenerator) -> void:
	if part == Part.RULERS or part == Part.STONES:
		_floor(x, x + FLOOR_LIP, color)
		_floor(x + PART - FLOOR_LIP, x + PART, color)
	else:
		_floor(x, x + PART, color)
	match part:
		Part.SWEEPERS:
			for index: int in 2:
				var mover: Mover = _mover(part, x + 4.2 + 5.6 * float(index), 0.0, dice.randf() * TAU)
				mover.reach = half_z() - 0.25
				mover.speed = (1.55 + 0.35 * float(index)) * (1.0 if index == 0 else -1.0)
				if columns() > 4:  # long arms overlap, so they mesh like an egg beater and never touch
					mover.x = x + 7.0 + 2.6 * (1.0 if index == 1 else -1.0) * minf(mover.reach / 4.4, 1.0)
					mover.speed = 1.3 * (1.0 if index == 0 else -1.0)
					mover.phase = 0.6 if index == 0 else PI / 2.0 - 0.6
				_post(Vector3(mover.x, 0.5, 0.0))
				_bar(mover.picture, Vector3(mover.reach * 2.0, 0.3, 0.3), Vector3(0.0, 0.42, 0.0), Color("e4574f"))
				for tip: float in [-1.0, 1.0]:
					_bar(mover.picture, Vector3(0.5, 0.5, 0.5), Vector3(mover.reach * tip, 0.42, 0.0), Color("ffe08a"))
		Part.HURDLES:
			for row: int in 3:
				var at: float = x + 3.6 + 3.5 * float(row)
				_rows.append(at)
				var low: int = dice.randi_range(0, columns() - 1)
				for column: int in columns():
					var z: float = -half_z() + COLUMN * (float(column) + 0.5)
					var tall: bool = (column - low + columns()) % columns() % 2 == 1 or (columns() == 5 and (column - low + 5) % 5 == 4)
					var height: float = 2.1 if tall else 0.6
					Look.add_box(self, Vector3(0.8, height, 1.52), Vector3(at, height / 2.0, z), Color("d9776b") if tall else Color("fff1d0"))
					if tall:
						_tall.append(Rect2(at - 0.4, z - 0.8, 0.8, 1.6))
		Part.PILLOWS:
			for index: int in 3:
				var phase_of_row: float = float(index) * 2.1 + dice.randf()
				for z: float in _side_by_side():
					var mover: Mover = _mover(part, x + 3.4 + 3.6 * float(index), z, phase_of_row)
					mover.reach = 2.7 if columns() == 4 else half_z() / 2.0 - 0.45
					mover.speed = 1.75 + 0.2 * float(index)
					_bar(mover.picture, Vector3(0.8, 1.5, 1.7), Vector3(0.0, 0.95, 0.0), [Color("f4b8c4"), Color("b9d8f2"), Color("f7dd9a")][index] as Color, 0.38)
					_bar(mover.picture, Vector3(0.08, 6.0, 0.08), Vector3(0.0, 4.6, 0.0), Color("f7efdd"))
		Part.RULERS:
			for index: int in 2:
				var phase_of_pair: float = PI * float(index) + dice.randf()
				for z: float in _side_by_side():
					var mover: Mover = _mover(part, x + 4.9 + 4.2 * float(index), z, phase_of_pair)
					mover.reach = 1.9 if columns() == 4 else half_z() / 2.0 - 1.3
					mover.speed = 0.95 + 0.15 * float(index)
					_platform(mover, Vector3(3.0, 0.4, 2.5), Color("f2cf5b"))
		Part.BALLS:
			var many: int = 5 if columns() == 4 else 7
			for index: int in many:
				var z: float = [-2.4, 0.9, -0.9, 2.3, 0.0][index] if many == 5 else (float(index * 3 % 7) / 3.0 - 1.0) * (half_z() - 0.8)
				var mover: Mover = _mover(part, x, z, float(index) * PART / float(many))
				mover.picture.position.y = BALL
				var ball := SphereMesh.new()
				ball.radius = BALL
				ball.height = BALL * 2.0
				var node := MeshInstance3D.new()
				node.mesh = ball
				node.material_override = Look.toy_material([Color("e4574f"), Color("4f9fe4"), Color("f2b84b"), Color("5fbf7a"), Color("b07ad8")][index % 5] as Color, 0.35)
				mover.picture.add_child(node)
				_bar(node, Vector3(0.3, 0.3, 0.3), Vector3(0.0, BALL - 0.08, 0.0), Color("fff6e0"))
		Part.STONES:
			for column: int in 3:
				var middle: float = dice.randf_range(-0.7, 0.7) if columns() == 4 else dice.randf_range(-0.5, 0.5)
				for side: float in ([-1.45, 1.45] if columns() == 4 else [1.0 - half_z() + 0.5, 0.0, half_z() - 1.5]):
					var mover: Mover = _mover(part, x + 4.4 + 2.6 * float(column), middle + side, dice.randf() * TAU)
					_platform(mover, Vector3(1.75, 0.5, 1.75), Color("e98aa0") if column % 2 == 0 else Color("8fc7e8"))


## Where the swinging things of one row hang: one in the middle, or two on a wide course.
func _side_by_side() -> Array[float]:
	if columns() == 4:
		return [0.0]
	return [-half_z() / 2.0, half_z() / 2.0]


# ---- Where things are at a given moment ---------------------------------------------------

func place_of(mover: Mover, when: float) -> Vector3:
	match mover.part:
		Part.PILLOWS:
			return Vector3(mover.x, 0.0, mover.z + mover.reach * sin(when * mover.speed + mover.phase))
		Part.RULERS:
			return Vector3(mover.x, -0.2, mover.z + mover.reach * sin(when * mover.speed + mover.phase))
		Part.STONES:
			return Vector3(mover.x, -0.25 + 0.22 * sin(when * 1.7 + mover.phase), mover.z)
		Part.BALLS:
			return Vector3(mover.x + PART - fposmod(when * BALL_SPEED + mover.phase, PART), BALL, mover.z)
	return Vector3(mover.x, 0.0, 0.0)


# ---- Rules (host) -------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	clock += delta
	for mover: Mover in _movers:
		if mover.body != null:
			mover.body.position = place_of(mover, clock)
	super(delta)


func tick_host(delta: float) -> void:
	if _call_left >= 0.0:
		_call_left = maxf(_call_left - delta, 0.0)
	var front: float = 0.0
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var at: Vector3 = alien.global_position
		front = maxf(front, minf(at.x, finish_x))
		_hurt_wait[seat] = maxf((_hurt_wait.get(seat, 0.0) as float) - delta, 0.0)
		if at.y < FELL:
			_back_to_flag(alien, _flags[seat] as float)
			continue
		if _finish_at.has(seat):
			alien.global_position.x = clampf(at.x, finish_x + 0.4, finish_x + 8.0)
			continue
		if alien.is_on_floor():
			var part: int = floori((at.x - START) / PART)
			_flags[seat] = maxf(_flags[seat] as float, START + PART * float(part) + 0.6 if part >= 0 else 0.0)
		if at.x > finish_x + 0.3:
			_finish_at[seat] = duration() - time_left
			if _call_left < 0.0:
				_call_left = LAST_CALL
			continue
		if (_hurt_wait[seat] as float) <= 0.0:
			_check_hits(alien)
	# On one screen nobody may be left behind the camera.
	if Net.mode == Net.Mode.LOCAL and Session.human_count() > 1 and not Session.demo:
		for alien: Alien in net_world.alien_list():
			if not Session.is_bot(alien.player_index) and alien.global_position.x < front - 15.0:
				_back_to_flag(alien, maxf(_flags[alien.player_index] as float, START + PART * floorf((front - 8.0 - START) / PART) + 0.6))


func _check_hits(alien: Alien) -> void:
	for mover: Mover in _movers:
		var push: Vector3 = _hit_by(mover, alien.global_position)
		if push != Vector3.ZERO:
			alien.drop_guard()
			alien.receive_shove(push)
			_hurt_wait[alien.player_index] = 0.9
			return


## The push something gives an alien standing here (zero = it misses).
func _hit_by(mover: Mover, at: Vector3) -> Vector3:
	var place: Vector3 = place_of(mover, clock)
	match mover.part:
		Part.SWEEPERS:
			var away := Vector2(at.x - mover.x, at.z)
			var arm: Vector2 = Vector2.from_angle(clock * mover.speed + mover.phase)
			if at.y < ARM_CLEAR and away.length() < mover.reach + 0.4 and absf(away.cross(arm)) < 0.42:
				var side: Vector2 = arm.orthogonal() * -signf(away.dot(arm)) * signf(mover.speed)
				return Vector3(side.x - 0.5, 0.0, side.y) * 6.0
		Part.PILLOWS:
			if absf(at.x - mover.x) < 0.75 and absf(at.z - place.z) < 1.15 and at.y < 1.4:
				return Vector3(-1.0, 0.0, signf(cos(clock * mover.speed + mover.phase)) * 7.5)
		Part.BALLS:
			if Vector2(at.x - place.x, at.z - place.z).length() < BALL + 0.36 and at.y < BALL * 1.3:
				return Vector3(-7.0, 0.0, (at.z - place.z) * 3.0)
	return Vector3.ZERO


func _back_to_flag(alien: Alien, flag: float) -> void:
	alien.global_position = Vector3(flag, 1.6, clampf(alien.global_position.z, 1.4 - half_z(), half_z() - 1.4))
	alien.velocity = Vector3.ZERO
	alien.reset_physics_interpolation()
	_hurt_wait[alien.player_index] = 1.0


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = 1000.0 - (_finish_at[seat] as float) if _finish_at.has(seat) else maxf(alien_of(seat).global_position.x, 0.0)
	return result


func is_over() -> bool:
	return _finish_at.size() >= seats().size() or _call_left == 0.0


func collect_state() -> Dictionary:
	return {"s": _seed, "c": clock, "k": _call_left, "f": _finish_at}


func apply_state(game_state: Dictionary) -> void:
	var course_seed: int = game_state.get("s", 0)
	if order.is_empty() and course_seed != 0:
		_build_course(course_seed)
	clock = lerpf(clock, game_state.get("c", clock) as float, 0.2) if absf(clock - (game_state.get("c", clock) as float)) < 0.5 else game_state.get("c", clock) as float
	_call_left = game_state.get("k", _call_left) as float
	_finish_at = game_state.get("f", _finish_at) as Dictionary


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	var at: Vector3 = alien.global_position
	bot.effort = bot.by_level(0.78, 0.9, 1.0)
	if _finish_at.has(seat):
		bot.steer_to(Vector3(finish_x + 4.0, 0.0, spawn_points()[slot_of(seat)].z), 0.4)
		return
	if not _bot_lane.has(seat):
		_bot_lane[seat] = clampf(spawn_points()[slot_of(seat)].z, 1.3 - half_z(), half_z() - 1.3)
	var lane: float = _bot_lane[seat]
	var index: int = floori((at.x - START) / PART)
	# How much of the danger this CPU sees coming.
	var ahead: float = bot.by_level(0.12, 0.26, 0.34)
	if index >= 0 and index < order.size():
		var x: float = START + PART * float(index)
		match order[index] as Part:
			Part.SWEEPERS:
				if _arm_soon(at, ahead):
					bot.press("jump", 0.3)
				lane = signf(lane + 0.001) * clampf(absf(lane), 1.7, 2.6)  # round the post
			Part.HURDLES:
				lane = _open_lane(at, lane)
				for row: float in _rows:
					if row - at.x > 0.4 and row - at.x < 1.25 and absf(at.z - lane) < 0.7:
						bot.press("jump", 0.4)
					elif row - at.x > 0.4 and row - at.x < 1.4:
						bot.steer(Vector2(0.0, signf(lane - at.z)))
						return
			Part.PILLOWS:
				for mover: Mover in _movers:
					var gap: float = mover.x - at.x
					if mover.part == Part.PILLOWS and gap > 0.7 and gap < 1.7:
						var there: Vector3 = place_of(mover, clock + gap / Alien.MOVE_SPEED)
						var later: Vector3 = place_of(mover, clock + (gap + 0.8) / Alien.MOVE_SPEED)
						if minf(absf(there.z - at.z), absf(later.z - at.z)) < bot.by_level(0.8, 1.35, 1.5):
							bot.steer(Vector2.ZERO)
							return
			Part.RULERS:
				if _bot_cross(bot, alien, x):
					return
			Part.BALLS:
				for mover: Mover in _movers:
					if mover.part != Part.BALLS:
						continue
					var ball: Vector3 = place_of(mover, clock)
					var gap: float = ball.x - at.x
					if absf(ball.z - at.z) > BALL + 0.45 or gap < -0.3 or gap > 1.0 + ahead * 9.0:
						continue
					# Step out of its way, or over it when it is already here.
					var side: float = signf(at.z - ball.z) if absf(at.z - ball.z) > 0.1 else -signf(at.z + 0.01)
					if absf(at.z) > half_z() - 0.8:
						side = -signf(at.z)
					if gap < 1.7 and gap > 1.0:
						bot.press("jump", 0.3)
					bot.steer(Vector2(0.45, side))
					return
			Part.STONES:
				if _bot_cross(bot, alien, x):
					return
	bot.steer(Vector2(1.0, clampf((lane - at.z) * 0.9, -0.9, 0.9)))
	_bot_shove(bot, alien)


func _arm_soon(at: Vector3, ahead: float) -> bool:
	for mover: Mover in _movers:
		if mover.part != Part.SWEEPERS or absf(mover.x - at.x) > mover.reach + 1.2:
			continue
		for step: int in 3:
			var when: float = clock + ahead * float(step + 1) / 3.0 + 0.04
			var away := Vector2(at.x + 5.0 * (when - clock) - mover.x, at.z)
			if away.length() < mover.reach + 0.4 and absf(away.cross(Vector2.from_angle(when * mover.speed + mover.phase))) < 0.5:
				return true
	return false


## The nearest place in the next hurdle row that is low enough to jump.
func _open_lane(at: Vector3, lane: float) -> float:
	var row: float = INF
	for x: float in _rows:
		if x > at.x + 0.3:
			row = minf(row, x)
	if row > at.x + 5.0:
		return lane
	var best: float = lane
	var best_away: float = INF
	for column: int in columns():
		var z: float = -half_z() + COLUMN * (float(column) + 0.5)
		var blocked: bool = false
		for wall: Rect2 in _tall:
			blocked = blocked or wall.has_point(Vector2(row, z))
		if not blocked and absf(z - at.z) < best_away:
			best_away = absf(z - at.z)
			best = z
	return best


## Over a hole: wait at the edge until the next platform is close enough, jump, and steer onto it.
func _bot_cross(bot: Bot, alien: Alien, x: float) -> bool:
	var at: Vector3 = alien.global_position
	var next: Mover = null
	for mover: Mover in _movers:
		if (mover.part != Part.RULERS and mover.part != Part.STONES) or mover.x < at.x + 0.9 or mover.x > x + PART:
			continue
		if next == null or mover.x < next.x - 0.5 or (absf(mover.x - next.x) < 0.5 and absf(mover.z - at.z) < absf(next.z - at.z)):
			next = mover
	var goal := Vector3(x + PART - FLOOR_LIP + 0.8, 0.0, at.z)
	if next != null and next.x - at.x < 6.5:
		goal = place_of(next, clock + 0.35)
	if not alien.is_on_floor():
		bot.steer_to(goal, 0.15)
		return true
	var edge: float = _edge_ahead(at)
	if edge > 0.55:
		bot.steer(Vector2(1.0, clampf(goal.z - at.z, -1.0, 1.0) * 0.8))
		return true
	var enough: float = 1.9 if next != null and next.part == Part.STONES else bot.by_level(1.3, 0.95, 0.8)
	if absf(goal.z - at.z) > enough:
		var stays: bool = absf(at.z) < half_z() - 0.6 or signf(goal.z - at.z) != signf(at.z)
		bot.steer(Vector2(0.0, clampf(goal.z - at.z, -1.0, 1.0) * 0.7) if stays else Vector2.ZERO)
		return true
	bot.steer_to(goal, 0.1)
	bot.press("jump", 0.3)
	return true


## Metres of floor left in front of someone standing here.
func _edge_ahead(at: Vector3) -> float:
	var index: int = floori((at.x - START) / PART)
	var x: float = START + PART * float(index)
	for mover: Mover in _movers:
		if mover.body != null and absf(mover.x - at.x) < 1.7:
			var half: float = 1.5 if mover.part == Part.RULERS else 0.87
			if absf(mover.x - at.x) < half + 0.5:
				return mover.x + half - at.x
	return x + FLOOR_LIP - at.x if at.x < x + FLOOR_LIP + 0.4 else 9.0


func _bot_shove(bot: Bot, alien: Alien) -> void:
	for other: Alien in net_world.alien_list():
		var offset: Vector3 = other.global_position - alien.global_position
		if other != alien and offset.length() < 1.3 and offset.x > 0.0 and alien.facing().dot(offset.normalized()) > 0.6:
			if randf() < bot.by_level(0.01, 0.03, 0.05):
				bot.press("shove", 2.5)


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_follow(delta)
	for mover: Mover in _movers:
		mover.picture.visible = absf(mover.x - _focus) < 28.0
		if not mover.picture.visible:
			continue
		var place: Vector3 = place_of(mover, clock)
		mover.picture.position = place
		if mover.part == Part.SWEEPERS:
			mover.picture.rotation.y = -(clock * mover.speed + mover.phase)
		elif mover.part == Part.PILLOWS:
			mover.picture.rotation.x = -place.z * 0.09
		elif mover.part == Part.BALLS:
			mover.picture.rotation.z = -place.x / BALL * -1.0
	for seat: int in _finish_at:
		if not _seen_in.has(seat):
			_seen_in[seat] = true
			var alien: Alien = alien_of(seat)
			if alien != null:
				Fx.popup(self, alien.picture_position() + Vector3(0.0, 1.6, 0.0), ORDINALS[clampi(_seen_in.size() - 1, 0, ORDINALS.size() - 1)].to_upper() + "!", seat_color(seat).lightened(0.3), 120)
				Fx.burst(self, alien.picture_position(), seat_color(seat), 30, 8.0)
				Sfx.play("score", -2.0)


## Online you follow yourself; on one screen the camera follows the group, near its front.
func _follow(delta: float) -> void:
	var most: float = -INF
	var total: float = 0.0
	var count: int = 0
	for alien: Alien in net_world.alien_list():
		var watched: bool = alien.is_mine() if Net.mode != Net.Mode.LOCAL else (Session.demo or not Session.is_bot(alien.player_index))
		if watched:
			var x: float = minf(alien.picture_position().x, finish_x + 3.0)
			most = maxf(most, x)
			total += x
			count += 1
	if count == 0:
		return
	_focus = lerpf(_focus, maxf(total / float(count), most - 5.0), 1.0 - exp(-6.0 * delta))
	_camera_home.x = camera_from().x + _focus
	_confetti.position.x = _focus


func _mover(part: Part, x: float, z: float, phase: float) -> Mover:
	var mover := Mover.new()
	mover.part = part
	mover.x = x
	mover.z = z
	mover.phase = phase
	mover.picture = Node3D.new()
	mover.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mover.picture)
	_movers.append(mover)
	return mover


func _platform(mover: Mover, size: Vector3, color: Color) -> void:
	_bar(mover.picture, size, Vector3.ZERO, color)
	mover.body = AnimatableBody3D.new()
	mover.body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	mover.body.add_child(shape)
	mover.body.position = place_of(mover, clock)
	add_child(mover.body)


func _bar(parent: Node3D, size: Vector3, at: Vector3, color: Color, corner: float = 0.14) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Look.rounded_box(size, corner)
	node.material_override = Look.toy_material(color, 0.5)
	node.position = at
	parent.add_child(node)


func _post(at: Vector3) -> void:
	Look.add_box(self, Vector3(0.7, 1.0, 0.7), at, Color("fff1d0"))


func _floor(from: float, to: float, color: Color) -> void:
	Look.add_box(self, Vector3(to - from, 0.7, half_z() * 2.0), Vector3((from + to) / 2.0, -0.35, 0.0), color)
	# Legs, so it reads as a bridge of toy blocks high above the floor.
	for z: float in [-1.0, 1.0]:
		Look.add_box(self, Vector3(0.7, 3.0, 0.7), Vector3((from + to) / 2.0, -2.1, z * (half_z() - 0.6)), color.darkened(0.25), false)


func _flag(x: float, color: Color) -> void:
	_bar(self, Vector3(0.25, 0.04, half_z() * 2.0 - 0.3), Vector3(x, 0.01, 0.0), color.lightened(0.5), 0.02)
	_bar(self, Vector3(0.12, 2.4, 0.12), Vector3(x, 1.2, -half_z() + 0.15), Color("fff1d0"), 0.05)
	_bar(self, Vector3(0.9, 0.55, 0.08), Vector3(x + 0.5, 2.1, -half_z() + 0.15), color.darkened(0.1), 0.04)


func _build_finish() -> void:
	for z: float in [0.2 - half_z(), half_z() - 0.2]:
		_bar(self, Vector3(0.5, 3.6, 0.5), Vector3(finish_x + 0.3, 1.8, z), Color("e4574f"))
	for index: int in columns() * 5 / 2:
		_bar(self, Vector3(0.4, 0.62, 0.62), Vector3(finish_x + 0.3, 3.7, -half_z() + 0.32 + 0.64 * float(index)), Color("fff6e6") if index % 2 == 0 else Color("3a3458"), 0.05)
		for row: int in 2:
			_bar(self, Vector3(0.5, 0.03, 0.62), Vector3(finish_x + 0.1 + 0.5 * float(row), 0.01, -half_z() + 0.32 + 0.64 * float(index)), Color("fff6e6") if (index + row) % 2 == 0 else Color("3a3458"), 0.01)
	RoomKit.prop(self, "bunny", Vector3(finish_x + 7.4, 0.0, -1.6), -30.0, 0.8)
