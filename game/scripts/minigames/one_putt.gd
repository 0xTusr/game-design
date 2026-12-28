class_name OnePutt
extends Minigame
## One Putt: mini golf with one putt a hole. Everybody tees off from the same spot at the same moment and rolls right
## through the others. Six holes with bends, hills, banks and bowls: the ball goes where the floor lets it.
## Aim with the stick, stop the power meter, and once while rolling: a nudge.
## The game rolls the balls itself (PuttCourse has the shape of the floor); the aliens only ride along (Alien.steered).

enum Step { AIM, ROLL, LOOK }
## What stands on a course: a post, a train that drives across, a post that goes round.
enum Kind { POST, TRAIN, ORBIT }

const HOLES: int = 6
const BALL: float = 0.62
const CUP: float = 0.95
const FLOOR: float = -2.4
const DIP: float = 2.2  # this close the cup pulls a little
const DIP_PULL: float = 13.0
const NAMES: Array[String] = ["THE BEND", "OVER THE HILLS", "THE HORSESHOE", "MIND THE TRAIN", "THE VOLCANO", "THE BIG BOWL"]

@export_group("One Putt")
@export_range(3.0, 15.0, 0.5) var aim_seconds: float = 7.5
## A ball that still rolls after this long is picked up.
@export_range(4.0, 20.0, 0.5) var roll_limit: float = 11.0
@export_range(1.0, 6.0, 0.1) var look_seconds: float = 2.6
@export_range(1.0, 10.0, 0.1) var slowest: float = 4.0
@export_range(10.0, 35.0, 0.5) var fastest: float = 23.0
## Speed lost every second, whatever the speed, and the share of it that is lost on top.
@export_range(0.2, 6.0, 0.05) var drag: float = 1.7
@export_range(0.0, 1.0, 0.01) var drag_share: float = 0.33
## How strongly a slope pulls.
@export_range(0.0, 40.0, 0.5) var slope_pull: float = 15.0
@export_range(0.2, 1.0, 0.02) var bounce: float = 0.8
@export_range(0.0, 10.0, 0.1) var nudge: float = 3.6
## Sweeps of the power meter a second.
@export_range(0.2, 2.0, 0.02) var meter_speed: float = 0.52
## Faster than this and the ball flies over the cup.
@export_range(4.0, 25.0, 0.5) var catch_speed: float = 12.0
## How fast the arrow swings to where the stick points.
@export_range(0.4, 5.0, 0.1) var turn_speed: float = 1.7
## Metres from the camera to your ball, and to the whole hole at the start.
@export_range(10.0, 40.0, 0.5) var camera_near: float = 19.0
@export_range(15.0, 50.0, 0.5) var camera_far: float = 29.0
@export_range(0.0, 6.0, 0.1) var overview_seconds: float = 2.2
@export_group("")


class Piece extends RefCounted:
	var kind: Kind = Kind.POST
	var at: Vector2 = Vector2.ZERO
	var size: Vector2 = Vector2.ONE  # half width and half depth; size.x is the radius of round ones
	var push: Vector2 = Vector2.ZERO  # train: how far it drives. orbit: how far from the middle, and how fast
	var phase: float = 0.0
	var node: Node3D


class Hole extends RefCounted:
	var course: PuttCourse
	var tee: Vector2 = Vector2.ZERO
	var cup: Vector2 = Vector2.ZERO
	var pieces: Array[Piece] = []
	var hint: Vector2 = Vector2.ZERO  # an angle and a power that go in
	var node: Node3D


class Ball extends RefCounted:
	var at: Vector2 = Vector2.ZERO
	var speed: Vector2 = Vector2.ZERO
	var angle: float = 0.0
	var power: float = -1.0  # -1 = not chosen yet
	var place: int = 0  # 1 = first one in the cup, 0 = not in
	var nudged: bool = false
	var plan: Vector2 = Vector2.ZERO  # a computer player's angle and power


var points: Dictionary = {}
var hole: int = 0
var step: Step = Step.AIM
var clock: float = 0.0  # since this hole began
var holes: Array[Hole] = []
var _balls: Dictionary[int, Ball] = {}
var _cup_node: Node3D
var _in_cup: int = 0
var _look_from: float = 0.0
var _gained: Dictionary = {}
var _seen_places: Dictionary = {}
var _seen_points: Dictionary = {}
var _shells: Dictionary = {}
var _heard_step: Step = Step.AIM
var _heard_nudge: Dictionary = {}  # seat -> true: its nudge of this hole was heard
var _stickers: Dictionary = {}  # seat -> its shape on the front of the ball
var _arrows: Dictionary = {}
var _meters: Dictionary = {}
var _eye: Vector3 = Vector3.ZERO
var _eye_far: float = 1.0
var _eye_glide := Glide.new()
var _far_glide := Spring.new(1.0)
var _back: Vector3 = Vector3(0.0, 0.80, 0.60)


func allows_block() -> bool:
	return false


func team_ring() -> float:
	return 0.0


func title() -> String:
	return "ONE PUTT"


func rules() -> String:
	return "Mini golf with one putt a hole!\nAim, stop the power meter, and nudge once while you roll.\nSink it for 5 points. The first one in gets 7."


func controls() -> Array:
	if phase == Phase.PLAYING and step != Step.AIM:
		return [["move", "Which way"], ["shove", "Nudge (once)"]]
	return [["move", "Aim"], ["jump", "Stop the power meter"], ["shove", "Nudge while rolling"]]


func duration() -> float:
	return float(HOLES) * (aim_seconds + roll_limit + look_seconds) + 5.0


func clock_text() -> String:
	if step == Step.AIM:
		return str(ceili(maxf(aim_seconds - clock, 0.0)))
	return ""


func shout() -> String:
	if clock < 1.7 and step == Step.AIM:
		return "LAST HOLE: x2!" if hole == HOLES - 1 else "%d. %s" % [hole + 1, NAMES[hole]]
	return "PUTT!" if step == Step.ROLL and clock < aim_seconds + 0.7 else ""


func mood() -> String:
	return "race"


func camera_from() -> Vector3:
	return camera_target() + _back * camera_far


func camera_target() -> Vector3:
	return Vector3(0.0, 0.0, 0.6)


func room_size() -> float:
	return 1.7


## While everybody waits: side by side on the tee. The putt itself starts from one spot.
func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for index: int in crowd:
		var line: int = index / 3
		var many: int = mini(crowd - line * 3, 3)
		spots.append(Vector3(-12.8 + 1.4 * float(line), 0.1, 3.0 + (float(index % 3) - float(many - 1) / 2.0) * 1.4))
	return spots


func build_world() -> void:
	RoomKit.corner(self, FLOOR, RoomKit.WALL_Z - 3.0, [Color("6f9fb4"), Color("7aabc0"), Color("f6e3a8")], [
			["bed", Vector3(-7.4, 0.0, -11.6), 6.0, 1.0, 0.15], ["books", Vector3(4.2, 0.0, -9.4), -12.0, 1.3, 0.15],
			["mushroom_lamp", Vector3(9.4, 0.0, -9.6), 0.0, 1.3, 0.0], ["toy_box", Vector3(-11.6, 0.0, -7.4), 30.0, 1.1, 0.2],
			["rings", Vector3(0.4, 0.0, -9.0), 0.0, 1.0, 0.15], ["robot", Vector3(11.6, 0.0, 1.4), -60.0, 1.0, 0.2],
			["block_star", Vector3(-11.6, 0.0, 5.0), 20.0, 1.0, 0.2], ["rocket", Vector3(6.8, 0.0, -9.6), 0.0, 1.0, 0.15],
			["duck", Vector3(-3.0, 0.0, 7.2), 160.0, 0.9, 0.3], ["ball", Vector3(6.0, 0.0, 7.4), 0.0, 0.9, 0.3]])
	var ground := StaticBody3D.new()  # to stand on until the first putt
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 24.0)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	holes = _design()
	for index: int in HOLES:
		_build_hole(holes[index], index)
	_cup_node = _build_cup()
	_show_hole()


# ---- The six holes ------------------------------------------------------------------------

func _design() -> Array[Hole]:
	var list: Array[Hole] = []
	# 1: an S. Off the walls, or cut the corner over the small hill inside it.
	var one := _hole(Vector2(-12.0, 3.0), Vector2(11.6, -3.0), Vector2(0.064, 0.949))
	one.course.arm(Vector2(-12.0, 3.0), Vector2(-3.0, 3.0), 2.5).arm(Vector2(-3.0, 3.0), Vector2(3.0, -3.0), 2.7).arm(Vector2(3.0, -3.0), Vector2(11.8, -3.0), 2.5)
	one.course.mound(Vector2(0.0, 0.0), 2.4, 0.55)
	one.course.route = PackedVector2Array([one.tee, Vector2(-3.0, 3.0), Vector2(3.0, -3.0), one.cup])
	list.append(one)
	# 2: two hills right across, and the green leans to one side.
	var two := _hole(Vector2(-12.4, 0.0), Vector2(11.4, 1.6), Vector2(0.040, 0.629))
	two.course.arm(Vector2(-12.4, 0.0), Vector2(4.0, 0.0), 2.6).arm(Vector2(4.0, 0.0), Vector2(10.4, 0.0), 4.2)
	two.course.ridge(Vector2(-4.4, 0.0), Vector2.RIGHT, 2.6, 0.9).ridge(Vector2(2.4, 0.0), Vector2(1.0, 0.25), 2.6, 1.25)
	two.course.ramp(Vector2(8.0, 4.0), Vector2(8.0, -4.6), 0.0, 0.75)
	two.pieces.append(_piece(Kind.POST, Vector2(7.4, -0.6), Vector2(0.7, 0.7)))
	two.course.route = PackedVector2Array([two.tee, two.cup])
	list.append(two)
	# 3: there and back. The bend stands up on the outside: fast enough and it carries you round.
	var three := _hole(Vector2(-9.6, 4.2), Vector2(-5.6, -4.2), Vector2(0.116, 0.958))
	three.course.arm(Vector2(-9.6, 4.2), Vector2(4.0, 4.2), 2.3).bend(Vector2(4.0, 0.0), 4.2, 90.0, -90.0, 2.3).arm(Vector2(4.0, -4.2), Vector2(-5.8, -4.2), 2.3)
	three.course.bank(Vector2(4.0, 0.0), 3.8, 2.7, Vector2.RIGHT, 1.5)
	three.course.ramp(Vector2(0.0, 3.4), Vector2(0.0, -3.4), 0.9, -0.8)
	three.course.route = PackedVector2Array([three.tee, Vector2(4.0, 4.2), Vector2(8.2, 0.0), Vector2(4.0, -4.2), three.cup])
	list.append(three)
	# 4: a round square in the middle where the train crosses.
	var four := _hole(Vector2(-12.6, 0.0), Vector2(11.8, 0.0), Vector2(0.049, 0.730))
	four.course.arm(Vector2(-12.6, 0.0), Vector2(11.8, 0.0), 2.4).arm(Vector2(0.0, -2.2), Vector2(0.0, 2.2), 4.6)
	four.course.mound(Vector2(-5.6, 1.6), 2.2, 0.6).mound(Vector2(-7.8, -1.7), 2.0, 0.6).mound(Vector2(6.8, -1.6), 2.2, 0.6)
	four.pieces.append(_piece(Kind.TRAIN, Vector2(0.0, 0.0), Vector2(0.75, 1.4), Vector2(0.0, 4.6)))
	four.course.route = PackedVector2Array([four.tee, four.cup])
	list.append(four)
	# 5: up the mountain and into its crater. Too soft and you roll back down, too hard and you are over it.
	var five := _hole(Vector2(-12.4, 0.0), Vector2(5.6, 0.0), Vector2(0.173, 0.767))
	five.course.arm(Vector2(-12.4, 0.0), Vector2(0.0, 0.0), 2.3).arm(Vector2(5.4, 0.0), Vector2(5.8, 0.0), 6.6)
	five.course.mound(Vector2(5.6, 0.0), 6.0, 1.7).mound(Vector2(5.6, 0.0), 2.3, -0.75)
	five.pieces.append(_piece(Kind.POST, Vector2(-3.4, -1.0), Vector2(0.55, 0.55)))
	five.course.route = PackedVector2Array([five.tee, five.cup])
	list.append(five)
	# 6: into the big bowl, round and round, past the four posts that go round as well.
	var six := _hole(Vector2(-12.4, 4.2), Vector2(4.6, 0.0), Vector2(-0.724, 0.794))
	six.course.arm(Vector2(-12.4, 4.2), Vector2(3.0, 4.2), 2.2).arm(Vector2(4.5, 0.0), Vector2(4.7, 0.0), 7.0)
	six.course.mound(Vector2(4.6, 0.0), 7.4, -0.8).ridge(Vector2(-6.4, 4.2), Vector2.RIGHT, 2.0, 0.6)
	for index: int in 4:
		var post: Piece = _piece(Kind.ORBIT, six.cup, Vector2(0.75, 0.75), Vector2(2.7, 1.1))
		post.phase = PI / 2.0 * float(index)
		six.pieces.append(post)
	six.course.route = PackedVector2Array([six.tee, six.cup])
	list.append(six)
	return list


func _hole(tee: Vector2, cup: Vector2, hint: Vector2) -> Hole:
	var one := Hole.new()
	one.course = PuttCourse.new()
	one.tee = tee
	one.cup = cup
	one.hint = hint
	return one


func _piece(kind: Kind, at: Vector2, size: Vector2, push: Vector2 = Vector2.ZERO) -> Piece:
	var piece := Piece.new()
	piece.kind = kind
	piece.at = at
	piece.size = size
	piece.push = push
	return piece


func _build_hole(one: Hole, index: int) -> void:
	one.course.bake()
	one.node = Node3D.new()
	add_child(one.node)
	var greens: Array = [["8ecb86", "7dbd78"], ["9bd0a0", "88c190"], ["a5cf7c", "93c06c"], ["8fcfae", "7cc09d"], ["c9b98a", "bcab7c"], ["8fc3d8", "7db3ca"]][index]
	var rim := Color(["e98aa0", "f2b84b", "8f9fe8", "e4574f", "d9776b", "b58ae0"][index] as String)
	one.course.build(one.node, Color(greens[0] as String), Color(greens[1] as String), rim, FLOOR)
	_drum(one.node, 1.5, 0.03, 0.02 + one.course.height(one.tee), Look.toy_material(rim.lightened(0.35), 0.7), Vector3(one.tee.x, 0.0, one.tee.y))
	for piece: Piece in one.pieces:
		piece.node = Node3D.new()
		piece.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		piece.node.position = Vector3(piece.at.x, one.course.height(piece.at), piece.at.y)
		one.node.add_child(piece.node)
		if piece.kind == Kind.TRAIN:
			var train: MeshInstance3D = RoomKit.prop(piece.node, "train", Vector3.ZERO, 0.0, 1.25)
			var box: AABB = train.mesh.get_aabb()
			if box.size.x > box.size.z:
				train.rotation_degrees.y = 90.0
			train.scale = Vector3.ONE * (piece.size.y * 2.0 / maxf(box.size.x, box.size.z))
			for rail: float in [-0.45, 0.45]:
				Look.add_box(one.node, Vector3(0.14, 0.05, 13.0), Vector3(piece.at.x + rail, 0.03, 0.0), Color("8a6f5c"), false)
		else:
			var color := Color("f2cf5b") if piece.kind == Kind.POST else Color("ff8a5c")
			_drum(piece.node, piece.size.x, 1.1, 0.5, Look.toy_material(color, 0.45))
			_drum(piece.node, piece.size.x * 0.7, 0.1, 1.08, Look.toy_material(color.lightened(0.35), 0.45))


func _show_hole() -> void:
	for index: int in HOLES:
		holes[index].node.visible = index == hole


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
	_drum(node, CUP + 0.14, 0.05, 0.05, Look.toy_material(Color("fff6dc"), 0.6))
	_drum(node, CUP, 0.055, 0.055, Look.toy_material(Color("2a2140"), 0.9))
	Look.add_box(node, Vector3(0.1, 3.0, 0.1), Vector3(CUP + 0.05, 1.5, -0.3), Color("fff6dc"), false)
	Look.add_box(node, Vector3(1.2, 0.7, 0.06), Vector3(CUP + 0.65, 2.6, -0.3), Color("ff5a5a"), false)
	return node


## Everything that moves is a function of the clock.
func place_of(piece: Piece, when: float) -> Vector2:
	match piece.kind:
		Kind.TRAIN:
			return piece.at + piece.push * sin(when * 1.35)
		Kind.ORBIT:
			return piece.at + Vector2.from_angle(when * piece.push.y + piece.phase) * piece.push.x
	return piece.at


# ---- Rolling (host, and in the head of a computer player) -----------------------------------

## One step of one ball over the course. True when it dropped into the cup.
func _roll(state: PackedVector2Array, when: float, delta: float) -> bool:
	var here: Hole = holes[hole]
	var at: Vector2 = state[0]
	var speed: Vector2 = state[1]
	speed -= here.course.slope(at) * slope_pull * delta
	var to_cup: Vector2 = here.cup - at
	if to_cup.length() < DIP:
		speed += to_cup.normalized() * DIP_PULL * delta
		if speed.length() < 4.0:  # and it does not circle for ever
			speed = speed.lerp(to_cup.normalized() * speed.length(), 5.0 * delta)
	speed = speed.move_toward(Vector2.ZERO, (drag + speed.length() * drag_share) * delta)
	at += speed * delta
	for piece: Piece in here.pieces:
		var middle: Vector2 = place_of(piece, when)
		var way: Vector2 = at - middle
		var deep: float = BALL - way.length() + piece.size.x
		if piece.kind == Kind.TRAIN:
			way = at - (middle + way.clamp(-piece.size, piece.size))
			deep = BALL - way.length()
		if deep <= 0.0:
			continue
		var normal: Vector2 = way.normalized() if way.length() > 0.001 else Vector2.LEFT
		at += normal * deep
		var its_speed: Vector2 = (middle - place_of(piece, when - 0.02)) / 0.02 if piece.kind != Kind.POST else Vector2.ZERO
		var into: float = (speed - its_speed).dot(normal)
		if into < 0.0:
			speed -= normal * into * (1.0 + bounce)
	var over: float = here.course.edge(at) + BALL
	if over > 0.0:
		var normal: Vector2 = here.course.out(at)
		at -= normal * over
		var into: float = speed.dot(normal)
		if into > 0.0:
			speed -= normal * into * (1.0 + bounce)
	state[0] = at
	state[1] = speed
	return at.distance_to(here.cup) < CUP * 0.85 and speed.length() < catch_speed


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		alien.steered = true
		alien.pressed.connect(_on_press)
		points[seat] = 0
		_seen_points[seat] = 0
		_seen_places[seat] = 0
		_balls[seat] = Ball.new()
		_build_shell(alien)
	_tee_up()


func tick_host(delta: float) -> void:
	clock += delta
	match step:
		Step.AIM:
			_aim(delta)
			if clock >= aim_seconds:
				_putt()
		Step.ROLL:
			_roll_all(delta)
		Step.LOOK:
			if clock > _look_from + look_seconds and hole < HOLES - 1:
				hole += 1
				_tee_up()
	_show_aliens()


func _tee_up() -> void:
	step = Step.AIM
	clock = 0.0
	_in_cup = 0
	_gained.clear()
	for seat: int in _balls:
		var ball: Ball = _balls[seat]
		ball.at = holes[hole].tee
		ball.speed = Vector2.ZERO
		ball.angle = (holes[hole].course.route[1] - ball.at).angle()
		ball.power = -1.0
		ball.place = 0
		ball.nudged = false
		if Session.is_bot(seat):  # knows a good putt, but the hand is never as steady as the head
			var level: int = Session.cpu_level(seat)
			ball.plan = holes[hole].hint + Vector2(randfn(0.0, [0.26, 0.13, 0.05][level] as float), randfn(0.0, [0.2, 0.11, 0.045][level] as float))
			ball.plan.y = clampf(ball.plan.y, 0.05, 1.0)


func _aim(delta: float) -> void:
	for seat: int in _balls:
		var alien: Alien = alien_of(seat)
		var ball: Ball = _balls[seat]
		if alien == null or ball.power >= 0.0:
			continue
		if Session.is_bot(seat):
			ball.angle = rotate_toward(ball.angle, ball.plan.x, turn_speed * 0.6 * delta)
			if clock > aim_seconds - 2.4 + 0.25 * float(slot_of(seat) % 8) and absf(meter() - ball.plan.y) < 0.03:
				ball.angle = ball.plan.x
				ball.power = ball.plan.y
			continue
		var stick: Vector2 = alien.stick()
		if stick.length() > 0.25:
			ball.angle = rotate_toward(ball.angle, stick.angle(), turn_speed * minf(stick.length(), 1.0) * delta)


## 0 to 1 and back, the same for everybody.
func meter() -> float:
	return pingpong(clock * meter_speed * 2.0, 1.0)


func _on_press(alien: Alien, action: String) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	var ball: Ball = _balls[alien.player_index]
	if step == Step.AIM and action == "jump" and ball.power < 0.0:
		ball.power = meter()
	elif step == Step.ROLL and action in ["shove", "jump"] and not ball.nudged and ball.place == 0 and clock > aim_seconds + 0.25:
		var way: Vector2 = alien.stick()
		if way.length() < 0.3:
			way = ball.speed.normalized()
		ball.nudged = true
		ball.speed += way.normalized() * nudge


func _putt() -> void:
	step = Step.ROLL
	for seat: int in _balls:
		var ball: Ball = _balls[seat]
		if ball.power < 0.0:
			ball.power = 0.5
			if Session.is_bot(seat):
				ball.angle = ball.plan.x
				ball.power = ball.plan.y
		ball.speed = Vector2.from_angle(ball.angle) * lerpf(slowest, fastest, ball.power)


func _roll_all(delta: float) -> void:
	var moving: bool = false
	var rolling: int = 0
	for seat: int in _balls:
		var ball: Ball = _balls[seat]
		if ball.place > 0 or alien_of(seat) == null:
			continue
		var state := PackedVector2Array([ball.at, ball.speed])
		var dropped: bool = _roll(state, clock, delta)
		var moved: float = state[0].distance_to(ball.at)
		ball.at = state[0]
		ball.speed = state[1]
		if dropped:
			_in_cup += 1
			ball.place = _in_cup
			ball.at = holes[hole].cup
			ball.speed = Vector2.ZERO
			continue
		rolling += 1
		moving = moving or moved > 0.15 * delta
	if (not moving and clock > aim_seconds + 0.6) or rolling == 0 or clock > aim_seconds + roll_limit:
		_score_hole()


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
	var course: PuttCourse = holes[hole].course
	missed.sort_custom(func(a: int, b: int) -> bool: return course.way_left(_balls[a].at) < course.way_left(_balls[b].at))
	for index: int in missed.size():
		_gained[missed[index]] = maxi(3 - index, 0)
	for seat: int in _gained:
		if hole == HOLES - 1:
			_gained[seat] = (_gained[seat] as int) * 2
		points[seat] = (points[seat] as int) + (_gained[seat] as int)


func is_over() -> bool:
	return hole == HOLES - 1 and step == Step.LOOK and clock > _look_from + look_seconds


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
		alien.global_position = Vector3(ball.at.x, holes[hole].course.height(ball.at) - (0.55 if ball.place > 0 else 0.0), ball.at.y)
		if step == Step.AIM and not Session.is_bot(seat) and ball.power < 0.0 and Net.mode == Net.Mode.LOCAL:
			alien.set_facing(Vector3(cos(ball.angle), 0.0, sin(ball.angle)))
		elif ball.speed.length() > 0.3:
			alien.set_facing(Vector3(ball.speed.x, 0.0, ball.speed.y))


func collect_state() -> Dictionary:
	var aims := PackedFloat32Array()
	var extra := PackedByteArray()
	for seat: int in _balls:
		var ball: Ball = _balls[seat]
		aims.append_array([snappedf(ball.angle, 0.005), snappedf(ball.power, 0.01)])
		extra.append_array([seat, ball.place, int(ball.nudged)])
	return {"h": hole, "s": step, "c": clock, "a": aims, "e": extra, "p": points, "g": _gained}


func apply_state(game_state: Dictionary) -> void:
	hole = clampi(game_state.get("h", hole) as int, 0, HOLES - 1)
	step = game_state.get("s", step) as Step
	clock = game_state.get("c", clock) as float
	points = game_state.get("p", points) as Dictionary
	_gained = game_state.get("g", _gained) as Dictionary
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

## How far from the cup this putt ends. 0 = in. Used to find the hint of a hole, and by the tests.
func imagine(idea: Vector2, delta: float = 1.0 / 60.0) -> float:
	var state := PackedVector2Array([holes[hole].tee, Vector2.from_angle(idea.x) * lerpf(slowest, fastest, idea.y)])
	var when: float = aim_seconds
	while when < aim_seconds + roll_limit:
		when += delta
		var before: Vector2 = state[0]
		if _roll(state, when, delta):
			return 0.0
		if state[0].distance_to(before) < 0.15 * delta and when > aim_seconds + 0.6:
			break
	return holes[hole].course.way_left(state[0]) + 0.5


func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING or step != Step.ROLL:
		return
	# The nudge: when it is rolling out close to the cup, toward the cup.
	var ball: Ball = _balls[alien.player_index]
	var way: Vector2 = holes[hole].cup - ball.at
	if not ball.nudged and ball.place == 0 and ball.speed.length() < 2.5 and way.length() < bot.by_level(1.6, 2.8, 3.8) and way.length() > 0.5:
		bot.steer(way.normalized())
		if randf() < bot.by_level(0.02, 0.08, 0.2):
			alien.queue_action("shove")


# ---- The picture ---------------------------------------------------------------------------

## Whose ball the camera follows: yours. With several people at one screen it shows the whole hole instead.
func _watched() -> int:
	var mine: Array[int] = []
	for alien: Alien in net_world.alien_list():
		if is_me(alien):
			mine.append(alien.player_index)
	if mine.size() == 1:
		return mine[0]
	return seats()[0] if mine.is_empty() and not seats().is_empty() else -1


func _process(delta: float) -> void:
	if not holes[hole].node.visible:
		_show_hole()
	if not is_authority() and phase == Phase.PLAYING:
		clock += delta
	var here: Hole = holes[hole]
	_cup_node.position = Vector3(here.cup.x, here.course.height(here.cup), here.cup.y)
	for piece: Piece in here.pieces:
		if piece.kind != Kind.POST:
			var at: Vector2 = place_of(piece, clock)
			piece.node.position = Vector3(at.x, here.course.height(at) + 0.03, at.y)
		if piece.kind == Kind.TRAIN:
			piece.node.rotation.y = 0.0 if cos(clock * 1.35) > 0.0 else PI
	_move_camera(delta)
	for alien: Alien in net_world.alien_list():
		_draw_player(alien, delta)
	_sound_putts()


## A clack for the putt, a bump for a nudge, and something quiet when your own ball did not make it.
func _sound_putts() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var nudged: bool = _balls[seat].nudged
		if nudged and not (_heard_nudge.get(seat, false) as bool):
			Sfx.play("bump", -6.0 if is_me(alien) else -14.0, 1.2)
		_heard_nudge[seat] = nudged
	if step == _heard_step:
		return
	_heard_step = step
	if step == Step.ROLL:
		Sfx.play("clack", -7.0, 0.8)
	elif step == Step.LOOK and net_world.alien_list().any(func(alien: Alien) -> bool: return is_me(alien) and _balls[alien.player_index].place == 0):
		Sfx.play("steal", -12.0, 0.7)


## The whole hole first, then your ball with some of the way ahead of it.
func _move_camera(delta: float) -> void:
	var seat: int = _watched()
	var goal: Vector3 = camera_target()
	var far: float = camera_far
	if phase == Phase.INTRO:
		goal = Vector3(-7.0, 0.0, 1.5)
		far = lerpf(camera_near, camera_far, 0.3)
	elif seat >= 0 and phase == Phase.PLAYING and not (step == Step.AIM and clock < overview_seconds):
		var at: Vector3 = alien_of(seat).picture_position()
		var cup := Vector3(holes[hole].cup.x, 0.0, holes[hole].cup.y)
		goal = at + ((cup - at) * 0.42).limit_length(6.0) * Vector3(1.0, 0.0, 1.0)
		goal.z = clampf(goal.z, -3.2, 3.6)
		far = camera_near
	var halflife: float = 0.26 if step == Step.AIM else 0.15
	_eye = _eye_glide.to(goal, halflife, delta)
	_eye_far = _far_glide.smooth(far / camera_far, halflife, delta)
	_camera_home = _eye + _back * camera_far * _eye_far
	var lens := _camera.attributes as CameraAttributesPractical
	if lens != null:
		lens.dof_blur_near_distance = maxf(camera_far * _eye_far - 11.0, 0.5)
		lens.dof_blur_far_distance = camera_far * _eye_far + 12.0


func _draw_player(alien: Alien, delta: float) -> void:
	var seat: int = alien.player_index
	var ball: Ball = _balls[seat]
	var at: Vector3 = alien.picture_position()
	var shell: MeshInstance3D = _shells[seat]
	var moved: Vector3 = at - (shell.get_meta("was", at) as Vector3)
	shell.set_meta("was", at)
	if moved.length() > 0.001 and moved.length() < 1.0:
		shell.global_basis = (Basis(Vector3(moved.z, 0.0, -moved.x).normalized(), moved.length() / BALL) * shell.global_basis).orthonormalized()
	shell.global_position = at + Vector3(0.0, 0.56, 0.0)
	var mine: bool = is_me(alien)
	# On the tee everybody sits in the same spot: there you see only your own ball.
	var shown: bool = phase != Phase.PLAYING or mine or seat == _watched() or step != Step.AIM
	alien.picture().visible = shown
	shell.visible = shown
	var sticker: Label3D = _stickers[seat]
	sticker.visible = shown
	sticker.position = at + Vector3(0.0, 0.36, 0.86)
	var aiming: bool = mine and step == Step.AIM and phase == Phase.PLAYING
	var arrow: Node3D = _arrows[seat]
	arrow.visible = aiming
	arrow.position = Vector3(at.x, at.y + 0.16, at.z)
	arrow.rotation.y = lerp_angle(arrow.rotation.y, -ball.angle, 1.0 - exp(-22.0 * delta))
	var bar: TimingBar = _meters[seat]
	bar.visible = aiming
	if aiming:
		var power: float = ball.power if ball.power >= 0.0 else meter()
		arrow.scale.x = 0.45 + power * 0.9
		bar.global_basis = _camera.global_basis
		bar.global_position = at + Vector3(0.0, 2.3, 0.0)
		bar.show_power(power, "POWER" if ball.power < 0.0 else "SET!")
	alien.set_tag(str(points.get(seat, 0)) if shown and not aiming else "", seat_color(seat).lightened(0.35), 1.85)
	if ball.place != (_seen_places[seat] as int):
		_seen_places[seat] = ball.place
		if ball.place > 0:
			Fx.burst(self, at + Vector3(0.0, 0.8, 0.0), seat_color(seat), 22, 7.0)
			Fx.popup(self, at + Vector3(0.0, 1.9, 0.0), "FIRST!" if ball.place == 1 else "IN!", Brand.TITLE, 110)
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
	var sticker: Label3D = add_shape(self, seat, 0.42, seat_color(seat).lightened(0.45))
	sticker.rotation = Vector3.ZERO
	sticker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sticker.outline_size = 30
	sticker.outline_modulate = Brand.OUTLINE
	_stickers[seat] = sticker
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
