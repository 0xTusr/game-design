class_name LaserHop
extends Survival
## Laser Hop: jump rope with light. A toy lighthouse on a record player sweeps the disc.
## Hop over the red beam; stay down under the blue one. It gets faster, more beams join (each charges up first, so you
## see where it will be), and now and then the whole thing stops and turns the other way.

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
const LASER: Shader = preload("res://shaders/laser.gdshader")

@export_group("Map")
## Radius of the disc for 2, 3, 4 and 8 players.
@export var disc_sizes: Vector4 = Vector4(6.1, 6.9, 7.6, 9.7)
@export_group("Lasers")
## Seconds a new laser glows and hums before it burns.
@export_range(0.5, 5.0, 0.1) var charge_seconds: float = 2.2
## How fast the tower in the middle turns, next to the beams.
@export_range(0.0, 5.0, 0.1) var tower_spin: float = 1.0
@export_group("")


class Beam extends RefCounted:
	var angle: float = 0.0
	var share: float = 1.0
	var high: bool = false
	var on: bool = false
	var charge: float = 0.0  # 0 to 1 while it warms up, before it is on
	var picture: Node3D
	var shown: float = 0.0
	var core: MeshInstance3D
	var glow: ShaderMaterial
	var line: StandardMaterial3D  # its light on the floor
	var ball: MeshInstance3D  # grows at the tower while it charges
	var sparks: MeshInstance3D  # where it ends


var _beams: Array[Beam] = []
var _spin: float = 0.0
var _way: float = 1.0
var _flip_in: float = 9.0
var _head: Node3D
var _tower: Node3D
var _disc: Node3D
var _head_paint: StandardMaterial3D
var _bot_error: Dictionary = {}
var _seen_way: float = 1.0
var _seen_on: int = 1
var _seen_warning: bool = false
var _seen_charging: int = 0


func allows_catch() -> bool:
	return true


func title() -> String:
	return "LASER HOP"


func rules() -> String:
	return "Last one in wins!\nLow red beam: jump over it.\nHigh blue beam: stay down.\nYou have three lives."


func hurt_word() -> String:
	return "ZAP!"


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "fort"


func radius() -> float:
	return by_crowd(disc_sizes.x, disc_sizes.y, disc_sizes.z, disc_sizes.w)


func room_size() -> float:
	return super() * 1.22


func camera_from() -> Vector3:
	return Vector3(0.0, 13.2, 15.2) * by_crowd(0.98, 1.07, 1.16, 1.42)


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
		var joins: float = JOINING[index][0] as float
		beam.on = elapsed >= joins
		beam.charge = clampf(1.0 - (joins - elapsed) / charge_seconds, 0.0, 1.0) if not beam.on else 0.0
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
		# On: its angle. Charging: 20 and more, with how far it is in the tens. Off: 99.
		angles.append(beam.angle if beam.on else (99.0 if beam.charge <= 0.0 else 20.0 + 10.0 * floorf(beam.charge * 6.0) + beam.angle))
	state["a"] = angles
	state["s"] = _spin
	state["f"] = _flip_in
	return state


func apply_state(game_state: Dictionary) -> void:
	super(game_state)
	var angles: PackedFloat32Array = game_state.get("a", PackedFloat32Array())
	for index: int in mini(angles.size(), _beams.size()):
		var said: float = angles[index]
		_beams[index].on = said < 10.0
		_beams[index].charge = 0.0
		if said < 10.0:
			_beams[index].angle = said
		elif said < 98.0:
			var step: float = floorf((said - 15.0) / 10.0)
			_beams[index].charge = clampf((step + 0.5) / 6.0, 0.05, 1.0)
			_beams[index].angle = said - 20.0 - 10.0 * step
	_spin = game_state.get("s", _spin) as float
	_flip_in = game_state.get("f", _flip_in) as float


# ---- Computer player ---------------------------------------------------------------------

## Keep a place on the disc, and hop when the next red beam is about a third of a second away.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	if alien.is_ghost():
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
		_draw_beam(beam, time, delta)
	_tower.rotation.y -= _spin * delta * tower_spin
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
	var charging: int = 0
	for beam: Beam in _beams:
		charging += int(beam.charge > 0.0)
	if charging > _seen_charging and elapsed > 1.0:
		Sfx.play("whoosh", -3.0, 0.6)
	_seen_charging = charging


## Off, charging (a thin flickering line and a ball of light that grows at the tower) or burning.
func _draw_beam(beam: Beam, time: float, delta: float) -> void:
	var charging: bool = beam.charge > 0.0
	beam.picture.visible = (beam.on or charging) and phase != Phase.FINISHED
	if not beam.picture.visible:
		beam.shown = beam.angle
		return
	beam.shown = lerp_angle(beam.shown, beam.angle, 1.0 - exp(-30.0 * delta))
	beam.picture.rotation.y = -beam.shown
	var beat: float = 1.0 + 0.10 * sin(time * 31.0)
	var flicker: float = 1.0 if fmod(time * (6.0 + 12.0 * beam.charge), 1.0) < 0.55 else 0.35
	beam.core.visible = beam.on
	beam.core.scale = Vector3(beat, 1.0, beat)
	beam.sparks.visible = beam.on
	beam.sparks.scale = Vector3.ONE * (0.8 + 0.5 * absf(sin(time * 23.0)))
	beam.sparks.rotation.x = time * 9.0
	beam.ball.scale = Vector3.ONE * ((0.25 + 1.0 * beam.charge) * (0.85 + 0.3 * absf(sin(time * 17.0))) if charging else 0.8 * beat)
	beam.glow.set_shader_parameter("power", 1.5 if beam.on else 0.5 * beam.charge * flicker)
	beam.line.albedo_color.a = 0.42 if beam.on else 0.34 * flicker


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
	# The tower turns, and its stripes wind upwards so that you see it.
	_tower = Node3D.new()
	_tower.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_tower)
	_round(_tower, 0.78, 0.2, Vector3(0.0, 0.1, 0.0), Look.toy_material(Color("3f3a6b"), 0.4))
	var stripes := MeshInstance3D.new()
	stripes.mesh = _striped_mesh(0.66, 0.5, 0.2, 1.52)
	var paint: StandardMaterial3D = Look.toy_material(Color.WHITE, 0.45)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	stripes.material_override = paint
	_tower.add_child(stripes)
	for side: int in 4:  # little windows
		var turn: float = TAU * float(side) / 4.0
		Look.add_box(_tower, Vector3(0.16, 0.26, 0.16), Vector3(cos(turn), 0.0, sin(turn)) * 0.56 + Vector3(0.0, 1.05, 0.0), Color("ffe9a8"), false)
	_head = Node3D.new()
	_head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_head.position.y = 1.75
	add_child(_head)
	_head_paint = Look.glow_material(Color("ff6a5a"), 1.2)
	_round(_head, 0.5, 0.5, Vector3.ZERO, _head_paint)
	_round(_head, 0.68, 0.16, Vector3(0.0, 0.32, 0.0), Look.toy_material(Color("e4574f"), 0.5))
	_round(_head, 0.36, 0.22, Vector3(0.0, 0.5, 0.0), Look.toy_material(Color("ffe08a"), 0.5))


## A round tower with three red bands that wind round it.
static func _striped_mesh(bottom: float, top: float, from: float, to: float) -> ArrayMesh:
	const AROUND: int = 48
	const UP: int = 14
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for level: int in UP:
		for step: int in AROUND:
			var red: bool = posmod(step + level * 2, 16) < 8
			tool.set_color(Color("e4574f") if red else Color("f8f0e0"))
			for pair: Array in [[0, 0], [1, 0], [0, 1], [0, 1], [1, 0], [1, 1]]:
				var turn: float = TAU * float(step + (pair[0] as int)) / float(AROUND)
				var part: float = float(level + (pair[1] as int)) / float(UP)
				var out := Vector3(cos(turn), 0.0, sin(turn))
				tool.set_normal(out)
				tool.add_vertex(out * lerpf(bottom, top, part) + Vector3(0.0, lerpf(from, to, part), 0.0))
	return tool.commit()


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
	var length: float = radius() + 0.1
	var high: float = HIGH_Y if beam.high else LOW_Y
	# A white-hot core in a glow that runs outwards.
	beam.core = _stick(beam.picture, 0.055, length, Look.glow_material(color.lightened(0.78), 3.4))
	beam.core.position = Vector3(length / 2.0 + 0.3, high, 0.0)
	beam.glow = ShaderMaterial.new()
	beam.glow.shader = LASER
	beam.glow.set_shader_parameter("tint", color)
	_stick(beam.picture, 0.24, length, beam.glow).position = beam.core.position
	var ball := SphereMesh.new()
	ball.radius = 0.24
	ball.height = 0.48
	beam.ball = _bare(beam.picture, ball, Look.glow_material(color.lightened(0.25), 3.0))
	beam.ball.position = Vector3(0.66, high, 0.0)
	beam.sparks = _bare(beam.picture, Look.rounded_box(Vector3(0.2, 0.34, 0.34), 0.04), Look.glow_material(color.lightened(0.5), 3.0))
	beam.sparks.position = Vector3(length + 0.3, high, 0.0)
	# Its glow on the floor shows exactly where it is, whatever its height.
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(color, 0.42)
	beam.line = glow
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


## A thin stick along x.
func _stick(parent: Node3D, thick: float, length: float, paint: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = thick
	mesh.bottom_radius = thick
	mesh.height = length
	mesh.radial_segments = 14
	mesh.cap_top = false
	mesh.cap_bottom = false
	var node: MeshInstance3D = _bare(parent, mesh, paint)
	node.rotation.z = -PI / 2.0
	return node


func _bare(parent: Node3D, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
