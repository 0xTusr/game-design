class_name LightsOut
extends Minigame
## Lights Out: a long way through the dark bedroom to the cookies, past the giant who should be asleep, and back home to
## fill your own jar. The giant turns round slowly, you can see and hear it coming: stand still before the face is
## there. Whoever moves in the light loses the cookies and goes back a line. Big toys throw a shadow to hide in,
## the polished floor lets you slide on, and a duck you step on squeaks: then the giant turns at once.

enum Step { AWAY, TURN, LOOK, BACK }
## What stands in the way, in a new order every time.
enum Part { POLISH, HURDLES, DUCKS, CLEANER, TOYS }

const PART: float = 6.4  # length of one part
const MOVING: float = 1.2  # faster than this counts
const HEAD_AT: float = 7.0  # the giant is this far behind the cookies
const LAMP_HIGH: float = 12.0
const HURDLE: float = 0.55
const CLEANER: float = 1.05  # radius of the robot that sweeps the floor

@export_group("Lights Out")
@export_range(30.0, 180.0, 5.0) var game_seconds: float = 120.0
@export_range(0.4, 1.2, 0.01) var sneak_pace: float = 0.86
## Cookies you can carry, and how much slower each one makes you.
@export_range(1, 6) var carry_most: int = 3
@export_range(0.0, 0.2, 0.01) var cookie_weight: float = 0.05
## Seconds beside the plate for every cookie you take.
@export_range(0.1, 3.0, 0.05) var take_seconds: float = 0.5
## Cookies that make a full jar. Whoever has it first wins right away.
@export_range(2, 20) var jar_size: int = 8
## Seconds the giant sleeps on between two looks: the shortest and the longest.
@export var sleep_seconds: Vector2 = Vector2(2.0, 4.2)
## Seconds it takes to turn round. Longer = more warning.
@export_range(0.6, 4.0, 0.05) var turn_seconds: float = 1.7
@export var look_seconds: Vector2 = Vector2(1.5, 2.4)
## Seconds of light before moving counts.
@export_range(0.0, 1.0, 0.02) var grace: float = 0.16
## How often it only turns half way and sleeps on.
@export_range(0.0, 0.8, 0.05) var fake_share: float = 0.2
@export_range(0.05, 1.0, 0.05) var slippery: float = 0.15
@export_group("")

## seat -> cookies in the jar.
var points: Dictionary = {}
var step: Step = Step.AWAY
var clock: float = 0.0
var order: Array[int] = []
var _seed: int = 0
var _step_left: float = 3.0
var _step_age: float = 0.0
var _fake: bool = false
var _carry: Dictionary = {}  # seat -> cookies in the hands
var _taking: Dictionary = {}  # seat -> seconds beside the plate
var _safe_for: Dictionary = {}
var _caught: Dictionary = {}  # seat -> how often
var _hides: Array[Array] = []  # [place, radius, height]
var _polished: Array[Rect2] = []
var _hurdles: PackedFloat32Array = []  # z of every row
var _ducks: Array[Vector3] = []
var _duck_nodes: Array[Node3D] = []
var _duck_wait: PackedFloat32Array = []
var _squeaks := PackedByteArray()  # how often each one squeaked
var _seen_squeaks := PackedByteArray()
var _cleaners: Array[Vector2] = []  # z and phase
var _cleaner_nodes: Array[Node3D] = []
var _lamp: SpotLight3D
var _head: Node3D
var _eyes: Array[Node3D] = []
var _snore: Label3D
var _warn: Panel
var _warn_fill: Panel
var _warn_text: Label
var _warn_paint: StyleBoxFlat
var _tick_clock: float = 0.0
var _jar_cookies: Dictionary = {}  # seat -> Array[Node3D]
var _held: Dictionary = {}  # seat -> Array[Node3D]
var _seen_points: Dictionary = {}
var _seen_caught: Dictionary = {}
var _seen_step: Step = Step.AWAY
var _bot_nerve: Dictionary = {}
var _focus: float = 0.0
var _glide := Spring.new()


func title() -> String:
	return "LIGHTS OUT"


func rules() -> String:
	return "Bring the most cookies home to your jar!\nWhen the giant turns around, stand still or hide behind a big toy."


func controls() -> Array:
	return [["move", "Sneak"], ["shove", "Shove them into the light"], ["jump", "Jump"]]


func duration() -> float:
	return game_seconds


func shout() -> String:
	return "FREEZE!" if step == Step.LOOK and _step_age < 0.6 else ""


func mood() -> String:
	return "night"


## Half the width of the course.
func half_x() -> float:
	return by_crowd(4.6, 5.0, 5.4, 7.4)


## z of the line in front of the jars, and of the plate with the cookies.
func home_z() -> float:
	return PART * float(Part.size()) / 2.0


func plate_z() -> float:
	return -home_z() - 1.6


func camera_from() -> Vector3:
	return Vector3(0.0, 7.6, 12.4) * by_crowd(1.0, 1.0, 1.04, 1.2) + Vector3(0.0, 0.0, home_z())


func camera_target() -> Vector3:
	return Vector3(0.0, 2.0, home_z() - 3.6)


func room_size() -> float:
	return 1.0


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for index: int in crowd:
		spots.append(jar_of(index) + Vector3(0.0, 0.1, -2.0 - 1.1 * float(index % 2 if crowd > 5 else 0)))
	return spots


## Where the jar of this player stands.
func jar_of(slot: int) -> Vector3:
	return Vector3((float(slot) - float(crowd - 1) / 2.0) * minf(2.4, (half_x() * 2.0 - 1.6) / float(crowd - 1)), 0.0, home_z() + 2.9)


func build_world() -> void:
	var back: float = plate_z() - HEAD_AT
	RoomKit.corner(self, Look.BEDROOM_FLOOR, back - 6.0, [Color("3d4478"), Color("454d86"), Color("c9c2ff")], [
			["star_light", Vector3(-half_x() - 4.4, 0.0, -9.0), 20.0, 1.3, 0.1], ["robot", Vector3(-half_x() - 3.6, 0.0, 3.4), 50.0, 1.2, 0.3],
			["books", Vector3(-half_x() - 4.0, 0.0, -15.0), 14.0, 1.6, 0.3], ["toy_box", Vector3(half_x() + 4.2, 0.0, -13.0), -34.0, 1.4, 0.3],
			["bunny", Vector3(half_x() + 3.8, 0.0, -2.0), -50.0, 1.3, 0.3], ["rocket", Vector3(half_x() + 3.8, 0.0, 8.0), 0.0, 1.1, 0.3],
			["train", Vector3(-half_x() - 3.2, 0.0, 11.0), 60.0, 1.1, 0.3]])
	var deep: float = home_z() + 4.4
	Look.add_mat(self, half_x(), Color("7f79b8"), Color("766fae"), 0, Color("544c8c"), deep)
	RoomKit.fence(self, half_x(), "cushions", [Color("6b74c0"), Color("8a7fd0"), Color("5f9ac0")] as Array[Color], deep)
	keep_inside(half_x(), deep)
	for index: int in Part.size() + 1:  # the pillow lines you are put back to
		var z: float = home_z() - PART * float(index)
		for stitch: int in 9:
			Look.add_box(self, Vector3(half_x() * 0.16, 0.05, 0.2), Vector3((float(stitch) - 4.0) * half_x() * 0.22, 0.02, z), Color("ffe6a8") if index == 0 else Color("cfc6ff"), false)
	for side: float in [-1.0, 1.0]:  # small night lights along the way
		for index: int in 2:
			var light := OmniLight3D.new()
			light.light_color = Color("a9b4ff")
			light.light_energy = 1.1
			light.omni_range = 11.0
			light.light_specular = 0.1
			light.position = Vector3(side * half_x(), 3.4, home_z() * (0.55 - 1.1 * float(index)))
			add_child(light)
	_build_plate()
	_build_giant()
	_build_warning()
	if is_authority():
		_build_course(randi())


func on_aliens_ready() -> void:
	# The giant's face is what you have to watch: the title and the clock go aside.
	for label: Label in [_title_label, _timer_label] as Array[Label]:
		label.anchor_left = 0.12
		label.anchor_right = 0.12
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		points[seat] = 0
		_seen_points[seat] = 0
		_carry[seat] = 0
		_caught[seat] = 0
		_seen_caught[seat] = 0
		_held[seat] = [] as Array[Node3D]
		alien.stun_scale = 0.8
		alien.safe_after_hit = 0.8
		_build_jar(seat)
	_focus = home_z() - 1.0
	_glide.x = _focus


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
	var wide: float = half_x()
	for index: int in order.size():
		var near: float = home_z() - PART * float(index)  # the side of home
		var middle: float = near - PART / 2.0
		var side: float = 1.0 if dice.randf() < 0.5 else -1.0
		match order[index] as Part:
			Part.POLISH:
				var strip := Rect2(-wide, near - PART + 0.9, wide * 2.0, PART - 1.8)
				_polished.append(strip)
				var sheet: Node3D = Look.add_box(self, Vector3(strip.size.x - 0.1, 0.04, strip.size.y), Vector3(0.0, 0.0, middle), Color("a9d4f0"), false)
				var shiny: StandardMaterial3D = Look.toy_material(Color("9cc8ec"), 0.08)
				shiny.metallic_specular = 0.9
				(sheet.get_child(0) as MeshInstance3D).material_override = shiny
				_hide("ball", Vector3(side * wide * 0.42, 0.0, middle), 0.95, 1.8)
			Part.HURDLES:
				for row: int in 2:
					var z: float = near - 1.9 - 2.7 * float(row)
					_hurdles.append(z)
					var many: int = int(wide * 2.0 / 1.8)
					for part: int in many:
						Look.add_box(self, Vector3(wide * 2.0 / float(many) - 0.06, HURDLE, 0.7),
								Vector3((float(part) + 0.5) * wide * 2.0 / float(many) - wide, HURDLE / 2.0, z), Color("8a7fd0") if (part + row) % 2 == 0 else Color("a99bea"))
			Part.DUCKS:
				var many: int = int(by_crowd(6.0, 7.0, 8.0, 12.0))
				for duck: int in many:
					var line: int = duck % 3
					var at := Vector3(((float(duck) + 0.5) / float(many) * 2.0 - 1.0) * (wide - 0.5) + dice.randf_range(-0.3, 0.3), 0.0, near - 1.4 - 1.8 * float(line) + dice.randf_range(-0.3, 0.3))
					_ducks.append(at)
					_duck_wait.append(0.0)
					_squeaks.append(0)
					_seen_squeaks.append(0)
					var node := Node3D.new()
					node.position = at
					add_child(node)
					RoomKit.prop(node, "duck", Vector3.ZERO, dice.randf() * 360.0, 0.42)
					_duck_nodes.append(node)
			Part.CLEANER:
				for robot: int in 2:
					_cleaners.append(Vector2(near - 1.9 - 2.6 * float(robot), PI * float(robot) + dice.randf()))
					_cleaner_nodes.append(_build_cleaner())
			Part.TOYS:
				var toys: Array[String] = ["books", "die", "block_moon", "tape", "block_dot", "rings"]
				var many: int = int(by_crowd(3.0, 3.0, 3.0, 4.0))
				for row: int in 2:
					for toy: int in many - row:
						var x: float = (float(toy) - float(many - row - 1) / 2.0) * wide * 2.0 / float(many)
						_hide(toys[(toy + row * 3) % toys.size()], Vector3(x, 0.0, near - 1.7 - 3.0 * float(row)), 0.9, 1.7)
	# Somewhere to hide halfway as well, wherever the toys ended up.
	for index: int in order.size():
		if order[index] == Part.DUCKS or order[index] == Part.CLEANER:
			var x: float = (1.0 if index % 2 == 0 else -1.0) * (wide - 0.8)
			_hide("block_star", Vector3(x, 0.0, home_z() - PART * float(index) - 0.1), 0.85, 1.6)


## A solid toy whose shadow hides you.
func _hide(toy: String, at: Vector3, radius: float, height: float) -> void:
	_hides.append([at, radius, height])
	RoomKit.solid_prop(self, toy, at, radius, height)


# ---- Rules (host) -------------------------------------------------------------------------

func tick_host(delta: float) -> void:
	_step_age += delta
	_step_left -= delta
	if _step_left <= 0.0:
		_next_step()
	for index: int in _duck_wait.size():
		_duck_wait[index] = maxf(_duck_wait[index] - delta, 0.0)
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var at: Vector3 = alien.global_position
		var smooth: bool = _on_polish(at)
		alien.friction_scale = slippery if smooth else 1.0
		alien.accel_scale = 0.45 if smooth else 1.0
		alien.speed_scale = sneak_pace * (1.0 - cookie_weight * float(_carry[seat] as int))
		_safe_for[seat] = maxf((_safe_for.get(seat, 0.0) as float) - delta, 0.0)
		if step == Step.LOOK and _step_age > grace and (_safe_for[seat] as float) <= 0.0 and at.z < home_z() and _is_moving(alien) and not is_hidden(at):
			_catch(alien)
			continue
		_step_on_things(alien)
		_fetch(alien, delta)


func _next_step() -> void:
	_step_age = 0.0
	match step:
		Step.AWAY:
			step = Step.TURN
			_fake = randf() < fake_share
			_step_left = turn_seconds
		Step.TURN:
			step = Step.AWAY if _fake else Step.LOOK
			_step_left = randf_range(look_seconds.x, look_seconds.y) if step == Step.LOOK else randf_range(sleep_seconds.x, sleep_seconds.y) * 0.6
		Step.LOOK:
			step = Step.BACK
			_step_left = 0.6
		Step.BACK:
			step = Step.AWAY
			_step_left = randf_range(sleep_seconds.x, sleep_seconds.y)


## 0 = the back of its head, 1 = it looks at you.
func turned() -> float:
	match step:
		Step.TURN:
			var share: float = clampf(_step_age / turn_seconds, 0.0, 1.0)
			return 0.5 * sin(share * PI) if _fake else smoothstep(0.0, 1.0, share)
		Step.LOOK:
			return 1.0
		Step.BACK:
			return 1.0 - smoothstep(0.0, 0.6, _step_age)
	return 0.0


func _step_on_things(alien: Alien) -> void:
	var at: Vector3 = alien.global_position
	for index: int in _ducks.size():
		if _duck_wait[index] <= 0.0 and at.y < 0.35 and ((at - _ducks[index]) * Vector3(1.0, 0.0, 1.0)).length() < 0.62:
			_duck_wait[index] = 3.0
			_squeaks[index] = (_squeaks[index] + 1) % 256
			if step == Step.AWAY:
				_wake()
	for robot: Vector2 in _cleaners:
		var off := Vector2(at.x - cleaner_x(robot, clock), at.z - robot.x)
		if at.y < 0.5 and off.length() < CLEANER + 0.38:
			alien.hit_by_world(Vector3(signf(off.x + 0.01) * 4.5, 0.0, signf(off.y + 0.01) * 3.0))


## A squeak: it turns round now, and all the way.
func _wake() -> void:
	step = Step.TURN
	_fake = false
	_step_age = 0.0
	_step_left = turn_seconds


func cleaner_x(robot: Vector2, when: float) -> float:
	return (half_x() - CLEANER - 0.1) * sin(when * 0.85 + robot.y)


func _fetch(alien: Alien, delta: float) -> void:
	var seat: int = alien.player_index
	var at: Vector3 = alien.global_position
	if at.z < plate_z() + 1.9 and (_carry[seat] as int) < carry_most:
		_taking[seat] = (_taking.get(seat, 0.0) as float) + delta
		if (_taking[seat] as float) >= take_seconds:
			_taking[seat] = 0.0
			_carry[seat] = (_carry[seat] as int) + 1
	else:
		_taking[seat] = 0.0
	if (_carry[seat] as int) > 0 and ((at - jar_of(slot_of(seat))) * Vector3(1.0, 0.0, 1.0)).length() < 1.45:
		points[seat] = mini((points[seat] as int) + (_carry[seat] as int), jar_size)
		_carry[seat] = 0


func _is_moving(alien: Alien) -> bool:
	return Vector2(alien.velocity.x, alien.velocity.z).length() > MOVING or not alien.is_on_floor()


func _on_polish(at: Vector3) -> bool:
	for strip: Rect2 in _polished:
		if strip.has_point(Vector2(at.x, at.z)):
			return true
	return false


func lamp_place() -> Vector3:
	return Vector3(0.0, LAMP_HIGH, plate_z() - HEAD_AT + 1.5)


## True when a big toy stands between the lamp and the middle of this alien, high enough to shade it.
func is_hidden(at: Vector3) -> bool:
	var lamp: Vector3 = lamp_place()
	var from := Vector2(lamp.x, lamp.z)
	var way: Vector2 = Vector2(at.x, at.z) - from
	for hide: Array in _hides:
		var middle := Vector2((hide[0] as Vector3).x, (hide[0] as Vector3).z)
		var share: float = (middle - from).dot(way) / way.length_squared()
		if share <= 0.0 or share >= 1.0:
			continue
		if (from + way * share).distance_to(middle) < (hide[1] as float) and lerpf(lamp.y, 0.5, share) < (hide[2] as float):
			return true
	return false


## The cookies are gone, and back to the last line on the way here.
func _catch(alien: Alien) -> void:
	var seat: int = alien.player_index
	_carry[seat] = 0
	_caught[seat] = (_caught[seat] as int) + 1
	_safe_for[seat] = 1.3
	var line: float = ceilf((home_z() - alien.global_position.z) / PART) - 1.0
	var back: float = home_z() - PART * maxf(line, 0.0)
	if back - alien.global_position.z < 1.4:
		back = minf(back + PART, home_z())
	alien.global_position = Vector3(alien.global_position.x, 0.1, back + 0.8)
	alien.velocity = Vector3.ZERO
	alien.reset_physics_interpolation()


func is_over() -> bool:
	return points.values().any(func(count: int) -> bool: return count >= jar_size)


## Just as many cookies: whoever still carries some is ahead.
func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(points.get(seat, 0) as int) + 0.1 * float(_carry.get(seat, 0) as int)
	return result


func collect_state() -> Dictionary:
	return {"s": step, "a": snappedf(_step_age, 0.01), "f": _fake, "o": points, "c": _carry, "n": _caught, "q": _squeaks, "k": clock, "e": _seed}


func apply_state(game_state: Dictionary) -> void:
	var course_seed: int = game_state.get("e", 0)
	if order.is_empty() and course_seed != 0:
		_build_course(course_seed)
	step = game_state.get("s", step) as Step
	_step_age = game_state.get("a", _step_age) as float
	_fake = game_state.get("f", _fake) as bool
	points = game_state.get("o", points) as Dictionary
	_carry = game_state.get("c", _carry) as Dictionary
	_caught = game_state.get("n", _caught) as Dictionary
	_squeaks = game_state.get("q", _squeaks) as PackedByteArray
	var said: float = game_state.get("k", clock)
	clock = lerpf(clock, said, 0.2) if absf(clock - said) < 0.5 else said


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	var at: Vector3 = alien.global_position
	bot.effort = 1.0
	var nerve: float = _bot_nerve.get(seat, 0.5)
	var at_home: bool = at.z > home_z()
	if step == Step.LOOK and not at_home:
		_bot_nerve[seat] = randf()
		return
	if step == Step.TURN and not at_home:
		# How long it dares to go on. The good ones know that polish needs a longer way to stop.
		var dares: float = turn_seconds * (bot.by_level(0.72, 0.6, 0.62) + nerve * bot.by_level(0.42, 0.28, 0.24))
		if _on_polish(at):
			dares -= bot.by_level(0.1, 0.35, 0.5)
		if _step_age > dares:
			for other: Alien in net_world.alien_list():
				var gap: Vector3 = other.global_position - at
				if other != alien and gap.length() < 1.5 and alien.facing().dot(gap.normalized()) > 0.4 and randf() < bot.by_level(0.02, 0.05, 0.09):
					alien.queue_action("shove")
			return
	elif step == Step.AWAY and _step_age < bot.by_level(0.5, 0.3, 0.12) * nerve and not at_home:
		return
	var carries: int = _carry[seat]
	var wants: int = clampi(int(bot.by_level(1.0, 2.0, 3.0)) + int(nerve * 1.5), 1, carry_most)
	var going_home: bool = carries >= wants or carries > 0 and (at.z > plate_z() + 3.0 or time_left < 12.0)
	var goal := Vector3(clampf(at.x, 1.0 - half_x(), half_x() - 1.0), 0.0, plate_z() + 1.4)
	if going_home:
		goal = jar_of(slot_of(seat))
		if at.z < home_z() - 3.0:  # straight back first, everybody at once in front of the jars is a crowd
			goal.x = lerpf(at.x, goal.x, 0.3)
	var way: Vector3 = (goal - at) * Vector3(1.0, 0.0, 1.0)
	if way.length() < 0.4:
		return
	way = bot.around(way.normalized(), _hides)
	for hide: Array in _hides:  # one at the edge: only the inside leads past it
		var toy: Vector3 = hide[0]
		var gap: float = (toy.z - at.z) * signf(goal.z - at.z)
		if absf(toy.x) > half_x() - 1.5 and signf(toy.x) == signf(at.x) and gap > -0.3 and gap < 2.2 and absf(at.x) > absf(toy.x) - (hide[1] as float) - 0.55:
			way = Vector3(-signf(at.x), 0.0, 0.0)
	var ahead: float = signf(way.z)
	for row: float in _hurdles:
		if (row - at.z) * ahead > 0.3 and (row - at.z) * ahead < 1.15:
			bot.press("jump", 0.3)
	if randf() > bot.by_level(0.5, 0.2, 0.05):  # the easy ones do not look where they step
		for duck: Vector3 in _ducks:
			var off: Vector3 = (at - duck) * Vector3(1.0, 0.0, 1.0)
			if off.length() < 1.25 and off.normalized().dot(way) < 0.2:
				way += Vector3(signf(off.x + 0.01), 0.0, 0.0) * (1.4 - off.length()) * 1.8
	for robot: Vector2 in _cleaners:
		var off := Vector2(at.x - cleaner_x(robot, clock + 0.35), at.z - robot.x)
		if absf(off.x) < CLEANER + 0.7 and off.y * -ahead > 0.0 and off.y * -ahead < CLEANER + 1.0:
			way = Vector3(signf(off.x), 0.0, 0.0) if off.y * -ahead < CLEANER + 0.6 else Vector3.ZERO
	for other: Alien in net_world.alien_list():  # and not through each other: a bump in the light is a catch
		var gap: Vector3 = (at - other.global_position) * Vector3(1.0, 0.0, 1.0)
		if other != alien and gap.length() < 1.3:
			way += gap.normalized() * bot.by_level(0.2, 0.5, 0.8)
	bot.steer(Vector2(way.x, way.z).limit_length(1.0))


# ---- The picture ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	clock += delta
	if not is_authority():
		_step_age += delta
	super(delta)


func _process(delta: float) -> void:
	_follow(delta)
	var time: float = Time.get_ticks_msec() * 0.001
	var share: float = turned() if phase == Phase.PLAYING else 0.0
	_draw_giant(delta, time, share)
	_draw_warning(share)
	if step != _seen_step:
		_seen_step = step
		if phase == Phase.PLAYING and step == Step.LOOK:
			Sfx.play("clack", 0.0, 0.7)
			Sfx.play("count", -6.0, 0.6)
			add_shake(0.25)
	if step == Step.TURN and phase == Phase.PLAYING:  # ticks that come faster and faster
		_tick_clock -= delta
		if _tick_clock <= 0.0:
			_tick_clock = lerpf(0.32, 0.09, clampf(_step_age / turn_seconds, 0.0, 1.0))
			Sfx.play("tick", -5.0, 0.7 + 0.7 * share)
	for index: int in _duck_nodes.size():
		var node: Node3D = _duck_nodes[index]
		if _squeaks[index] != _seen_squeaks[index]:
			_seen_squeaks[index] = _squeaks[index]
			node.scale = Vector3(1.5, 0.35, 1.5)
			Fx.popup(self, node.position + Vector3(0.0, 1.0, 0.0), "SQUEAK!", Brand.TITLE, 100)
			Sfx.play("pop", 0.0, 2.2)
		node.scale = node.scale.lerp(Vector3.ONE, 1.0 - exp(-7.0 * delta))
	for index: int in _cleaner_nodes.size():
		var robot: Vector2 = _cleaners[index]
		_cleaner_nodes[index].position = Vector3(cleaner_x(robot, clock), 0.0, robot.x)
		_cleaner_nodes[index].rotation.y = clock * 1.4
	for alien: Alien in net_world.alien_list():
		_draw_player(alien)


## Online you follow yourself; on one screen the camera follows the middle of the group.
func _follow(delta: float) -> void:
	var total: float = 0.0
	var count: int = 0
	for alien: Alien in net_world.alien_list():
		var watched: bool = alien.is_mine() if Net.mode != Net.Mode.LOCAL else (Session.demo or not Session.is_bot(alien.player_index))
		if watched:
			total += alien.picture_position().z
			count += 1
	if count == 0:
		return
	_focus = _glide.smooth(clampf(total / float(count), -home_z() + 1.0, home_z() - 1.0), 0.15, delta)
	_camera_home.z = camera_from().z + _focus - home_z()
	var lens := _camera.attributes as CameraAttributesPractical
	if lens != null:
		lens.dof_blur_far_distance = 60.0  # the giant is never out of focus


func _draw_giant(delta: float, time: float, share: float) -> void:
	_lamp.light_energy = lerpf(0.0, 1.6, smoothstep(0.35, 0.95, share)) + (9.0 if step == Step.LOOK and phase == Phase.PLAYING else 0.0)
	_lamp.visible = _lamp.light_energy > 0.02
	_lamp.look_at(Vector3((1.0 - share) * 26.0, 0.0, 2.0))
	_head.rotation.y = PI * (1.0 - share)
	_head.position.y = 3.6 + 0.12 * sin(time * 2.0) * (1.0 - share) + 0.35 * share
	_head.rotation.z = lerpf(0.14, 0.0, share)
	for eye: Node3D in _eyes:
		eye.scale.y = lerpf(eye.scale.y, 1.0 if share > 0.9 else 0.35, 1.0 - exp(-22.0 * delta))
	_snore.position = _head.position + Vector3(3.2, 1.4 + 0.35 * sin(time * 2.2), 1.4)
	_snore.text = "!" if step == Step.LOOK else ("?" if step == Step.TURN else "Z z z")
	_snore.modulate = Color("ff8a6a") if step == Step.LOOK else (Brand.TITLE if step == Step.TURN else Color("c9c2ff"))


## The bar at the top fills while it turns: green, yellow, red.
func _draw_warning(share: float) -> void:
	_warn.visible = phase == Phase.PLAYING
	_warn_fill.size.x = 312.0 * share
	var looks: bool = step == Step.LOOK
	_warn_paint.bg_color = Color("ff4b3e") if looks else Color("5fd07a").lerp(Color("ffc93c"), clampf(share * 2.0, 0.0, 1.0)).lerp(Color("ff7a3a"), clampf(share * 2.0 - 1.0, 0.0, 1.0))
	_warn_text.text = "DON'T MOVE!" if looks else ("It is turning ..." if step == Step.TURN else "Fast asleep")


func _draw_player(alien: Alien) -> void:
	var seat: int = alien.player_index
	var has: int = _carry.get(seat, 0)
	var held: Array[Node3D] = _held[seat]
	while held.size() < has:
		var cookie: Node3D = _make_cookie(0.42)
		cookie.position = Vector3(0.0, 1.42 + 0.2 * float(held.size()), 0.0)
		cookie.rotation_degrees = Vector3(8.0, 40.0 * float(held.size()), 0.0)
		alien.picture().add_child(cookie)
		held.append(cookie)
		if is_me(alien):
			Sfx.play("pick", -5.0, 0.9 + 0.12 * float(held.size()))
	while held.size() > has:
		(held.pop_back() as Node3D).queue_free()
	if is_authority():
		alien.carrying = has > 0
	var at: Vector3 = alien.picture_position() + Vector3(0.0, 1.6, 0.0)
	var now: int = points.get(seat, 0)
	var cookies: Array[Node3D] = _jar_cookies[seat]
	for index: int in cookies.size():
		cookies[index].visible = index < now
	if now != (_seen_points[seat] as int):
		var jar: Vector3 = jar_of(slot_of(seat)) + Vector3(0.0, 2.2, 0.0)
		Fx.popup(self, jar, "+%d" % (now - (_seen_points[seat] as int)), Brand.TITLE, 110)
		Fx.burst(self, jar, Color("d99a5b"), 14, 5.0)
		_seen_points[seat] = now
		Sfx.play("score", -3.0 if is_me(alien) else -12.0)
	if (_caught.get(seat, 0) as int) != (_seen_caught[seat] as int):
		_seen_caught[seat] = _caught[seat]
		Fx.popup(self, at, "CAUGHT!", Color("ff8a7a"), 110)
		Fx.burst(self, at, Color("d99a5b"), 14, 6.0)
		Sfx.play("smash", -4.0 if is_me(alien) else -12.0, 1.2)
		if is_me(alien):
			add_shake(0.5)
	alien.set_tag("%d / %d" % [now, jar_size], seat_color(seat).lightened(0.35), 1.75 + 0.22 * float(has))


func _make_cookie(size: float) -> Node3D:
	var holder := Node3D.new()
	_disc(holder, size, 0.16, Vector3.ZERO, Look.toy_material(Color("d99a5b"), 0.8))
	for chip: int in 6:
		_disc(holder, size * 0.15, 0.2, Vector3(sin(float(chip) * 2.4), 0.0, cos(float(chip) * 2.4)) * size * (0.35 + 0.09 * float(chip % 3)), Look.toy_material(Color("5a3524"), 0.6))
	return holder


func _disc(parent: Node3D, radius: float, height: float, at: Vector3, paint: Material, top: float = -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius if top < 0.0 else top
	mesh.bottom_radius = radius
	mesh.height = height
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position = at
	parent.add_child(node)
	return node


## The jar of one player, empty at first, with room for exactly as many cookies as it takes.
func _build_jar(seat: int) -> void:
	var node := Node3D.new()
	node.position = jar_of(slot_of(seat))
	add_child(node)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.75, 0.92, 1.0, 0.24)
	glass.roughness = 0.08
	var cookies: Array[Node3D] = []
	for index: int in jar_size:
		var cookie: Node3D = _make_cookie(0.36)
		cookie.position = Vector3(sin(float(index) * 2.1) * 0.14, 0.14 + 1.25 * float(index) / float(jar_size), cos(float(index) * 2.1) * 0.14)
		cookie.rotation_degrees = Vector3(10.0 * sin(float(index) * 1.3), 0.0, 10.0 * cos(float(index)))
		cookie.visible = false
		node.add_child(cookie)
		cookies.append(cookie)
	_jar_cookies[seat] = cookies
	_disc(node, 0.58, 1.45, Vector3(0.0, 0.73, 0.0), glass)
	_disc(node, 0.62, 0.14, Vector3(0.0, 1.45, 0.0), Look.toy_material(seat_color(seat), 0.4))
	_disc(node, 1.0, 0.05, Vector3(0.0, 0.02, 0.0), Look.glow_material(seat_color(seat), 0.5))
	add_shape(node, seat, 0.75, ink_on(seat_color(seat))).position = Vector3(0.0, 1.53, 0.0)  # on the lid
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = 0.55
	tube.height = 1.5
	shape.shape = tube
	shape.position.y = 0.75
	body.add_child(shape)
	node.add_child(body)


## The long plate under the nose of the giant.
func _build_plate() -> void:
	var z: float = plate_z() - 0.5
	Look.add_box(self, Vector3(half_x() * 2.0 - 1.0, 0.5, 1.5), Vector3(0.0, 0.25, z), Color("fff6e6"))
	Look.add_box(self, Vector3(half_x() * 2.0 - 0.8, 0.12, 1.8), Vector3(0.0, 0.06, z), Color("8a7fd0"), false)
	for index: int in int(half_x() * 5.0):
		var cookie: Node3D = _make_cookie(0.42)
		cookie.position = Vector3((float(index) + 0.5) / float(int(half_x() * 5.0)) * (half_x() * 2.0 - 1.8) - half_x() + 0.9, 0.6 + 0.16 * float(index % 3), z + 0.3 * sin(float(index) * 1.9))
		cookie.rotation_degrees = Vector3(16.0 * sin(float(index) * 1.3), 0.0, 16.0 * cos(float(index)))
		add_child(cookie)
	var light := OmniLight3D.new()
	light.light_color = Color("ffcf8a")
	light.light_energy = 1.7
	light.omni_range = 7.5
	light.position = Vector3(0.0, 2.8, z + 0.9)
	add_child(light)


## A giant child in a night cap, over the edge of the bed. First you see the back of its head.
func _build_giant() -> void:
	var bed_z: float = plate_z() - HEAD_AT
	_head = Node3D.new()
	_head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_head.position = Vector3(0.0, 3.6, bed_z)
	_head.scale = Vector3.ONE * 1.5
	add_child(_head)
	var skin: StandardMaterial3D = Look.toy_material(Color("f2c09a"), 0.7)
	_ball(_head, Vector3.ZERO, Vector3(1.75, 1.6, 1.6), skin)
	_ball(_head, Vector3(0.0, 0.1, -0.35), Vector3(1.78, 1.6, 1.45), Look.toy_material(Color("8a5a3c"), 0.9))  # hair
	_ball(_head, Vector3(-1.7, 0.0, 0.0), Vector3(0.36, 0.45, 0.3), skin)
	_ball(_head, Vector3(1.7, 0.0, 0.0), Vector3(0.36, 0.45, 0.3), skin)
	_ball(_head, Vector3(0.0, -0.25, 1.6), Vector3(0.28, 0.24, 0.24), Look.toy_material(Color("eba988"), 0.7))
	for x: float in [-1.0, 1.0]:
		_ball(_head, Vector3(x * 0.95, -0.42, 1.22), Vector3(0.34, 0.22, 0.12), Look.toy_material(Color("f09a92"), 0.8))
		var eye := Node3D.new()
		eye.position = Vector3(x * 0.6, 0.18, 1.42)
		_head.add_child(eye)
		_ball(eye, Vector3.ZERO, Vector3(0.36, 0.44, 0.14), Look.toy_material(Color("ffffff"), 0.3))
		_ball(eye, Vector3(0.0, -0.06, 0.12), Vector3(0.18, 0.24, 0.08), Look.toy_material(Color("2a2140"), 0.2))
		_eyes.append(eye)
	_ball(_head, Vector3(0.0, -0.85, 1.32), Vector3(0.32, 0.10, 0.1), Look.toy_material(Color("a8534e"), 0.7))
	_disc(_head, 1.62, 1.9, Vector3(0.0, 1.55, -0.1), Look.toy_material(Color("5f7fd8"), 0.85), 0.35)
	_disc(_head, 1.72, 0.4, Vector3(0.0, 0.75, -0.1), Look.toy_material(Color("fff6e6"), 0.9))
	_ball(_head, Vector3(0.0, 2.65, -0.1), Vector3(0.42, 0.42, 0.42), Look.toy_material(Color("fff6e6"), 0.9))
	var wide: float = half_x() * 2.0 + 8.0
	Look.add_box(self, Vector3(wide, 2.6, 3.4), Vector3(0.0, 0.7, bed_z), Color("7a86d8"), false)
	Look.add_box(self, Vector3(wide + 0.2, 0.7, 3.6), Vector3(0.0, 2.1, bed_z), Color("eceaff"), false)
	_lamp = SpotLight3D.new()
	_lamp.light_color = Color("ffeab0")
	_lamp.spot_angle = 48.0
	_lamp.spot_range = 60.0
	_lamp.spot_attenuation = 0.25
	_lamp.spot_angle_attenuation = 0.6
	_lamp.shadow_enabled = true
	_lamp.light_energy = 0.0
	add_child(_lamp)
	_lamp.position = lamp_place()
	_snore = Label3D.new()
	_snore.font = load("res://assets/fonts/fredoka_bold.tres")
	_snore.font_size = 200
	_snore.outline_size = 44
	_snore.pixel_size = 0.012
	_snore.outline_modulate = Brand.OUTLINE
	_snore.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_snore.no_depth_test = true
	_snore.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_snore)


func _build_warning() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_warn = Panel.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Brand.PLATE
	back.set_corner_radius_all(15)
	_warn.add_theme_stylebox_override("panel", back)
	_warn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_warn.offset_left = -160.0
	_warn.offset_right = 160.0
	_warn.offset_top = 8.0
	_warn.offset_bottom = 42.0
	_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_warn)
	_warn_fill = Panel.new()
	_warn_paint = StyleBoxFlat.new()
	_warn_paint.set_corner_radius_all(12)
	_warn_fill.add_theme_stylebox_override("panel", _warn_paint)
	_warn_fill.position = Vector2(4.0, 4.0)
	_warn_fill.size = Vector2(0.0, 26.0)
	_warn.add_child(_warn_fill)
	_warn_text = Label.new()
	_warn_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_warn_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warn_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_warn_text.add_theme_font_size_override("font_size", 20)
	_warn_text.add_theme_constant_override("outline_size", 6)
	_warn_text.add_theme_color_override("font_outline_color", Brand.OUTLINE)
	_warn.add_child(_warn_text)


func _build_cleaner() -> Node3D:
	var node := Node3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	_disc(node, CLEANER, 0.34, Vector3(0.0, 0.2, 0.0), Look.toy_material(Color("e8ecf5"), 0.35))
	_disc(node, CLEANER * 0.72, 0.1, Vector3(0.0, 0.4, 0.0), Look.toy_material(Color("5a6488"), 0.3))
	_disc(node, 0.2, 0.08, Vector3(0.0, 0.48, 0.0), Look.glow_material(Color("ff6a5a"), 2.0))
	for turn: int in 3:
		var at: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, TAU * float(turn) / 3.0) * CLEANER
		_disc(node, 0.3, 0.06, at + Vector3(0.0, 0.06, 0.0), Look.toy_material(Color("ffc93c"), 0.8))
	return node


func _ball(parent: Node3D, at: Vector3, size: Vector3, paint: Material) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position = at
	node.scale = size
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # it sits in front of its own lamp
	parent.add_child(node)
