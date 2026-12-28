class_name AlienRig
extends Node3D
## The visible alien: model, colours, eyes and ALL animation, made in code.
##
## It is display only and never moves the physics body. It is fed the same few facts on every
## machine (position, facing, state, on the floor, carrying, "shoved now"), so an online
## friend sees exactly the same acting as the host.
##
## All characters share one skeleton (tools/characters/aliens.py). Every bone rests
## unrotated: +Z is forward, +X is the character's left, +Y is up.

## The roster: one name in each list, one file in assets/characters/fit/ (how hats and glasses sit). The network and the settings remember the number, so new ones go at the END.
const KINDS: PackedStringArray = ["gloop", "sprout", "chomp", "bubble", "archer", "knight", "mage", "thief"]
const TITLES: PackedStringArray = ["Gloop", "Sprout", "Chomp", "Bubble", "Archer", "Knight", "Mage", "Thief"]
## Who sits on which seat when nobody has chosen: an alien, somebody of the medieval four, an alien, and so on.
const BY_SEAT: Array[int] = [0, 5, 1, 6, 2, 4, 3, 7]
## Colours that stay the same whatever colour the player has: for paint 3, 4 and 5 of the model (tools/characters/clay.py).
const KITS: Dictionary[String, Array] = {
	"archer": ["8a5636", "f2c14e", "b9562e"],  # leather, buckle, hair
	"knight": ["bcc7d6", "262338", "f2c14e"],  # steel, the dark behind the visor, gold
	"mage": ["f6f2ea", "f4c545", "5b4478"],  # beard, gold, book and shoes
	"thief": ["322e47", "57526f", "a8713f"],  # mask and gloves, clothes, the bag
}
## How loosely the tip of the head hangs (hats and plumes hold on better than a curl of hair).
const LOOSE: Dictionary[String, float] = {"archer": 0.22, "knight": 0.7, "mage": 0.3, "thief": 0.4}
const MODEL_SCALE: float = 0.86
const PIVOT_HEIGHT: float = 0.5
const SKIN_SHADER: Shader = preload("res://shaders/toy_skin.gdshader")
const GHOST_SHADER: Shader = preload("res://shaders/ghost_skin.gdshader")
const EYE_SHADER: Shader = preload("res://shaders/cartoon_eye.gdshader")
## Inside a mouth (the same as in the shader).
const MOUTH := Color(0.33, 0.04, 0.12)
const TOP_SPEED: float = Alien.MOVE_SPEED
## How far Gloop's eyes lean away from a hat between them (radians).
const EYES_APART: float = 0.34
const SHOVE_TIME: float = 0.34
const GRAB_TIME: float = 0.26

enum Mood { PLAY, WIN, LOSE }

var kind: int = -1
## Which hat (AlienHat.FILES), 0 = none.
var hat: int = 0
## Which glasses (AlienGlasses.FILES), 0 = none.
var glasses: int = 0
var mood: Mood = Mood.PLAY
## Showing off in the menu, a calm version of WIN that fades in and out: how much (0 to 1), how high off the ground (metres)
## and how far turned (radians). The menu decides when.
var cheer: float = 0.0
var cheer_hop: float = 0.0
var cheer_turn: float = 0.0
## Where the eyes want to look (world position); only used while `has_look_target`.
var look_target: Vector3 = Vector3.ZERO
var has_look_target: bool = false

var _pivot: Node3D
var _skeleton: Skeleton3D
var _skin: ShaderMaterial
var _ghost_skin: ShaderMaterial
var _body_mesh: MeshInstance3D
var _dome: MeshInstance3D
var _worn: AlienHat
var _seen_through: AlienGlasses
var _fit: AlienFit
var _eyes: Array[ShaderMaterial] = []
var _bone: Dictionary[String, int] = {}
var _rest: Dictionary[String, Vector3] = {}
var _color: Color = Color.WHITE

var _state: Alien.State = Alien.State.NORMAL
var _shade: MeshInstance3D
var _state_time: float = 0.0
var _time: float = 0.0
var _phase: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _has_position: bool = false
var _was_grounded: bool = true
var _fall_speed: float = 0.0
var _shove_time: float = 1.0
var _grab_time: float = 1.0
var _freeze: float = 0.0
var _blink: float = 2.0
var _glance: Vector2 = Vector2.ZERO
var _glance_time: float = 0.0
var _spin: float = 0.0
var _flash: float = 0.0

var _vel_x := Spring.new()
var _vel_z := Spring.new()
var _vel_y := Spring.new()
var _height := Spring.new(1.0)
## How much of each pose there is right now, 0 to 1.
var _air := Spring.new()
var _limp := Spring.new()
var _joy := Spring.new()
var _gloom := Spring.new()
var _dive := Spring.new()
var _hop := Spring.new()
var _flap: Array[Spring] = [Spring.new(), Spring.new()]
var _pitch := Spring.new()
var _roll := Spring.new()
var _tumble := Spring.new()
var _sway_x := Spring.new()
var _sway_z := Spring.new()
var _tip_x := Spring.new()
var _tip_z := Spring.new()
var _run := Spring.new()
var _arms_up := Spring.new()
var _head_x := Spring.new()
var _look_x := Spring.new()
var _look_y := Spring.new()
var _lid := Spring.new(0.62)
var _low_lid := Spring.new(-0.95)
var _tilt := Spring.new()
var _mouth_wide := Spring.new(1.0)
var _mouth_open := Spring.new(0.6)
var _pupil := Spring.new(0.4)


func _ready() -> void:
	_time = randf() * 10.0
	_blink = randf_range(0.5, 4.0)
	rotation.y = PI  # models face +Z, the game's "forward" is -Z


## Build (or swap to) one of the characters.
func set_kind(new_kind: int) -> void:
	if new_kind == kind:
		return
	kind = posmod(new_kind, KINDS.size())
	if _pivot != null:
		_pivot.queue_free()
	_pivot = Node3D.new()
	_pivot.position.y = PIVOT_HEIGHT
	add_child(_pivot)
	var scene: PackedScene = load("res://assets/characters/%s.glb" % KINDS[kind])
	var model := scene.instantiate() as Node3D
	model.position.y = -PIVOT_HEIGHT
	model.scale = Vector3.ONE * MODEL_SCALE
	_pivot.add_child(model)
	_fit = load("res://assets/characters/fit/%s.tres" % KINDS[kind])
	_skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_body_mesh = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_bone.clear()
	for index: int in _skeleton.get_bone_count():
		var bone_name: String = _skeleton.get_bone_name(index)
		_bone[bone_name] = index
		_rest[bone_name] = _skeleton.get_bone_rest(index).origin
	_skin = ShaderMaterial.new()
	_skin.shader = SKIN_SHADER
	for what: String in ["paint", "normal", "orm"]:
		_skin.set_shader_parameter(what + "_map", Studio.picture("res://assets/characters/%s_%s.png" % [KINDS[kind], what]))
	_skin.set_shader_parameter("pictures", 1.0)
	_flash = 0.0
	_ghost_skin = ShaderMaterial.new()
	_ghost_skin.shader = GHOST_SHADER
	_body_mesh.material_override = _skin
	_build_eyes(model)
	_dome = null
	var dome_marker := model.find_child("dome", true, false) as Node3D
	if dome_marker != null:
		_dome = _make_dome()
		dome_marker.add_child(_dome)
	_worn = null  # it went with the old model
	_put_on_hat()
	_seen_through = null
	_put_on_glasses()
	set_color(_color)


func set_hat(index: int) -> void:
	if index != hat:
		hat = clampi(index, 0, AlienHat.FILES.size() - 1)
		_put_on_hat()


func set_glasses(index: int) -> void:
	if index != glasses:
		glasses = clampi(index, 0, AlienGlasses.FILES.size() - 1)
		_put_on_glasses()


func _put_on_glasses() -> void:
	if _seen_through != null:
		_seen_through.take_off()
		_seen_through = null
	if _skeleton != null and glasses > 0:
		_seen_through = AlienGlasses.make(glasses, _skeleton, _fit)


## A new hat falls from above.
func drop_hat() -> void:
	if _worn != null:
		_worn.pop(2.6)


func _put_on_hat() -> void:
	if _worn != null:
		_worn.queue_free()
		_worn = null
	if _skeleton == null:
		return
	# Sprout's curl would stick out through the hat, so it is tucked in.
	_skeleton.set_bone_pose_scale(_bone["tip1"], Vector3.ONE * (0.02 if hat > 0 else 1.0))
	if hat > 0:
		_worn = AlienHat.make(hat, _fit)
		_skeleton.find_child("hat", true, false).add_child(_worn)


func set_color(color: Color) -> void:
	_color = color
	if _skin == null:
		return
	# Belly and accents are mixed from the player colour, so the player colour always leads.
	var belly: Color = color.lerp(Color(1.0, 0.95, 0.84), 0.78)
	var accent := Color.from_hsv(fposmod(color.h - 0.06, 1.0), minf(color.s * 1.1, 1.0), color.v * 0.72)
	if KINDS[kind] == "sprout":
		accent = color.lerp(Color(1.0, 0.55, 0.75), 0.75)
	elif KINDS[kind] == "chomp":
		accent = color.lerp(Color(1.0, 0.93, 0.75), 0.55)
	elif KINDS[kind] == "bubble":
		accent = Color.from_hsv(fposmod(color.h + 0.12, 1.0), color.s * 0.55, 0.95)
	var kit: Array = KITS.get(KINDS[kind], [])
	for index: int in 3:
		_skin.set_shader_parameter("kit_%d" % index, Color(kit[index] as String) if not kit.is_empty() else (accent if index == 0 else MOUTH))
	_skin.set_shader_parameter("main_color", color)
	_skin.set_shader_parameter("belly_color", belly)
	_skin.set_shader_parameter("accent_color", accent)
	_ghost_skin.set_shader_parameter("main_color", color)
	var lid: Color = accent if KINDS[kind] == "bubble" else (belly.lerp(color, 0.35) if KITS.has(KINDS[kind]) and KINDS[kind] != "knight" else color)
	var iris := Color.from_hsv(fposmod(color.h + 0.5, 1.0), 0.65, 0.42)
	for eye: ShaderMaterial in _eyes:
		eye.set_shader_parameter("lid_color", lid)
		eye.set_shader_parameter("iris_color", iris)


## White for a blink: cannot be hit right now.
func set_flash(strength: float) -> void:
	if _skin != null and not is_equal_approx(strength, _flash):
		_flash = strength
		_skin.set_shader_parameter("flash", strength)


func play_shove() -> void:
	_shove_time = 0.0


func play_grab() -> void:
	_grab_time = 0.0


## Squash (below 1) or stretch (above 1); it springs back by itself and keeps its volume.
func kick(height_speed: float) -> void:
	_height.v += height_speed


## Forget all motion, for example after a respawn, so a teleport causes no wild swing.
func snap() -> void:
	_has_position = false
	for spring: Spring in [_vel_x, _vel_y, _vel_z, _sway_x, _sway_z, _tip_x, _tip_z, _pitch, _roll, _tumble]:
		spring.x = 0.0
		spring.v = 0.0


## Once per physics tick on every machine. `at` and `yaw` are the body's position and facing.
func tick(delta: float, at: Vector3, yaw: float, state: Alien.State, grounded: bool, carrying: bool) -> void:
	if _skeleton == null:
		return
	if state != _state:
		_enter(state)
	_state_time += delta
	_ground_shade(grounded)
	_time += delta
	_shove_time += delta
	_grab_time += delta
	if not _has_position or at.distance_to(_last_position) > 2.0:
		_has_position = true
		_last_position = at
	var velocity: Vector3 = ((at - _last_position) / delta).rotated(Vector3.UP, -(yaw + PI))
	_last_position = at
	# Hit-stop: hold the pose for a few frames when knocked, but only what you SEE.
	if _freeze > 0.0:
		_freeze -= delta
		return
	var before := Vector3(_vel_x.x, _vel_y.x, _vel_z.x)
	_vel_x.smooth(velocity.x, 0.05, delta)
	_vel_y.smooth(velocity.y, 0.03, delta)
	_vel_z.smooth(velocity.z, 0.05, delta)
	var push: Vector3 = (Vector3(_vel_x.x, _vel_y.x, _vel_z.x) - before) / delta
	_notice_floor(grounded)
	_animate_body(delta, push, grounded, carrying)
	_animate_face(delta, yaw, grounded, carrying)


## The dark between the feet and the floor. In the air there is none; the shadow of the sun says where you come down.
func _ground_shade(grounded: bool) -> void:
	if _shade == null:
		_shade = RoomKit.shade_spot(Vector2(1.15, 1.0))
		_shade.position.y = 0.02
		add_child(_shade)
	_shade.visible = grounded


func _enter(state: Alien.State) -> void:
	var before: Alien.State = _state
	_state = state
	_state_time = 0.0
	match state:
		Alien.State.STUNNED:
			_freeze = 0.07
			_height.x = 0.72
			_spin = TAU
			if _worn != null:
				_worn.pop(5.2)
		Alien.State.LUNGING:
			kick(4.0)
		Alien.State.GHOST:
			_body_mesh.material_override = _ghost_skin
			kick(5.0)
		Alien.State.NORMAL:
			if before == Alien.State.STUNNED:
				kick(5.0)
	if before == Alien.State.GHOST:
		_body_mesh.material_override = _skin


func _notice_floor(grounded: bool) -> void:
	if not grounded:
		_fall_speed = minf(_fall_speed, _vel_y.x)
	if grounded and not _was_grounded:
		kick(clampf(_fall_speed * 0.9, -8.0, -1.5))
		_sway_x.v += _fall_speed * 0.5
		_fall_speed = 0.0
	elif not grounded and _was_grounded and _vel_y.x > 1.0:
		kick(5.0)
	_was_grounded = grounded


func _animate_body(delta: float, push: Vector3, grounded: bool, carrying: bool) -> void:
	var speed: float = Vector2(_vel_x.x, _vel_z.x).length()
	var normal: bool = _state == Alien.State.NORMAL
	var floating: bool = _state == Alien.State.GHOST
	var stunned: bool = _state == Alien.State.STUNNED
	var lunging: bool = _state == Alien.State.LUNGING
	var run: float = _run.smooth(clampf(speed / (TOP_SPEED * 0.6), 0.0, 1.0) if grounded and normal else 0.0, 0.05, delta)
	# Steps are tied to distance covered, so the feet do not slide.
	_phase += speed * delta / lerpf(1.0, 1.9, clampf(speed / TOP_SPEED, 0.0, 1.0)) * TAU
	var step: float = sin(_phase)
	var breath: float = sin(_time * 2.6)
	# Every pose fades into the next one: nothing snaps from one picture to another.
	var air: float = _air.smooth(0.0 if grounded or not normal else 1.0, 0.035, delta)
	_limp.smooth(1.0 if stunned or floating else 0.0, 0.04, delta)
	var joy: float = _joy.smooth(1.0 if mood == Mood.WIN and normal else 0.0, 0.09, delta)
	var gloom: float = _gloom.smooth(1.0 if mood == Mood.LOSE and normal else 0.0, 0.14, delta)

	# Whole body: squash, lean into speed changes, tumble when knocked over.
	var tall: float = clampf(_height.wobble(1.0, 3.6, 0.32, delta), 0.55, 1.5)
	var lean_goal: float = clampf(_vel_z.x * 0.035 + push.z * 0.008, -0.35, 0.45)
	var roll_goal: float = clampf(-_vel_x.x * 0.03 - push.x * 0.008, -0.35, 0.35)
	if lunging:
		lean_goal = 1.15
	if floating:
		lean_goal = _vel_z.x * 0.05
	var pitch: float = _pitch.wobble(lean_goal, 4.5 if not lunging else 8.0, 0.55, delta)
	var roll: float = _roll.wobble(roll_goal, 4.5, 0.55, delta)
	var fallen: float = _tumble.wobble(-1.35 if stunned and _state_time < 0.72 else 0.0, 3.4, 0.6, delta)
	_spin = move_toward(_spin, 0.0, delta * 15.0)  # also when they are up again before the turn is over
	var turn: float = 0.0
	var hop: float = 0.0
	if joy > 0.01:
		hop = absf(sin(_time * 6.5)) * 0.42 * joy
		turn = sin(_time * 3.25) * 0.5 * joy
		tall *= 1.0 + 0.10 * cos(_time * 13.0) * joy
	elif gloom > 0.01:
		tall *= lerpf(1.0, 0.93 + 0.02 * breath, gloom)
	elif cheer > 0.0 and normal:
		hop = cheer_hop
		turn = cheer_turn
		tall *= 1.0 + hop * 0.25
	if floating:
		hop = sin(_time * 2.4) * 0.12
	hop = _hop.smooth(hop, 0.012, delta)
	_pivot.position.y = PIVOT_HEIGHT * lerpf(tall, 1.0, air) + hop + (0.05 * absf(fallen))
	_pivot.basis = Basis.from_euler(Vector3(fallen + _spin, turn, 0.0))
	_pivot.scale = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))

	# Hips carry the waddle; the head stays steadier and arrives a moment later.
	var bounce: float = absf(step) * 0.075 * run
	var shove: float = _shove_curve()
	# Standing still they shift their weight from one foot to the other now and then.
	var rest: float = (1.0 - run) * (1.0 - air) * (1.0 - _limp.x)
	var weight: float = sin(_time * 0.85) * rest
	_turn("hips", Vector3(pitch + shove * 0.35, step * 0.16 * run, roll + step * 0.13 * run + weight * 0.035), Vector3(weight * 0.018, bounce + breath * 0.008, shove * 0.12))
	var head_goal: float = -pitch * 0.55 + push.z * 0.004
	if mood == Mood.LOSE and normal:
		head_goal = 0.42
	if lunging:
		head_goal = -0.75
	var nod: float = _head_x.wobble(head_goal, 3.2, 0.4, delta)
	_turn("head", Vector3(nod - bounce * 0.8, -step * 0.10 * run + _look_x.x * 0.25, -roll * 0.5 - step * 0.09 * run + sin(_time * 1.3) * 0.03 - weight * 0.02))

	_animate_legs(step, run, air)
	_animate_arms(delta, step, run, grounded, carrying, shove, breath)
	_animate_dangly(delta, push, step, run, floating)
	if _worn != null:
		_worn.tick(delta, push, 0.0 if grounded else -_vel_y.x, run, carrying)
	if _seen_through != null:
		_seen_through.tick()


func _animate_legs(step: float, run: float, air: float) -> void:
	for side: float in [1.0, -1.0]:
		var swing: float = -step * side * 0.80 * run
		var lift: float = maxf(cos(_phase) * side, 0.0) * 0.10 * run
		swing = lerpf(swing, side * 0.35 + 0.2, air)
		if _limp.x > 0.01:
			var dangle: float = sin(_time * (16.0 if _state == Alien.State.STUNNED else 3.0) + side * 1.5) * (0.6 if _state == Alien.State.STUNNED else 0.25) + 0.25
			swing = lerpf(swing, dangle, _limp.x)
		_turn("leg_L" if side > 0.0 else "leg_R", Vector3(swing, 0.0, 0.0), Vector3(0.0, lift, 0.0))


func _animate_arms(delta: float, step: float, run: float, grounded: bool, carrying: bool, shove: float, breath: float) -> void:
	# "Up" is how far the arms are raised from the sides, in radians.
	var up_goal: float = 0.10 + 0.25 * run
	if not grounded and _state == Alien.State.NORMAL:
		up_goal = 1.15
	if carrying:
		up_goal = 1.95
	if mood == Mood.WIN:
		up_goal = 1.75
	elif mood == Mood.LOSE:
		up_goal = -0.35
	elif cheer > 0.0:
		up_goal = lerpf(up_goal, 1.4, cheer)
	if _state == Alien.State.STUNNED:
		up_goal = 1.0
	elif _state == Alien.State.GHOST:
		up_goal = 0.5
	if KINDS[kind] in ["chomp", "knight", "thief"]:
		up_goal *= 0.72  # big fists would cover its eyes
	var up: float = _arms_up.wobble(up_goal, 4.0, 0.45, delta)
	var reach: float = 1.0 - clampf(_grab_time / GRAB_TIME, 0.0, 1.0)
	reach = sin(reach * PI)
	for side: float in [1.0, -1.0]:
		var swing: float = step * side * 0.85 * run * (0.0 if carrying else 1.0)
		var flap: float = 0.0
		var hold: Spring = _flap[0 if side > 0.0 else 1]
		if not grounded and _state == Alien.State.NORMAL and not carrying:
			flap = sin(_time * 22.0) * 0.28
		elif _state == Alien.State.STUNNED:
			flap = sin(_time * 19.0 + side) * 0.55
		elif mood == Mood.WIN:
			flap = sin(_time * 13.0 + side * 0.6) * 0.3
		else:
			flap = lerpf(breath * 0.04, sin(_time * 6.0 + side * 0.6) * 0.14, cheer)
		flap = hold.smooth(flap, 0.014, delta)
		var forward: float = -shove * 1.35 - reach * 1.2
		if side > 0.0:
			_dive.smooth(1.0 if _state == Alien.State.LUNGING else 0.0, 0.022, delta)
		forward = lerpf(forward, -1.7, _dive.x)
		var letter: String = "L" if side > 0.0 else "R"
		_turn("arm_" + letter, Vector3(swing + forward, -side * shove * 0.5, side * (up + flap)))
		# The hand drags half a beat behind the arm.
		var trail: float = sin(_phase - 0.9) * side * 0.5 * run
		_turn("hand_" + letter, Vector3(trail + forward * 0.25 - 0.15, 0.0, side * (0.10 + up * 0.22 + flap * 0.6)))


## Stalks, ears, curls and tails: loose parts thrown around by every change of speed.
func _animate_dangly(delta: float, push: Vector3, step: float, run: float, floating: bool) -> void:
	var throw_x: float = clampf(-push.z * 0.012 + push.y * 0.004, -0.7, 0.7)
	var throw_z: float = clampf(push.x * 0.012, -0.6, 0.6)
	var idle: float = sin(_time * 1.9) * 0.05
	var ax: float = clampf(_sway_x.wobble(throw_x, 2.6, 0.16, delta), -0.8, 0.8)
	var az: float = clampf(_sway_z.wobble(throw_z, 2.6, 0.16, delta), -0.8, 0.8)
	var bx: float = clampf(_tip_x.wobble(ax, 3.1, 0.2, delta), -0.9, 0.9)
	var bz: float = clampf(_tip_z.wobble(az, 3.1, 0.2, delta), -0.9, 0.9)
	var bob: float = cos(_phase * 2.0) * 0.10 * run
	var droop: float = 0.45 * _gloom.x
	var apart: float = EYES_APART if _worn != null and KINDS[kind] == "gloop" else 0.0
	for side: float in [1.0, -1.0]:
		var letter: String = "_L" if side > 0.0 else "_R"
		_turn("top1" + letter, Vector3(ax * 0.55 + bob + droop * 0.6, 0.0, az * 0.55 - side * (idle + droop * 0.7 + apart)))
		_turn("top2" + letter, Vector3(bx * 0.75 + bob, 0.0, bz * 0.75 - side * (idle * 1.5 + droop * 0.4 - apart * 0.5)))
	var loose: float = LOOSE.get(KINDS[kind], 1.0)
	_turn("tip1", Vector3(ax * 0.6 + bob + droop, 0.0, az * 0.6 + idle) * loose)
	_turn("tip2", Vector3(bx + bob, 0.0, bz + idle * 2.0))
	var wag: float = lerpf(sin(_time * 3.0) * 0.12, sin(_time * 15.0) * 0.5, _joy.x)
	wag = lerpf(wag, sin(_time * 7.0) * 0.3, cheer)
	wag += -step * 0.35 * run
	var tail_lift: float = lerpf(-0.25, 0.3, _limp.x if floating else 0.0)
	_turn("tail1", Vector3(ax * 0.5 + tail_lift * run, wag, 0.0))
	_turn("tail2", Vector3(bx * 0.8, wag * 1.2 + sin(_time * 3.0 - 0.8) * 0.1, 0.0))


func _animate_face(delta: float, yaw: float, grounded: bool, carrying: bool) -> void:
	# Eyes: watch the nearest rival, otherwise glance about.
	_glance_time -= delta
	if _glance_time <= 0.0:
		_glance_time = randf_range(0.7, 2.6)
		_glance = Vector2(randf_range(-0.9, 0.9), randf_range(-0.4, 0.4)) if randf() < 0.7 else Vector2.ZERO
	var look: Vector2 = _glance
	if has_look_target and mood == Mood.PLAY:
		var to: Vector3 = (look_target - _last_position).rotated(Vector3.UP, -(yaw + PI)).normalized()
		look = Vector2(clampf(to.x * 1.3, -1.0, 1.0), clampf(to.y, -0.6, 0.6)) if to.z > -0.35 else Vector2(signf(to.x), 0.0)

	# At rest the eyes are half shut and a little stern: nothing impresses them.
	# Expression goals: upper lid, lower lid, angry(+) or sad(-) tilt, mouth width and height, pupil.
	var lid: float = 0.40
	var low: float = -0.95
	var tilt: float = 0.14
	var wide: float = 1.0
	var open: float = 0.55 + 0.05 * sin(_time * 2.6)
	var pupil: float = 0.40
	if _state == Alien.State.STUNNED:
		lid = 1.15
		wide = 0.85
		open = 1.6
		pupil = 0.18
		look = Vector2(cos(_time * 14.0), sin(_time * 14.0)) * 0.9
	elif _state == Alien.State.GHOST:
		lid = 0.45
		open = 0.35
		look *= 0.6
	elif mood == Mood.WIN:
		lid = 0.95
		low = -0.35
		wide = 1.2
		open = 1.5
		pupil = 0.46
	elif mood == Mood.LOSE:
		lid = 0.38
		tilt = -0.45
		wide = 0.7
		open = 0.25
		look = Vector2(0.0, -0.7)
	elif cheer > 0.0:
		lid = lerpf(lid, 0.9, cheer)
		low = lerpf(low, -0.45, cheer)
		tilt = lerpf(tilt, 0.0, cheer)
		wide = lerpf(wide, 1.15, cheer)
		open = lerpf(open, 1.15, cheer)
	elif _state == Alien.State.LUNGING or _shove_time < SHOVE_TIME:
		lid = 0.45
		tilt = 0.45
		open = 1.25
		wide = 1.1
	elif carrying:
		lid = 0.5
		tilt = 0.2
		wide = 1.15
		open = 0.3
	elif not grounded:
		lid = 1.1
		open = 1.25
		pupil = 0.32
	_look_x.smooth(look.x, 0.035, delta)
	_look_y.smooth(look.y, 0.035, delta)
	_lid.wobble(lid, 5.0, 0.6, delta)
	_low_lid.smooth(low, 0.05, delta)
	_tilt.smooth(tilt, 0.05, delta)
	_pupil.smooth(pupil, 0.04, delta)
	_mouth_wide.wobble(wide, 5.0, 0.5, delta)
	_mouth_open.wobble(open, 5.0, 0.45, delta)

	_blink -= delta
	if _blink < -0.12:
		_blink = randf_range(1.6, 4.5) if randf() > 0.2 else 0.12  # now and then a double blink
	var shut: float = sin(clampf(-_blink / 0.12, 0.0, 1.0) * PI) if _state != Alien.State.STUNNED else 0.0
	for index: int in _eyes.size():
		var eye: ShaderMaterial = _eyes[index]
		eye.set_shader_parameter("look", Vector2(_look_x.x, _look_y.x))
		eye.set_shader_parameter("lid_top", lerpf(_lid.x, -0.25, shut))
		eye.set_shader_parameter("lid_bottom", lerpf(_low_lid.x, -0.25, shut))
		eye.set_shader_parameter("lid_tilt", _tilt.x * (1.0 if index == 0 else -1.0) * (1.0 - shut))
		eye.set_shader_parameter("pupil_size", _pupil.x)
	var gape: float = _mouth_open.x * (0.6 if KINDS[kind] == "chomp" else 1.0) + (0.4 if KINDS[kind] == "chomp" else 0.0)
	_skeleton.set_bone_pose_scale(_bone["mouth"], Vector3(clampf(_mouth_wide.x, 0.4, 1.5), clampf(gape, 0.15, 1.9), 1.0))


## 0 at rest, slightly below 0 while winding up, 1 at the push, then easing back.
func _shove_curve() -> float:
	if _shove_time >= SHOVE_TIME:
		return 0.0
	if _shove_time < 0.04:
		return -0.35 * _shove_time / 0.04
	if _shove_time < 0.10:
		return lerpf(-0.35, 1.0, (_shove_time - 0.04) / 0.06)
	var back: float = (_shove_time - 0.10) / (SHOVE_TIME - 0.10)
	return 1.0 - back * back * (3.0 - 2.0 * back)


func _turn(bone_name: String, euler: Vector3, offset: Vector3 = Vector3.ZERO) -> void:
	var index: int = _bone[bone_name]
	_skeleton.set_bone_pose_rotation(index, Quaternion.from_euler(euler))
	if offset != Vector3.ZERO or bone_name == "hips" or bone_name.begins_with("leg"):
		_skeleton.set_bone_pose_position(index, _rest[bone_name] + offset)


func _build_eyes(model: Node3D) -> void:
	_eyes.clear()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 32
	ball.rings = 16
	for eye_name: String in ["eye_L", "eye_R"]:
		var marker := model.find_child(eye_name, true, false) as Node3D
		var material := ShaderMaterial.new()
		material.shader = EYE_SHADER
		# Eyes on stalks need skin on their backs; eyes set in a head do not.
		material.set_shader_parameter("hood", 0.0 if KINDS[kind] == "gloop" else -1.1)
		var eye := MeshInstance3D.new()
		eye.mesh = ball
		eye.material_override = material
		marker.add_child(eye)
		_eyes.append(material)


func _make_dome() -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.85, 0.96, 1.0, 0.12)
	glass.roughness = 0.04
	glass.metallic_specular = 0.9
	glass.rim_enabled = true
	glass.rim = 1.0
	ball.material = glass
	var node := MeshInstance3D.new()
	node.mesh = ball
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
