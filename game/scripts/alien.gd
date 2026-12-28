class_name Alien
extends CharacterBody3D
## One alien. Move, jump, lunge, shove, grab, tumble when shoved, and float as a ghost.
##
## Who drives it (the controller):
##   LOCAL  - reads this machine's keyboard or controller and simulates the physics
##   REMOTE - the host simulates it from inputs that arrive over the network
##   PUPPET - a client only displays it, following snapshots from the host
##
## Minigames tune an alien through the plain properties below (friction, speed, slopes...),
## and listen to its signals (shoved, fell off, grab, ghost action).

signal was_shoved(alien: Alien)
signal fell_off(alien: Alien)
signal grab_pressed(alien: Alien)
## A shove was thrown, hit or miss: minigames use it to knock their own objects about.
signal swung(alien: Alien)
## Out of the game (every machine).
signal knocked_out(alien: Alien)
## Host only: a shove landed on someone, or someone dived out of the way of it.
signal hit_landed(alien: Alien, victim: Alien)
signal dodged(alien: Alien, attacker: Alien)
## Host only: this alien dashes away.
signal dashed(alien: Alien)
signal blocked(alien: Alien, attacker: Alien)
## Host only: picked somebody up.
signal caught(alien: Alien, victim: Alien)
## Host only, while `frozen` or `steered`: a button went down ("jump", "shove" ...) or jump was let go ("jump_end").
signal pressed(alien: Alien, action: String)
## Host only: a friend's own PC measured this (0 to 1), for example where a moving marker was. See NetWorld.send_answer.
signal answered(alien: Alien, value: float)

enum State { NORMAL, LUNGING, STUNNED, GHOST }
enum Controller { LOCAL, REMOTE, PUPPET }

## 6.0 until the founder found it too fast (2026-12-24): 15% less.
const MOVE_SPEED: float = 5.1
const ACCEL: float = 40.0
const FRICTION: float = 35.0
const SLIDE_FRICTION: float = 14.0
## 1.54 m up: just enough to hop over somebody (they are 1.2 m).
const JUMP_SPEED: float = 9.4  # 1.84 m up: over somebody (1.2 m) with room to spare
## jump_scale for maps that were measured with the first jump (1.17 m).
const LOW_JUMP: float = 7.5 / JUMP_SPEED
const GRAVITY: float = 24.0
## Forgiving jumps: still works just after leaving an edge, or if pressed just before landing.
const JUMP_GRACE: float = 0.10
const JUMP_BUFFER: float = 0.12
const LUNGE_SPEED: float = 11.0
const LUNGE_TIME: float = 0.18
const SHOVE_RANGE: float = 1.7
const SHOVE_HEIGHT: float = 1.0  # jump higher than this and it goes under your feet
## A standing shove, plus a share of how fast you were running at them: speed is strength.
const SHOVE_IMPULSE: float = 5.0
const SHOVE_FROM_SPEED: float = 0.45
## The one who shoves is pushed back a little (you feel it most on ice).
const SHOVE_RECOIL: float = 1.8
## Both freeze for a blink when a hit lands; it is what makes it feel solid.
const HIT_PAUSE: float = 0.06
## Aliens running into each other hand over this share of the closing speed.
const BUMP_SHARE: float = 0.55
const BUMP_MIN: float = 2.0
## How much speed is left after being knocked into a wall.
const WALL_BOUNCE: float = 0.5
## A press this long before it is possible still counts.
const ACTION_BUFFER: float = 0.12
const SHOVE_COOLDOWN: float = 0.45
const SHOVE_CONE_DOT: float = 0.3
## Lying there after a hit. After it you run at full speed again, long before the safe time is over (0.6 until 0.8.0).
const STUN_TIME: float = 0.42
const STUN_POP: float = 3.0
## Block beats shove and dive. Catch beats block. Jump and dive beat catch.
const BLOCK_TIME: float = 0.5
const BLOCK_COOLDOWN: float = 1.4
const BLOCK_RECOIL: float = 5.0
## Whoever runs into a block cannot shove or dive for this long.
const BLOCKED_PAUSE: float = 0.7
const CATCH_RANGE: float = 1.25
const CATCH_TIME: float = 1.0
const CATCH_COOLDOWN: float = 2.5
const CATCH_PACE: float = 0.55
const CATCH_HEIGHT: float = 1.15
## Nobody can be caught again this soon.
const CATCH_SAFE: float = 1.8
## So many jump presses and you are free.
const WRIGGLES: int = 3
const FALL_LIMIT: float = -8.0
## The physics layer of the aliens, and what they bump into: the map and each other.
const LAYER: int = 2
const MASK: int = 3
const BODY_RADIUS: float = 0.45  # as in scenes/shared/alien.tscn
const TURN_SPEED: float = 14.0
const GHOST_SPEED: float = 5.0
const GHOST_HEIGHT: float = 3.0
const RIDE_ACCEL: float = 13.0
const RIDE_BRAKE: float = 10.0
const BOOST_TIME: float = 0.9
const BOOST_COOLDOWN: float = 5.0
const BOOST_SCALE: float = 1.5
## A dodge works a moment longer than the dive itself.
const DODGE_EXTRA: float = 0.10
## Turning to the camera in the wardrobe: calmer than on the run.
const POSE_TURN: float = 5.5
const PUPPET_SMOOTHING: float = 25.0
const PUPPET_SNAP_DISTANCE: float = 4.0

## Seat number: decides spawn point and colour.
@export var player_index: int = 0
@export var body_color: Color = Color.WHITE
## Which of the eight characters (see AlienRig.KINDS). Looks only: they all play the same.
@export var character: int = 0
@export var hat: int = 0
@export var glasses: int = 0
## Set before the alien enters the scene tree.
@export var controller: Controller = Controller.LOCAL

# Numbers to play with: open scenes/shared/alien.tscn and change them in the Inspector.
@export_group("Jump")
## Upward speed of a jump. Height = speed x speed / 48.
@export_range(6.0, 14.0, 0.1) var jump_speed: float = JUMP_SPEED
@export_group("Dash")
## Seconds from one dash to the next. A dash hurts nobody: it only gets you away, and shoves go through you.
@export_range(0.0, 6.0, 0.1) var dash_cooldown: float = 2.0
@export_group("After a hit")
## Seconds nobody can hit you again, counted from the hit. A minigame can make it longer (safe_after_hit), never shorter.
## Only other players and what they throw or push are kept off: the world (cars, beams, boulders) still hits, see hit_by_world.
@export_range(0.0, 4.0, 0.1) var hit_immunity: float = 1.0
## Seconds you lie there after a hit. The rest of the safe time you move freely.
@export_range(0.1, 1.0, 0.02) var stun_seconds: float = STUN_TIME
## Seconds until the world can hit you a second time, or a car would run you over every tick.
@export_range(0.1, 2.0, 0.05) var world_immunity: float = 0.7
## Flashes per second meanwhile, and how white they are.
@export_range(0.0, 12.0, 0.5) var flash_rate: float = 5.0
@export_range(0.0, 1.0, 0.05) var flash_strength: float = 0.55
@export_group("Throw")
## How fast somebody you carried flies off, the way you face, and how fast up. About three metres.
@export_range(2.0, 12.0, 0.1) var throw_speed: float = 5.6
@export_range(1.0, 9.0, 0.1) var throw_lift: float = 4.2
@export_group("Ghost")
## Size of a ghost, so it never hides those who still play.
@export_range(0.2, 1.0, 0.05) var ghost_scale: float = 0.45
@export_group("Name over the head")
@export_range(0.002, 0.01, 0.0002) var name_size: float = 0.0042
@export_range(1.0, 3.0, 0.05) var name_height: float = 1.6
@export_group("Computer player")
## How much better than Normal a Hard one is: 0 = the same, 1 = as good as the games allow.
@export_range(0.0, 1.0, 0.05) var hard_edge: float = 0.7
@export_group("")

## Which local input set drives this alien (only used by LOCAL controllers).
var input_player: int = 0
## The network peer this alien belongs to (0 when playing locally).
var peer_id: int = 0
var spawn_position: Vector3 = Vector3.ZERO

# Knobs for minigames.
var frozen: bool = false
var speed_scale: float = 1.0
## How hard hits land on this alien, how long they knock it over, and how long it then
## cannot be hit again. Minigames set these: a gentle one uses less push and more safety.
var hit_scale: float = 1.0
var stun_scale: float = 1.0
var safe_after_hit: float = 0.0
var shove_scale: float = 1.0
## How far a shove reaches, from middle to middle.
var shove_reach: float = SHOVE_RANGE
## Above 0 a shove only hits what is this close to the straight line in front (a fist). 0 = a wide cone (both arms).
var shove_lane: float = 0.0
## How big we are for somebody's shove or punch, compared to our real size. Bigger is easier to hit.
var hitbox_scale: float = 1.0
## Seconds between pressing shove and the hit. Above 0 it can be seen coming, and dodged.
var windup: float = 0.0
var can_shove: bool = true
var can_block: bool = false
var can_catch: bool = false
var jump_scale: float = 1.0
var ghost_height: float = GHOST_HEIGHT
## Speed the floor itself gives you (tilted ice): standing still means sliding along with it.
var drift: Vector3 = Vector3.ZERO
## Riding something: the stick says where to go, and the ride turns after it (see mount()).
var riding: bool = false
var ride_speed: float = 8.0
var ride_turn: float = 3.6
## How fast sideways sliding dies out; low is slippery.
var ride_grip: float = 7.0
## Where the road goes here. The game keeps it up to date, on a friend's screen as well.
var ride_way: Vector3 = Vector3.FORWARD
## How far (radians) the nose can point away from the road.
var ride_limit: float = 1.15
## How fast the wheel follows the stick, and how much the nose follows the road when nobody steers.
var ride_response: float = 7.0
var ride_help: float = 1.0
## Nobody at the wheel: it follows ride_way (after the finish).
var ride_auto: bool = false
var accel_scale: float = 1.0
var friction_scale: float = 1.0
var external_accel: Vector3 = Vector3.ZERO
## The game moves this alien itself (a rolling ball, somebody fishing) and reads stick() and `pressed`.
var steered: bool = false
## On a friend's screen: the game places this alien by itself, because it knows better than the snapshots where something
## fast is by now (Paper Pilots).
var led: bool = false
var respawn_on_fall: bool = true
## Holding something over its head (only changes the pose).
var carrying: bool = false

## The visible character and all of its animation.
var rig: AlienRig

var _state: State = State.NORMAL
var _facing: Vector3 = Vector3.BACK  # toward the camera, so the eyes show at the start
var _lunge_left: float = 0.0
var _lunge_cooldown: float = 0.0
var _shove_cooldown: float = 0.0
var _stun_left: float = 0.0
var _fall_reported: bool = false
var _actions: Dictionary[String, StringName] = {}
var _shove_count: int = 0
var _grab_count: int = 0
var _jump_grace: float = 0.0
var _jump_buffer: float = 0.0
var _jump_rising: bool = false
var _want_jump_end: bool = false
var _shove_buffer: float = 0.0
var _lunge_buffer: float = 0.0
var _pause: float = 0.0
var _safe_left: float = 0.0
var _world_safe: float = 0.0
var _bump_quiet: float = 0.0
var _windup_left: float = 0.0
var _dodge_left: float = 0.0
var _boost_left: float = 0.0
var _boost_wait: float = 0.0
var _block_left: float = 0.0
var _block_wait: float = 0.0
var _catch_left: float = 0.0
var _catch_wait: float = 0.0
var _catch_safe: float = 0.0
var _wriggles: int = 0
var _victim: Alien  # whom we hold up
var _holder: Alien  # who holds us up
var _poses: bool = false
var _pose_eye: Vector3 = Vector3.ZERO
var _bubble: MeshInstance3D
var _bubble_power: float = 0.0
var _puppet_flags: int = 0
## Online, on our own screen: walks ahead of the host (see OwnSteps).
var _ahead: OwnSteps
var _heard_state: State = State.NORMAL
var _puppet_safe: bool = false
var _ride: Node3D
var _ride_lean: Spring = Spring.new()
var _ride_yaw: float = 0.0
var _ride_steer: float = 0.0
var _ride_height: float = 0.0
var _ride_at: Vector3 = Vector3.INF
var _ride_pitch: float = 0.0
var _ride_climb: float = 0.0
var _ride_bob: Spring = Spring.new()
var _tag: Label3D
var _tag_height: float = 1.75
var _name: Label3D
## How high the letters of a name are on the screen at least (of 720), with a mouse or controller and on the small screen of a phone.
const NAME_PIXELS: float = 15.0
const NAME_PIXELS_THUMBS: float = 19.0
static var _named: Array[Alien] = []  # everybody with a name over the head, so no two names lie on each other
var _name_box := Rect2()
var _name_lift: float = 0.0
## A hiding game (Clone Audit) never shows who is who.
var nameless: bool = false
var _dash_shown: float = 0.0  # seconds until our ring lights up again: the next dash is ready

# What the last drawn frame showed, to notice changes (works the same for network puppets).
var _seen_state: State = State.NORMAL
var _seen_grounded: bool = true
var _seen_shoves: int = 0
var _seen_at: Vector3 = Vector3.ZERO
var _seen_fall: float = 0.0
var _trail: GPUParticles3D
var _look_clock: float = 0.0
var _look_at: Alien

var _move_input: Vector2 = Vector2.ZERO
var _want_jump: bool = false
var _want_shove: bool = false
var _want_lunge: bool = false
var _want_grab: bool = false
var _want_block: bool = false

var _puppet_target: Vector3 = Vector3.ZERO
var _puppet_yaw: float = 0.0
var _puppet_has_target: bool = false
var _puppet_grounded: bool = true

@onready var _visual: Node3D = $Visual
var _ring: Node3D
var _team_ring: Node3D


func _ready() -> void:
	add_to_group("aliens")
	for action: String in PlayerInput.ACTIONS:
		_actions[action] = PlayerInput.action_name(input_player, action)
	# The picture is moved by hand every drawn frame (see _process), so it is as smooth as
	# the frame rate, while the physics keeps its fixed 60 steps a second.
	_visual.top_level = true
	_visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_visual.global_position = global_position
	rig = AlienRig.new()
	_visual.add_child(rig)
	rig.set_kind(character)
	rig.set_hat(hat)
	rig.set_glasses(glasses)
	rig.set_color(body_color)
	set_trail(Color(1.0, 0.97, 0.92, 0.35))
	_visual.rotation.y = facing_yaw()
	_puppet_yaw = _visual.rotation.y


func set_body_color(color: Color) -> void:
	body_color = color
	if rig != null:
		rig.set_color(color)


func set_character(index: int) -> void:
	character = index
	if rig != null:
		rig.set_kind(index)


func set_hat(index: int) -> void:
	hat = index
	if rig != null:
		rig.set_hat(index)


func set_glasses(index: int) -> void:
	glasses = index
	if rig != null:
		rig.set_glasses(index)


## What the feet throw up when moving fast: dust, or ice chips.
func set_trail(color: Color) -> void:
	if _trail != null:
		_trail.queue_free()
	_trail = Fx.trail(color)
	_visual.add_child(_trail)


## Where the picture of this alien is right now (smoother than the physics position).
func picture_position() -> Vector3:
	return _visual.global_position


## Only on this screen: turn slowly to somebody who looks at us from there, and look back at them (the wardrobe).
func pose_for(eye: Vector3) -> void:
	_poses = true
	_pose_eye = eye


func stop_posing() -> void:
	if _poses and controller != Controller.PUPPET:
		set_facing(_pose_eye - global_position)  # stay like that until we walk again
	_poses = false


## True when the person at this machine plays this alien.
func is_mine() -> bool:
	return controller == Controller.LOCAL or (controller == Controller.PUPPET and player_index == Net.local_seat())


func is_stunned() -> bool:
	return _state == State.STUNNED


## A punch is on its way (works on a friend's screen too).
func is_winding() -> bool:
	return _windup_left > 0.0 or _puppet_flags & 1 == 1


func is_dodging() -> bool:
	return _state == State.LUNGING or _dodge_left > 0.0


## Just hit: nobody can hit us for a moment (works on a friend's screen too).
func is_safe() -> bool:
	return _state != State.GHOST and (_safe_left > 0.0 or _puppet_safe)


## Nobody can hit us for at least this long.
func protect(seconds: float) -> void:
	_safe_left = maxf(_safe_left, seconds)


## Before a hit that must land, whatever we are doing (a minigame has its own rules for it).
func drop_guard() -> void:
	_safe_left = 0.0
	_dodge_left = 0.0
	if _state == State.LUNGING:
		_state = State.NORMAL


## The next dash is ready at once (somebody robbed us).
func refill_dash() -> void:
	_lunge_cooldown = 0.0


## In the bubble right now (works on a friend's screen too).
func is_blocking() -> bool:
	return _block_left > 0.0 or _puppet_flags & 4 == 4


func is_held() -> bool:
	return _holder != null or _puppet_flags & 8 == 8


func is_holding() -> bool:
	return _victim != null


func is_boosting() -> bool:
	return _boost_left > 0.0 or _puppet_flags & 2 == 2


## 0 (just used) to 1 (ready).
func boost_ready() -> float:
	return 1.0 - _boost_wait / BOOST_COOLDOWN


func can_be_hit() -> bool:
	return _state != State.GHOST and _safe_left <= 0.0 and not is_dodging()


## Goes up by one with every shove, on every machine.
func swing_count() -> int:
	return _shove_count


## Things a minigame hangs on the picture (gloves, a ride) go in here.
func picture() -> Node3D:
	return _visual


func is_on_ground() -> bool:
	if _ahead != null and _ahead.on:
		return _ahead.grounded()
	return _puppet_grounded if controller == Controller.PUPPET else steered or is_on_floor()


## Where the stick points right now (x = right, y = toward the camera). Zero while frozen.
func stick() -> Vector2:
	return _move_input


## Sit on something. `height` is where the seat is; the ride faces the way we go.
func mount(ride: Node3D, height: float) -> void:
	riding = true
	_ride = ride
	_visual.add_child(ride)
	_ride_height = height
	rig.position.y = height


## A free burst of speed (a boost strip), or our own turbo.
func boost(seconds: float = BOOST_TIME) -> void:
	_boost_left = maxf(_boost_left, seconds)


## Thrown up into the air, still in control (bouncy pillow).
func launch(speed: float) -> void:
	if _ahead != null and controller == Controller.PUPPET:
		_ahead.launch(speed)
	velocity.y = speed
	_jump_rising = false


## A few words or symbols floating over the head. Empty text hides it.
func set_tag(text: String, color: Color = Color.WHITE, height: float = 1.75) -> void:
	if _tag == null:
		_tag = Label3D.new()
		_tag.font = load("res://assets/fonts/fredoka_bold.tres")
		_tag.font_size = 72
		_tag.outline_size = 22
		_tag.pixel_size = 0.0062
		_tag.outline_modulate = Brand.OUTLINE
		_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tag.no_depth_test = true
		_visual.add_child(_tag)
	_tag_height = height
	_tag.modulate = color
	if _tag.text != text:
		_tag.text = text


## A soft ring under the feet of whoever plays at this screen, so you find yourself in a crowd of eight.
## Only drawn here: nobody else sees it on theirs.
func show_ring() -> void:
	if _ring == null:
		_ring = _flat_ring([[0.50, 0.64, Color(0.12, 0.08, 0.22, 0.45)], [0.53, 0.61, Color(body_color.lightened(0.55), 0.85)]])


## A wide ring in the colour of the team, for everybody to see. Under a ride it has to be bigger.
func show_team(color: Color, wide: float = 1.0) -> void:
	if _team_ring != null:
		_team_ring.queue_free()
	_team_ring = _flat_ring([[0.68 * wide, 0.94 * wide, Color(Brand.INK, 0.55)], [0.71 * wide, 0.91 * wide, Color(color, 0.95)]])


func _flat_ring(parts: Array) -> Node3D:
	var ring := Node3D.new()
	_visual.add_child(ring)
	for part: Array in parts:
		var mesh := TorusMesh.new()
		mesh.inner_radius = part[0] as float
		mesh.outer_radius = part[1] as float
		mesh.rings = 40
		mesh.ring_segments = 4
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color = part[2] as Color
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.scale.y = 0.12
		node.position.y = 0.05 if ring.get_child_count() == 0 else 0.065
		ring.add_child(node)
	return ring


func is_ghost() -> bool:
	return _state == State.GHOST


func state_id() -> int:
	return _state


func facing() -> Vector3:
	return _facing


func facing_yaw() -> float:
	return atan2(-_facing.x, -_facing.z)


func set_facing(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length() > 0.001:
		_facing = flat.normalized()


## Network input for a REMOTE alien. Never trust the length: clients can send anything.
func set_remote_move(move: Vector2) -> void:
	_move_input = move.limit_length(1.0) if move.is_finite() else Vector2.ZERO


func queue_action(action: String) -> void:
	match action:
		"jump":
			_want_jump = true
		"jump_end":
			_want_jump_end = true
		"shove":
			_want_shove = true
		"lunge":
			_want_lunge = true
		"grab":
			_want_grab = true
		"block":
			_want_block = true


## A client applies what the host says about this alien (PUPPET only).
func apply_snapshot(pos: Vector3, yaw: float, packed: int) -> void:
	_puppet_target = pos
	_puppet_yaw = yaw
	if not led and (not _puppet_has_target or global_position.distance_to(pos) > PUPPET_SNAP_DISTANCE):
		global_position = pos
		reset_physics_interpolation()
	_puppet_has_target = true
	var was: State = _state
	_heard_state = (packed & 3) as State
	_state = _heard_state
	if _ahead != null:
		_ahead.heard(pos, yaw)
		if _ahead.on and heard_free():
			if _ahead.waits_for_dash():  # the host sees our dash one trip later than we do
				_state = State.LUNGING if _ahead.dashing > 0.0 else State.NORMAL
			elif _heard_state == State.LUNGING and _ahead.dashing <= 0.0:
				_state = State.NORMAL
	if _state == State.STUNNED and was != State.STUNNED:
		was_shoved.emit(self)  # so a friend's screen shakes too
	_puppet_grounded = (packed >> 2) & 1 == 1
	carrying = (packed >> 3) & 1 == 1
	_puppet_flags = packed >> 12
	_puppet_safe = (packed >> 11) & 1 == 1
	var shoves: int = (packed >> 4) & 15
	var grabs: int = (packed >> 8) & 7
	if shoves != _shove_count and not (_ahead != null and _ahead.waits_for_shove()):
		if _ahead == null or shoves != (_shove_count - 1) & 15:  # one less: the host did not let our punch happen
			rig.play_shove()
		_shove_count = shoves
	if grabs != _grab_count:
		_grab_count = grabs
		rig.play_grab()


# ---- A friend's own alien, on their own screen (OwnSteps) -------------------------------

## Host: may this alien's own player walk ahead of us?
func may_walk_ahead() -> bool:
	return why_not_ahead() == OwnSteps.Why.NOTHING


## What keeps a friend's own alien from going ahead of the host, for the connection report.
func why_not_ahead() -> OwnSteps.Why:
	if riding and _ride == null:
		return OwnSteps.Why.RIDING
	if steered or led or ride_auto:
		return OwnSteps.Why.STEERED
	if frozen:
		return OwnSteps.Why.WAITING
	if _holder != null:
		return OwnSteps.Why.HELD
	return OwnSteps.Why.NOTHING if _state == State.NORMAL or _state == State.LUNGING else OwnSteps.Why.DOWN


## Host: how fast it can walk right now, 1 = normal.
func pace_now() -> float:
	return speed_scale * (0.35 if _windup_left > 0.0 or _block_left > 0.0 else 1.0) * (CATCH_PACE if _victim != null else 1.0)


func feel(data: PackedByteArray) -> void:
	if controller != Controller.PUPPET:
		return
	if _ahead == null:
		_ahead = OwnSteps.new(self)
	_ahead.feel(data)


func press_ahead(action: String) -> void:
	if _ahead != null and controller == Controller.PUPPET:
		_ahead.press(action)


## A button on a friend's own ride: at once here, and the host hears about it too.
func press_on_ride(action: String, jump: float) -> void:
	match action:
		"jump":
			if is_on_floor() and jump > 0.0:
				velocity.y = jump_speed * jump
				_jump_rising = true
		"jump_end":
			if _jump_rising and velocity.y > 0.0:
				velocity.y *= 0.5
			_jump_rising = false
		"lunge":
			if _boost_wait <= 0.0:
				_boost_wait = BOOST_COOLDOWN
				boost()


## On a friend's screen: is this their own ride, going ahead of the host?
func may_drive_here() -> bool:
	return _ahead != null and _ahead.on


## Which way the host says we face.
func heard_way() -> Vector3:
	return Vector3(-sin(_puppet_yaw), 0.0, -cos(_puppet_yaw))


## The last thing the host said: on our feet, and nobody has us.
func heard_free() -> bool:
	return (_heard_state == State.NORMAL or _heard_state == State.LUNGING) and _puppet_flags & 8 == 0


func heard_grounded() -> bool:
	return _puppet_grounded


## Metres the host had to put us right since the last time somebody asked.
func take_corrected() -> float:  # for the tests; the report has ahead_report()
	var metres: float = _ahead.corrected if _ahead != null else 0.0
	if _ahead != null:
		_ahead.corrected = 0.0
	return metres


func ahead_report() -> String:
	return _ahead.take_report() if _ahead != null else "not ahead (nothing heard yet)"


func show_own_shove() -> void:
	_shove_count = (_shove_count + 1) & 15
	rig.play_shove()


## Push every alien in a short cone in front of us, harder the faster we run at them.
func shove() -> void:
	if _victim != null:
		_let_go(true)
		return
	if _state != State.NORMAL or _shove_cooldown > 0.0 or not can_shove:
		return
	_shove_cooldown = SHOVE_COOLDOWN + windup
	_shove_buffer = 0.0
	if windup > 0.0:
		_windup_left = windup  # the hit comes at the end of it
	else:
		_swing()


func _swing() -> void:
	_shove_count = (_shove_count + 1) & 15
	rig.play_shove()
	var hits: Array[Alien] = _nearby_aliens(shove_reach, true)
	for other: Alien in hits:
		if other.is_dodging():
			other.dodged.emit(other, self)
			continue
		if other.is_blocking():
			other.stop_with_block(self)
			continue
		if other.can_be_hit():
			hit_landed.emit(self, other)
		# Lands after everyone has moved, so two shoves at once hit both (no first-player advantage).
		var way: Vector3 = (_flat_offset_to(other).normalized() + _facing).normalized()
		other.receive_shove.call_deferred(way * shove_power(way))
	if not hits.is_empty():
		_pause = HIT_PAUSE
		velocity -= _facing * SHOVE_RECOIL
	swung.emit(self)


## Speed given to whatever we shove in direction `way`.
func shove_power(way: Vector3) -> float:
	return (SHOVE_IMPULSE + clampf(velocity.dot(way), 0.0, MOVE_SPEED) * SHOVE_FROM_SPEED) * shove_scale


func lunge() -> void:
	if _victim != null:
		return
	if _state != State.NORMAL or _lunge_cooldown > 0.0:
		return
	_state = State.LUNGING
	_block_left = 0.0
	_lunge_left = LUNGE_TIME
	_lunge_cooldown = dash_cooldown
	_lunge_buffer = 0.0
	_windup_left = 0.0  # diving cancels a punch: that is a feint
	_dodge_left = LUNGE_TIME + DODGE_EXTRA
	velocity.y = 2.0
	dashed.emit(self)


## Somebody hit our bubble: they stagger back, we hardly move.
func stop_with_block(attacker: Alien) -> void:
	var way: Vector3 = _flat_offset_to(attacker).normalized()
	attacker.bounce_off(way * BLOCK_RECOIL)
	velocity -= way * 1.2
	_block_wait = 0.0  # a good block is ready again at once
	blocked.emit(self, attacker)


func bounce_off(push: Vector3) -> void:
	_shove_cooldown = maxf(_shove_cooldown, BLOCKED_PAUSE)
	_lunge_cooldown = maxf(_lunge_cooldown, BLOCKED_PAUSE)
	_shove_buffer = 0.0
	_lunge_buffer = 0.0
	if _state == State.LUNGING:
		_state = State.NORMAL
	velocity = Vector3(push.x, 2.0, push.z)
	_pause = HIT_PAUSE


# ---- Catch: lift somebody over your head for a second, and throw them -------------------------

func _try_catch() -> void:
	if not can_catch or _catch_wait > 0.0 or _victim != null or not is_on_floor():
		return
	_catch_wait = 0.6  # grabbed at air: a short wait
	for other: Alien in _nearby_aliens(CATCH_RANGE, true):
		if other.can_be_caught():
			_victim = other
			_catch_left = CATCH_TIME
			other._get_held(self)
			carrying = true
			caught.emit(self, other)
			return


func can_be_caught() -> bool:
	return can_be_hit() and _state != State.LUNGING and _catch_safe <= 0.0 and _holder == null and _victim == null \
			and not riding and not frozen and absf(velocity.y) < 3.0


func _get_held(by: Alien) -> void:
	_holder = by
	_wriggles = 0
	_block_left = 0.0
	_windup_left = 0.0
	_state = State.NORMAL
	add_collision_exception_with(by)
	by.add_collision_exception_with(self)


## Put down whom we hold: `throw` them forward, or they slipped out.
func _let_go(throw: bool) -> void:
	if _victim == null:
		return
	var other: Alien = _victim
	_victim = null
	carrying = false
	_catch_wait = CATCH_COOLDOWN
	_shove_buffer = 0.0
	_shove_cooldown = SHOVE_COOLDOWN
	if not is_instance_valid(other):
		return
	other._get_free(self)
	if throw:
		_shove_count = (_shove_count + 1) & 15
		rig.play_shove()
		other.receive_shove(_facing * throw_speed)
		if other._state == State.STUNNED:
			other.velocity = _facing * throw_speed * shove_scale * maxf(other.hit_scale, 0.75) \
					+ Vector3(velocity.x, 0.0, velocity.z) * 0.35 + Vector3.UP * throw_lift


func _get_free(from: Alien) -> void:
	_holder = null
	_catch_safe = CATCH_SAFE
	remove_collision_exception_with(from)
	from.remove_collision_exception_with(self)
	# Land next to them, not on their head.
	velocity = Vector3(from.velocity.x, 3.0, from.velocity.z) + from.facing() * 2.5


## While we are held: hang over their head, and wriggle.
func _process_held() -> void:
	if not is_instance_valid(_holder) or _holder._victim != self:
		_holder = null
		return
	velocity = Vector3.ZERO
	global_position = _holder.global_position + Vector3.UP * CATCH_HEIGHT
	set_facing(_holder.facing())
	if _want_jump:
		_wriggles += 1
		if _wriggles >= WRIGGLES:
			_holder._let_go(false)


func _process_holding(delta: float) -> void:
	if not is_instance_valid(_victim) or _victim._holder != self:
		_victim = null
		carrying = false
		return
	_catch_left -= delta
	if _want_grab:
		_let_go(true)
	elif _catch_left <= 0.0 or frozen:
		_let_go(false)


func receive_shove(impulse: Vector3) -> void:
	if _state == State.GHOST or _safe_left > 0.0 or is_dodging():
		return
	if _holder != null:
		_holder._let_go(false)
	_let_go(false)
	_block_left = 0.0
	_windup_left = 0.0
	_boost_left = 0.0
	_state = State.STUNNED
	_stun_left = stun_seconds * stun_scale
	_safe_left = maxf(hit_immunity, _stun_left + safe_after_hit)
	_pause = HIT_PAUSE
	velocity = Vector3(impulse.x * hit_scale, STUN_POP, impulse.z * hit_scale)
	was_shoved.emit(self)


## Host only. The world hits us: a car, a boulder, a sweeping arm. Being safe from the other players does not help here,
## diving out of the way does. False when nothing happened.
func hit_by_world(push: Vector3) -> bool:
	if _state == State.GHOST or _world_safe > 0.0 or is_dodging():
		return false
	_safe_left = 0.0
	receive_shove(push)
	_world_safe = world_immunity
	return true


## Knocked by another body, but still on our feet.
func bump(push: Vector3) -> void:
	if _state != State.GHOST and not frozen:
		velocity += push


## Become a small floating ghost that watches: nobody can touch you and you cannot touch anyone or anything.
func enter_ghost() -> void:
	if _holder != null:
		_holder._let_go(false)
	_let_go(false)
	_block_left = 0.0
	_state = State.GHOST
	_fall_reported = true
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	var at: Vector3 = global_position
	global_position = Vector3(at.x, ghost_height, at.z)
	reset_physics_interpolation()


## Back among the living, for the next round.
func leave_ghost(at: Vector3) -> void:
	_state = State.NORMAL
	_fall_reported = false
	collision_layer = LAYER
	collision_mask = MASK
	velocity = Vector3.ZERO
	drift = Vector3.ZERO
	_safe_left = 0.0
	_stun_left = 0.0
	_pause = 0.0
	_lunge_cooldown = 0.0
	global_position = at
	reset_physics_interpolation()
	rig.snap()


func _physics_process(delta: float) -> void:
	if controller == Controller.PUPPET:
		_process_puppet(delta)
		return
	if controller == Controller.LOCAL:
		_read_local_input()
	if frozen or steered:
		if frozen:
			_move_input = Vector2.ZERO
		_report_presses()
		_clear_action_flags()
	if steered:
		velocity = Vector3.ZERO
		return
	_shove_buffer = ACTION_BUFFER if _want_shove else maxf(_shove_buffer - delta, 0.0)
	_lunge_buffer = ACTION_BUFFER if _want_lunge else maxf(_lunge_buffer - delta, 0.0)
	_bump_quiet = maxf(_bump_quiet - delta, 0.0)
	_safe_left = maxf(_safe_left - delta, 0.0)
	_world_safe = maxf(_world_safe - delta, 0.0)
	_dodge_left = maxf(_dodge_left - delta, 0.0)
	_boost_left = maxf(_boost_left - delta, 0.0)
	_boost_wait = maxf(_boost_wait - delta, 0.0)
	_block_left = maxf(_block_left - delta, 0.0)
	_block_wait = maxf(_block_wait - delta, 0.0)
	_catch_wait = maxf(_catch_wait - delta, 0.0)
	_catch_safe = maxf(_catch_safe - delta, 0.0)
	if _holder != null:
		_process_held()
		if _holder != null:
			_clear_action_flags()
			return
	if _pause > 0.0:
		_pause -= delta
		return
	if _victim != null:
		_process_holding(delta)
		_want_grab = false
	_shove_cooldown = maxf(_shove_cooldown - delta, 0.0)
	_lunge_cooldown = maxf(_lunge_cooldown - delta, 0.0)
	if _state != State.GHOST and not is_on_floor():
		velocity.y -= GRAVITY * delta
	match _state:
		State.NORMAL:
			if riding:
				_process_riding(delta)
			else:
				_process_normal(delta)
		State.LUNGING:
			_process_lunging(delta)
		State.STUNNED:
			_process_stunned(delta)
		State.GHOST:
			_process_ghost(delta)
	_move_and_bump()
	_clear_action_flags()
	if global_position.y < FALL_LIMIT and _state != State.GHOST:
		_handle_fall()


## Move, hand momentum to anyone we run into, and bounce off walls when knocked over.
func _move_and_bump() -> void:
	var before: Vector3 = velocity
	move_and_slide()
	for index: int in get_slide_collision_count():
		var contact: KinematicCollision3D = get_slide_collision(index)
		var normal: Vector3 = contact.get_normal()
		if absf(normal.y) > 0.6:
			continue
		normal = Vector3(normal.x, 0.0, normal.z).normalized()
		var other := contact.get_collider() as Alien
		if other != null:
			var closing: float = (other.velocity - before).dot(normal)
			if closing > BUMP_MIN:
				other.bump(-normal * closing * BUMP_SHARE)
				var after: Vector3 = before + normal * closing * BUMP_SHARE
				velocity = Vector3(after.x, velocity.y, after.z)
				if _bump_quiet <= 0.0:
					_bump_quiet = 0.25
					Sfx.play("bump", -7.0)
		elif _state == State.STUNNED and before.dot(normal) < -2.0:
			var back: Vector3 = before.bounce(normal) * WALL_BOUNCE
			velocity = Vector3(back.x, velocity.y, back.z)
			Sfx.play("bump", -3.0)


func _report_presses() -> void:
	for pair: Array in [["jump", _want_jump], ["jump_end", _want_jump_end], ["shove", _want_shove], ["lunge", _want_lunge], ["grab", _want_grab]]:
		if pair[1] as bool:
			pressed.emit(self, pair[0] as String)


func _clear_action_flags() -> void:
	_want_jump_end = false
	_want_jump = false
	_want_shove = false
	_want_lunge = false
	_want_grab = false
	_want_block = false


func _read_local_input() -> void:
	if PlayerInput.is_typing():
		_move_input = Vector2.ZERO
		return
	_move_input = Input.get_vector(
			_actions["left"], _actions["right"], _actions["up"], _actions["down"])
	if not PlayerInput.can_press():
		return
	# OR with anything already queued (tests and scripted actions use queue_action).
	_want_jump = _want_jump or Input.is_action_just_pressed(_actions["jump"])
	_want_jump_end = _want_jump_end or Input.is_action_just_released(_actions["jump"])
	_want_shove = _want_shove or Input.is_action_just_pressed(_actions["shove"])
	_want_lunge = _want_lunge or Input.is_action_just_pressed(_actions["lunge"])
	_want_grab = _want_grab or Input.is_action_just_pressed(_actions["grab"])
	_want_block = _want_block or Input.is_action_just_pressed(_actions["block"])


func _process_puppet(delta: float) -> void:
	if not _puppet_has_target or led:
		return
	if riding:
		_boost_left = maxf(_boost_left - delta, 0.0)
		_boost_wait = maxf(_boost_wait - delta, 0.0)
	if _ahead != null and is_mine() and Net.world != null and _ahead.step(delta, Net.world.my_move(), _puppet_target.y):
		return
	global_position = global_position.lerp(_puppet_target, clampf(PUPPET_SMOOTHING * delta, 0.0, 1.0))


func _process_normal(delta: float) -> void:
	if _windup_left > 0.0:
		_windup_left -= delta
		if _windup_left <= 0.0:
			_swing()
	var horizontal := Vector2(velocity.x, velocity.z)
	var flow := Vector2(drift.x, drift.z)
	var pace: float = MOVE_SPEED * speed_scale * (0.35 if _windup_left > 0.0 or _block_left > 0.0 else 1.0)
	if _victim != null:
		pace *= CATCH_PACE
	if _want_block and can_block and _block_wait <= 0.0 and _victim == null:
		_block_left = BLOCK_TIME
		_block_wait = BLOCK_COOLDOWN
		_windup_left = 0.0
	if _move_input.length() > 0.0:
		horizontal = horizontal.move_toward(
				_move_input * pace + flow, ACCEL * accel_scale * delta)
		set_facing(Vector3(_move_input.x, 0.0, _move_input.y))
	else:
		horizontal = horizontal.move_toward(flow, FRICTION * friction_scale * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	velocity += external_accel * delta
	_try_jump(delta)
	if _want_grab:
		_grab_count = (_grab_count + 1) & 7
		rig.play_grab()
		grab_pressed.emit(self)
		_try_catch()
	if _shove_buffer > 0.0 and _windup_left <= 0.0 and _block_left <= 0.0:
		shove()
	if _lunge_buffer > 0.0:
		lunge()


func _try_jump(delta: float) -> void:
	_jump_grace = JUMP_GRACE if is_on_floor() else maxf(_jump_grace - delta, 0.0)
	_jump_buffer = JUMP_BUFFER if _want_jump else maxf(_jump_buffer - delta, 0.0)
	if _jump_buffer > 0.0 and _jump_grace > 0.0:
		velocity.y = jump_speed * jump_scale
		_jump_buffer = 0.0
		_jump_grace = 0.0
		_jump_rising = true
	elif _want_jump_end and _jump_rising and velocity.y > 0.0:
		velocity.y *= 0.5  # let go early for a small hop
	if velocity.y <= 0.0 or _want_jump_end:
		_jump_rising = false


func _process_riding(delta: float) -> void:
	if frozen:  # waiting for GO
		velocity.x = 0.0
		velocity.z = 0.0
		return
	drive(delta, _move_input.x, is_on_floor())
	_try_jump(delta)
	if _shove_buffer > 0.0:
		shove()
	if _lunge_buffer > 0.0 and _boost_wait <= 0.0:
		_lunge_buffer = 0.0
		_boost_wait = BOOST_COOLDOWN
		boost()


## The ride goes forward by itself, `steer` (-1 left, 1 right) turns it. Speed lives along the nose; sideways speed is
## a slide that the grip eats up. A friend's screen drives their own ride with this as well (OwnSteps).
func drive(delta: float, steer: float, grounded: bool) -> void:
	var off: float = _facing.signed_angle_to(ride_way, Vector3.UP)  # above 0: the road goes left from here
	if ride_auto:
		steer = clampf(-off * 2.5, -1.0, 1.0)
	_ride_steer = move_toward(_ride_steer, steer, ride_response * delta)
	var turn: float = -_ride_steer * ride_turn * (1.0 if grounded else 0.45)
	if absf(steer) < 0.1:
		turn += clampf(off, -0.6, 0.6) * ride_help
	_facing = _facing.rotated(Vector3.UP, turn * delta).normalized()
	off = _facing.signed_angle_to(ride_way, Vector3.UP)
	if absf(off) > ride_limit:  # nobody ends up driving back
		_facing = _facing.rotated(Vector3.UP, (off - signf(off) * ride_limit) * (1.0 - exp(-10.0 * delta))).normalized()
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var along: float = flat.dot(_facing)
	var aside: Vector3 = (flat - _facing * along) * exp(-ride_grip * delta)
	var top: float = ride_speed * speed_scale * (BOOST_SCALE if _boost_left > 0.0 else 1.0)
	along = move_toward(along, top, (RIDE_ACCEL * (2.5 if _boost_left > 0.0 else 1.0) if top > along else RIDE_BRAKE) * delta)
	velocity.x = _facing.x * along + aside.x
	velocity.z = _facing.z * along + aside.z


## One step of a friend's own ride on their own screen. Other rides are not solid here: we see them where they were a
## moment ago, and the host knows better who bumps into whom.
func ride_ahead(delta: float, steer: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	drive(delta, steer, is_on_floor())
	collision_mask = MASK & ~LAYER
	move_and_slide()
	collision_mask = MASK


func _process_lunging(delta: float) -> void:
	velocity.x = _facing.x * LUNGE_SPEED
	velocity.z = _facing.z * LUNGE_SPEED
	_lunge_left -= delta
	if _lunge_left <= 0.0:
		_state = State.NORMAL
		# Leave the dive at running speed, or on ice you would slide straight off the edge.
		var after: Vector2 = Vector2(velocity.x, velocity.z).limit_length(MOVE_SPEED * 0.6)
		velocity.x = after.x
		velocity.z = after.y


func _process_stunned(delta: float) -> void:
	if is_on_floor():
		var horizontal := Vector2(velocity.x, velocity.z)
		horizontal = horizontal.move_toward(Vector2.ZERO, SLIDE_FRICTION * friction_scale * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.y
	velocity += external_accel * delta
	_stun_left -= delta
	if _stun_left <= 0.0:
		_state = State.NORMAL


func _process_ghost(_delta: float) -> void:
	velocity = Vector3(_move_input.x, 0.0, _move_input.y) * GHOST_SPEED
	global_position.y = ghost_height
	if _move_input.length() > 0.0:
		set_facing(Vector3(_move_input.x, 0.0, _move_input.y))


func _handle_fall() -> void:
	_let_go(false)
	if respawn_on_fall:
		_respawn()
	elif not _fall_reported:
		_fall_reported = true
		fell_off.emit(self)


func _nearby_aliens(range_limit: float, need_in_front: bool) -> Array[Alien]:
	var found: Array[Alien] = []
	for node: Node in get_tree().get_nodes_in_group("aliens"):
		var other := node as Alien
		if other == null or other == self or other.is_ghost() or Teams.together(player_index, other.player_index):
			continue
		if absf(other.global_position.y - global_position.y) > SHOVE_HEIGHT:
			continue  # on another floor
		var offset: Vector3 = _flat_offset_to(other)
		var bigger: float = BODY_RADIUS * (other.hitbox_scale - 1.0)
		if offset.length() > range_limit + bigger:
			continue
		if need_in_front and shove_lane > 0.0 and range_limit == shove_reach:
			if offset.dot(_facing) < 0.0 or absf(offset.cross(_facing).y) > shove_lane + bigger:
				continue
		elif need_in_front and offset.normalized().dot(_facing) < SHOVE_CONE_DOT:
			continue
		found.append(other)
	return found


func _flat_offset_to(other: Alien) -> Vector3:
	var offset: Vector3 = other.global_position - global_position
	offset.y = 0.0
	return offset


func _respawn() -> void:
	global_position = spawn_position
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_state = State.NORMAL
	rig.snap()


## Every drawn frame: put the picture where the body is between two physics steps, and act.
func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var puppet: bool = controller == Controller.PUPPET and not led and not (_ahead != null and _ahead.on)
	var goal_yaw: float = _puppet_yaw if puppet else facing_yaw()
	_visual.global_position = get_global_transform_interpolated().origin
	if riding and _state == State.STUNNED:
		_visual.rotation.y += 13.0 * delta  # spun round by the hit
	elif _poses:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(global_position.x - _pose_eye.x, global_position.z - _pose_eye.z), 1.0 - exp(-POSE_TURN * delta))
	else:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, goal_yaw, 1.0 - exp(-TURN_SPEED * delta))
	if _ride != null:
		_animate_ride(delta)
	if _ring != null:
		_ring.visible = _state != State.GHOST and _ride == null
		_dash_shown = maxf(_dash_shown - delta, 0.0)
		# Small while the dash charges, full size when it is ready again.
		_ring.scale = Vector3.ONE * (1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.005)) * (lerpf(1.0, 0.72, _dash_shown / dash_cooldown) if _dash_shown > 0.0 else 1.0)
	var grounded: bool = is_on_ground()
	_animate(delta, grounded or _state == State.GHOST)
	_draw_bubble(delta)
	_react(delta, grounded)
	var on: bool = is_safe() and not steered and sin(Time.get_ticks_msec() * 0.001 * TAU * flash_rate) > 0.0
	rig.set_flash(flash_strength if on else 0.0)
	var size: float = ghost_scale if _state == State.GHOST else 1.0
	if not is_equal_approx(rig.scale.x, size):
		rig.scale = Vector3.ONE * move_toward(rig.scale.x, size, 2.5 * delta)
	if _tag != null:
		var above: float = 0.0
		if _name != null and _name.visible:  # a camera from high up sees little of a height, so the gap has to be bigger
			var camera: Camera3D = get_viewport().get_camera_3d()
			above = 0.34 / maxf(camera.global_basis.y.y, 0.4) if camera != null else 0.34
		_tag.position.y = _tag_height + above + (_name_lift if above > 0.0 else 0.0)


## A small name over the head, under whatever the game shows there. Settings can switch it off.
func _draw_name() -> void:
	var on: bool = Options.show_names and not nameless and _state != State.GHOST
	if on and _name == null:
		_name = Label3D.new()
		_name.font = load("res://assets/fonts/fredoka_bold.tres")
		_name.font_size = 64
		_name.outline_size = 20
		_name.outline_modulate = Brand.OUTLINE
		_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name.no_depth_test = true
		_name.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_visual.add_child(_name)
		_named.append(self)
		tree_exiting.connect(func() -> void: _named.erase(self))
	if _name == null:
		return
	_name.visible = on
	_name.pixel_size = name_size * minf(1.0, 11.0 / maxf(float(_name.text.length()), 1.0))  # a long name is a little smaller
	_name.position.y = _tag_height if _tag != null and not _tag.text.is_empty() else name_height
	_keep_name_readable()
	_name.modulate = Teams.color_of(player_index).lightened(0.25) if Teams.are_on() else body_color.lightened(0.55)
	var text: String = "%s %s" % [Teams.sign_of(player_index) if Teams.are_on() else Marks.of_seat(player_index), Session.seat_name(player_index)]
	if _name.text != text:
		_name.text = text


## From far away a name would be too small to read, on a phone sooner than on a monitor; and two aliens next to each other would
## write over each other. So it grows a little, and whoever comes later in the list writes above the other one.
func _keep_name_readable() -> void:
	var view: Viewport = get_viewport()
	var camera: Camera3D = view.get_camera_3d()
	if camera == null or not _name.visible or camera.is_position_behind(_name.global_position):
		_name_box = Rect2()
		return
	var tall: float = view.get_visible_rect().size.y
	var a_metre: float = tall / (2.0 * camera.global_position.distance_to(_name.global_position) * tan(deg_to_rad(camera.fov) * 0.5))  # in pixels
	var high: float = _name.pixel_size * float(_name.font_size) * a_metre
	var grow: float = clampf((NAME_PIXELS_THUMBS if Touch.on else NAME_PIXELS) / maxf(high, 1.0), 1.0, 1.7)
	_name.pixel_size *= grow
	high *= grow
	var middle: Vector2 = camera.unproject_position(_name.global_position)
	var wide: float = high * 0.56 * float(_name.text.length())
	var all_high: float = high * (1.0 if _tag == null or _tag.text.is_empty() else 2.9)  # with what stands above the name
	var box := Rect2(middle + Vector2(-wide * 0.5, high * 0.5 - all_high), Vector2(wide, all_high))
	var top: float = box.position.y
	for _again: int in 3:  # above one of them there may be the next one
		for other: Alien in _named:  # the ones before me in the list already have their place
			if other == self:
				break
			if is_instance_valid(other) and other._name_box.has_area() and other._name_box.intersects(box):
				box.position.y = minf(box.position.y, other._name_box.position.y - all_high)
	var wish: float = minf((top - box.position.y) / (a_metre * maxf(camera.global_basis.y.y, 0.4)), 2.6)
	_name_lift = lerpf(_name_lift, wish, 1.0 - exp(-12.0 * get_process_delta_time()))
	_name_box = box
	_name.position.y += _name_lift


func _draw_bubble(delta: float) -> void:
	var on: bool = is_blocking()
	if on and _bubble == null:
		var ball := SphereMesh.new()
		ball.radius = 0.92
		ball.height = 1.84
		ball.radial_segments = 28
		ball.rings = 14
		var skin := ShaderMaterial.new()
		skin.shader = load("res://shaders/block_bubble.gdshader")
		skin.set_shader_parameter("main_color", body_color.lightened(0.35))
		_bubble = MeshInstance3D.new()
		_bubble.mesh = ball
		_bubble.material_override = skin
		_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bubble.position.y = 0.62
		_visual.add_child(_bubble)
	if _bubble == null:
		return
	if on and not _bubble.visible:
		Sfx.play("block", -9.0, 1.1)
	_bubble_power = move_toward(_bubble_power, 1.0 if on else 0.0, delta * (14.0 if on else 6.0))
	_bubble.visible = _bubble_power > 0.0
	_bubble.scale = Vector3.ONE * (0.7 + 0.3 * _bubble_power if on else 1.0 + 0.25 * (1.0 - _bubble_power))
	(_bubble.material_override as ShaderMaterial).set_shader_parameter("power", _bubble_power)


## Sounds, dust, chunks and rumble. Driven only by what is seen to change, so a friend's
## machine reacts exactly like the host's.
func _react(delta: float, grounded: bool) -> void:
	var at: Vector3 = _visual.global_position
	var moved: Vector3 = at - _seen_at
	var speed: float = Vector2(moved.x, moved.z).length() / delta if moved.length() < 2.0 else 0.0
	var place: Node = get_parent()
	if _state != _seen_state:
		match _state:
			State.STUNNED:
				var way: Vector3 = Vector3(velocity.x, 0.0, velocity.z).normalized()
				Sfx.play("hit", 0.0 if is_mine() else -4.0)
				if is_mine(): Sfx.play("stun", -11.0)
				Fx.burst(place, at + Vector3(0.0, 0.7, 0.0), body_color.lightened(0.25), 14, 6.0, way)
				Fx.ring(place, at + Vector3(0.0, 0.5, 0.0), Color(1.0, 0.98, 0.9, 0.8), 1.2, 0.22)
				rumble(0.5, 0.8, 0.18)
			State.LUNGING:
				Sfx.play("dive", -6.0)
				Fx.dust(place, at)
				_dash_shown = dash_cooldown
			State.GHOST:
				Sfx.play("pop")
				Fx.burst(place, at, body_color, 26, 8.0)
				Fx.popup(place, at + Vector3(0.0, 1.2, 0.0), "OUT!", body_color.lightened(0.2))
				rumble(0.7, 1.0, 0.35)
				knocked_out.emit(self)
	if _shove_count != _seen_shoves:
		Sfx.play("whoosh", -9.0 if is_mine() else -14.0)
		rumble(0.35, 0.0, 0.07)
	if grounded and not _seen_grounded and _seen_fall < -4.0:
		Fx.dust(place, at, Color(1.0, 0.97, 0.92, 0.4), 6)
		Sfx.play("land", -9.0)
	elif not grounded and _seen_grounded and _state == State.NORMAL and moved.y > 0.01 and not frozen:
		Sfx.play("jump", -10.0 if is_mine() else -16.0)
	_seen_fall = minf(moved.y / delta, _seen_fall) if not grounded else 0.0
	_trail.emitting = grounded and speed > 3.2 and _state != State.GHOST
	_seen_state = _state
	_seen_shoves = _shove_count
	_seen_grounded = grounded
	_seen_at = at


## Shake the controller of whoever plays this alien at this machine.
func rumble(weak: float, strong: float, seconds: float) -> void:
	if is_mine() and Options.rumble > 0.0:
		for device: int in PlayerInput.devices_of(input_player):
			Input.start_joy_vibration(device, weak * Options.rumble, strong * Options.rumble, seconds)
		if Phone.app and Touch.on:
			Input.vibrate_handheld(roundi(seconds * 1000.0), clampf(maxf(weak * 0.6, strong) * Options.rumble, 0.05, 1.0))


## Everything the picture needs, packed into one small number for the network:
## state, on the floor, carrying, and counters that tick up on every shove and grab.
func pack_state() -> int:
	return _state | (int(is_on_ground()) << 2) | (int(carrying) << 3) | (_shove_count << 4) | (_grab_count << 8) | (int(_safe_left > 0.0) << 11) \
			| (int(_windup_left > 0.0) << 12) | (int(_boost_left > 0.0) << 13) | (int(_block_left > 0.0) << 14) | (int(_holder != null) << 15)


func _animate(delta: float, grounded: bool) -> void:
	_look_clock -= delta
	if _look_clock <= 0.0:
		_look_clock = 0.25
		_draw_name()
		_look_at = _nearest_other()
	rig.has_look_target = is_instance_valid(_look_at)
	if _poses:
		rig.has_look_target = true
		rig.look_target = _pose_eye
	elif rig.has_look_target:
		rig.look_target = _look_at.global_position
	if riding:
		# Sitting: no running legs, just the bumps of the road.
		rig.has_look_target = false
		rig.tick(delta, Vector3(0.0, _visual.global_position.y, 0.0), _visual.rotation.y, _state, true, false)
		return
	rig.tick(delta, _visual.global_position, _visual.rotation.y, _state, grounded, carrying)


## Lean into turns, nose along the slope and up when boosting, and springs that give way when we land.
func _animate_ride(delta: float) -> void:
	var turned: float = angle_difference(_ride_yaw, _visual.rotation.y) / delta
	_ride_yaw = _visual.rotation.y
	_ride_lean.wobble(clampf(turned * 0.07, -0.3, 0.3), 2.4, 0.35, delta)
	var at: Vector3 = _visual.global_position
	if _ride_at.is_finite() and at.distance_to(_ride_at) < 1.5:
		var gone: float = Vector2(at.x - _ride_at.x, at.z - _ride_at.z).length() / delta
		var climb: float = lerpf(_ride_climb, (at.y - _ride_at.y) / delta, 1.0 - exp(-30.0 * delta))
		_ride_bob.v -= clampf(climb - _ride_climb, -2.0, 2.0) * 0.28
		_ride_climb = climb
		var slope: float = clampf(atan2(climb, maxf(gone, 2.0)), -0.6, 0.6) + (0.14 if is_boosting() else 0.0)
		_ride_pitch = lerpf(_ride_pitch, slope, 1.0 - exp(-14.0 * delta))
	_ride_at = at
	_ride_bob.x = clampf(_ride_bob.wobble(0.0, 3.2, 0.35, delta), -0.16, 0.2)
	_ride.rotation = Vector3(_ride_pitch, _ride.rotation.y, _ride_lean.x)
	_ride.position.y = maxf(_ride_bob.x * 0.5, -0.04)
	rig.rotation.x = _ride_pitch
	rig.rotation.z = -_ride_lean.x * 0.8
	rig.position = Vector3(0.0, _ride_height * cos(_ride_pitch) + _ride_bob.x, _ride_height * sin(_ride_pitch))


func _nearest_other() -> Alien:
	var best: Alien = null
	var best_distance: float = 7.0
	for node: Node in get_tree().get_nodes_in_group("aliens"):
		var other := node as Alien
		if other == null or other == self:
			continue
		var distance: float = global_position.distance_to(other.global_position)
		if distance < best_distance:
			best_distance = distance
			best = other
	return best
