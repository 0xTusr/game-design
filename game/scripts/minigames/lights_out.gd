class_name LightsOut
extends Survival
## Lights Out: sneak to the cookie jar while the giant sleeper snores, and carry a cookie home.
## When the snoring stutters, stop: the lamp comes on, and whoever moves in its light is caught. The first
## two times you are put back one line, the third time you are out, as a ghost that blows at the others.
## The polished floor lets you slide on, big toys throw a shadow to hide in, and a shove moves somebody else.

enum Step { SLEEP, STIR, LOOK }

const GAME_SECONDS: float = 65.0
const PACE: float = 0.74
const MOVING: float = 1.2  # faster than this counts
const GRACE: float = 0.30  # after the lamp comes on
const FAKE: float = 0.25  # how often the stutter is nothing
const TAKE: int = 2
const BRING: int = 3
const LAMP_HEIGHT: float = 5.2
const SLIPPERY: float = 0.15

var points: Dictionary = {}
var step: Step = Step.SLEEP
var side: int = 0  # where the sleeper is: 0 on the right, 1 in the middle of the back wall
var _step_left: float = 2.4
var _step_age: float = 0.0
var _fake: bool = false
var _cookies: Dictionary = {}  # seat -> carrying one
var _hides: Array[Array] = []  # [place, radius, height]
var _polished: Array[Rect2] = []
var _lamp: SpotLight3D
var _head: Node3D
var _eyes: Array[Node3D] = []
var _snore: Label3D
var _snore_clock: float = 0.0
var _seen_points: Dictionary = {}
var _seen_step: Step = Step.SLEEP
var _carried: Dictionary = {}
var _bot_nerve: Dictionary = {}


func title() -> String:
	return "LIGHTS OUT"


func rules() -> String:
	return "Fetch a cookie and bring it home while the giant sleeps.\nLamp on? Do not move! Caught: back one line. Three times: out."


func moves() -> Array:
	return [["move", "Sneak"], ["shove", "Shove them into the light"], ["jump", "Jump"]]


func start_lives() -> int:
	return 3


func duration() -> float:
	return GAME_SECONDS


func shout() -> String:
	return "FREEZE!" if step == Step.LOOK and _step_age < 0.7 else ""


func mood() -> String:
	return "night"


func half() -> Vector2:
	return Vector2(by_crowd(9.0, 9.4, 10.0, 12.0), by_crowd(4.2, 4.6, 5.0, 6.2))


func camera_from() -> Vector3:
	return Vector3(0.0, 12.6, 14.6) * by_crowd(0.98, 1.02, 1.08, 1.30)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.4, -1.1)


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var columns: int = 1 if crowd <= 4 else 2
	var rows: int = ceili(float(crowd) / float(columns))
	for index: int in crowd:
		var row: float = float(index / columns) - float(rows - 1) / 2.0
		spots.append(Vector3(-half().x + 0.8 + 1.35 * float(index % columns), 0.1, (row + 0.4 * float(index % columns)) * minf(2.0, (half().y * 2.0 - 2.2) / float(maxi(rows - 1, 1)))))
	return spots


## The pillow lines you are put back to.
func lines() -> Array[float]:
	return [-half().x + 1.4, -half().x / 3.0, half().x / 3.0]


func jar() -> Vector3:
	return Vector3(half().x - 1.3, 0.0, 0.0)


func build_world() -> void:
	RoomKit.corner(self, Look.BEDROOM_FLOOR, RoomKit.WALL_Z, [Color("3d4478"), Color("454d86"), Color("c9c2ff")], [
			["bed", Vector3(-10.0, 0.0, -12.0), 0.0, 1.2, 0.35], ["books", Vector3(-3.8, 0.0, -10.8), 14.0, 1.4, 0.3],
			["star_light", Vector3(-13.4, 0.0, -5.8), 20.0, 1.3, 0.1], ["robot", Vector3(-14.4, 0.0, 1.4), 50.0, 1.2, 0.3],
			["toy_box", Vector3(14.6, 0.0, -3.4), -34.0, 1.2, 0.3]])
	Look.add_mat(self, half().x, Color("7f79b8"), Color("766fae"), 0, Color("544c8c"), half().y)
	RoomKit.fence(self, half().x, "cushions", [Color("6b74c0"), Color("8a7fd0"), Color("5f9ac0")] as Array[Color], half().y)
	for x: float in [-half().x * 0.58, half().x * 0.62]:  # two strips of polished floor
		var strip := Rect2(x - half().x * 0.17, -half().y, half().x * 0.34, half().y * 2.0)
		_polished.append(strip)
		var plate: Node3D = Look.add_box(self, Vector3(strip.size.x, 0.04, strip.size.y - 0.3), Vector3(strip.get_center().x, 0.0, 0.0), Color("a9d4f0"), false)
		var shiny: StandardMaterial3D = Look.toy_material(Color("9cc8ec"), 0.08)
		shiny.metallic_specular = 0.9
		(plate.get_child(0) as MeshInstance3D).material_override = shiny
	for index: int in lines().size():
		var line: float = lines()[index]
		for stitch: int in 7:
			var z: float = (float(stitch) - 3.0) * half().y * 0.29
			Look.add_box(self, Vector3(0.22, 0.05, half().y * 0.2), Vector3(line, 0.02, z), Color("ffe6a8") if index == 0 else Color("e6ddff"), false)
	var d: float = half().y
	_hide("books", Vector3(-half().x * 0.30, 0.0, -d * 0.45), 1.0, 1.9)
	_hide("ball", Vector3(half().x * 0.10, 0.0, d * 0.42), 0.95, 1.8)
	_hide("die", Vector3(half().x * 0.38, 0.0, -d * 0.40), 0.85, 1.6)
	if crowd > 4:
		_hide("block_moon", Vector3(-half().x * 0.36, 0.0, d * 0.56), 0.85, 1.6)
		_hide("block_dot", Vector3(half().x * 0.06, 0.0, -d * 0.66), 0.85, 1.6)
	_build_jar()
	_build_sleeper()


func on_aliens_ready() -> void:
	super()
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		points[seat] = 0
		_seen_points[seat] = 0
		_cookies[seat] = false
		alien.speed_scale = PACE
		alien.stun_scale = 0.8
		alien.safe_after_hit = 0.8


## A solid toy whose shadow hides you.
func _hide(toy: String, at: Vector3, radius: float, height: float) -> void:
	_hides.append([at, radius, height])
	var node: MeshInstance3D = RoomKit.prop(self, toy, at, at.x * 13.0, 1.0)
	var box: AABB = node.mesh.get_aabb()
	node.scale = Vector3.ONE * minf(radius * 2.0 / maxf(box.size.x, box.size.z), height / box.size.y) * 1.08
	var body := StaticBody3D.new()
	body.position = at + Vector3(0.0, height / 2.0, 0.0)
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = radius * 0.92
	tube.height = height
	shape.shape = tube
	body.add_child(shape)
	add_child(body)


# ---- Rules (host) -------------------------------------------------------------------------

func tick_host(delta: float) -> void:
	super(delta)
	_step_age += delta
	_step_left -= delta
	if _step_left <= 0.0:
		_next_step()
	for alien: Alien in alive():
		var seat: int = alien.player_index
		var at: Vector3 = alien.global_position
		var smooth: bool = _on_polish(at)
		alien.friction_scale = SLIPPERY if smooth else 1.0
		alien.accel_scale = 0.45 if smooth else 1.0
		if step == Step.LOOK and _step_age > GRACE and not is_safe(alien) and _is_moving(alien) and not is_hidden(at):
			_catch(alien)
			continue
		if not (_cookies[seat] as bool) and ((at - jar()) * Vector3(1.0, 0.0, 1.0)).length() < 1.75:
			_cookies[seat] = true
			points[seat] = (points[seat] as int) + TAKE
		elif _cookies[seat] as bool and at.x < lines()[0]:
			_cookies[seat] = false
			points[seat] = (points[seat] as int) + BRING


func _next_step() -> void:
	_step_age = 0.0
	match step:
		Step.SLEEP:
			step = Step.STIR
			_fake = randf() < FAKE
			_step_left = randf_range(0.6, 0.95)
		Step.STIR:
			step = Step.SLEEP if _fake else Step.LOOK
			_step_left = randf_range(0.8, 1.6) if _fake else randf_range(1.5, 2.4)
		Step.LOOK:
			step = Step.SLEEP
			_step_left = randf_range(1.1, 3.0)
			if side == 0 and elapsed > GAME_SECONDS * 0.6:
				side = 1  # got up and went to the other window


func _is_moving(alien: Alien) -> bool:
	return Vector2(alien.velocity.x, alien.velocity.z).length() > MOVING or not alien.is_on_floor()


func _on_polish(at: Vector3) -> bool:
	for strip: Rect2 in _polished:
		if strip.has_point(Vector2(at.x, at.z)):
			return true
	return false


func lamp_place() -> Vector3:
	return Vector3(half().x * (0.72 if side == 0 else -0.25), LAMP_HEIGHT, -half().y - 3.6)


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
		if (from + way * share).distance_to(middle) < (hide[1] as float) and lerpf(lamp.y, 0.6, share) < (hide[2] as float):
			return true
	return false


func _catch(alien: Alien) -> void:
	var seat: int = alien.player_index
	_cookies[seat] = false
	lives[seat] = (lives[seat] as int) - 1
	_safe[seat] = 1.3
	if (lives[seat] as int) <= 0:
		_out_at[seat] = elapsed
		alien.enter_ghost()
		return
	var back: float = lines()[0]
	for line: float in lines():
		if alien.global_position.x > line + 0.6:
			back = line
	alien.global_position = Vector3(back - 0.7, 0.1, alien.global_position.z)
	alien.velocity = Vector3.ZERO
	alien.reset_physics_interpolation()


func is_over() -> bool:
	return alive().is_empty()


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():  # equal points: whoever stayed in longer
		result[seat] = float(points.get(seat, 0) as int) + 0.001 * (_out_at.get(seat, GAME_SECONDS + 1.0) as float)
	return result


func collect_state() -> Dictionary:
	var state: Dictionary = super()
	state.merge({"s": step, "a": _step_age, "w": side, "o": points, "c": _cookies})
	return state


func apply_state(game_state: Dictionary) -> void:
	super(game_state)
	step = game_state.get("s", step) as Step
	_step_age = game_state.get("a", _step_age) as float
	side = game_state.get("w", side) as int
	points = game_state.get("o", points) as Dictionary
	_cookies = game_state.get("c", _cookies) as Dictionary


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	if alien.is_ghost():
		bot_haunt(bot, alien)
		return
	var seat: int = alien.player_index
	var at: Vector3 = alien.global_position
	bot.effort = 1.0
	if step == Step.LOOK:
		_bot_nerve[seat] = randf()
		return
	var nerve: float = _bot_nerve.get(seat, 0.5)
	if step == Step.STIR:
		# How long it dares to go on. The good ones know that polish needs a longer way to stop.
		var dares: float = bot.by_level(0.42, 0.25, 0.12) + nerve * bot.by_level(0.42, 0.30, 0.22)
		if _on_polish(at):
			dares -= bot.by_level(0.0, 0.12, 0.2)
		if _step_age > dares:
			for other: Alien in alive():
				var gap: Vector3 = other.global_position - at
				if other != alien and gap.length() < 1.5 and alien.facing().dot(gap.normalized()) > 0.4 and randf() < bot.by_level(0.02, 0.05, 0.09):
					alien.queue_action("shove")
			return
	elif _step_age < bot.by_level(0.5, 0.3, 0.15) * (0.6 + nerve):
		return
	var home: bool = _cookies[seat]
	var goal: Vector3 = Vector3(lines()[0] - 0.7, 0.0, at.z * 0.9) if home else jar()
	var way: Vector3 = ((goal - at) * Vector3(1.0, 0.0, 1.0)).normalized()
	for hide: Array in _hides:  # round the big toys
		var off: Vector3 = (at - (hide[0] as Vector3)) * Vector3(1.0, 0.0, 1.0)
		var near: float = off.length() - (hide[1] as float)
		if near < 1.3 and off.normalized().dot(way) < 0.2:
			var turn := Vector3(-off.z, 0.0, off.x).normalized()
			way += turn * signf(turn.dot(way) + 0.01) * (1.3 - near) * 1.4 + off.normalized() * 0.4
	for other: Alien in alive():  # and not through each other: a bump in the light is a catch
		var gap: Vector3 = (at - other.global_position) * Vector3(1.0, 0.0, 1.0)
		if other != alien and gap.length() < 1.3:
			way += gap.normalized() * bot.by_level(0.2, 0.5, 0.8)
	bot.steer(Vector2(way.x, way.z).normalized())


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	var time: float = Time.get_ticks_msec() * 0.001
	var awake: bool = step == Step.LOOK and phase == Phase.PLAYING
	_lamp.light_energy = move_toward(_lamp.light_energy, 9.0 if awake else 0.0, delta * 60.0)
	_lamp.visible = _lamp.light_energy > 0.05
	var place: Vector3 = lamp_place()
	_lamp.position = _lamp.position.lerp(place, 1.0 - exp(-3.0 * delta))
	_lamp.look_at(Vector3(-half().x * 0.1, 0.0, half().y * 0.2))
	var lift: float = 0.75 if awake else (0.35 + 0.12 * sin(time * 34.0) if step == Step.STIR else 0.12 * sin(time * 2.2))
	_head.position = _head.position.lerp(Vector3(place.x, 1.2 + lift, place.z + 0.3), 1.0 - exp(-9.0 * delta))
	_head.rotation.z = lerpf(_head.rotation.z, 0.0 if awake else 0.16, 1.0 - exp(-8.0 * delta))
	for eye: Node3D in _eyes:
		eye.scale.y = lerpf(eye.scale.y, 1.0 if awake else (0.35 if step == Step.STIR else 0.09), 1.0 - exp(-22.0 * delta))
	_snore_clock += delta
	_snore.position = _head.position + Vector3(2.0, 1.7 + 0.35 * sin(time * 2.2), 0.6)
	_snore.text = "!" if awake else ("?" if step == Step.STIR else "Z z z")
	_snore.modulate = Color("ff8a6a") if awake else (Color("ffe08a") if step == Step.STIR else Color("c9c2ff"))
	if step != _seen_step:
		_seen_step = step
		if phase == Phase.PLAYING:
			if step == Step.STIR:
				Sfx.play("tick", -2.0, 0.7)
			elif step == Step.LOOK:
				Sfx.play("clack", 0.0, 0.7)
				Sfx.play("count", -6.0, 0.6)
				add_shake(0.25)
	for alien: Alien in net_world.alien_list():
		_draw_player(alien)


func _draw_player(alien: Alien) -> void:
	var seat: int = alien.player_index
	var has: bool = _cookies.get(seat, false) and not alien.is_ghost()
	if has and not _carried.has(seat):
		var cookie: Node3D = _make_cookie(0.42)
		cookie.position = Vector3(0.0, 1.55, 0.0)
		cookie.rotation_degrees.x = 60.0
		alien.picture().add_child(cookie)
		_carried[seat] = cookie
	elif not has and _carried.has(seat):
		(_carried[seat] as Node3D).queue_free()
		_carried.erase(seat)
	if is_authority():
		alien.carrying = has
	var at: Vector3 = alien.picture_position() + Vector3(0.0, 1.6, 0.0)
	var now: int = points.get(seat, 0)
	if now != (_seen_points[seat] as int):
		Fx.popup(self, at, "+%d" % (now - (_seen_points[seat] as int)), Color("ffe08a"), 100)
		Fx.burst(self, at, Color("d99a5b"), 12, 5.0)
		_seen_points[seat] = now
		Sfx.play("score", -4.0)
	if not alien.is_ghost():
		alien.set_tag("%s  %d" % ["●".repeat(lives.get(seat, 0) as int), now], seat_color(seat).lightened(0.35), 2.15 if has else 1.75)
	else:
		alien.set_tag(str(now), seat_color(seat).lightened(0.35))


func hurt_word() -> String:
	return "CAUGHT!"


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


func _build_jar() -> void:
	var node := Node3D.new()
	node.position = jar()
	add_child(node)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.75, 0.92, 1.0, 0.28)
	glass.roughness = 0.08
	for index: int in 9:
		var cookie: Node3D = _make_cookie(0.42)
		cookie.position = Vector3(sin(float(index) * 2.1) * 0.32, 0.18 + 0.17 * float(index), cos(float(index) * 2.1) * 0.32)
		cookie.rotation_degrees = Vector3(14.0 * sin(float(index) * 1.3), 0.0, 14.0 * cos(float(index)))
		node.add_child(cookie)
	_disc(node, 0.95, 1.9, Vector3(0.0, 0.95, 0.0), glass)
	_disc(node, 1.0, 0.24, Vector3(0.0, 2.0, 0.0), Look.toy_material(Color("e4574f"), 0.4))
	_disc(node, 0.22, 0.3, Vector3(0.0, 2.25, 0.0), Look.toy_material(Color("ffd76a"), 0.4))
	_disc(node, 1.35, 0.05, Vector3(0.0, 0.02, 0.0), Look.glow_material(Color("ffc84a"), 0.5))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = 0.9
	tube.height = 2.0
	shape.shape = tube
	shape.position.y = 1.0
	body.add_child(shape)
	node.add_child(body)
	var light := OmniLight3D.new()
	light.light_color = Color("ffcf8a")
	light.light_energy = 1.3
	light.omni_range = 4.5
	light.position = Vector3(0.0, 2.6, 1.0)
	node.add_child(light)


## A giant child in a night cap, peeping over the edge of the bed.
func _build_sleeper() -> void:
	_head = Node3D.new()
	_head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_head.position = lamp_place() + Vector3(0.0, 1.2 - LAMP_HEIGHT, 0.3)
	add_child(_head)
	var skin: StandardMaterial3D = Look.toy_material(Color("f2c09a"), 0.7)
	_ball(_head, Vector3.ZERO, Vector3(1.75, 1.6, 1.6), skin)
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
	var cap: Material = Look.toy_material(Color("5f7fd8"), 0.85)
	_disc(_head, 1.62, 1.9, Vector3(0.0, 1.55, -0.1), cap, 0.35)
	_disc(_head, 1.72, 0.4, Vector3(0.0, 0.75, -0.1), Look.toy_material(Color("fff6e6"), 0.9))
	_ball(_head, Vector3(0.0, 2.65, -0.1), Vector3(0.42, 0.42, 0.42), Look.toy_material(Color("fff6e6"), 0.9))
	# The edge of the bed, wide enough for both places.
	Look.add_box(self, Vector3(half().x * 2.0 + 6.0, 1.5, 2.6), Vector3(1.0, 0.1, -half().y - 3.0), Color("7a86d8"), false)
	Look.add_box(self, Vector3(half().x * 2.0 + 6.2, 0.5, 2.8), Vector3(1.0, 0.95, -half().y - 3.0), Color("eceaff"), false)
	_lamp = SpotLight3D.new()
	_lamp.light_color = Color("ffeab0")
	_lamp.spot_angle = 62.0
	_lamp.spot_range = 34.0
	_lamp.spot_attenuation = 0.4
	_lamp.spot_angle_attenuation = 0.5
	_lamp.shadow_enabled = true
	_lamp.light_energy = 0.0
	_lamp.position = lamp_place()
	add_child(_lamp)
	_snore = Label3D.new()
	_snore.font = load("res://assets/fonts/fredoka_bold.tres")
	_snore.font_size = 150
	_snore.outline_size = 34
	_snore.pixel_size = 0.008
	_snore.outline_modulate = Color(0.12, 0.08, 0.22)
	_snore.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_snore.no_depth_test = true
	_snore.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_snore)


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
