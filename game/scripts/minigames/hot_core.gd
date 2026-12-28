class_name HotCore
extends Survival
## Hot Core: a ticking toy reactor. Whoever holds it when it blows loses a life. Shove a rival
## to hand it over, or throw it: it bounces round the room and sticks to the first one it
## touches. The holder runs a little faster, and its head swells. A throw bends a little toward the one
## you aimed at, and a dive at the right moment sends it straight back. Eight solid walls, nobody gets out.

const SIDES: int = 8
const FUSE_FIRST: Vector2 = Vector2(9.0, 12.0)
const FUSE_LAST: Vector2 = Vector2(5.0, 7.0)
const REST: float = 1.6  # between two cores, for up to four players
const THROW: float = 12.5
const CORE: float = 0.42
const TOUCH: float = 0.85
const REFLECT: float = 1.35  # a dive this close to the core sends it back
const HOMING_AFTER: float = 1.4  # a core nobody catches goes looking for someone

@export var extra_fuse: float = 3.0  ## seconds added to every countdown
@export_range(0.0, 4.0, 0.05) var homing: float = 1.1  ## how sharply a throw bends toward its target, in radians a second
@export var reflect_speed: float = 15.0  ## how fast it flies back off a dive

var holder: int = -1
var fuse: float = 0.0
var loose: bool = false
var _core_at: Vector3 = Vector3(0.0, 0.7, 0.0)
var _core_speed: Vector3 = Vector3.ZERO
var _loose_for: float = 0.0
var _thrower: int = -1
var _target: Alien
var _backs: int = 0  # how often it was sent back
var _seen_backs: int = 0
var _rest: float = 0.8
var _booms: int = 0
var _seen_booms: int = 0
var _seen_holder: int = -1
var _picture: Node3D
var _paint: StandardMaterial3D
var _tick: float = 0.0


func allows_block() -> bool:
	return false


func title() -> String:
	return "HOT CORE"


func rules() -> String:
	return "Don't be holding it when it blows!\nShove somebody to pass it on, or throw it. Dive just as it reaches you to send it back."


func moves() -> Array:
	return [["move", "Move"], ["shove", "Pass it"], ["grab", "Throw it"], ["lunge", "Send it back"], ["jump", "Jump"]]


func start_lives() -> int:
	return int(by_crowd(3.0, 2.0, 2.0, 2.0))


func hurt_word() -> String:
	return "KABOOM!"


func duration() -> float:
	return by_crowd(100.0, 105.0, 110.0, 135.0)


func mood() -> String:
	return "ring"


func half() -> float:
	return by_crowd(5.2, 5.9, 6.6, 8.5)


func camera_from() -> Vector3:
	return Vector3(0.0, 11.4, 15.4) * by_crowd(0.84, 0.93, 1.0, 1.26)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.3, 0.0)


func spawn_points() -> Array[Vector3]:
	return ring_of_spots(half() * 0.72)


func build_world() -> void:
	RoomKit.corner(self, Look.BEDROOM_FLOOR, RoomKit.WALL_Z, [Color("5b4f8f"), Color("65599a"), Color("ffb98a")], [
			["robot", Vector3(-4.4, 0.0, -10.4), 14.0, 1.4, 0.05], ["gear", Vector3(0.4, 0.0, -9.4), 0.0, 1.3, 0.1],
			["rocket", Vector3(4.6, 0.0, -10.4), -8.0, 1.2, 0.1], ["mushroom_lamp", Vector3(9.6, 0.0, -9.0), 0.0, 1.4, 0.0],
			["toy_box", Vector3(-11.4, 0.0, -6.8), 34.0, 1.2, 0.2], ["tape", Vector3(-10.4, 0.0, 0.8), 0.0, 1.3, 0.2],
			["screwdriver", Vector3(10.6, 0.0, 0.4), 70.0, 1.2, 0.2], ["books", Vector3(11.4, 0.0, -4.4), -26.0, 1.1, 0.2]])
	RoomKit.many_sided(self, SIDES, half(), [Color("6f7fb8"), Color("6675ad"), Color("4d5a90")] as Array[Color], [Color("f2843b"), Color("f2c45b"), Color("e45b4f")] as Array[Color])
	_build_core()


func on_aliens_ready() -> void:
	super()
	for alien: Alien in net_world.alien_list():
		alien.hit_scale = 0.75
		alien.stun_scale = 0.7
		alien.safe_after_hit = 0.25
		alien.hit_landed.connect(_on_hit)
		alien.grab_pressed.connect(_on_throw)


func tick_host(delta: float) -> void:
	super(delta)
	if holder < 0 and not loose:
		_rest -= delta
		if _rest <= 0.0:
			_new_core()
		return
	if holder >= 0 and (alien_of(holder) == null or alien_of(holder).is_ghost()):
		_pass_on()
	fuse -= delta
	if loose:
		_fly(delta)
	var carrier: Alien = alien_of(holder) if holder >= 0 else null
	for alien: Alien in net_world.alien_list():
		alien.carrying = alien == carrier
		alien.speed_scale = 1.14 if alien == carrier else 1.0
	if carrier != null:
		_core_at = carrier.global_position + Vector3(0.0, 2.2, 0.0)
	if fuse <= 0.0:
		_blow(carrier)


## It starts with someone who has the most lives left.
func _new_core() -> void:
	var most: int = 0
	for alien: Alien in alive():
		most = maxi(most, lives[alien.player_index] as int)
	var picks: Array[Alien] = alive().filter(func(alien: Alien) -> bool: return lives[alien.player_index] == most)
	if picks.is_empty():
		return
	_give(picks.pick_random())
	var share: float = clampf(elapsed / 60.0, 0.0, 1.0)
	# With eight there are many more lives to blow through, so every core is quicker.
	fuse = by_crowd(1.0, 1.0, 1.0, 0.55) * randf_range(lerpf(FUSE_FIRST.x, FUSE_LAST.x, share), lerpf(FUSE_FIRST.y, FUSE_LAST.y, share)) + extra_fuse


func _give(alien: Alien) -> void:
	holder = alien.player_index
	loose = false
	_thrower = -1


## Whoever held it has left: the nearest one gets it at once. The fuse burns on.
func _pass_on() -> void:
	var nearest: Alien = null
	for alien: Alien in alive():
		if alien.player_index != holder and (nearest == null or alien.global_position.distance_to(_core_at) < nearest.global_position.distance_to(_core_at)):
			nearest = alien
	if nearest == null:
		holder = -1
	else:
		_give(nearest)


func _on_hit(alien: Alien, victim: Alien) -> void:
	if is_authority() and phase == Phase.PLAYING and holder == alien.player_index and not victim.is_ghost():
		_give(victim)


func _on_throw(alien: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING or holder != alien.player_index:
		return
	loose = true
	holder = -1
	_thrower = alien.player_index
	_loose_for = 0.0
	_core_at = alien.global_position + alien.facing() * 0.7 + Vector3(0.0, 0.75, 0.0)
	_core_speed = alien.facing() * THROW
	_target = _aimed_at(alien.global_position, alien.facing(), alien)


## Whoever stands closest to the line of the throw.
func _aimed_at(from: Vector3, way: Vector3, thrower: Alien) -> Alien:
	var best: Alien = null
	var straightest: float = 0.6  # about fifty degrees to either side
	for alien: Alien in alive():
		var offset: Vector3 = (alien.global_position - from) * Vector3(1.0, 0.0, 1.0)
		if alien != thrower and not Teams.together(alien.player_index, thrower.player_index) and offset.normalized().dot(way) > straightest:
			straightest = offset.normalized().dot(way)
			best = alien
	return best


## The way out through a wall.
static func out_of(side: int) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, TAU * float(side) / float(SIDES))


func _send_back(alien: Alien) -> void:
	var goal: Alien = alien_of(_thrower)
	if goal == null or goal.is_ghost() or goal == alien:
		goal = _aimed_at(alien.global_position, -_core_speed.normalized(), alien)
	var way: Vector3 = -_core_speed.normalized() if goal == null else ((goal.global_position - _core_at) * Vector3(1.0, 0.0, 1.0)).normalized()
	_core_speed = way * reflect_speed
	_target = goal
	_thrower = alien.player_index
	_loose_for = 0.0
	_backs += 1


func _fly(delta: float) -> void:
	_loose_for += delta
	_core_at += _core_speed * delta
	_core_at.y = 0.7
	for side: int in SIDES:
		var out: Vector3 = out_of(side)
		var over: float = _core_at.dot(out) - (half() - CORE)
		if over > 0.0:
			_core_at -= out * over
			if _core_speed.dot(out) > 0.0:
				_core_speed = _core_speed.bounce(out) * 0.92
				_target = null
	if _target != null and is_instance_valid(_target) and not _target.is_ghost():
		var there: Vector3 = (_target.global_position - _core_at) * Vector3(1.0, 0.0, 1.0)
		if _core_speed.dot(there) > 0.0:  # past it is past it
			var off: float = _core_speed.signed_angle_to(there, Vector3.UP)
			_core_speed = _core_speed.rotated(Vector3.UP, clampf(off, -homing * delta, homing * delta))
	_core_speed *= exp(-0.45 * delta)
	var nearest: Alien = null
	var nearest_away: float = INF
	for alien: Alien in alive():
		var away: float = ((alien.global_position - _core_at) * Vector3(1.0, 0.0, 1.0)).length()
		if alien.player_index == _thrower and _loose_for < 0.45 or Teams.together(alien.player_index, _thrower):
			continue
		if away < nearest_away:
			nearest_away = away
			nearest = alien
	if nearest == null:
		return
	if nearest_away < REFLECT and nearest.is_dodging() and nearest.player_index != _thrower:
		_send_back(nearest)
	elif nearest_away < TOUCH and not nearest.is_dodging() and nearest.global_position.y < 0.9:
		_give(nearest)
	elif _loose_for > HOMING_AFTER:
		var way: Vector3 = ((nearest.global_position - _core_at) * Vector3(1.0, 0.0, 1.0)).normalized()
		_core_speed = _core_speed.lerp(way * 8.0, 1.0 - exp(-4.0 * delta))


## Whoever holds it, or stands nearest when it is loose.
func _blow(carrier: Alien) -> void:
	var victim: Alien = carrier
	if victim == null:
		var best: float = INF
		for alien: Alien in alive():
			var away: float = alien.global_position.distance_to(_core_at)
			if away < best:
				best = away
				victim = alien
	holder = -1
	loose = false
	_rest = REST * by_crowd(1.0, 1.0, 1.0, 0.65)
	_booms += 1
	for alien: Alien in alive():
		alien.carrying = false
		alien.speed_scale = 1.0
		var offset: Vector3 = (alien.global_position - _core_at) * Vector3(1.0, 0.0, 1.0)
		if alien != victim and offset.length() < 2.6:
			alien.receive_shove(offset.normalized() * 7.0)
	if victim != null:
		_safe[victim.player_index] = 0.0
		hurt(victim, -victim.facing() * 9.0, 1.0)


func collect_state() -> Dictionary:
	var state: Dictionary = super()
	state.merge({"h": holder, "f": fuse, "o": loose, "c": _core_at, "b": _booms, "r": _backs})
	return state


func apply_state(game_state: Dictionary) -> void:
	super(game_state)
	holder = game_state.get("h", holder) as int
	fuse = game_state.get("f", fuse) as float
	loose = game_state.get("o", loose) as bool
	_core_at = game_state.get("c", _core_at) as Vector3
	_booms = game_state.get("b", _booms) as int
	_backs = game_state.get("r", _backs) as int


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	if alien.is_ghost():
		return
	bot.effort = bot.by_level(0.72, 0.88, 1.0)
	var at: Vector3 = alien.global_position
	if holder == alien.player_index:
		_bot_pass(bot, alien)
		return
	var danger: Vector3 = _core_at if holder >= 0 or loose else Vector3.ZERO
	var away: Vector3 = (at - danger) * Vector3(1.0, 0.0, 1.0)
	if holder < 0 and not loose:
		bot.steer_to(spawn_points()[slot_of(alien.player_index)], 0.8)
		return
	if away.length() < bot.by_level(1.3, 1.7, 1.9) and randf() < bot.by_level(0.008, 0.03, 0.07):
		bot.press("lunge", 1.0)
	if loose and away.length() < bot.by_level(2.6, 2.4, 2.2) and _core_speed.dot(away) > 4.0 * away.length() and randf() < bot.by_level(0.02, 0.10, 0.22):
		bot.press("lunge", 0.8)
	# Run from it, but not into a corner.
	var flee: Vector3 = away.normalized() * clampf((bot.by_level(3.0, 4.5, 6.0) - away.length()) / 2.0, 0.0, 1.0)
	var wall: float = half() - 1.3
	for side: int in SIDES:
		var over: float = at.dot(out_of(side)) - wall
		if over > 0.0:
			flee -= out_of(side) * over * 1.6
	flee += Vector3(-away.z, 0.0, away.x).normalized() * 0.35 * (1.0 if slot_of(alien.player_index) % 2 == 0 else -1.0)
	bot.steer(Vector2(flee.x, flee.z))


func _bot_pass(bot: Bot, alien: Alien) -> void:
	var goal: Alien = null
	var best: float = INF
	for other: Alien in alive():
		var away: float = other.global_position.distance_to(alien.global_position)
		if other != alien and away < best and not Teams.together(alien.player_index, other.player_index):
			best = away
			goal = other
	if goal == null:
		return
	var offset: Vector3 = (goal.global_position + goal.velocity * 0.12 - alien.global_position) * Vector3(1.0, 0.0, 1.0)
	bot.steer(Vector2(offset.x, offset.z).normalized())
	var aim: float = alien.facing().dot(offset.normalized())
	if best < 1.6 and aim > 0.5:
		bot.press("shove", bot.by_level(0.9, 0.5, 0.35))
	elif aim > bot.by_level(0.9, 0.95, 0.97) and best < 5.0 and fuse < bot.by_level(1.0, 2.2, 3.0) and best > 1.8:
		bot.press("grab", 1.2)


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	super(delta)
	var live: bool = (holder >= 0 or loose) and phase == Phase.PLAYING
	_picture.visible = live
	var carrier: Alien = alien_of(holder) if holder >= 0 else null
	var goal: Vector3 = carrier.picture_position() + Vector3(0.0, 2.45, 0.0) if carrier != null else _core_at
	_picture.position = _picture.position.lerp(goal, 1.0 - exp(-32.0 * delta))
	_picture.rotation += Vector3(3.0, 4.0, 0.0) * delta * (4.0 if loose else 1.0)
	# The ticking gets faster, but nobody sees the exact second.
	var hurry: float = clampf(1.0 - fuse / 9.0, 0.0, 1.0)
	_tick += delta * lerpf(1.6, 9.0, hurry * hurry)
	if live and _tick > 1.0:
		_tick = 0.0
		Sfx.play("tick", -7.0, 1.0 + hurry * 0.7)
	var pulse: float = 1.0 - minf(_tick * 2.0, 1.0)
	_paint.emission_energy_multiplier = 0.8 + 3.2 * pulse
	_picture.scale = Vector3.ONE * (1.0 + 0.28 * pulse + 0.35 * hurry)
	for alien: Alien in net_world.alien_list():
		var swell: float = 1.0 + (0.16 + 0.14 * hurry) * float(alien == carrier)
		alien.rig.scale = alien.rig.scale.lerp(Vector3.ONE * swell, 1.0 - exp(-9.0 * delta))
	if holder != _seen_holder:
		if carrier != null:
			Fx.ring(self, carrier.picture_position(), Color("ff9a3a"), 1.6, 0.35)
			Sfx.play("steal", -4.0, 1.2)
			carrier.rumble(0.6, 0.3, 0.2)
			if carrier.is_mine() and not Session.is_bot(carrier.player_index):
				Fx.popup(self, carrier.picture_position() + Vector3(0.0, 2.4, 0.0), "YOU HAVE IT!", Color("ffb04a"), 80)
		_seen_holder = holder
	if _backs != _seen_backs:
		_seen_backs = _backs
		Fx.ring(self, _core_at, Color("8fe8ff"), 2.2, 0.35)
		Fx.popup(self, _core_at + Vector3(0.0, 1.2, 0.0), "SENT BACK!", Color("8fe8ff"), 90)
		Sfx.play("bump", 0.0, 1.5)
		add_shake(0.3)
	if _booms != _seen_booms:
		_seen_booms = _booms
		Fx.burst(self, _core_at, Color("ff8a2a"), 50, 13.0)
		Fx.burst(self, _core_at, Brand.TITLE, 30, 9.0)
		Fx.ring(self, Vector3(_core_at.x, 0.1, _core_at.z), Color("ffb04a"), 3.4, 0.5)
		Sfx.play("smash", 1.0, 0.55)
		add_shake(0.9)


func _build_core() -> void:
	_picture = Node3D.new()
	_picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_picture.visible = false
	add_child(_picture)
	var ball := SphereMesh.new()
	ball.radius = CORE
	ball.height = CORE * 2.0
	_paint = Look.glow_material(Color("ff6a2a"), 1.0)
	var node := MeshInstance3D.new()
	node.mesh = ball
	node.material_override = _paint
	_picture.add_child(node)
	for axis: int in 3:  # a little metal cage round it
		var hoop := TorusMesh.new()
		hoop.inner_radius = CORE * 1.02
		hoop.outer_radius = CORE * 1.22
		hoop.rings = 28
		hoop.ring_segments = 8
		var bar := MeshInstance3D.new()
		bar.mesh = hoop
		bar.material_override = Look.toy_material(Color("4b4a66"), 0.35)
		bar.rotation = [Vector3.ZERO, Vector3(PI / 2.0, 0.0, 0.0), Vector3(0.0, 0.0, PI / 2.0)][axis]
		_picture.add_child(bar)
