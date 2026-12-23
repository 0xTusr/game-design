class_name LaserHop
extends Survival
## Laser Hop: jump rope with light. A toy lighthouse on a record player sweeps the disc.
## Hop over the red beam; stay down under the blue one. It gets faster, more beams join,
## and now and then the whole thing stops and turns the other way.

const GAME_SECONDS: float = 60.0
const LOW_Y: float = 0.42  # height of a red beam
const HIGH_Y: float = 1.72  # height of a blue beam
const LOW_CLEAR: float = 0.38  # feet above this are over the red beam
const HIGH_CLEAR: float = 0.80  # feet above this put your head in the blue one
const BEAM_HALF: float = 0.40  # half the beam plus half an alien
const SPIN_FROM: float = 1.15  # radians per second
const SPIN_TO: float = 3.1
const TOWER: float = 0.95
## [seconds, angle behind the first beam, share of the spin, blue?]
const JOINING: Array = [[0.0, 0.0, 1.0, false], [13.0, PI, 1.0, false], [25.0, PI * 0.5, -0.45, true], [40.0, PI * 0.66, 1.0, false]]
const FLIP_WARNING: float = 1.0


class Beam extends RefCounted:
	var angle: float = 0.0
	var share: float = 1.0
	var high: bool = false
	var on: bool = false
	var picture: Node3D
	var shown: float = 0.0


var _beams: Array[Beam] = []
var _spin: float = 0.0
var _way: float = 1.0
var _flip_in: float = 9.0
var _head: Node3D
var _disc: Node3D
var _head_paint: StandardMaterial3D
var _bot_error: Dictionary = {}
var _seen_way: float = 1.0
var _seen_on: int = 1
var _seen_warning: bool = false


func allows_catch() -> bool:
	return true


func title() -> String:
	return "LASER HOP"


func rules() -> String:
	return "Jump over the red beam. Stay DOWN under the blue one!\nThree lives. Last one in wins."


func hurt_word() -> String:
	return "ZAP!"


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "fort"


func radius() -> float:
	return by_crowd(4.9, 5.5, 6.1, 7.8)


func camera_from() -> Vector3:
	return Vector3(0.0, 11.6, 14.6) * by_crowd(0.86, 0.94, 1.02, 1.27)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.3, 0.2)


func spawn_points() -> Array[Vector3]:
	return ring_of_spots(radius() * 0.66)


func build_world() -> void:
	RoomKit.corner(self, -1.7, -15.0, [Color("4a4588"), Color("524d94"), Color("ffd98a")], [
			["robot", Vector3(-5.6, 0.0, -9.6), 18.0, 1.25, 0.2], ["snow_globe", Vector3(0.6, 0.0, -11.0), 0.0, 1.5, 0.2],
			["rocket", Vector3(6.2, 0.0, -9.8), -8.0, 1.15, 0.2], ["mushroom_lamp", Vector3(11.0, 0.0, -8.4), 0.0, 1.5, 0.0],
			["books", Vector3(-11.4, 0.0, -7.2), 28.0, 1.3, 0.3], ["ball", Vector3(-10.6, 0.0, 0.4), 0.0, 1.2, 0.3],
			["rings", Vector3(10.8, 0.0, -0.6), 0.0, 1.1, 0.3], ["duck", Vector3(9.6, 0.0, 4.6), -40.0, 0.9, 0.35]])
	_build_disc()
	for entry: Array in JOINING:
		_build_beam(entry)


func on_aliens_ready() -> void:
	super()
	for alien: Alien in net_world.alien_list():
		_safe[alien.player_index] = 2.0  # nobody loses a life to the very first turn
	for alien: Alien in net_world.alien_list():
		alien.hit_scale = 0.62  # a shove puts you in the way of the beam, it does not end you
		alien.stun_scale = 0.8
		alien.jump_scale = Alien.LOW_JUMP  # the beams are measured for it
		alien.safe_after_hit = 0.9


func tick_host(delta: float) -> void:
	super(delta)
	_turn(delta)
	for alien: Alien in alive():
		if alien.global_position.y < -1.2:
			_back_on(alien)
			continue
		for beam: Beam in _beams:
			if beam.on and touches(beam, alien.global_position):
				var out: Vector3 = (alien.global_position * Vector3(1.0, 0.0, 1.0)).normalized()
				# Swept along with the beam, and a little inwards so it does not throw you off as well.
				hurt(alien, (Vector3(-out.z, 0.0, out.x) * signf(_spin * beam.share) * 5.0 - out * 2.0))
				break


func _turn(delta: float) -> void:
	_flip_in -= delta
	if _flip_in <= 0.0:
		_way = -_way
		_flip_in = randf_range(7.0, 12.0)
	var pace: float = lerpf(SPIN_FROM, SPIN_TO, clampf(elapsed / GAME_SECONDS, 0.0, 1.0))
	# Slowing to a stop is the warning that it is about to turn round.
	var wanted: float = 0.0 if _flip_in < FLIP_WARNING else _way * pace
	_spin = move_toward(_spin, wanted, 5.0 * delta)
	for index: int in _beams.size():
		var beam: Beam = _beams[index]
		beam.on = elapsed >= (JOINING[index][0] as float)
		beam.angle = wrapf(beam.angle + _spin * beam.share * delta, -PI, PI)


func touches(beam: Beam, at: Vector3) -> bool:
	if at.y <= HIGH_CLEAR if beam.high else at.y > LOW_CLEAR:
		return false
	var away := Vector2(at.x, at.z)
	var beam_way: Vector2 = Vector2.from_angle(beam.angle)
	return away.dot(beam_way) > 0.0 and absf(away.cross(beam_way)) < BEAM_HALF


func _back_on(alien: Alien) -> void:
	var spot: Vector3 = spawn_points()[slot_of(alien.player_index)]
	hurt(alien, Vector3.ZERO, 2.2)
	if not alien.is_ghost():
		alien.global_position = spot + Vector3(0.0, 2.0, 0.0)
		alien.reset_physics_interpolation()


func collect_state() -> Dictionary:
	var state: Dictionary = super()
	var angles := PackedFloat32Array()
	for beam: Beam in _beams:
		angles.append(beam.angle if beam.on else 99.0)
	state["a"] = angles
	state["s"] = _spin
	state["f"] = _flip_in
	return state


func apply_state(game_state: Dictionary) -> void:
	super(game_state)
	var angles: PackedFloat32Array = game_state.get("a", PackedFloat32Array())
	for index: int in mini(angles.size(), _beams.size()):
		_beams[index].on = angles[index] < 50.0
		if _beams[index].on:
			_beams[index].angle = angles[index]
	_spin = game_state.get("s", _spin) as float
	_flip_in = game_state.get("f", _flip_in) as float


# ---- Computer player ---------------------------------------------------------------------

## Keep a place on the disc, and hop when the next red beam is about a third of a second away.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	if alien.is_ghost():
		bot_haunt(bot, alien)
		return
	var seat: int = alien.player_index
	var at: Vector3 = alien.global_position
	bot.effort = bot.by_level(0.55, 0.7, 0.85)
	var home: Vector3 = spawn_points()[slot_of(seat)]
	home = home.rotated(Vector3.UP, sin(elapsed * 0.4 + float(seat)) * 0.5)
	bot.steer_to(home, 0.5)
	if not _bot_error.has(seat):
		_bot_error[seat] = randf_range(-1.0, 1.0)
	var jump_at: float = 0.29 + (_bot_error[seat] as float) * bot.by_level(0.27, 0.185, 0.145)
	var low: float = INF
	var high: float = INF
	for beam: Beam in _beams:
		if beam.on:
			if beam.high:
				high = minf(high, seconds_until(beam, at))
			else:
				low = minf(low, seconds_until(beam, at))
	if low < jump_at and alien.is_on_floor():
		if bot.press("jump", 0.35):
			_bot_error[seat] = randf_range(-1.0, 1.0)
	elif not alien.is_on_floor() and high < 0.5 and alien.velocity.y > 4.5 and alien.velocity.y < 6.2 and bot.by_level(0.0, 1.0, 1.0) > 0.5:
		alien.queue_action("jump_end")  # a small hop fits between the two
	_bot_shove(bot, alien, low)


func _bot_shove(bot: Bot, alien: Alien, low: float) -> void:
	if low < 0.6 or not bot.is_ready("shove"):
		return
	for other: Alien in alive():
		var offset: Vector3 = (other.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if other != alien and offset.length() < 1.5 and not is_safe(other):
			bot.steer(Vector2(offset.x, offset.z).normalized())
			if alien.facing().dot(offset.normalized()) > 0.6:
				bot.press("shove", 2.2)
			return


## How long until this beam reaches a point, with the speed it has now.
func seconds_until(beam: Beam, at: Vector3) -> float:
	var speed: float = _spin * beam.share
	if absf(speed) < 0.3:
		return INF
	var gap: float = wrapf((atan2(at.z, at.x) - beam.angle) * signf(speed), 0.0, TAU)
	return gap / absf(speed)


# ---- The picture -------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	var time: float = Time.get_ticks_msec() * 0.001
	var warning: bool = phase == Phase.PLAYING and _flip_in < FLIP_WARNING
	var on: int = 0
	for beam: Beam in _beams:
		on += int(beam.on)
		beam.picture.visible = beam.on and phase != Phase.FINISHED
		if beam.on:
			beam.shown = lerp_angle(beam.shown, beam.angle, 1.0 - exp(-30.0 * delta))
			beam.picture.rotation.y = -beam.shown
			beam.picture.scale = Vector3(1.0, 1.0 + 0.12 * sin(time * 30.0), 1.0 + 0.12 * sin(time * 30.0))
	_head.rotation.y = -_beams[0].shown
	_disc.rotation.y -= _spin * delta * 0.35
	_head_paint.emission_energy_multiplier = (2.6 if fmod(time, 0.2) < 0.1 else 0.3) if warning else 1.2
	if warning != _seen_warning:
		_seen_warning = warning
		if warning:
			Sfx.play("tick", -2.0, 0.7)
	if on > _seen_on and phase == Phase.PLAYING:
		var blue: bool = _beams[on - 1].high
		Fx.popup(self, Vector3(0.0, 3.4, 0.0), "BLUE: STAY DOWN!" if blue else "ONE MORE!", Color("7fc8ff") if blue else Color("ff7a6a"), 120)
		Sfx.play("go", -6.0, 1.2)
	_seen_on = on


func _build_disc() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var round_shape := CylinderShape3D.new()
	round_shape.radius = radius()
	round_shape.height = 1.0
	shape.shape = round_shape
	body.add_child(shape)
	body.position.y = -0.5
	add_child(body)
	# The tower in the middle is solid: you cannot hide in the one spot where every beam is late.
	var tower := CollisionShape3D.new()
	var post := CylinderShape3D.new()
	post.radius = TOWER
	post.height = 4.0
	tower.shape = post
	tower.position.y = 2.5
	body.add_child(tower)
	_disc = Node3D.new()
	_disc.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_disc)
	_round(_disc, radius(), 0.5, Vector3(0.0, -0.25, 0.0), Look.toy_material(Color("35305c"), 0.35))
	for ring: int in 4:
		var share: float = 0.94 - 0.16 * float(ring)
		_round(_disc, radius() * share, 0.02, Vector3(0.0, 0.0 + 0.006 * float(ring), 0.0), Look.toy_material(Color("453f74") if ring % 2 == 0 else Color("3b3566"), 0.4))
	_round(_disc, 1.75, 0.03, Vector3(0.0, 0.03, 0.0), Look.toy_material(Color("f0a35a"), 0.5))
	for dot: int in 6:  # so you can see it turn
		var turn: float = TAU * float(dot) / 6.0
		_round(_disc, 0.13, 0.03, Vector3(cos(turn), 0.0, sin(turn)) * (radius() - 0.35) + Vector3(0.0, 0.015, 0.0), Look.toy_material(Color("ffe08a")))
	Look.add_box(self, Vector3(radius() * 2.0 + 2.2, 1.1, radius() * 2.0 + 2.2), Vector3(0.0, -1.15, 0.0), Color("b8674f"), false)
	_round(self, 0.62, 0.9, Vector3(0.0, 0.45, 0.0), Look.toy_material(Color("f4ead8"), 0.5))
	_round(self, 0.66, 0.24, Vector3(0.0, 0.62, 0.0), Look.toy_material(Color("e4574f"), 0.5))
	_round(self, 0.54, 0.75, Vector3(0.0, 1.2, 0.0), Look.toy_material(Color("f4ead8"), 0.5))
	_head = Node3D.new()
	_head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_head.position.y = 1.75
	add_child(_head)
	_head_paint = Look.glow_material(Color("ff6a5a"), 1.2)
	_round(_head, 0.5, 0.5, Vector3.ZERO, _head_paint)
	_round(_head, 0.68, 0.16, Vector3(0.0, 0.32, 0.0), Look.toy_material(Color("e4574f"), 0.5))
	_round(_head, 0.36, 0.22, Vector3(0.0, 0.5, 0.0), Look.toy_material(Color("ffe08a"), 0.5))


func _round(parent: Node3D, wide: float, tall: float, at: Vector3, paint: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = wide
	mesh.bottom_radius = wide
	mesh.height = tall
	mesh.radial_segments = 48
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position = at
	parent.add_child(node)


func _build_beam(entry: Array) -> void:
	var beam := Beam.new()
	beam.angle = -PI / 2.0 - (entry[1] as float)
	beam.shown = beam.angle
	beam.share = entry[2] as float
	beam.high = entry[3] as bool
	beam.picture = Node3D.new()
	beam.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(beam.picture)
	var color := Color("38a8ff") if beam.high else Color("ff3b30")
	var length: float = radius() + 0.3
	var bar := MeshInstance3D.new()
	bar.mesh = Look.rounded_box(Vector3(length, 0.17, 0.17), 0.08)
	bar.material_override = Look.glow_material(color, 3.2)
	bar.position = Vector3(length / 2.0 + 0.3, HIGH_Y if beam.high else LOW_Y, 0.0)
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.picture.add_child(bar)
	# Its glow on the floor shows exactly where it is, whatever its height.
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(color, 0.42)
	var strip := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius() - 0.6, 0.5)
	strip.mesh = plane
	strip.material_override = glow
	strip.position = Vector3(radius() / 2.0 + 0.3, 0.06, 0.0)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.picture.add_child(strip)
	beam.picture.visible = false
	_beams.append(beam)
