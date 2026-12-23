class_name TumbleRoom
extends Survival
## Tumble Room: the big arrow in the middle spins and stops, and that wall is "down". Everything
## slides toward it, you too, and the wall itself turns into pins. Run against the pull, or get
## behind a pillar: there is one fewer than there are players.

const GAME_SECONDS: float = 75.0
const SPIN: float = 1.9  # seconds the arrow spins (the warning)
const PULL_FOR: float = 3.6
const CALM: float = 1.1
const PULL_FROM: float = 4.8  # metres per second; an alien runs 6
const PULL_TO: float = 8.2  # by now running is not enough: get behind a pillar
const PILLAR: float = 0.62  # half its width
const PINS: float = 0.85  # how close to the wall hurts
const TOY: float = 0.55

enum Step { SPIN, PULL, CALM }


class Junk extends RefCounted:
	var at: Vector3 = Vector3.ZERO
	var speed: Vector3 = Vector3.ZERO
	var kind: int = 0
	var picture: Node3D


var step: Step = Step.CALM
var side: int = 0  # 0 front, 1 right, 2 back, 3 left
var _step_left: float = 1.2
var _turns: int = 0
var _pillars: Array[Vector3] = []
var _junk: Array[Junk] = []
var _arrow: Node3D
var _arrow_paint: StandardMaterial3D
var _pins: Array[Node3D] = []
var _walls: Array[StandardMaterial3D] = []
var _tilt: Vector2 = Vector2.ZERO
var _seen_step: Step = Step.CALM
var _bot_pillar: Dictionary = {}


func allows_catch() -> bool:
	return true


func title() -> String:
	return "TUMBLE ROOM"


func rules() -> String:
	return "The arrow picks which wall is DOWN. Run the other way,\nor hold on behind a pillar. The pins hurt!"


func hurt_word() -> String:
	return "PRICKED!"


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "ring"


func camera_from() -> Vector3:
	return Vector3(0.0, 13.6, 13.6) * by_crowd(1.0, 1.0, 1.0, 1.26)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.0, 0.1)


func spawn_points() -> Array[Vector3]:
	return ring_of_spots(3.6 if crowd <= 4 else half() - 1.5)


func half() -> float:
	return by_crowd(6.0, 6.0, 6.0, 7.9)


## One pillar fewer than there are players.
func _pillar_spots() -> Array[Vector3]:
	match crowd:
		2:
			return [Vector3.ZERO]
		3:
			return [Vector3(-2.5, 0.0, 0.6), Vector3(2.5, 0.0, -0.6)]
		4:
			return [Vector3(-2.7, 0.0, 1.5), Vector3(2.7, 0.0, 1.5), Vector3(0.0, 0.0, -2.6)]
	# A ring round the arrow. For eight there is one in the middle as well, with the arrow on top.
	var spots: Array[Vector3] = []
	var round: int = 6 if crowd == 8 else crowd - 1
	for index: int in round:
		spots.append(Vector3.RIGHT.rotated(Vector3.UP, TAU * (float(index) + 0.25) / float(round)) * (half() * 0.55))
	if crowd == 8:
		spots.append(Vector3.ZERO)
	return spots


static func way_of(index: int) -> Vector3:
	return [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT][index]


func build_world() -> void:
	RoomKit.corner(self, -2.0, -17.0, [Color("7a5a86"), Color("856592"), Color("ffd59a")], [
			["ball", Vector3(-6.0, 0.0, -10.6), 0.0, 1.8, 0.15], ["bunny", Vector3(0.0, 0.0, -12.0), 0.0, 1.7, 0.15],
			["duck", Vector3(6.4, 0.0, -10.8), -14.0, 1.6, 0.15], ["mushroom_lamp", Vector3(12.0, 0.0, -9.4), 0.0, 1.9, 0.0],
			["toy_box", Vector3(-13.0, 0.0, -7.0), 30.0, 1.5, 0.2], ["rings", Vector3(-12.4, 0.0, 1.6), 0.0, 1.5, 0.2],
			["rocket", Vector3(12.8, 0.0, 0.0), 0.0, 1.3, 0.2]])
	Look.add_mat(self, half() + 0.4, Color("f2d9a8"), Color("eacb94"), 0, Color("c99f66"))
	var colors: Array[Color] = [Color("e4775f"), Color("6fa8d6"), Color("7fbf8a"), Color("c48ad6")]
	for index: int in 4:
		_build_wall(index, colors[index])
	for spot: Vector3 in _pillar_spots():
		_pillars.append(spot)
		Look.add_box(self, Vector3(PILLAR * 2.0, 1.9, PILLAR * 2.0), spot + Vector3(0.0, 0.95, 0.0), Color("fff1d0"))
		Look.add_box(self, Vector3(PILLAR * 2.3, 0.3, PILLAR * 2.3), spot + Vector3(0.0, 1.85, 0.0), Color("f2b84b"), false)
	_build_arrow()
	for index: int in 3 + crowd / 2:
		_build_junk(index)


func on_aliens_ready() -> void:
	super()
	for alien: Alien in net_world.alien_list():
		alien.hit_scale = 0.7
		alien.stun_scale = 0.65
		alien.safe_after_hit = 0.9


func tick_host(delta: float) -> void:
	super(delta)
	_step_left -= delta
	if _step_left <= 0.0:
		_next_step()
	var pull: Vector3 = way_of(side) * strength() if step == Step.PULL else Vector3.ZERO
	for alien: Alien in net_world.alien_list():
		alien.drift = alien.drift.move_toward(pull, 14.0 * delta) if not alien.is_ghost() else Vector3.ZERO
		if alien.is_ghost():
			continue
		# Knocked over or in the air, the pull gets you as well.
		if alien.is_stunned():
			alien.velocity += pull * 1.6 * delta
		if step == Step.PULL and alien.global_position.dot(way_of(side)) > half() - PINS:
			_pricked(alien)
	for junk: Junk in _junk:
		_tumble(junk, pull, delta)


func strength() -> float:
	return lerpf(PULL_FROM, PULL_TO, clampf(elapsed / 55.0, 0.0, 1.0))


func _next_step() -> void:
	match step:
		Step.SPIN:
			step = Step.PULL
			_step_left = PULL_FOR
		Step.PULL:
			step = Step.CALM
			_step_left = lerpf(CALM, 0.4, clampf(elapsed / 50.0, 0.0, 1.0))
		Step.CALM:
			step = Step.SPIN
			_step_left = lerpf(SPIN, 1.2, clampf(elapsed / 55.0, 0.0, 1.0))
			_turns += 1
			var next: int = randi() % 4
			side = next if next != side else (side + 1 + randi() % 3) % 4


## Thrown back to the middle, with a moment to get up.
func _pricked(alien: Alien) -> void:
	if hurt(alien, -way_of(side) * 13.0, 2.2):
		alien.velocity.y = 6.5


func _tumble(junk: Junk, pull: Vector3, delta: float) -> void:
	junk.speed += pull * 2.4 * delta
	junk.speed *= exp(-(0.9 if step == Step.PULL else 2.4) * delta)
	junk.at += junk.speed * delta
	var edge: float = half() - TOY
	for axis: int in [0, 2]:
		if absf(junk.at[axis]) > edge:
			junk.at[axis] = clampf(junk.at[axis], -edge, edge)
			junk.speed[axis] *= -0.45
	for pillar: Vector3 in _pillars:
		var gap: Vector3 = junk.at - pillar
		if absf(gap.x) < PILLAR + TOY and absf(gap.z) < PILLAR + TOY:
			var axis: int = 0 if absf(gap.x) > absf(gap.z) else 2
			junk.at[axis] = pillar[axis] + signf(gap[axis]) * (PILLAR + TOY)
			junk.speed[axis] *= -0.4
	for alien: Alien in alive():
		var offset: Vector3 = (alien.global_position - junk.at) * Vector3(1.0, 0.0, 1.0)
		if offset.length() < TOY + 0.4 and alien.global_position.y < 0.7:
			if junk.speed.length() > 3.6 and alien.can_be_hit() and not is_safe(alien):
				alien.receive_shove(junk.speed.limit_length(6.0))
			elif junk.speed.length() < 3.0:
				junk.speed -= offset.normalized() * 1.5  # just kick it aside


func collect_state() -> Dictionary:
	var state: Dictionary = super()
	var places := PackedVector3Array()
	for junk: Junk in _junk:
		places.append(junk.at)
	state.merge({"s": step, "d": side, "e": _step_left, "j": places})
	return state


func apply_state(game_state: Dictionary) -> void:
	super(game_state)
	step = game_state.get("s", step) as Step
	side = game_state.get("d", side) as int
	_step_left = game_state.get("e", _step_left) as float
	var places: PackedVector3Array = game_state.get("j", PackedVector3Array())
	for index: int in mini(places.size(), _junk.size()):
		_junk[index].at = places[index]


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	if alien.is_ghost():
		bot_haunt(bot, alien)
		return
	var seat: int = alien.player_index
	var at: Vector3 = alien.global_position
	bot.effort = bot.by_level(0.8, 0.92, 1.0)
	# Hard CPUs read the arrow before it stops.
	var known: bool = step == Step.PULL or (step == Step.SPIN and _step_left < bot.by_level(0.0, 0.5, 1.0))
	if not known:
		_bot_pillar.erase(seat)
		bot.steer_to(spawn_points()[slot_of(seat)] * 0.55, 0.5)
		return
	var down: Vector3 = way_of(side)
	if not _bot_pillar.has(seat):
		_bot_pillar[seat] = _bot_pick(alien, down) if randf() < bot.by_level(0.35, 0.7, 0.95) else -1
	var pick: int = _bot_pillar[seat]
	if pick >= 0:
		# Upstream of the pillar: the pull holds us against it.
		var spot: Vector3 = _pillars[pick] - down * (PILLAR + 0.45)
		bot.steer_to(spot, 0.2)
		for other: Alien in alive():
			var offset: Vector3 = (other.global_position - at) * Vector3(1.0, 0.0, 1.0)
			if other != alien and offset.length() < 1.4 and alien.facing().dot(offset.normalized()) > 0.4:
				bot.press("shove", 1.5)
		return
	var goal: Vector3 = -down * (half() - 1.6)
	goal += Vector3(down.z, 0.0, down.x) * (float(slot_of(seat)) - float(crowd - 1) / 2.0) * 1.8
	bot.steer_to(goal, 0.3)
	for junk: Junk in _junk:
		if junk.at.distance_to(at) < 1.5 and junk.speed.length() > 3.0 and randf() < bot.by_level(0.02, 0.1, 0.3):
			bot.press("jump", 0.5)


func _bot_pick(alien: Alien, down: Vector3) -> int:
	var best: int = -1
	var best_away: float = 4.6
	for index: int in _pillars.size():
		var spot: Vector3 = _pillars[index] - down * (PILLAR + 0.45)
		var away: float = ((spot - alien.global_position) * Vector3(1.0, 0.0, 1.0)).length()
		for other: Alien in alive():
			if other != alien and other.global_position.distance_to(spot) < away - 0.4:
				away += 2.0
		if away < best_away:
			best_away = away
			best = index
	return best


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	var time: float = Time.get_ticks_msec() * 0.001
	var goal: float = atan2(-way_of(side).z, way_of(side).x)
	if step == Step.SPIN and _step_left > 0.35:
		_arrow.rotation.y += delta * lerpf(5.0, 17.0, clampf(_step_left / SPIN, 0.0, 1.0))
		if fmod(time, 0.14) < delta:
			Sfx.play("tick", -12.0, 1.3)
	else:
		_arrow.rotation.y = lerp_angle(_arrow.rotation.y, goal, 1.0 - exp(-16.0 * delta))
	_arrow_paint.emission_energy_multiplier = 1.6 + 1.2 * sin(time * 14.0) if step == Step.PULL else 0.5
	for index: int in 4:
		var hot: bool = index == side and (step == Step.PULL or (step == Step.SPIN and _step_left < 0.35)) and phase == Phase.PLAYING
		var out: float = lerpf(_pins[index].get_meta("out") as float, 1.0 if hot else 0.0, 1.0 - exp(-14.0 * delta))
		_pins[index].set_meta("out", out)
		_pins[index].visible = out > 0.04
		_pins[index].position = way_of(index) * (half() + 0.35 - 0.75 * out)
		_walls[index].emission_energy_multiplier = (0.5 + 0.4 * sin(time * 16.0)) * out
	# The whole picture leans, so your stomach feels which way is down.
	var lean: Vector2 = Vector2(way_of(side).x, way_of(side).z) if step == Step.PULL else Vector2.ZERO
	_tilt = _tilt.lerp(lean, 1.0 - exp(-4.0 * delta))
	_camera.rotation.z += _tilt.x * 0.085
	_camera.position += Vector3(-_tilt.x * 0.9, _tilt.y * 0.5, -_tilt.y * 0.7) * 0.6
	for index: int in _junk.size():
		var junk: Junk = _junk[index]
		var there := Vector3(junk.at.x, TOY, junk.at.z)
		var moved: Vector3 = there - junk.picture.position
		junk.picture.position = junk.picture.position.lerp(there, 1.0 - exp(-24.0 * delta))
		if moved.length() > 0.02:
			junk.picture.rotate(Vector3.UP.cross(moved.normalized()).normalized(), moved.length() * 0.4 / TOY)
	if step != _seen_step:
		_seen_step = step
		if step == Step.PULL:
			Sfx.play("whoosh", 0.0, 0.5)
			add_shake(0.35)


func shout() -> String:
	return "DOWN!" if step == Step.PULL and _step_left > PULL_FOR - 0.7 else ""


func _build_wall(index: int, color: Color) -> void:
	var turn: float = 0.0 if index % 2 == 0 else PI / 2.0
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half() * 2.0 + 1.0, 4.0, 0.5)
	shape.shape = box
	body.add_child(shape)
	body.position = way_of(index) * (half() + 0.25) + Vector3(0.0, 2.0, 0.0)
	body.rotation.y = turn
	add_child(body)
	var paint: StandardMaterial3D = Look.toy_material(color, 0.6)
	paint.emission_enabled = true
	paint.emission = Color("ff3a20")
	paint.emission_energy_multiplier = 0.0
	_walls.append(paint)
	var tall: float = 0.55 if index == 0 else 1.4  # low toward the camera
	for block: int in 6:
		var node := MeshInstance3D.new()
		node.mesh = Look.rounded_box(Vector3(half() / 3.0 - 0.06, tall, 0.6), 0.16)
		node.material_override = paint
		node.position = way_of(index) * (half() + 0.42) + Vector3(cos(turn), 0.0, sin(turn)) * (float(block) - 2.5) * (half() / 3.0) + Vector3(0.0, tall / 2.0 - 0.05, 0.0)
		node.rotation.y = turn
		add_child(node)
	var pins := Node3D.new()
	pins.set_meta("out", 0.0)
	pins.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(pins)
	_pins.append(pins)
	var count: int = roundi(half() * 2.0 / 0.88) - 1
	for pin: int in count:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = 0.17
		mesh.height = 0.85
		mesh.radial_segments = 10
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = Look.toy_material(Color("ff5a4a"), 0.35)
		node.position = Vector3(cos(turn), 0.0, sin(turn)) * (float(pin) - float(count - 1) / 2.0) * 0.88 + Vector3(0.0, 0.38, 0.0)
		node.basis = Basis(Quaternion(Vector3.UP, -way_of(index)))
		pins.add_child(node)


func _build_arrow() -> void:
	_arrow = Node3D.new()
	_arrow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_arrow.position.y = 2.35 if _pillars.has(Vector3.ZERO) else 0.03  # with a pillar in the middle: on top of it
	add_child(_arrow)
	_arrow_paint = Look.glow_material(Color("ff8a3a"), 0.6)
	var long: float = 0.8 if _pillars.has(Vector3.ZERO) else 1.0
	for part: Array in [[Vector3(1.9, 0.06, 0.5), Vector3(-0.4, 0.0, 0.0), 0.0], [Vector3(1.35, 0.06, 0.42), Vector3(0.78, 0.0, 0.4), 0.75], [Vector3(1.35, 0.06, 0.42), Vector3(0.78, 0.0, -0.4), -0.75]]:
		var node := MeshInstance3D.new()
		node.mesh = Look.rounded_box(part[0] as Vector3, 0.03)
		node.material_override = _arrow_paint
		node.position = part[1] as Vector3
		node.rotation.y = part[2] as float
		_arrow.add_child(node)
	_arrow.scale = Vector3.ONE * long


func _build_junk(index: int) -> void:
	var junk := Junk.new()
	junk.kind = index
	var out: float = 4.4 if crowd <= 4 else 2.15  # inside the ring of pillars
	junk.at = Vector3(cos(float(index) * 1.9 + 0.5) * out, TOY, sin(float(index) * 1.9 + 0.5) * out)
	junk.picture = Node3D.new()
	junk.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	junk.picture.position = junk.at
	add_child(junk.picture)
	var toy: String = ["die", "ball", "block_star", "ball", "die"][index % 5]
	var size: float = {"die": 1.1, "ball": 0.7, "block_star": 0.65}[toy]
	RoomKit.prop(junk.picture, toy, Vector3(0.0, -TOY, 0.0), 0.0, size)
	_junk.append(junk)
