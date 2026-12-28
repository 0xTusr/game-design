class_name BrickBreach
extends Minigame
## Brick Breach: everybody guards a wall of toy bricks. A bouncing ball that reaches your side
## breaks one. Block it with your body, or shove it: it shoots off the way you look, in your
## colour. A ball in your colour never breaks your own wall. No bricks left and your side becomes a plain wall. Last wall standing wins.
## Up to four players stand in a square. From five on the room has one side for each of them.

const GAME_SECONDS: float = 80.0
const DEPTH: float = 0.7  # how thick a row of bricks is
const BALL: float = 0.42
const SLOW: float = 5.4
const FAST: float = 9.0
const SMASH: float = 12.5
const SMASH_REACH: float = 1.9
## [seconds, balls on the floor]
const BALL_AT: Array = [[0.0, 1], [10.0, 2], [28.0, 3], [48.0, 4]]


class Ball extends RefCounted:
	var at: Vector3 = Vector3.ZERO
	var speed: Vector3 = Vector3.ZERO
	var owner: int = -1
	var quiet: float = 0.0
	var picture: MeshInstance3D
	var paint: StandardMaterial3D
	var shape: Label3D


@export var own_ball_is_safe: bool = true  ## a ball you touched last bounces off your own bricks

## seat -> which side it guards: 0 is the one near the camera, then to the right and round
var side_of: Dictionary = {}
var bricks: Dictionary = {}  # seat -> one byte per brick, 1 = still there
var _balls: Array[Ball] = []
var _elapsed: float = 0.0
var _out_at: Dictionary = {}
var _nodes: Dictionary = {}  # seat -> Array of pictures
var _shown: Dictionary = {}
var _hits: int = 0
var _seen_hits: int = 0
var _soft: int = 0  # own ball against own wall
var _soft_at: Vector3 = Vector3.ZERO
var _seen_soft: int = 0


func allows_catch() -> bool:
	return true


func title() -> String:
	return "BRICK BREACH"


func rules() -> String:
	return "Guard your own wall of bricks!\nBlock the ball, or shove it at another wall.\nA ball that you or your team touched last cannot break it."


func controls() -> Array:
	var mine: Alien = my_alien()
	if mine != null and mine.is_ghost():
		return [["move", "Fly"]]
	return [["move", "Move"], ["shove", "Hit the ball"], ["lunge", "Dive"], ["jump", "Jump"]]


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "bench"


func camera_from() -> Vector3:
	return Vector3(0.0, 14.0, 14.2) * by_crowd(1.0, 1.0, 1.0, 1.24)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.0, by_crowd(0.2, 0.2, 0.2, 1.2))


## From the middle of the floor to a wall.
func half() -> float:
	return by_crowd(6.2, 6.2, 6.2, 7.8)


func side_count() -> int:
	return maxi(crowd, 4)


## How long one wall is.
func side_length() -> float:
	return 2.0 * half() * tan(PI / float(side_count()))


## How many bricks each wall has. Fewer players, longer walls to hold.
func brick_count() -> int:
	return [9, 8, 7, 7, 6, 6, 5][crowd - 2]


func _sides() -> Array[int]:
	if crowd == 2:
		return [3, 1]
	if crowd == 3:
		return [3, 1, 2]
	var sides: Array[int] = []
	sides.assign(range(crowd))
	return sides


## The way out through a side.
func out_of(side: int) -> Vector3:
	return Vector3.BACK.rotated(Vector3.UP, TAU * float(side) / float(side_count()))


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for side: int in _sides():
		spots.append(out_of(side) * (half() - 1.9) + Vector3(0.0, 0.1, 0.0))
	return spots


func build_world() -> void:
	RoomKit.corner(self, Look.BEDROOM_FLOOR, RoomKit.WALL_Z, [Color("8fa0b8"), Color("9aabc2"), Color("5a6a86")], [
			["block_star", Vector3(-5.0, 0.0, -10.4), 14.0, 1.6, 0.1], ["block_moon", Vector3(-1.4, 0.0, -10.8), -10.0, 1.6, 0.1],
			["block_plus", Vector3(2.4, 0.0, -10.4), 8.0, 1.6, 0.1], ["robot", Vector3(6.8, 0.0, -10.4), -14.0, 1.3, 0.1],
			["mushroom_lamp", Vector3(11.0, 0.0, -8.6), 0.0, 1.4, 0.0], ["toy_box", Vector3(-11.6, 0.0, -6.6), 34.0, 1.2, 0.2],
			["ball", Vector3(-11.0, 0.0, 1.6), 0.0, 1.2, 0.2], ["rings", Vector3(11.2, 0.0, 0.6), 0.0, 1.1, 0.2]])
	_build_floor()
	for side: int in side_count():  # invisible walls keep everybody in; the bricks are only a picture
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(side_length() + 2.0, 3.0, 0.5)
		shape.shape = box
		body.add_child(shape)
		body.position = out_of(side) * (half() + 0.05) + Vector3(0.0, 1.5, 0.0)
		body.rotation.y = _turn(side)
		add_child(body)
		# A post in every corner.
		var corner: Vector3 = out_of(side).rotated(Vector3.UP, PI / float(side_count())) * (half() + 0.35) / cos(PI / float(side_count()))
		_box(self, Vector3(0.95, 1.5, 0.95), corner + Vector3(0.0, 0.5, 0.0), Color("d8b98a"))


func on_aliens_ready() -> void:
	var free: Array[int] = []
	free.assign(range(side_count()))
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		side_of[seat] = _sides()[slot_of(seat) % crowd]
		free.erase(side_of[seat])
		var row := PackedByteArray()
		row.resize(brick_count())
		row.fill(1)
		bricks[seat] = row
		_shown[seat] = row.duplicate()
		_nodes[seat] = _build_bricks(side_of[seat] as int, seat_color(seat), brick_count())
		_name_wall(seat)
		alien.hit_scale = 0.7
		alien.stun_scale = 0.8
		alien.safe_after_hit = 0.8
		alien.swung.connect(_on_swing)
		alien.set_facing(-out_of(side_of[seat] as int))
	for side: int in free:
		_plain_wall(side)


## The owner's shape, standing over the middle of their wall.
func _name_wall(seat: int) -> void:
	var made: Label3D = add_shape(self, seat, 0.8, seat_color(seat).lightened(0.25))
	made.rotation = Vector3.ZERO
	made.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	made.outline_size = 34
	made.outline_modulate = Brand.OUTLINE
	made.position = out_of(side_of[seat] as int) * (half() + 0.3) + Vector3(0.0, 1.6, 0.0)


func _plain_wall(side: int) -> void:
	var holder := Node3D.new()
	holder.position = out_of(side) * (half() + 0.3)
	holder.rotation.y = _turn(side)
	add_child(holder)
	_box(holder, Vector3(side_length() - 0.3, 0.8, DEPTH * 0.7), Vector3(0.0, 0.4, 0.0), Color("d8b98a"))


## Turns something that lies along x so that it lies along this side.
func _turn(side: int) -> float:
	return TAU * float(side) / float(side_count())


## A floor with as many corners as the room.
func _build_floor() -> void:
	if crowd <= 4:
		Look.add_mat(self, half() + DEPTH, Color("7fae93"), Color("76a58a"), 0, Color("56806a"))
		return
	Look.add_box(self, Vector3(half() * 2.0 + 4.0, 1.0, half() * 2.0 + 4.0), Vector3(0.0, -0.5, 0.0), Color.WHITE).get_child(1).free()
	var mesh := CylinderMesh.new()
	mesh.radial_segments = crowd
	mesh.rings = 1
	mesh.top_radius = (half() + DEPTH + 0.1) / cos(PI / float(crowd))
	mesh.bottom_radius = mesh.top_radius
	mesh.height = 1.0
	var paint: ShaderMaterial = Look.floor_material(Color("7fae93"), Color("76a58a"), half() / 4.0, 0)
	paint.set_shader_parameter("arena", half() + DEPTH)
	paint.set_shader_parameter("groove_color", Color("56806a"))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position.y = -0.5
	node.rotation.y = PI / float(crowd)  # a flat side toward the camera
	add_child(node)


func tick_host(delta: float) -> void:
	_elapsed += delta
	var wanted: int = 0
	for row: Array in BALL_AT:
		if _elapsed >= (row[0] as float):
			wanted = roundi((row[1] as int) * by_crowd(1.0, 1.0, 1.0, 1.75))
	if _balls.size() < wanted:
		_serve()
	for ball: Ball in _balls:
		_roll(ball, delta)


func _serve() -> void:
	var ball := Ball.new()
	ball.at = Vector3(0.0, BALL, 0.0)
	ball.speed = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * SLOW
	_balls.append(ball)


func _roll(ball: Ball, delta: float) -> void:
	var pace: float = lerpf(SLOW, FAST, clampf(_elapsed / GAME_SECONDS, 0.0, 1.0))
	ball.quiet = maxf(ball.quiet - delta, 0.0)
	# A smashed ball slows down to the normal pace, a slow one picks up.
	var speed: float = ball.speed.length()
	speed = move_toward(speed, pace, (5.0 if speed > pace else 9.0) * delta)
	ball.speed = ball.speed.normalized() * speed if ball.speed.length() > 0.1 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * pace
	ball.at += ball.speed * delta
	for side: int in side_count():
		var out: Vector3 = out_of(side)
		if ball.at.dot(out) > half() - BALL and ball.speed.dot(out) > 0.0:
			ball.speed = ball.speed.bounce(out)
			ball.at += out * (half() - BALL - ball.at.dot(out))
			# Never let it bounce for ever between the same two walls.
			ball.speed = ball.speed.rotated(Vector3.UP, randf_range(-0.22, 0.22))
			_hits += 1
			if _harmless(ball.owner, side):
				_soft += 1
				_soft_at = ball.at
			else:
				_breach(side, ball)
	if ball.quiet > 0.0:
		return
	for alien: Alien in net_world.alien_list():
		if alien.is_ghost() or alien.global_position.y > 0.75:
			continue
		var offset: Vector3 = (ball.at - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if offset.length() < BALL + 0.45 and ball.speed.dot(offset) < 0.0:
			ball.speed = ball.speed.bounce(offset.normalized()) + alien.velocity * 0.35
			ball.owner = alien.player_index
			ball.quiet = 0.08
			_hits += 1
			if speed > FAST + 0.8:
				alien.receive_shove(-offset.normalized() * 6.0)  # a smash knocks you over
			return


## A ball last hit by this wall's owner, or by somebody of their team, only bounces off it.
func _harmless(owner: int, side: int) -> bool:
	if owner < 0:
		return false
	if own_ball_is_safe and side_of.get(owner, -1) == side:
		return true
	return side_of.keys().any(func(seat: int) -> bool: return side_of[seat] == side and Teams.together(owner, seat))


func _breach(side: int, ball: Ball) -> void:
	for seat: int in side_of:
		if side_of[seat] != side or _out_at.has(seat):
			continue
		var row: PackedByteArray = bricks[seat]
		var along: float = ball.at.dot(_along(side)) / side_length() + 0.5
		var hit: int = clampi(floori(along * float(row.size())), 0, row.size() - 1)
		var best: int = -1
		for index: int in row.size():  # a hole lets the ball reach the nearest one that is left
			if row[index] == 1 and (best < 0 or absi(index - hit) < absi(best - hit)):
				best = index
		if best >= 0:
			row[best] = 0
			bricks[seat] = row
		if row.count(1) == 0:
			_out_at[seat] = _elapsed
			var alien: Alien = alien_of(seat)
			if alien != null:
				alien.respawn_on_fall = false
				alien.enter_ghost()


func _along(side: int) -> Vector3:
	return Vector3.UP.cross(out_of(side))


## A shove sends every ball in front of you away, the way you look.
func _on_swing(alien: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	for ball: Ball in _balls:
		var offset: Vector3 = (ball.at - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if offset.length() < SMASH_REACH and (offset.length() < 0.8 or offset.normalized().dot(alien.facing()) > 0.1):
			ball.speed = (alien.facing() * 1.5 + offset.normalized() * 0.5).normalized() * SMASH
			ball.owner = alien.player_index
			ball.quiet = 0.12
			_hits += 1


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = _out_at[seat] if _out_at.has(seat) else GAME_SECONDS + float((bricks[seat] as PackedByteArray).count(1))
	return result


func is_over() -> bool:
	return last_one_left(_out_at)


func collect_state() -> Dictionary:
	var balls := PackedVector3Array()
	var owners := PackedInt32Array()
	for ball: Ball in _balls:
		balls.append(ball.at)
		owners.append(ball.owner)
	return {"b": balls, "o": owners, "r": bricks, "h": _hits, "s": _soft, "a": _soft_at}


func apply_state(game_state: Dictionary) -> void:
	bricks = game_state.get("r", bricks) as Dictionary
	_hits = game_state.get("h", _hits) as int
	_soft = game_state.get("s", _soft) as int
	_soft_at = game_state.get("a", _soft_at) as Vector3
	var places: PackedVector3Array = game_state.get("b", PackedVector3Array())
	var owners: PackedInt32Array = game_state.get("o", PackedInt32Array())
	while _balls.size() < places.size():
		var made := Ball.new()
		made.at = places[_balls.size()]
		_balls.append(made)
	for index: int in mini(places.size(), owners.size()):
		_balls[index].at = places[index]
		_balls[index].owner = owners[index]


# ---- Computer player -----------------------------------------------------------------------

## Stand where the next ball will arrive at our wall, and smash it when it is close.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	if alien.is_ghost():
		return
	bot.effort = bot.by_level(0.62, 0.85, 1.0)
	var side: int = side_of[seat]
	var out: Vector3 = out_of(side)
	var at: Vector3 = alien.global_position
	var soonest: float = INF
	var goal: Vector3 = out * (half() - 1.7)
	var target: Ball = null
	for ball: Ball in _balls:
		var closing: float = ball.speed.dot(out)
		if closing < 0.5 or (_harmless(ball.owner, side) and bot.by_level(0.0, 1.0, 1.0) > 0.5):
			continue  # that one cannot hurt us
		var seconds: float = (half() - 1.5 - ball.at.dot(out)) / closing
		if seconds > -0.1 and seconds < soonest and seconds < bot.by_level(0.7, 1.2, 2.0):
			var there: float = (ball.at + ball.speed * maxf(seconds, 0.0)).dot(_along(side))
			var edge: float = side_length() / 2.0 - 0.6
			if crowd > 4:
				if absf(there) > edge + 1.2:
					continue  # that one is for a neighbour
				there = clampf(there, -edge, edge)
			else:  # off the side walls and back
				there = pingpong(there + edge, edge * 2.0) - edge
			goal = out * (half() - 1.5) + _along(side) * there
			soonest = seconds
			target = ball
	if target != null:
		var offset: Vector3 = (target.at - at) * Vector3(1.0, 0.0, 1.0)
		if offset.length() < bot.by_level(1.3, 1.6, 1.8) and offset.dot(-out) > -0.4:
			# Look at the wall we want to hit, then swing.
			var aim: Vector3 = (_bot_aim(alien) - at).normalized()
			bot.steer(Vector2(aim.x, aim.z) * 0.6)
			if alien.facing().dot(aim) > 0.5:
				bot.press("shove", bot.by_level(0.8, 0.45, 0.35))
			return
	bot.steer_to(goal, 0.25)


## The middle of the wall with the most bricks left.
func _bot_aim(alien: Alien) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	var most: int = 0
	for seat: int in side_of:
		var left: int = (bricks[seat] as PackedByteArray).count(1)
		if seat != alien.player_index and not Teams.together(seat, alien.player_index) and left > most:
			most = left
			best = out_of(side_of[seat] as int) * half()
	return best


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	for ball: Ball in _balls:
		if ball.picture == null:
			var mesh := SphereMesh.new()
			mesh.radius = BALL
			mesh.height = BALL * 2.0
			ball.picture = MeshInstance3D.new()
			ball.picture.mesh = mesh
			ball.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			ball.paint = Look.glow_material(Color("fff3da"), 0.5)
			ball.picture.material_override = ball.paint
			ball.picture.position = ball.at
			add_child(ball.picture)
			Fx.ring(self, ball.at, Brand.TITLE, 2.4, 0.5)
			Sfx.play("go", -8.0, 1.2)
		var goal := Vector3(ball.at.x, BALL + 0.02, ball.at.z)
		var moved: Vector3 = goal - ball.picture.position
		ball.picture.position = ball.picture.position.lerp(goal, 1.0 - exp(-30.0 * delta))
		moved.y = 0.0
		if moved.length() > 0.01:
			ball.picture.rotate(Vector3.UP.cross(moved.normalized()).normalized(), moved.length() * 0.6 / BALL)
		var color: Color = seat_color(ball.owner) if ball.owner >= 0 else Color("fff3da")
		ball.paint.albedo_color = color
		ball.paint.emission = color
		# Whose ball it is, lying on top of it (the ball rolls, the shape does not).
		if ball.shape == null:
			ball.shape = Marks.decal("", BALL * 1.3, Brand.INK)
			ball.shape.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(ball.shape)
		ball.shape.text = shape_of(ball.owner) if ball.owner >= 0 else ""
		ball.shape.modulate = ink_on(color)
		ball.shape.position = ball.picture.position + Vector3(0.0, BALL + 0.02, 0.0)
	if _hits != _seen_hits:
		_seen_hits = _hits
		Sfx.play("bump", -7.0, 1.3)
	if _soft != _seen_soft:
		_seen_soft = _soft
		Fx.ring(self, _soft_at, Color("ffffff"), 1.6, 0.3)
		Sfx.play("pop", -6.0, 0.8)
	for seat: int in bricks:
		var row: PackedByteArray = bricks[seat]
		var shown: PackedByteArray = _shown.get(seat, PackedByteArray())
		for index: int in mini(row.size(), shown.size()):
			if row[index] == 0 and shown[index] == 1:
				var node := (_nodes[seat] as Array)[index] as Node3D
				Fx.burst(self, node.position, seat_color(seat), 22, 8.0, -out_of(side_of[seat] as int))
				Sfx.play("smash", -3.0, 1.1)
				add_shake(0.3)
				node.visible = false
		if row.count(1) == 0 and shown.count(1) > 0:
			_plain_wall(side_of[seat] as int)
			add_shake(0.6)
		_shown[seat] = row.duplicate()


func _build_bricks(side: int, color: Color, count: int) -> Array:
	var made: Array = []
	var wide: float = side_length() / float(count)
	for index: int in count:
		var holder := Node3D.new()
		holder.position = out_of(side) * (half() + 0.28) + _along(side) * (wide * (float(index) + 0.5) - side_length() / 2.0)
		holder.rotation.y = _turn(side)
		add_child(holder)
		var tint: Color = color.lightened(0.08 * float(index % 2))
		_box(holder, Vector3(wide - 0.08, 0.85, DEPTH), Vector3(0.0, 0.43, 0.0), tint)
		for knob: float in [-0.25, 0.25]:  # studs on top
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.17
			mesh.bottom_radius = 0.17
			mesh.height = 0.14
			var stud := MeshInstance3D.new()
			stud.mesh = mesh
			stud.material_override = Look.toy_material(tint, 0.4)
			stud.position = Vector3(knob * wide, 0.92, 0.0)
			holder.add_child(stud)
		made.append(holder)
	return made


func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Look.rounded_box(size, 0.1)
	node.material_override = Look.toy_material(color, 0.45)
	node.position = at
	parent.add_child(node)
