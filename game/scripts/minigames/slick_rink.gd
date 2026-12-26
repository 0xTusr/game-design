class_name SlickRink
extends Rounds
## Slick Rink Brawl. A slippery ice island that slowly shrinks and tips toward whoever
## stands on it (crowd one side and everybody slides that way), with snowballs rolling across it. Shove rivals off. Last one standing wins the round.
## Snowballs drop in, roll, burst on whoever they hit, and can be shoved back.
## Two rounds for everybody, then the best half meets on a smaller island (scripts/rounds.gd).

const ICE_FRICTION_SCALE: float = 0.36
const ICE_ACCEL_SCALE: float = 0.4
const TILT_START: float = 4.0
const TILT_RAMP: float = 16.0
const TILT_MOST: float = 0.13  # radians, about 7.5 degrees
const TILT_FOLLOW: float = 1.1  # how fast it answers, per second
const TILT_SLIDE: float = 26.0  # sliding speed per radian: about 3.4 m/s at the most
const BOULDER_RADIUS: float = 0.8
const BOULDER_FIRST: float = 6.0
const BOULDER_SLOWEST_GAP: float = 4.5
const BOULDER_FASTEST_GAP: float = 2.2
const BOULDER_SPEED: float = 6.0
const BOULDER_PUSH: float = 6.5
## Camera distance on the smallest ice, as a share of the distance at the start.
const CLOSEST_VIEW: float = 0.78
const BOULDER_GRAVITY: float = 24.0
const BOULDER_DROP_HEIGHT: float = 7.0
const BOULDER_HIT_SPEED: float = 11.0
## A shove reaches a snowball from a little further than a rival; it is big.
const BOULDER_SHOVE_RANGE: float = 2.6
const RUG_DEPTH: float = -7.5

@export_group("Snowballs")
## Times as many snowballs as in version 0.6.
@export_range(0.5, 6.0, 0.1) var snowball_rate: float = 2.0
@export_group("Island")
## Times as fast as in version 0.6: how quickly it may get steep, how quickly it answers, and how fast it sways round.
@export_range(0.5, 6.0, 0.1) var tilt_rate: float = 2.0
## How steep it gets at the most, compared with version 0.6. Much more, and nobody can run uphill any more.
@export_range(0.5, 2.0, 0.05) var tilt_steepness: float = 1.1
## Size of the island in the final, compared with the rounds before.
@export_range(0.4, 1.0, 0.05) var final_island: float = 0.7
@export_group("")


class Boulder extends RefCounted:
	var position: Vector3 = Vector3.ZERO
	var direction: Vector3 = Vector3.FORWARD
	var id: int = 0
	var speed: float = BOULDER_SPEED
	var fall: float = 0.0
	var sender: int = -1  # seat that flung or hit it last: it cannot hit them for a moment
	var safe_for: float = 0.0


var radius: float = 9.0
var _glide := Spring.new(1.0)
var start_radius: float = 9.0
var end_radius: float = 5.0

var _boulder_clock: float = 0.0
var _boulders: Array[Boulder] = []
## Which way is down, and how steep (length in radians): x and z of the world.
var tilt: Vector2 = Vector2.ZERO
var _shown_tilt: Vector2 = Vector2.ZERO
var _island: AnimatableBody3D
var _creaked: bool = false

var _island_shape: CylinderShape3D
var _ice_mesh: CylinderMesh
var _ice_material: ShaderMaterial
var _rim_mesh: CylinderMesh
## id -> the snowball you see. Every machine draws its own from the positions.
var _boulder_nodes: Dictionary[int, MeshInstance3D] = {}
var _boulder_places: Dictionary[int, Vector3] = {}
var _next_boulder: int = 0


func allows_catch() -> bool:
	return true


func title() -> String:
	return "SLICK RINK BRAWL"


func rules() -> String:
	return "Shove everybody off the ice!\nIt tips toward whoever stands on it. After two rounds the best meet on a smaller island."


func spawn_points() -> Array[Vector3]:
	_measure()
	return ring_of_spots(start_ring())


func start_ring() -> float:
	return start_radius * 0.58


func _measure() -> void:
	var size: float = final_island if is_final() else 1.0
	start_radius = by_crowd(6.6, 7.8, 9.0, 11.6) * size
	end_radius = by_crowd(3.9, 4.5, 5.0, 6.4) * lerpf(size, 1.0, 0.4)


func begin_round() -> void:
	_measure()
	_boulders.clear()
	_boulder_clock = 0.0
	tilt = Vector2.ZERO
	_place_island(tilt)
	_set_radius(start_radius)


func mood() -> String:
	return "ice"


## The island is wider than the other arenas, so the camera stands further back.
func camera_from() -> Vector3:
	return Vector3(0.0, 13.3, 20.0) * by_crowd(0.83, 0.91, 1.0, 1.24)


## A little toward us, so the front edge of the ice stays clear of the controls bar.
func camera_target() -> Vector3:
	return Vector3(0.0, 0.2, 1.2)


func controls() -> Array:
	var mine: Alien = my_alien()
	if mine != null and mine.is_ghost():
		return [["move", "Fly"]]
	return [["move", "Move"], ["shove", "Shove"], ["lunge", "Dive"], ["jump", "Jump"]]


func build_world() -> void:
	_build_island()
	_build_scenery()
	_set_radius(start_radius)


func on_aliens_ready() -> void:
	super()
	for alien: Alien in net_world.alien_list():
		alien.respawn_on_fall = false
		alien.friction_scale = ICE_FRICTION_SCALE
		alien.accel_scale = ICE_ACCEL_SCALE
		alien.fell_off.connect(handle_fall)
		alien.swung.connect(_on_swung)
		alien.set_trail(Color(0.86, 0.95, 1.0, 0.75))
		alien.knocked_out.connect(func(_who: Alien) -> void: add_shake(0.7))


func tick_round(delta: float) -> void:
	_set_radius(lerpf(start_radius, end_radius, clampf(round_time / round_length(), 0.0, 1.0)))
	_update_tilt(delta)
	_update_boulders(delta)


func collect_state() -> Dictionary:
	var ids := PackedInt32Array()
	var places := PackedVector3Array()
	for boulder: Boulder in _boulders:
		ids.append(boulder.id)
		places.append(boulder.position)
	var state: Dictionary = super()
	state.merge({"r": radius, "t": tilt, "i": ids, "b": places})
	return state


func apply_state(game_state: Dictionary) -> void:
	super(game_state)
	_measure()
	_set_radius(game_state.get("r", radius) as float)
	tilt = game_state.get("t", tilt)
	var ids: PackedInt32Array = game_state.get("i", PackedInt32Array())
	var places: PackedVector3Array = game_state.get("b", PackedVector3Array())
	_boulder_places.clear()
	for index: int in mini(ids.size(), places.size()):
		_boulder_places[ids[index]] = places[index]


## Draw the snowballs: roll by the distance covered, thud on landing, burst when they vanish.
func _process(delta: float) -> void:
	# Move in as the ice shrinks, so the aliens grow on screen toward the end.
	var near: float = lerpf(CLOSEST_VIEW, 1.0, clampf((radius - end_radius) / (by_crowd(6.6, 7.8, 9.0, 11.6) - end_radius), 0.0, 1.0))
	_camera_home = camera_from() * _glide.smooth(near, 0.2, delta)
	_show_tilt(delta)
	if is_authority():
		_boulder_places.clear()
		for boulder: Boulder in _boulders:
			_boulder_places[boulder.id] = boulder.position
	for id: int in _boulder_places:
		var goal: Vector3 = _boulder_places[id]
		if not _boulder_nodes.has(id):
			_boulder_nodes[id] = _make_boulder_node()
			_boulder_nodes[id].position = goal
		var node: MeshInstance3D = _boulder_nodes[id]
		var before: Vector3 = node.position
		node.position = before.lerp(goal, 1.0 - exp(-25.0 * delta))
		var step: Vector3 = node.position - before
		var flat := Vector3(step.x, 0.0, step.z)
		if flat.length() > 0.0001:
			node.rotate(Vector3.UP.cross(flat).normalized(), flat.length() / BOULDER_RADIUS)
		var falling: float = step.y / delta
		if (node.get_meta("fall", 0.0) as float) < -5.0 and falling > -2.0 and node.position.y > 0.0:
			Sfx.play("land", 0.0, 0.7)
			Fx.dust(self, node.position - Vector3(0.0, 0.7, 0.0), Color(0.95, 0.98, 1.0, 0.8), 12)
			add_shake(0.25)
		node.set_meta("fall", falling)
	for id: int in _boulder_nodes.keys():
		if not _boulder_places.has(id):
			var gone: MeshInstance3D = _boulder_nodes[id]
			if gone.position.y > -2.0:
				Sfx.play("smash", -2.0)
				Fx.burst(self, gone.position, Color(0.95, 0.98, 1.0), 30, 7.0)
			gone.queue_free()
			_boulder_nodes.erase(id)


## Computer player. On ice you cannot just "walk to a spot", so it steers by wishing for a
## velocity and pushing toward it: stay away from the edge, dodge snowballs, then hunt the
## nearest rival from the centre side so a shove sends them outward.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING or rest != Rest.NONE:
		return
	bot.effort = 1.0
	var me := Vector3(alien.global_position.x, 0.0, alien.global_position.z)
	if alien.is_ghost():
		return
	var velocity := Vector3(alien.velocity.x, 0.0, alien.velocity.z)
	# Easy ones look less far ahead, so they slide off more often.
	var ahead: Vector3 = me + velocity * bot.by_level(0.22, 0.6, 0.75) + alien.drift * 0.4
	# 1. Do not slide off the edge.
	if me.length() > radius - bot.by_level(0.9, 1.5, 1.7) or ahead.length() > radius - 1.0:
		_bot_wish(bot, -me.normalized() * 3.0, velocity)
		return
	# 2. Get out of the way of a rolling snowball.
	for boulder: Boulder in _boulders:
		var rel: Vector3 = boulder.position - me
		rel.y = 0.0
		if rel.length() < 2.2 and alien.facing().dot(rel.normalized()) > 0.6:
			bot.press("shove", 0.8)  # hit it back
		if rel.length() > bot.by_level(2.2, 4.5, 5.5) or boulder.direction.dot(-rel.normalized()) < 0.4:
			continue
		var lateral: Vector3 = rel - boulder.direction * rel.dot(boulder.direction)
		if lateral.length() < BOULDER_RADIUS + 1.2:
			var sidestep: Vector3 = -lateral.normalized() if lateral.length() > 0.05 else boulder.direction.cross(Vector3.UP)
			_bot_wish(bot, sidestep * 5.0, velocity)
			return
	# 3. Hunt the nearest rival.
	var target: Alien = _nearest_rival(alien, me)
	if target == null:
		_bot_wish(bot, -me * 0.5, velocity)
		return
	var rival := Vector3(target.global_position.x, 0.0, target.global_position.z)
	var to_rival: Vector3 = rival - me
	var distance: float = to_rival.length()
	var aim: Vector3 = rival
	if distance > 2.5 and rival.length() > 1.0:
		aim = rival - rival.normalized() * 1.1
	var toward: Vector3 = (aim - me)
	var speed: float = clampf(toward.length() * 1.7, 0.0, bot.by_level(3.0, 3.7, 4.0))
	_bot_wish(bot, toward.normalized() * speed, velocity)
	if distance < 1.6 and alien.facing().dot(to_rival.normalized()) > 0.5 and rival.length() > 0.5:
		bot.press("shove", 1.0)


## Push toward a wished-for velocity (what an alien on ice has to do to steer at all).
func _bot_wish(bot: Bot, wanted: Vector3, current: Vector3) -> void:
	var change: Vector3 = wanted - current
	bot.steer(Vector2(change.x, change.z) / 3.0)


func _nearest_rival(alien: Alien, me: Vector3) -> Alien:
	var best: Alien = null
	var best_distance: float = INF
	for other: Alien in net_world.alien_list():
		if other == alien or other.is_ghost() or Teams.together(alien.player_index, other.player_index):
			continue
		var offset: Vector3 = other.global_position - me
		offset.y = 0.0
		if offset.length() < best_distance:
			best_distance = offset.length()
			best = other
	return best


## An alien dropped off the island: it is out, and becomes a ghost.
func handle_fall(alien: Alien) -> void:
	if not is_authority():
		return
	var flat := Vector2(alien.global_position.x, alien.global_position.z).limit_length(8.0)
	alien.global_position = Vector3(flat.x, 0.0, flat.y)
	knock_out(alien)


## The island is a seesaw in every direction: it leans toward the average of everyone on it.
func _update_tilt(delta: float) -> void:
	var lean := Vector2.ZERO
	var count: int = 0
	for alien: Alien in net_world.alien_list():
		if not alien.is_ghost():
			lean += Vector2(alien.global_position.x, alien.global_position.z)
			count += 1
	if count > 0:
		lean = (lean / float(count) / radius * 2.2).limit_length(1.0)
	# A slow sway of its own, so it is never quite level.
	lean = (lean + Vector2(cos(round_time * 0.5 * tilt_rate), sin(round_time * 0.37 * tilt_rate)) * 0.25).limit_length(1.0)
	var most: float = TILT_MOST * tilt_steepness * clampf((round_time * tilt_rate - TILT_START) / TILT_RAMP, 0.0, 1.0)
	tilt = tilt.lerp(lean * most, 1.0 - exp(-TILT_FOLLOW * tilt_rate * delta))
	_place_island(tilt)
	for alien: Alien in net_world.alien_list():
		alien.drift = Vector3.ZERO if alien.is_ghost() else Vector3(tilt.x, 0.0, tilt.y) * TILT_SLIDE


## Height of the ice at a spot (the middle always stays at 0).
func height_at(at: Vector3) -> float:
	return -(at.x * tilt.x + at.z * tilt.y)


func _place_island(lean: Vector2) -> void:
	var up := Vector3(tan(lean.x), 1.0, tan(lean.y)).normalized()
	var turn := Basis(Quaternion(Vector3.UP, up))
	_island.transform = Transform3D(turn, turn * Vector3(0.0, -0.5, 0.0))


## Friends' screens tip their own island; everybody hears it creak when it gets steep.
func _show_tilt(delta: float) -> void:
	if not is_authority():
		_shown_tilt = _shown_tilt.lerp(tilt, 1.0 - exp(-15.0 * delta))
		_place_island(_shown_tilt)
	var steep: bool = tilt.length() > TILT_MOST * 0.72
	if steep and not _creaked:
		Sfx.play("land", -4.0, 0.45)
		add_shake(0.3)
		var way: Vector2 = tilt.normalized() * radius * 0.92
		Fx.dust(self, Vector3(way.x, height_at(Vector3(way.x, 0.0, way.y)), way.y), Color(0.9, 0.97, 1.0, 0.9), 14)
	_creaked = steep or (_creaked and tilt.length() > TILT_MOST * 0.5)


func _update_boulders(delta: float) -> void:
	_boulder_clock -= delta
	if _boulder_clock <= 0.0 and round_time * snowball_rate >= BOULDER_FIRST:
		_boulder_clock = by_crowd(1.5, 1.2, 1.0, 0.65) * lerpf(BOULDER_SLOWEST_GAP, BOULDER_FASTEST_GAP, clampf(round_time / round_length(), 0.0, 1.0)) / snowball_rate
		var angle: float = randf() * TAU
		var start := Vector3(cos(angle), 0.0, sin(angle)) * radius * 0.8
		var aim := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * radius * 0.4
		_spawn_boulder(start + Vector3(0.0, BOULDER_DROP_HEIGHT, 0.0), aim - start)
	for boulder: Boulder in _boulders.duplicate():
		_move_boulder(boulder, delta)
		if boulder.position.y < RUG_DEPTH or _boulder_hit_someone(boulder):
			_boulders.erase(boulder)


## Falls, bounces a little, rolls on, and drops off the edge like anything else.
func _move_boulder(boulder: Boulder, delta: float) -> void:
	boulder.safe_for = maxf(boulder.safe_for - delta, 0.0)
	boulder.fall -= BOULDER_GRAVITY * delta
	var ice_y: float = height_at(boulder.position)
	var in_air: bool = boulder.position.y > ice_y + BOULDER_RADIUS + 0.4
	# While dropping in it hardly drifts, so the shadow shows where it will land.
	boulder.position += boulder.direction * boulder.speed * (0.15 if in_air and boulder.speed <= BOULDER_SPEED else 1.0) * delta
	boulder.position.y += boulder.fall * delta
	boulder.speed = move_toward(boulder.speed, BOULDER_SPEED + round_time * 0.06, 4.0 * delta)
	if not in_air and boulder.speed <= BOULDER_SPEED + 3.0:  # it rolls downhill, too
		boulder.direction = (boulder.direction + Vector3(tilt.x, 0.0, tilt.y) * 9.0 * delta).normalized()
	var on_ice: bool = Vector2(boulder.position.x, boulder.position.z).length() < radius + 0.2
	if on_ice and boulder.position.y < ice_y + BOULDER_RADIUS and boulder.position.y > ice_y - 0.5:
		boulder.position.y = ice_y + BOULDER_RADIUS
		boulder.fall = -boulder.fall * 0.3 if boulder.fall < -4.0 else 0.0


func _boulder_hit_someone(boulder: Boulder) -> bool:
	for alien: Alien in net_world.alien_list():
		if alien.is_ghost() or (alien.player_index == boulder.sender and boulder.safe_for > 0.0):
			continue
		var offset: Vector3 = alien.global_position + Vector3(0.0, 0.6, 0.0) - boulder.position
		if offset.length() < BOULDER_RADIUS + 0.5:
			var flat := Vector3(offset.x, 0.0, offset.z).normalized()
			var push: Vector3 = (boulder.direction + flat * 0.6).normalized() * BOULDER_PUSH * clampf(boulder.speed / BOULDER_SPEED, 1.0, 1.25)
			if boulder.sender >= 0:  # somebody sent it: that is a player's hit
				alien.receive_shove.call_deferred(push)
			else:
				alien.hit_by_world.call_deferred(push)
			return true
	return false


## Shove a snowball: it shoots off where you face, faster than it came.
func _on_swung(alien: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING or rest != Rest.NONE:
		return
	for boulder: Boulder in _boulders:
		var offset: Vector3 = boulder.position - alien.global_position
		offset.y = 0.0
		if offset.length() < BOULDER_SHOVE_RANGE and boulder.position.y < 2.5 and offset.normalized().dot(alien.facing()) > 0.0:
			boulder.direction = alien.facing()
			boulder.speed = BOULDER_HIT_SPEED
			boulder.fall = 2.5
			boulder.sender = alien.player_index
			boulder.safe_for = 0.8


func _spawn_boulder(from: Vector3, toward: Vector3) -> Boulder:
	var boulder := Boulder.new()
	_next_boulder += 1
	boulder.id = _next_boulder
	boulder.direction = Vector3(toward.x, 0.0, toward.z).normalized()
	boulder.position = from
	_boulders.append(boulder)
	return boulder


func _make_boulder_node() -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = BOULDER_RADIUS
	mesh.height = BOULDER_RADIUS * 2.0
	mesh.material = Look.toy_material(Color(0.93, 0.97, 1.0), 0.35)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved every drawn frame
	add_child(node)
	return node


func _set_radius(value: float) -> void:
	radius = value
	_island_shape.radius = value
	_ice_mesh.top_radius = value
	_ice_mesh.bottom_radius = value
	_rim_mesh.top_radius = value + 0.2
	_rim_mesh.bottom_radius = value + 0.2
	_ice_material.set_shader_parameter("radius", value)


func _build_island() -> void:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	_island = body
	body.position = Vector3(0.0, -0.5, 0.0)
	_island_shape = CylinderShape3D.new()
	_island_shape.height = 1.0
	var shape := CollisionShape3D.new()
	shape.shape = _island_shape
	body.add_child(shape)
	_ice_mesh = CylinderMesh.new()
	_ice_mesh.height = 1.0
	_ice_mesh.radial_segments = 64
	_ice_material = ShaderMaterial.new()
	_ice_material.shader = preload("res://shaders/ice.gdshader")
	_ice_mesh.material = _ice_material
	var ice := MeshInstance3D.new()
	ice.mesh = _ice_mesh
	body.add_child(ice)
	_rim_mesh = CylinderMesh.new()
	_rim_mesh.height = 0.5
	_rim_mesh.radial_segments = 64
	_rim_mesh.material = Look.toy_material(Color("e2574c"), 0.5)
	var rim := MeshInstance3D.new()
	rim.mesh = _rim_mesh
	rim.position = Vector3(0.0, -0.45, 0.0)
	body.add_child(rim)
	add_child(body)


## The moonlit room far below, which the aliens fall into.
func _build_scenery() -> void:
	RoomKit.ice_night(self, RUG_DEPTH)
