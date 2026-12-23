class_name OnePutt
extends Minigame
## One Putt: six toy holes, one putt each, and everybody putts at the same moment. You sit in the ball.
## Aim with the stick, stop the power meter, and once while rolling: a nudge. The balls hit each other.
## The game rolls the balls itself, in two dimensions; the aliens only ride along (Alien.steered).

enum Step { AIM, ROLL, LOOK }
## What a piece of a course does to a ball.
enum Kind { WALL, POST, TRAIN, SPONGE, DISC, HILL }

const HOLES: int = 6
const AIM_SECONDS: float = 6.5
const ROLL_LIMIT: float = 8.5
const LOOK_SECONDS: float = 2.6
const BALL: float = 0.62
const CUP: float = 0.95
const FASTEST: float = 17.0
const SLOWEST: float = 3.0
const DRAG: float = 2.3  # speed lost every second, whatever the speed
const DRAG_SHARE: float = 0.42  # and this share of it
const SPONGE_DRAG: float = 17.0
const BOUNCE: float = 0.78
const NUDGE: float = 3.4
const TURN: float = 1.7  # how fast the arrow swings to where the stick points
const METER: float = 0.62  # sweeps a second
const DIP: float = 2.3  # the green slopes down to the cup from this far away
const DIP_PULL: float = 15.0
const CATCH_SPEED: float = 11.5  # faster than this and it flies over the cup


class Piece extends RefCounted:
	var kind: Kind = Kind.WALL
	var at: Vector2 = Vector2.ZERO
	var size: Vector2 = Vector2.ONE  # half width and half depth; size.x is the radius of round ones
	var push: Vector2 = Vector2.ZERO  # hill: which way it pulls. train: how far it drives
	var node: Node3D


class Ball extends RefCounted:
	var at: Vector2 = Vector2.ZERO
	var speed: Vector2 = Vector2.ZERO
	var home: Vector2 = Vector2.ZERO
	var angle: float = 0.0
	var power: float = -1.0  # -1 = not chosen yet
	var place: int = 0  # 1 = first one in the cup, 0 = not in
	var nudged: bool = false
	var plan: Vector2 = Vector2.ZERO  # a computer player's angle and power
	var plan_miss: float = INF


var points: Dictionary = {}
var hole: int = 0
var step: Step = Step.AIM
var clock: float = 0.0  # since this hole began
var _balls: Dictionary[int, Ball] = {}
var _pieces: Array[Piece] = []
var _course: Node3D
var _cup: Vector2 = Vector2.ZERO
var _cup_node: Node3D
var _in_cup: int = 0
var _look_from: float = 0.0
var _gained: Dictionary = {}
var _dreamer: int = 0
var _built: int = -1
var _seen_places: Dictionary = {}
var _seen_points: Dictionary = {}
var _shells: Dictionary = {}
var _arrows: Dictionary = {}
var _meters: Dictionary = {}
var _hits: int = 0
var _seen_hits: int = 0


func allows_block() -> bool:
	return false


func title() -> String:
	return "ONE PUTT"


func rules() -> String:
	return "One putt per hole, all at the same time! Aim, stop the power meter,\nand nudge once while you roll. In the cup: 5 points, first one in: 7."


func controls() -> Array:
	if phase == Phase.PLAYING and step != Step.AIM:
		return [["move", "Which way"], ["shove", "Nudge (once)"]]
	return [["move", "Aim"], ["jump", "Stop the power meter"], ["shove", "Nudge while rolling"]]


func duration() -> float:
	return float(HOLES) * (AIM_SECONDS + ROLL_LIMIT + LOOK_SECONDS) + 5.0


func clock_text() -> String:
	if step == Step.AIM:
		return str(ceili(maxf(AIM_SECONDS - clock, 0.0)))
	return ""


func shout() -> String:
	if clock < 1.3 and step == Step.AIM:
		return "LAST HOLE: x2!" if hole == HOLES - 1 else "HOLE %d" % (hole + 1)
	return "PUTT!" if step == Step.ROLL and clock < AIM_SECONDS + 0.7 else ""


func mood() -> String:
	return "race"


func half() -> Vector2:
	return Vector2(by_crowd(9.0, 9.0, 9.4, 11.0), by_crowd(4.6, 4.8, 5.2, 6.4))


func camera_from() -> Vector3:
	return Vector3(0.0, 14.6, 11.4) * by_crowd(1.0, 1.0, 1.05, 1.23)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.0, 0.3)


## A wide arc round the tee, so nobody is in front of anybody.
func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var columns: int = 1 if crowd <= 4 else 2
	var rows: int = ceili(float(crowd) / float(columns))
	for index: int in crowd:
		var row: float = float(index / columns) - float(rows - 1) / 2.0
		var gap: float = minf(1.75, (half().y * 2.0 - 2.0) / maxf(float(rows - 1), 1.0))
		var x: float = -half().x + 1.2 + 1.55 * float(index % columns) - 0.05 * row * row
		spots.append(Vector3(x, 0.0, (row + (0.25 if index % columns == 1 else -0.25) * float(columns - 1)) * gap))
	return spots


func build_world() -> void:
	RoomKit.corner(self, Look.BEDROOM_FLOOR, RoomKit.WALL_Z, [Color("6f9fb4"), Color("7aabc0"), Color("f6e3a8")], [
			["bunny", Vector3(-7.4, 0.0, -10.6), 10.0, 1.4, 0.1], ["books", Vector3(5.2, 0.0, -10.2), -12.0, 1.4, 0.15],
			["mushroom_lamp", Vector3(12.0, 0.0, -9.6), 0.0, 1.5, 0.0], ["toy_box", Vector3(-13.6, 0.0, -7.4), 30.0, 1.3, 0.2],
			["rings", Vector3(-3.4, 0.0, -10.4), 0.0, 1.2, 0.15], ["robot", Vector3(14.2, 0.0, 0.4), -60.0, 1.1, 0.2],
			["block_star", Vector3(-14.2, 0.0, 2.0), 20.0, 1.2, 0.2], ["rocket", Vector3(9.4, 0.0, -10.4), 0.0, 1.1, 0.15]])
	Look.add_mat(self, half().x, Color("8ecb86"), Color("83c07c"), 0, Color("5f9a62"), half().y)
	RoomKit.fence(self, half().x, "blocks", [Color("e98aa0"), Color("f2cf5b"), Color("8fc7e8")] as Array[Color], half().y)
	_cup_node = _build_cup()
	_build_hole()


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		alien.steered = true
		alien.pressed.connect(_on_press)
		points[seat] = 0
		_seen_points[seat] = 0
		_seen_places[seat] = 0
		var ball := Ball.new()
		ball.home = Vector2(alien.spawn_position.x, alien.spawn_position.z)
		_balls[seat] = ball
		_build_shell(alien)
	_tee_up()


# ---- The six holes ------------------------------------------------------------------------

func _build_hole() -> void:
	_built = hole
	if _course != null:
		_course.queue_free()
	_course = Node3D.new()
	add_child(_course)
	_pieces.clear()
	var w: float = half().x
	var d: float = half().y
	_cup = Vector2(w - 2.4, 0.0)
	match hole:
		0:  # one brick in the way of the straight line
			_piece(Kind.WALL, Vector2(0.6, 0.0), Vector2(0.45, d * 0.28), Color("e4574f"))
			_piece(Kind.POST, Vector2(w - 5.2, -d * 0.62), Vector2(0.7, 0.7), Color("f2cf5b"))
			_piece(Kind.POST, Vector2(w - 5.2, d * 0.62), Vector2(0.7, 0.7), Color("f2cf5b"))
		1:  # a book to roll over: too soft and you come back
			_piece(Kind.HILL, Vector2(-0.6, 0.0), Vector2(1.5, d), Color("7fb3e0"), Vector2(-9.5, 0.0))
			_piece(Kind.HILL, Vector2(2.4, 0.0), Vector2(1.5, d), Color("6aa0d0"), Vector2(9.5, 0.0))
		2:  # the train
			_piece(Kind.TRAIN, Vector2(0.4, 0.0), Vector2(0.75, 1.35), Color("e4574f"), Vector2(0.0, d - 1.5))
			_piece(Kind.WALL, Vector2(w - 4.6, d * 0.66), Vector2(0.4, d * 0.34), Color("8fc7e8"))
			_piece(Kind.WALL, Vector2(w - 4.6, -d * 0.66), Vector2(0.4, d * 0.34), Color("8fc7e8"))
		3:  # the record player turns you off your line
			_piece(Kind.DISC, Vector2(0.4, 0.0), Vector2(d * 0.74, 1.0), Color("3c3560"), Vector2(2.3, 0.0))
			_cup = Vector2(w - 2.4, -d * 0.45)
		4:  # sponges: around, or straight through with all you have
			_piece(Kind.SPONGE, Vector2(w * 0.22, 0.0), Vector2(1.0, d * 0.34), Color("f2cf5b"))
			_piece(Kind.POST, Vector2(-1.8, -d * 0.62), Vector2(0.6, 0.6), Color("e98aa0"))
			_piece(Kind.POST, Vector2(-1.8, d * 0.62), Vector2(0.6, 0.6), Color("e98aa0"))
		5:  # the cup itself moves
			_piece(Kind.POST, Vector2(0.0, 0.0), Vector2(0.75, 0.75), Color("b07ad8"))
			_piece(Kind.POST, Vector2(3.0, d * 0.55), Vector2(0.7, 0.7), Color("f2cf5b"))
			_piece(Kind.POST, Vector2(3.0, -d * 0.55), Vector2(0.7, 0.7), Color("f2cf5b"))


func _piece(kind: Kind, at: Vector2, size: Vector2, color: Color, push: Vector2 = Vector2.ZERO) -> void:
	var piece := Piece.new()
	piece.kind = kind
	piece.at = at
	piece.size = size
	piece.push = push
	piece.node = Node3D.new()
	piece.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	piece.node.position = Vector3(at.x, 0.0, at.y)
	_course.add_child(piece.node)
	_pieces.append(piece)
	match kind:
		Kind.WALL:
			Look.add_box(piece.node, Vector3(size.x * 2.0, 0.9, size.y * 2.0), Vector3(0.0, 0.45, 0.0), color, false)
		Kind.POST:
			_drum(piece.node, size.x, 1.0, 0.5, Look.toy_material(color, 0.45))
			_drum(piece.node, size.x * 0.7, 0.1, 1.03, Look.toy_material(color.lightened(0.35), 0.45))
		Kind.TRAIN:
			var train: MeshInstance3D = RoomKit.prop(piece.node, "train", Vector3.ZERO, 0.0, 1.25)
			var box: AABB = train.mesh.get_aabb()
			if box.size.x > box.size.z:
				train.rotation_degrees.y = 90.0
			train.scale = Vector3.ONE * (size.y * 2.0 / maxf(box.size.x, box.size.z))
			for rail: float in [-0.45, 0.45]:
				Look.add_box(_course, Vector3(0.14, 0.05, half().y * 2.0), Vector3(at.x + rail, 0.03, 0.0), Color("8a6f5c"), false)
		Kind.SPONGE:
			Look.add_box(piece.node, Vector3(size.x * 2.0, 0.10, size.y * 2.0), Vector3(0.0, 0.03, 0.0), color, false)
			for spot: int in 16:
				var hole_at := Vector3(sin(float(spot) * 2.4) * size.x * 0.8, 0.075, cos(float(spot) * 1.7 + 0.6) * size.y * 0.86)
				_drum(piece.node, 0.09 + 0.05 * float(spot % 3), 0.03, hole_at.y, Look.toy_material(color.darkened(0.28), 0.9), hole_at)
		Kind.DISC:
			_drum(piece.node, size.x, 0.06, 0.03, Look.toy_material(color, 0.25))
			for ring: int in 3:
				var torus := TorusMesh.new()
				torus.outer_radius = size.x * (0.9 - 0.2 * float(ring))
				torus.inner_radius = torus.outer_radius - 0.05
				var node := MeshInstance3D.new()
				node.mesh = torus
				node.material_override = Look.toy_material(color.lightened(0.25), 0.3)
				node.scale.y = 0.3
				node.position.y = 0.06
				piece.node.add_child(node)
			_drum(piece.node, size.x * 0.28, 0.05, 0.05, Look.toy_material(Color("ff8a5c"), 0.4))
			Look.add_box(piece.node, Vector3(size.x * 0.2, 0.05, 0.12), Vector3(size.x * 0.16, 0.07, 0.0), Color("fff6dc"), false)
		Kind.HILL:
			var slope := PrismMesh.new()
			slope.size = Vector3(size.x * 2.0, 0.62, size.y * 2.0)
			slope.left_to_right = 1.0 if push.x < 0.0 else 0.0
			var ramp := MeshInstance3D.new()
			ramp.mesh = slope
			ramp.material_override = Look.toy_material(color, 0.6)
			ramp.position.y = 0.31
			piece.node.add_child(ramp)
			for row: int in 3:  # arrows, so you see which way it pulls
				var mark := Label3D.new()
				mark.text = "◀" if push.x < 0.0 else "▶"
				mark.font_size = 120
				mark.pixel_size = 0.006
				mark.modulate = Color(1.0, 1.0, 1.0, 0.55)
				mark.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
				mark.position = Vector3(0.0, 0.66, (float(row) - 1.0) * size.y * 0.6)
				piece.node.add_child(mark)


func _drum(parent: Node3D, radius: float, height: float, y: float, paint: Material, at: Vector3 = Vector3.ZERO) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 40
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position = Vector3(at.x, y, at.z)
	parent.add_child(node)


func _build_cup() -> Node3D:
	var node := Node3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	_drum(node, DIP, 0.012, 0.006, Look.toy_material(Color("74b56e"), 0.8))
	_drum(node, CUP + 0.14, 0.03, 0.02, Look.toy_material(Color("fff6dc"), 0.6))
	_drum(node, CUP, 0.035, 0.025, Look.toy_material(Color("2a2140"), 0.9))
	Look.add_box(node, Vector3(0.1, 2.6, 0.1), Vector3(CUP + 0.05, 1.3, -0.3), Color("fff6dc"), false)
	Look.add_box(node, Vector3(1.0, 0.6, 0.06), Vector3(CUP + 0.55, 2.25, -0.3), Color("ff5a5a"), false)
	return node


## The cup of the last hole goes up and down; the train drives. Everything is a function of the clock.
func cup_at(when: float) -> Vector2:
	return _cup + (Vector2(0.0, sin(when * 1.15) * half().y * 0.42) if hole == 5 else Vector2.ZERO)


func train_at(piece: Piece, when: float) -> Vector2:
	return piece.at + piece.push * sin(when * 1.5)


# ---- Rolling (host, and in the head of a computer player) -----------------------------------

## One step of one ball against the course. True when it dropped into the cup.
func _roll(ball_at: PackedVector2Array, when: float, delta: float) -> bool:
	var at: Vector2 = ball_at[0]
	var speed: Vector2 = ball_at[1]
	var drag: float = DRAG
	for piece: Piece in _pieces:
		match piece.kind:
			Kind.HILL:
				if absf(at.x - piece.at.x) < piece.size.x:
					speed += piece.push * delta
			Kind.SPONGE:
				var off: Vector2 = (at - piece.at).abs()
				if off.x < piece.size.x and off.y < piece.size.y:
					drag = SPONGE_DRAG
			Kind.DISC:
				var arm: Vector2 = at - piece.at
				if arm.length() < piece.size.x:
					at += Vector2(-arm.y, arm.x) * piece.push.x * delta
	var to_cup: Vector2 = cup_at(when) - at
	if to_cup.length() < DIP:
		speed += to_cup.normalized() * DIP_PULL * delta
		if speed.length() < 4.0:  # and it does not circle for ever
			speed = speed.lerp(to_cup.normalized() * speed.length(), 5.0 * delta)
	var pace: float = speed.length()
	speed = speed.move_toward(Vector2.ZERO, (drag + pace * DRAG_SHARE) * delta)
	at += speed * delta
	for piece: Piece in _pieces:
		if piece.kind > Kind.TRAIN:
			continue
		var middle: Vector2 = train_at(piece, when) if piece.kind == Kind.TRAIN else piece.at
		var way: Vector2 = at - middle
		if piece.kind != Kind.POST:
			way = at - (middle + way.clamp(-piece.size, piece.size))
		var deep: float = (BALL + (piece.size.x if piece.kind == Kind.POST else 0.0)) - way.length()
		if deep <= 0.0:
			continue
		var normal: Vector2 = way.normalized() if way.length() > 0.001 else Vector2.LEFT
		at += normal * deep
		var wall_speed: Vector2 = piece.push * cos(when * 1.5) * 1.5 if piece.kind == Kind.TRAIN else Vector2.ZERO
		var into: float = (speed - wall_speed).dot(normal)
		if into < 0.0:
			speed -= normal * into * (1.0 + BOUNCE)
	var edge: Vector2 = half() - Vector2.ONE * BALL
	for axis: int in 2:
		if absf(at[axis]) > edge[axis]:
			at[axis] = signf(at[axis]) * edge[axis]
			if speed[axis] * at[axis] > 0.0:
				speed[axis] *= -BOUNCE
	ball_at[0] = at
	ball_at[1] = speed
	return at.distance_to(cup_at(when)) < CUP * 0.85 and speed.length() < CATCH_SPEED


func tick_host(delta: float) -> void:
	clock += delta
	match step:
		Step.AIM:
			_aim(delta)
			if clock >= AIM_SECONDS:
				_putt()
		Step.ROLL:
			_roll_all(delta)
		Step.LOOK:
			if clock > _look_from + LOOK_SECONDS and hole < HOLES - 1:
				hole += 1
				_build_hole()
				_tee_up()
	_show_aliens()


func _tee_up() -> void:
	step = Step.AIM
	clock = 0.0
	_in_cup = 0
	_gained.clear()
	for seat: int in _balls:
		var ball: Ball = _balls[seat]
		ball.at = ball.home
		ball.speed = Vector2.ZERO
		ball.angle = (_cup - ball.home).angle()
		ball.power = -1.0
		ball.place = 0
		ball.nudged = false
		ball.plan = Vector2(ball.angle, 0.6)
		ball.plan_miss = INF


func _aim(delta: float) -> void:
	for seat: int in _balls:
		var alien: Alien = alien_of(seat)
		var ball: Ball = _balls[seat]
		if alien != null and Session.is_bot(seat):
			ball.angle = rotate_toward(ball.angle, ball.plan.x, TURN * delta)
			continue
		if alien == null or ball.power >= 0.0:
			continue
		var stick: Vector2 = alien.stick()
		if stick.length() > 0.25:
			ball.angle = rotate_toward(ball.angle, stick.angle(), TURN * minf(stick.length(), 1.0) * delta)
	_dream()


## 0 to 1 and back, the same for everybody.
func meter() -> float:
	return pingpong(clock * METER * 2.0, 1.0)


func _on_press(alien: Alien, action: String) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	var ball: Ball = _balls[alien.player_index]
	if step == Step.AIM and action == "jump" and ball.power < 0.0:
		ball.power = meter()
	elif step == Step.ROLL and action in ["shove", "jump"] and not ball.nudged and ball.place == 0 and clock > AIM_SECONDS + 0.25:
		var way: Vector2 = alien.stick()
		if way.length() < 0.3:
			way = ball.speed.normalized()
		ball.nudged = true
		ball.speed += way.normalized() * NUDGE


func _putt() -> void:
	step = Step.ROLL
	for seat: int in _balls:
		var ball: Ball = _balls[seat]
		if Session.is_bot(seat):
			ball.angle = ball.plan.x
			ball.power = ball.plan.y
		if ball.power < 0.0:
			ball.power = 0.5
		ball.speed = Vector2.from_angle(ball.angle) * lerpf(SLOWEST, FASTEST, ball.power)


func _roll_all(delta: float) -> void:
	var moving: bool = false
	var rolling: Array[Ball] = []
	for seat: int in _balls:
		var ball: Ball = _balls[seat]
		if ball.place > 0 or alien_of(seat) == null:
			continue
		var state := PackedVector2Array([ball.at, ball.speed])
		var dropped: bool = _roll(state, clock, delta)
		ball.at = state[0]
		ball.speed = state[1]
		if dropped:
			_in_cup += 1
			ball.place = _in_cup
			ball.at = cup_at(clock)
			ball.speed = Vector2.ZERO
			continue
		rolling.append(ball)
		moving = moving or ball.speed.length() > 0.12
	for first: int in rolling.size():
		for second: int in first:
			_knock(rolling[first], rolling[second])
	if (not moving and clock > AIM_SECONDS + 0.6) or rolling.is_empty() or clock > AIM_SECONDS + ROLL_LIMIT:
		_score_hole()


func _knock(one: Ball, two: Ball) -> void:
	var gap: Vector2 = one.at - two.at
	var deep: float = BALL * 2.0 - gap.length()
	if deep <= 0.0:
		return
	var normal: Vector2 = gap.normalized() if gap.length() > 0.001 else Vector2.UP
	one.at += normal * deep / 2.0
	two.at -= normal * deep / 2.0
	var closing: float = (one.speed - two.speed).dot(normal)
	if closing < 0.0:
		one.speed -= normal * closing * 0.95
		two.speed += normal * closing * 0.95
		if closing < -1.5:
			_hits += 1


func _score_hole() -> void:
	step = Step.LOOK
	_look_from = clock
	var missed: Array[int] = []
	for seat: int in _balls:
		if alien_of(seat) == null:
			continue
		var place: int = _balls[seat].place
		if place > 0:
			_gained[seat] = 7 if place == 1 else 5
		else:
			missed.append(seat)
	var cup: Vector2 = cup_at(clock)
	missed.sort_custom(func(a: int, b: int) -> bool: return _balls[a].at.distance_to(cup) < _balls[b].at.distance_to(cup))
	for index: int in missed.size():
		_gained[missed[index]] = maxi(3 - index, 0)
	for seat: int in _gained:
		if hole == HOLES - 1:
			_gained[seat] = (_gained[seat] as int) * 2
		points[seat] = (points[seat] as int) + (_gained[seat] as int)


func is_over() -> bool:
	return hole == HOLES - 1 and step == Step.LOOK and clock > _look_from + LOOK_SECONDS


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(points.get(seat, 0) as int)
	return result


func _show_aliens() -> void:
	for seat: int in _balls:
		var alien: Alien = alien_of(seat)
		if alien == null:
			continue
		var ball: Ball = _balls[seat]
		alien.global_position = Vector3(ball.at.x, _height(ball.at) - (0.55 if ball.place > 0 else 0.0), ball.at.y)
		if step == Step.AIM and not Session.is_bot(seat) and ball.power < 0.0 and Net.mode == Net.Mode.LOCAL:
			alien.set_facing(Vector3(cos(ball.angle), 0.0, sin(ball.angle)))
		elif ball.speed.length() > 0.3:
			alien.set_facing(Vector3(ball.speed.x, 0.0, ball.speed.y))


## How high the book lifts you.
func _height(at: Vector2) -> float:
	for piece: Piece in _pieces:
		if piece.kind == Kind.HILL and absf(at.x - piece.at.x) < piece.size.x:
			var along: float = (at.x - piece.at.x + piece.size.x) / (piece.size.x * 2.0)
			return 0.62 * (along if piece.push.x < 0.0 else 1.0 - along)
	return 0.0


func collect_state() -> Dictionary:
	var aims := PackedFloat32Array()
	var extra := PackedByteArray()
	for seat: int in _balls:
		var ball: Ball = _balls[seat]
		aims.append_array([snappedf(ball.angle, 0.005), snappedf(ball.power, 0.01)])
		extra.append_array([seat, ball.place, int(ball.nudged)])
	return {"h": hole, "s": step, "c": clock, "a": aims, "e": extra, "p": points, "g": _gained, "k": _hits}


func apply_state(game_state: Dictionary) -> void:
	hole = clampi(game_state.get("h", hole) as int, 0, HOLES - 1)
	step = game_state.get("s", step) as Step
	clock = game_state.get("c", clock) as float
	points = game_state.get("p", points) as Dictionary
	_gained = game_state.get("g", _gained) as Dictionary
	_hits = game_state.get("k", _hits) as int
	var aims: PackedFloat32Array = game_state.get("a", PackedFloat32Array())
	var extra: PackedByteArray = game_state.get("e", PackedByteArray())
	for index: int in mini(aims.size() / 2, extra.size() / 3):
		var ball: Ball = _balls.get(extra[index * 3] as int)
		if ball != null:
			ball.angle = aims[index * 2]
			ball.power = aims[index * 2 + 1]
			ball.place = extra[index * 3 + 1]
			ball.nudged = extra[index * 3 + 2] == 1


# ---- Computer player -----------------------------------------------------------------------

## They play the hole in their head: one try per tick, taking turns, and keep the best one.
func _dream() -> void:
	var bots: Array[int] = seats().filter(func(seat: int) -> bool: return Session.is_bot(seat))
	if bots.is_empty():
		return
	_dreamer += 1
	var seat: int = bots[_dreamer % bots.size()]
	var ball: Ball = _balls[seat]
	var level: int = Session.cpu_level(seat)
	if clock > AIM_SECONDS - 0.4 - 0.5 * float(2 - level):
		if ball.power < 0.0:  # the hand is never as steady as the head
			ball.plan += Vector2(randfn(0.0, [0.17, 0.075, 0.03][level] as float), randfn(0.0, [0.14, 0.06, 0.025][level] as float))
			ball.plan.y = clampf(ball.plan.y, 0.05, 1.0)
			ball.power = ball.plan.y
			ball.angle = ball.plan.x
		return
	var idea := Vector2((_cup - ball.home).angle() + randf_range(-1.0, 1.0), randf_range(0.3, 1.0))
	if ball.plan_miss < INF and randf() < 0.6:
		var spread: float = clampf(ball.plan_miss * 0.05, 0.02, 0.4)
		idea = ball.plan + Vector2(randfn(0.0, spread), randfn(0.0, spread))
	idea.y = clampf(idea.y, 0.05, 1.0)
	var miss: float = _imagine(ball.home, idea)
	if miss < ball.plan_miss:
		ball.plan_miss = miss
		ball.plan = idea


## How close this putt comes to the cup, with nobody else in the way. 0 = in.
func _imagine(from: Vector2, idea: Vector2) -> float:
	var state := PackedVector2Array([from, Vector2.from_angle(idea.x) * lerpf(SLOWEST, FASTEST, idea.y)])
	var when: float = AIM_SECONDS
	for tick: int in 300:
		when += 1.0 / 60.0
		if _roll(state, when, 1.0 / 60.0):
			return 0.0
		if state[1].length() < 0.12:
			break
	return state[0].distance_to(cup_at(when)) + 0.5


func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING or step != Step.ROLL:
		return
	# The nudge: when it is rolling out close to the cup, toward the cup.
	var ball: Ball = _balls[alien.player_index]
	var way: Vector2 = cup_at(clock + 0.2) - ball.at
	if not ball.nudged and ball.place == 0 and ball.speed.length() < 2.5 and way.length() < bot.by_level(1.5, 2.6, 3.4) and way.length() > 0.5:
		bot.steer(way.normalized())
		if randf() < bot.by_level(0.02, 0.08, 0.2):
			alien.queue_action("shove")


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _built != hole:
		_build_hole()
	if not is_authority() and phase == Phase.PLAYING:
		clock += delta
	var cup: Vector2 = cup_at(clock)
	_cup_node.position = Vector3(cup.x, 0.0, cup.y)
	for piece: Piece in _pieces:
		if piece.kind == Kind.TRAIN:
			var at: Vector2 = train_at(piece, clock)
			piece.node.position = Vector3(at.x, 0.05, at.y)
			piece.node.rotation.y = 0.0 if cos(clock * 1.5) > 0.0 else PI
		elif piece.kind == Kind.DISC:
			piece.node.rotation.y = -clock * piece.push.x
	if _hits != _seen_hits:
		_seen_hits = _hits
		Sfx.play("clack", -4.0)
		add_shake(0.18)
	for alien: Alien in net_world.alien_list():
		_draw_player(alien, delta)


func _draw_player(alien: Alien, delta: float) -> void:
	var seat: int = alien.player_index
	var ball: Ball = _balls[seat]
	var at: Vector3 = alien.picture_position()
	var shell: MeshInstance3D = _shells[seat]
	var moved: Vector3 = at - (shell.get_meta("was", at) as Vector3)
	shell.set_meta("was", at)
	if moved.length() > 0.001 and moved.length() < 1.0:
		shell.global_basis = Basis(Vector3(moved.z, 0.0, -moved.x).normalized(), moved.length() / BALL) * shell.global_basis
	shell.global_position = at + Vector3(0.0, 0.56, 0.0)
	var mine: bool = is_me(alien)
	var aiming: bool = mine and step == Step.AIM and phase == Phase.PLAYING
	var arrow: Node3D = _arrows[seat]
	arrow.visible = aiming
	arrow.position = Vector3(at.x, 0.12, at.z)
	arrow.rotation.y = lerp_angle(arrow.rotation.y, -ball.angle, 1.0 - exp(-22.0 * delta))
	var bar: TimingBar = _meters[seat]
	bar.visible = aiming
	if aiming:
		var power: float = ball.power if ball.power >= 0.0 else meter()
		arrow.scale.x = 0.45 + power * 0.9
		bar.global_basis = _camera.global_basis
		bar.global_position = at + Vector3(0.0, 2.3, 0.0)
		bar.show_power(power, "POWER" if ball.power < 0.0 else "SET!")
	alien.set_tag(str(points.get(seat, 0)) if not aiming else "", seat_color(seat).lightened(0.35), 1.85)
	if ball.place != (_seen_places[seat] as int):
		_seen_places[seat] = ball.place
		if ball.place > 0:
			Fx.burst(self, at + Vector3(0.0, 0.8, 0.0), seat_color(seat), 22, 7.0)
			Fx.popup(self, at + Vector3(0.0, 1.9, 0.0), "FIRST!" if ball.place == 1 else "IN!", Color("ffe08a"), 110)
			Sfx.play("score", -2.0)
	var now: int = points.get(seat, 0)
	if now != (_seen_points[seat] as int):
		var gain: int = now - (_seen_points[seat] as int)
		_seen_points[seat] = now
		Fx.popup(self, at + Vector3(0.0, 2.7, 0.0), "+%d" % gain, seat_color(seat).lightened(0.4), 100)


func _build_shell(alien: Alien) -> void:
	var seat: int = alien.player_index
	# A see-through ball with two stripes, so you see it roll.
	var sphere := SphereMesh.new()
	sphere.radius = 0.86
	sphere.height = 1.72
	var glass := ShaderMaterial.new()
	glass.shader = load("res://shaders/block_bubble.gdshader")
	glass.set_shader_parameter("main_color", seat_color(seat).lightened(0.25))
	glass.set_shader_parameter("power", 1.0)
	var shell := MeshInstance3D.new()
	shell.mesh = sphere
	shell.material_override = glass
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(shell)
	for turn: int in 2:
		var hoop := TorusMesh.new()
		hoop.inner_radius = 0.83
		hoop.outer_radius = 0.90
		var band := MeshInstance3D.new()
		band.mesh = hoop
		band.material_override = Look.toy_material(seat_color(seat).lightened(0.15 if turn == 0 else 0.55), 0.35)
		band.rotation_degrees = Vector3(90.0 * float(turn), 0.0, 25.0)
		shell.add_child(band)
	_shells[seat] = shell
	var arrow := Node3D.new()
	arrow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(arrow)
	var paint: StandardMaterial3D = Look.glow_material(seat_color(seat).lightened(0.35), 0.9)
	for dot: int in 5:
		_drum(arrow, 0.13, 0.05, 0.0, paint, Vector3(1.2 + 0.62 * float(dot), 0.0, 0.0))
	var tip := PrismMesh.new()
	tip.size = Vector3(0.9, 0.8, 0.06)
	var head := MeshInstance3D.new()
	head.mesh = tip
	head.material_override = paint
	head.rotation_degrees = Vector3(-90.0, 0.0, -90.0)
	head.position = Vector3(4.5, 0.0, 0.0)
	arrow.add_child(head)
	_arrows[seat] = arrow
	var bar := TimingBar.new()
	add_child(bar)
	_meters[seat] = bar


func _physics_process(delta: float) -> void:
	super(delta)
	if is_authority() and is_inside_tree() and phase != Phase.PLAYING:
		_show_aliens()
