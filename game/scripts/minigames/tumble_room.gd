class_name TumbleRoom
extends Survival
## Tumble Room: the big arrow on the dial slows down and rests on a wall: that one is "down". A moment
## later everything slides toward it, you too, and the wall itself turns into pins. Run against the pull,
## or get behind a pillar: there is one fewer than there are players. One round takes five seconds, and
## after each of them the pillars stand somewhere else and the toys drop in new places.

const GAME_SECONDS: float = 75.0
const DIAL: float = 1.75  # how big the dial round the arrow is
const RISE_TIME: float = 0.45  # a pillar comes up in this
const PILLAR: float = 0.62  # half its width
const PINS: float = 0.85  # how close to the wall hurts
const TOY: float = 0.28

enum Step { SPIN, PULL, CALM, AIM }


class Junk extends RefCounted:
	var at: Vector3 = Vector3.ZERO
	var speed: Vector3 = Vector3.ZERO
	var kind: int = 0
	var picture: Node3D


## The four add up to five seconds: that is how often the pillars change.
@export var spin_seconds: float = 1.3  ## the arrow turns, slower and slower
@export var aim_seconds: float = 0.9  ## it lies still and the wall glows: time to react
@export var pull_seconds: float = 2.4
@export var calm_seconds: float = 0.4
@export var pull_from: float = 4.3  ## metres per second at the start (an alien runs 5.1)
@export var pull_to: float = 7.4  ## and at the end: running is not enough, get behind a pillar

var step: Step = Step.CALM
var side: int = 0  # 0 front, 1 right, 2 back, 3 left
var _step_left: float = 1.0
var _turns: int = 0
var _pillars: Array[Vector3] = []
var _posts: Array[AnimatableBody3D] = []
var _post_age: float = 10.0  # seconds since the pillars moved
var _seen_pillars: Array[Vector3] = []
var _marks: Array[MeshInstance3D] = []
var _quarters: Array[StandardMaterial3D] = []
var _turn_from: float = 0.0
var _junk: Array[Junk] = []
var _arrow: Node3D
var _check: Label3D  # on the safe side
var _cross: Label3D  # on the side it all slides to
var _arrow_paint: StandardMaterial3D
var _pins: Array[Node3D] = []
var _walls: Array[StandardMaterial3D] = []
var _tilt := Glide.new()
var _seen_step: Step = Step.CALM
var _bot_pillar: Dictionary = {}


func allows_catch() -> bool:
	return true


func title() -> String:
	return "TUMBLE ROOM"


func rules() -> String:
	return "Last one in wins!\nThe arrow picks a wall and everything slides toward it.\nRun to the side with the check mark.\nA pillar stops you too, but they move every five seconds."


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


## One pillar fewer than there are players, in new places every round: not on the dial, not against a wall,
## not on top of anybody.
func _new_pillars() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var most: float = half() - 1.9
	for index: int in crowd - 1:
		var best: Vector3 = Vector3.ZERO
		var best_room: float = -INF
		for attempt: int in 40:
			var spot := Vector3(randf_range(-most, most), 0.0, randf_range(-most, most))
			var room: float = minf(spot.length() - DIAL - PILLAR * 1.5, 1.0)
			for other: Vector3 in spots:
				room = minf(room, spot.distance_to(other) - PILLAR * 2.0 - 1.4)
			for alien: Alien in alive():
				room = minf(room, ((alien.global_position - spot) * Vector3(1.0, 0.0, 1.0)).length() - PILLAR * 1.5 - 0.5)
			if room > best_room:
				best_room = room
				best = spot
		spots.append(best)
	return spots


## Where they stand before the first round.
func _pillar_spots() -> Array[Vector3]:
	match crowd:
		2:
			return [Vector3(0.0, 0.0, -2.9)]
		3:
			return [Vector3(-3.0, 0.0, 0.6), Vector3(3.0, 0.0, -0.6)]
		4:
			return [Vector3(-2.8, 0.0, 1.6), Vector3(2.8, 0.0, 1.6), Vector3(0.0, 0.0, -3.1)]
	# A ring round the arrow.
	var spots: Array[Vector3] = []
	var round: int = crowd - 1
	for index: int in round:
		spots.append(Vector3.RIGHT.rotated(Vector3.UP, TAU * (float(index) + 0.25) / float(round)) * (half() * 0.55))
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
		_build_post(spot)
	_seen_pillars = _pillars.duplicate()
	_build_arrow()
	for index: int in 5 + crowd / 2:
		_build_junk(index)


func on_aliens_ready() -> void:
	super()
	for alien: Alien in net_world.alien_list():
		alien.hit_scale = 0.7
		alien.stun_scale = 0.65
		alien.safe_after_hit = 0.9
	if is_authority():
		_scatter()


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
	return lerpf(pull_from, pull_to, clampf(elapsed / 55.0, 0.0, 1.0))


func _next_step() -> void:
	match step:
		Step.SPIN:
			step = Step.AIM
			_step_left += aim_seconds
		Step.AIM:
			step = Step.PULL
			_step_left += pull_seconds
		Step.PULL:
			step = Step.CALM
			_step_left += calm_seconds
			_pillars = _new_pillars()
			_scatter()
		Step.CALM:
			step = Step.SPIN
			_step_left += spin_seconds
			_turns += 1
			var next: int = randi() % 4
			side = next if next != side else (side + 1 + randi() % 3) % 4


## The toys drop in new places.
func _scatter() -> void:
	var most: float = half() - 1.0
	for junk: Junk in _junk:
		for attempt: int in 20:
			junk.at = Vector3(randf_range(-most, most), 0.0, randf_range(-most, most))
			var free: bool = _pillars.all(func(pillar: Vector3) -> bool: return pillar.distance_to(junk.at) > PILLAR * 1.5 + TOY)
			if free and alive().all(func(alien: Alien) -> bool: return ((alien.global_position - junk.at) * Vector3(1.0, 0.0, 1.0)).length() > 1.0):
				break
		junk.speed = Vector3.ZERO


## The pillars that are solid follow the plan, here and on a friend's PC alike.
func _physics_process(delta: float) -> void:
	super(delta)
	_post_age += delta
	if _seen_pillars != _pillars:
		_seen_pillars = _pillars.duplicate()
		_post_age = 0.0
	for index: int in mini(_posts.size(), _pillars.size()):
		var post: AnimatableBody3D = _posts[index]
		var up: float = clampf(_post_age / RISE_TIME, 0.0, 1.0)
		post.position = _pillars[index] + Vector3(0.0, -2.1 * (1.0 - up * up * (3.0 - 2.0 * up)), 0.0)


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
			if junk.speed.length() > 3.6 and not is_safe(alien):
				alien.hit_by_world(junk.speed.limit_length(6.0))
			elif junk.speed.length() < 3.0:
				junk.speed -= offset.normalized() * 1.5  # just kick it aside


func collect_state() -> Dictionary:
	var state: Dictionary = super()
	var places := PackedVector3Array()
	for junk: Junk in _junk:
		places.append(junk.at)
	state.merge({"s": step, "d": side, "e": _step_left, "j": places, "p": PackedVector3Array(_pillars)})
	return state


func apply_state(game_state: Dictionary) -> void:
	super(game_state)
	step = game_state.get("s", step) as Step
	side = game_state.get("d", side) as int
	_step_left = game_state.get("e", _step_left) as float
	var places: PackedVector3Array = game_state.get("j", PackedVector3Array())
	for index: int in mini(places.size(), _junk.size()):
		_junk[index].at = places[index]
	var spots: PackedVector3Array = game_state.get("p", PackedVector3Array())
	if spots.size() == _pillars.size():
		_pillars.assign(Array(spots))


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	if alien.is_ghost():
		return
	var seat: int = alien.player_index
	var at: Vector3 = alien.global_position
	bot.effort = bot.by_level(0.8, 0.92, 1.0)
	# Hard CPUs react to the arrow at once, easy ones when everything already slides.
	var known: bool = step == Step.PULL or (step == Step.AIM and _step_left < aim_seconds - bot.by_level(0.8, 0.45, 0.2))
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
	var telling: bool = (step == Step.PULL or step == Step.AIM) and phase == Phase.PLAYING
	if step == Step.SPIN:
		# Two turns and a bit, slower and slower: it comes to rest exactly there and never jumps.
		if _seen_step != Step.SPIN:
			_turn_from = _arrow.rotation.y
		var whole: float = _turn_from + TAU * 2.0 + fposmod(goal - _turn_from, TAU)
		var done: float = clampf(1.0 - _step_left / spin_seconds, 0.0, 1.0)
		var before: float = _arrow.rotation.y
		_arrow.rotation.y = lerpf(_turn_from, whole, 1.0 - pow(1.0 - done, 2.4))
		if floori(before / (PI / 4.0)) != floori(_arrow.rotation.y / (PI / 4.0)):
			Sfx.play("tick", -10.0, 1.3)
	else:
		_arrow.rotation.y = lerp_angle(_arrow.rotation.y, goal, 1.0 - exp(-16.0 * delta))
	_arrow_paint.emission_energy_multiplier = 1.8 + 1.2 * sin(time * 14.0) if telling else 0.6
	for index: int in 4:
		var color: Color = Color("fff1d0")
		if telling:
			color = Color("ff4a34") if index == side else (Color("5fe38a") if index == (side + 2) % 4 else Color("8a7a90"))
		_quarters[index].albedo_color = _quarters[index].albedo_color.lerp(color, 1.0 - exp(-18.0 * delta))
		_quarters[index].emission = _quarters[index].albedo_color
		_quarters[index].emission_energy_multiplier = 0.9 + 0.5 * sin(time * 14.0) if telling and index != (side + 1) % 4 and index != (side + 3) % 4 else 0.12
	# Never colour alone: a check mark on the safe side, a cross on the other.
	if _check == null:
		_check = _side_sign("✓", Color("123b22"))
		_cross = _side_sign("✕", Color("3d0b06"))
	_check.visible = telling
	_cross.visible = telling
	_check.position = way_of((side + 2) % 4) * (half() * 0.72) + Vector3(0.0, 0.06, 0.0)
	_cross.position = way_of(side) * (half() * 0.72) + Vector3(0.0, 0.06, 0.0)
	for index: int in _marks.size():  # a pillar on its way up
		_marks[index].position = Vector3(_pillars[index].x, 0.02, _pillars[index].z)
		_marks[index].visible = _post_age < RISE_TIME * 2.0
	for index: int in 4:
		var hot: bool = index == side and telling
		# While the arrow lies still the pins only peep out: a warning.
		var out: float = lerpf(_pins[index].get_meta("out") as float, (1.0 if step == Step.PULL else 0.45) if hot else 0.0, 1.0 - exp(-14.0 * delta))
		_pins[index].set_meta("out", out)
		_pins[index].visible = out > 0.04
		_pins[index].position = way_of(index) * (half() + 0.35 - 0.75 * out)
		_walls[index].emission_energy_multiplier = (0.5 + 0.4 * sin(time * 16.0)) * out
	# The whole picture leans, so your stomach feels which way is down.
	var lean: Vector2 = Vector2(way_of(side).x, way_of(side).z) if step == Step.PULL else Vector2.ZERO
	var tilt: Vector3 = _tilt.to(Vector3(lean.x, lean.y, 0.0), 0.17, delta)
	_camera_roll = tilt.x * 0.085
	_camera_lean = Vector3(-tilt.x * 0.9, tilt.y * 0.5, -tilt.y * 0.7) * 0.6
	for index: int in _junk.size():
		var junk: Junk = _junk[index]
		var there := Vector3(junk.at.x, TOY, junk.at.z)
		if (junk.picture.position * Vector3(1.0, 0.0, 1.0)).distance_to(junk.at * Vector3(1.0, 0.0, 1.0)) > 2.0:  # a new place: it falls out of the air
			junk.picture.position = there + Vector3(0.0, 3.0 + 0.6 * float(index % 4), 0.0)
			junk.picture.scale = Vector3.ONE * 0.2
		junk.picture.scale = junk.picture.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))
		var moved: Vector3 = there - junk.picture.position
		junk.picture.position = junk.picture.position.lerp(there, 1.0 - exp(-(24.0 if junk.picture.position.y < TOY + 0.3 else 9.0) * delta))
		moved.y = 0.0
		if moved.length() > 0.02:
			junk.picture.rotate(Vector3.UP.cross(moved.normalized()).normalized(), moved.length() * 0.4 / TOY)
	if step != _seen_step:
		_seen_step = step
		if step == Step.PULL:
			Sfx.play("whoosh", 0.0, 0.5)
			add_shake(0.35)
		elif step == Step.AIM:
			Sfx.play("go", -5.0, 0.9)
			Fx.ring(self, Vector3(0.0, 0.1, 0.0), Color("ff6a4a"), DIAL * 1.6, 0.5)


func shout() -> String:
	return "THAT WAY!" if step == Step.AIM else ""


func _side_sign(shape: String, color: Color) -> Label3D:
	var made: Label3D = Marks.decal(shape, 2.2, color)
	made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(made)
	return made


## A pillar that can sink into the floor and come up somewhere else.
func _build_post(spot: Vector3) -> void:
	var post := AnimatableBody3D.new()
	post.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(PILLAR * 2.0, 1.95, PILLAR * 2.0)
	shape.shape = box
	shape.position.y = 0.975
	post.add_child(shape)
	for part: Array in [[Vector3(PILLAR * 2.0, 1.9, PILLAR * 2.0), 0.95, Color("fff1d0")], [Vector3(PILLAR * 2.3, 0.3, PILLAR * 2.3), 1.85, Color("f2b84b")]]:
		var node := MeshInstance3D.new()
		node.mesh = Look.rounded_box(part[0] as Vector3, 0.12)
		node.material_override = Look.toy_material(part[2] as Color, 0.55)
		node.position.y = part[1]
		post.add_child(node)
	post.position = spot
	add_child(post)
	_posts.append(post)
	var frame := MeshInstance3D.new()
	frame.mesh = Look.rounded_box(Vector3(PILLAR * 2.8, 0.03, PILLAR * 2.8), 0.01)
	frame.material_override = Look.glow_material(Color("ffd23e"), 0.8)
	frame.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	frame.visible = false
	add_child(frame)
	_marks.append(frame)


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
	_arrow.position.y = 0.09
	add_child(_arrow)
	_arrow_paint = Look.glow_material(Color("ff8a3a"), 0.6)
	# The dial: a dark plate with a ring of four quarters, one for every wall.
	var plate := CylinderMesh.new()
	plate.top_radius = DIAL
	plate.bottom_radius = DIAL
	plate.height = 0.04
	plate.radial_segments = 56
	var ground := MeshInstance3D.new()
	ground.mesh = plate
	ground.material_override = Look.toy_material(Color("4a3a5e"), 0.6)
	ground.position.y = 0.02
	add_child(ground)
	for quarter: int in 4:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_normal(Vector3.UP)
		var middle: float = atan2(way_of(quarter).z, way_of(quarter).x)
		for piece: int in 12:
			var a: float = middle + (float(piece) / 12.0 - 0.5) * (PI / 2.0 - 0.12)
			var b: float = middle + (float(piece + 1) / 12.0 - 0.5) * (PI / 2.0 - 0.12)
			var corners: Array[Vector3] = [Vector3(cos(a), 0.0, sin(a)) * DIAL * 0.76, Vector3(cos(a), 0.0, sin(a)) * DIAL * 1.12, Vector3(cos(b), 0.0, sin(b)) * DIAL * 1.12, Vector3(cos(b), 0.0, sin(b)) * DIAL * 0.76]
			for corner: int in [0, 1, 2, 0, 2, 3] as Array[int]:
				tool.add_vertex(corners[corner])
		var band := MeshInstance3D.new()
		band.mesh = tool.commit()
		var paint: StandardMaterial3D = Look.glow_material(Color("fff1d0"), 0.12)
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		band.material_override = paint
		band.position.y = 0.05
		add_child(band)
		_quarters.append(paint)
	var long: float = 0.82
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
	junk.at = Vector3(cos(float(index) * 1.9 + 0.5), 0.0, sin(float(index) * 1.9 + 0.5)) * half() * 0.7
	junk.picture = Node3D.new()
	junk.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	junk.picture.position = junk.at
	add_child(junk.picture)
	var toy: String = ["die", "ball", "block_star", "ball", "die"][index % 5]
	var size: float = {"die": 0.55, "ball": 0.35, "block_star": 0.33}[toy]
	RoomKit.prop(junk.picture, toy, Vector3(0.0, -TOY, 0.0), 0.0, size)
	_junk.append(junk)
