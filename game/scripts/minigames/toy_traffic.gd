class_name ToyTraffic
extends Minigame
## Toy Traffic: a busy toy road. Parcels land between the lanes; grab them, but look both ways.
## Getting run over costs a parcel, and whoever shoved you there gets one. Every ten seconds
## the siren goes and all the traffic turns round. No jumping here! Now and then a big parcel lands
## in the middle of the road: the longer it lies there, the more it is worth.

const GAME_SECONDS: float = 60.0
const PITCH: float = 1.9  # from one lane to the next
const LANE_COUNTS: Array[int] = [6, 6, 6, 7, 7, 8, 8]  # for 2 to 8 players
const LANE_HALF: float = 0.7
const TURN_EVERY: float = 10.0
const SIREN: float = 1.3
const BLAME: float = 1.6  # a shove this long before the crash gets the parcel
## [toy, size, half length, speed share, turn so that it looks along +x]
const TOYS: Array = [["train", 0.74, 1.1, 0.8, 0.0], ["slipper", 0.92, 0.74, 1.35, 90.0], ["duck", 0.7, 0.63, 1.0, 90.0], ["ball", 0.63, 0.56, 1.15, 0.0]]


class Car extends RefCounted:
	var id: int = 0
	var kind: int = 0
	var lane: int = 0
	var x: float = 0.0
	var speed: float = 0.0
	var picture: Node3D
	var shown: float = 0.0


@export var parcel_every: float = 1.7  ## seconds between two parcels, for up to four players
@export var big_every: float = 11.0  ## seconds until the next big parcel
@export var big_grows: float = 1.6  ## seconds in which a big parcel becomes worth one more
@export var big_from: int = 2
@export var big_most: int = 6

var parcels: Dictionary = {}
var way: float = 1.0
var _cars: Array[Car] = []
var _drawn_cars: Array[Car] = []  # those with a picture
var _next_id: int = 0
var _clocks: Array[float] = [0.6, 1.7, 1.1, 2.4, 0.9, 2.0, 1.4, 0.7]
var _elapsed: float = 0.0
var _turn_in: float = TURN_EVERY
var _boxes: Dictionary[int, Vector3] = {}
var _next_box: int = 0
var _box_clock: float = 0.0
var _box_nodes: Dictionary[int, Node3D] = {}
var _big: Vector3 = Vector3.INF  # where the big parcel lies
var _big_age: float = 0.0
var _big_clock: float = 7.0
var _big_node: Node3D
var _big_label: Label3D
var _seen: Dictionary = {}
var _hit_wait: Dictionary = {}
var _blame: Dictionary = {}  # victim seat -> [who shoved, when]
var _seen_way: float = 1.0
var _seen_siren: bool = false
var _arrows: Array[Node3D] = []


func allows_catch() -> bool:
	return true


func title() -> String:
	return "TOY TRAFFIC"


func rules() -> String:
	return "Grab the most parcels, and don't get run over!\nThe big one is worth more the longer it lies there. Shove a rival into the traffic to steal one."


func controls() -> Array:
	return [["move", "Move"], ["shove", "Shove"], ["lunge", "Dive"]]


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "race"


func camera_from() -> Vector3:
	return Vector3(0.0, 14.4, 14.6) * by_crowd(1.22, 1.22, 1.22, 1.46)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.0, 0.2)


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var near: int = maxi(ceili(float(crowd) / 2.0), 2)  # the others start across the road
	var far: int = maxi(crowd - near, 1)
	var apart: float = 6.0 if near == 2 else 2.0 * (half_x() - 1.4) / float(near - 1)
	for index: int in crowd:
		var row: int = near if index < near else far
		var place: int = index if index < near else index - near
		spots.append(Vector3((float(place) - float(row - 1) / 2.0) * apart, 0.1, kerb() if index < near else -kerb()))
	return spots


func half_x() -> float:
	return by_crowd(8.2, 8.2, 8.2, 10.2)


func lane_count() -> int:
	return LANE_COUNTS[crowd - 2]


func lane_z(lane: int) -> float:
	return (float(lane) - float(lane_count() - 1) / 2.0) * PITCH


## The middle of the pavement.
func kerb() -> float:
	return half_z() - 0.7


func half_z() -> float:
	return PITCH * float(lane_count()) / 2.0 + 1.28


## Where toys appear and vanish, just off the screen.
func far_x() -> float:
	return by_crowd(20.0, 20.0, 20.0, 24.0)


func build_world() -> void:
	RoomKit.corner(self, -0.3, RoomKit.WALL_Z, [Color("7f9dc6"), Color("8aa8d0"), Color("fbe6ae")], [
			["bed", Vector3(-6.0, 0.0, -12.6), 0.0, 1.2, 0.2], ["bunny", Vector3(3.4, 0.0, -10.6), -6.0, 1.3, 0.1],
			["mushroom_lamp", Vector3(9.0, 0.0, -10.4), 0.0, 1.5, 0.0], ["toy_box", Vector3(14.0, 0.0, -9.6), -24.0, 1.3, 0.2],
			["books", Vector3(-13.6, 0.0, -9.6), 20.0, 1.4, 0.2]])
	# Two pavements and six to eight lanes of paper road that runs off the screen on both sides.
	var long: float = far_x() * 2.0 + 4.4
	var road: float = half_z() * 2.0 - 2.2
	Look.add_box(self, Vector3(long, 0.3, 1.5), Vector3(0.0, -0.15, half_z() - 0.65), Color("f3dfb8"))
	Look.add_box(self, Vector3(long, 0.3, 1.5), Vector3(0.0, -0.15, -half_z() + 0.65), Color("f3dfb8"))
	Look.add_box(self, Vector3(long, 0.26, road), Vector3(0.0, -0.13, 0.0), Color("5d6480"))
	for line: int in lane_count() - 1:
		for dash: int in 25:
			Look.add_box(self, Vector3(1.1, 0.02, 0.12), Vector3((float(dash) - 12.0) * 2.1, 0.01, lane_z(line) + PITCH / 2.0), Color("fff6dc"), false)
	for lane: int in lane_count():
		for index: int in 3:
			_arrows.append(_arrow(Vector3((float(index) - 1.0) * 5.6, 0.015, lane_z(lane))))
	for side: float in [-1.0, 1.0]:
		_wall(Vector3(half_x() * 2.0, 3.0, 0.5), Vector3(0.0, 1.5, (half_z() + 0.3) * side))
		_wall(Vector3(0.5, 3.0, half_z() * 2.0), Vector3((half_x() + 0.25) * side, 1.5, 0.0))
	for x: float in [-half_x(), half_x()]:  # chalk lines show where the sides are
		Look.add_box(self, Vector3(0.12, 0.02, road), Vector3(x, 0.012, 0.0), Color("ff9a7a"), false)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		parcels[alien.player_index] = 0
		_seen[alien.player_index] = 0
		alien.jump_scale = 0.0
		alien.safe_after_hit = 0.8
		alien.hit_landed.connect(func(from: Alien, victim: Alien) -> void: _blame[victim.player_index] = [from.player_index, _elapsed])


func tick_host(delta: float) -> void:
	_elapsed += delta
	_turn_in -= delta
	if _turn_in <= 0.0:
		_turn_in = TURN_EVERY
		way = -way
	_drive(delta)
	_box_clock -= delta
	if _box_clock <= 0.0 and _boxes.size() < int(by_crowd(2.0, 3.0, 3.0, 5.0)):
		_box_clock = parcel_every * by_crowd(1.0, 1.0, 1.0, 0.6)
		_boxes[_next_box] = Vector3(randf_range(1.2 - half_x(), half_x() - 1.2), 0.0, lane_z(randi() % lane_count()) + randf_range(-0.4, 0.4))
		_next_box += 1
	_tend_big(delta)
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		_hit_wait[seat] = maxf((_hit_wait.get(seat, 0.0) as float) - delta, 0.0)
		for id: int in _boxes.keys():
			if ((_boxes[id] - alien.global_position) * Vector3(1.0, 0.0, 1.0)).length() < 0.85 and not alien.is_stunned():
				_boxes.erase(id)
				parcels[seat] = (parcels[seat] as int) + 1
		if _big.is_finite() and ((_big - alien.global_position) * Vector3(1.0, 0.0, 1.0)).length() < 1.15 and not alien.is_stunned():
			parcels[seat] = (parcels[seat] as int) + big_worth()
			_big = Vector3.INF
		if (_hit_wait[seat] as float) <= 0.0:
			_check_crash(alien)


## One big parcel at a time, always near the middle of the road.
func _tend_big(delta: float) -> void:
	if _big.is_finite():
		_big_age += delta
		return
	_big_clock -= delta
	if _big_clock <= 0.0:
		_big_clock = big_every
		_big_age = 0.0
		_big = Vector3(randf_range(-0.45, 0.45) * half_x(), 0.0, lane_z(lane_count() / 2 - randi() % 2))


func big_worth() -> int:
	return mini(big_from + int(_big_age / big_grows), big_most)


## Cars stop for the siren and then drive back the way they came.
func _drive(delta: float) -> void:
	var stopping: bool = _turn_in < SIREN
	var pace: float = lerpf(6.0, 9.5, _elapsed / GAME_SECONDS)
	for car: Car in _cars.duplicate():
		var kind: Array = TOYS[car.kind]
		var wanted: float = 0.0 if stopping else way * _lane_way(car.lane) * pace * (kind[3] as float)
		# Nobody drives through the one in front.
		for other: Car in _cars:
			var ahead: float = (other.x - car.x) * signf(wanted)
			if other != car and other.lane == car.lane and ahead > 0.0 and ahead < (kind[2] as float) + (TOYS[other.kind][2] as float) + 0.8:
				wanted = signf(wanted) * minf(absf(wanted), absf(other.speed))
		car.speed = move_toward(car.speed, wanted, 16.0 * delta)
		car.x += car.speed * delta
		if absf(car.x) > far_x() + 1.0:
			_cars.erase(car)
	for lane: int in lane_count():
		_clocks[lane] -= delta
		if _clocks[lane] <= 0.0 and not stopping:
			_clocks[lane] = randf_range(1.9, 3.8) * lerpf(1.15, 0.75, _elapsed / GAME_SECONDS)
			var car := Car.new()
			car.id = _next_id
			_next_id += 1
			car.kind = randi() % TOYS.size()
			car.lane = lane
			car.x = -far_x() * way * _lane_way(lane)
			car.speed = way * _lane_way(lane) * pace * (TOYS[car.kind][3] as float)
			_cars.append(car)


## The near lanes go one way, the far ones the other.
func _lane_way(lane: int) -> float:
	return 1.0 if lane >= lane_count() / 2 else -1.0


func _check_crash(alien: Alien) -> void:
	for car: Car in _cars:
		if absf(alien.global_position.z - lane_z(car.lane)) > LANE_HALF or absf(car.speed) < 1.5:
			continue
		if absf(alien.global_position.x - car.x) > (TOYS[car.kind][2] as float) + 0.35:
			continue
		var seat: int = alien.player_index
		_hit_wait[seat] = 1.5
		alien.drop_guard()
		alien.receive_shove(Vector3(signf(car.speed) * 4.5, 0.0, signf(alien.global_position.z - lane_z(car.lane) + randf_range(-0.2, 0.2)) * 9.0))
		var lost: int = mini(parcels[seat] as int, 1)
		parcels[seat] = (parcels[seat] as int) - lost
		var blame: Array = _blame.get(seat, [])
		if not blame.is_empty() and _elapsed - (blame[1] as float) < BLAME:
			parcels[blame[0]] = (parcels[blame[0]] as int) + 1
		return


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(parcels[seat] as int)
	return result


func shout() -> String:
	return "TURN AROUND!" if _turn_in < SIREN and _turn_in > 0.4 else ""


func collect_state() -> Dictionary:
	var cars := PackedFloat32Array()
	for car: Car in _cars:
		cars.append_array([car.id, car.kind, car.lane, car.x, car.speed])
	return {"c": cars, "b": _boxes, "p": parcels, "t": _elapsed, "u": _turn_in, "w": way, "g": _big if _big.is_finite() else Vector3(0.0, -1.0, 0.0), "a": _big_age}


func apply_state(game_state: Dictionary) -> void:
	_elapsed = game_state.get("t", _elapsed) as float
	_turn_in = game_state.get("u", _turn_in) as float
	way = game_state.get("w", way) as float
	parcels = game_state.get("p", parcels) as Dictionary
	_big = game_state.get("g", _big) as Vector3
	if _big.y < -0.5:
		_big = Vector3.INF
	_big_age = game_state.get("a", _big_age) as float
	_boxes.assign(game_state.get("b", {}) as Dictionary)
	var cars: PackedFloat32Array = game_state.get("c", PackedFloat32Array())
	var kept: Array[Car] = []
	for at: int in range(0, cars.size() - 4, 5):
		var found: Car = null
		for car: Car in _cars:
			if car.id == int(cars[at]):
				found = car
		if found == null:
			found = Car.new()
			found.id = int(cars[at])
			found.kind = int(cars[at + 1])
			found.lane = int(cars[at + 2])
		found.x = cars[at + 3]
		found.speed = cars[at + 4]
		kept.append(found)
	for car: Car in _cars:
		if not kept.has(car) and car.picture != null:
			car.picture.queue_free()
	_cars = kept


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	bot.effort = bot.by_level(0.75, 0.9, 1.0)
	var at: Vector3 = alien.global_position
	var goal: Vector3 = Vector3(at.x, 0.0, signf(at.z + 0.01) * kerb())
	var best: float = INF
	for id: int in _boxes:
		var away: float = _boxes[id].distance_to(at)
		for other: Alien in net_world.alien_list():
			if other != alien and other.global_position.distance_to(_boxes[id]) < away - 0.5:
				away += 3.0
		if away < best:
			best = away
			goal = _boxes[id]
	if _big.is_finite():  # worth a longer walk, and worth waiting for
		var gap: float = _big.distance_to(at)
		if gap - 1.5 * float(big_worth()) < best:
			goal = _big
	var step: Vector3 = ((goal - at) * Vector3(1.0, 0.0, 1.0)).limit_length(1.0)
	# Look both ways: is something coming where I am, or where I am about to be?
	var look: float = bot.by_level(0.26, 0.5, 0.65)
	var here: bool = _danger(at, look)
	var there: bool = _danger(at + step * 1.2, look)
	if here:
		var up: bool = _danger(at + Vector3(0.0, 0.0, -1.5), look)
		var down: bool = _danger(at + Vector3(0.0, 0.0, 1.5), look)
		var side: float = -1.0 if (down and not up) or (up == down and step.z < 0.0) else 1.0
		bot.steer(Vector2(0.0, side))
		if not up or not down:
			return
		return
	if there:
		bot.steer(Vector2(step.x * 0.3, 0.0))
	else:
		bot.steer(Vector2(step.x, step.z))
	for other: Alien in net_world.alien_list():
		var offset: Vector3 = (other.global_position - at) * Vector3(1.0, 0.0, 1.0)
		if other != alien and offset.length() < 1.5 and alien.facing().dot(offset.normalized()) > 0.5:
			if _danger(other.global_position + offset.normalized() * 1.8, 0.7) or randf() < 0.01:
				bot.press("shove", 1.4)


func _danger(at: Vector3, seconds: float) -> bool:
	for car: Car in _cars:
		if absf(at.z - lane_z(car.lane)) > LANE_HALF + 0.15:
			continue
		var gap: float = (at.x - car.x) * signf(car.speed)
		var reach: float = (TOYS[car.kind][2] as float) + 0.5
		if gap > -reach and gap < reach + absf(car.speed) * seconds:
			return true
	return false


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	var time: float = Time.get_ticks_msec() * 0.001
	var siren: bool = _turn_in < SIREN and phase == Phase.PLAYING
	if siren != _seen_siren:
		_seen_siren = siren
		if siren:
			Sfx.play("go", -5.0, 0.75)
	for index: int in _arrows.size():
		var arrow: Node3D = _arrows[index]
		var goal: float = 0.0 if way * _lane_way(index / 3) > 0.0 else PI
		arrow.rotation.y = lerp_angle(arrow.rotation.y, goal, 1.0 - exp(-8.0 * delta))
		arrow.scale = Vector3.ONE * (1.0 + (0.25 * sin(time * 20.0) if siren else 0.0))
	for index: int in range(_drawn_cars.size() - 1, -1, -1):
		var gone: Car = _drawn_cars[index]
		if _cars.has(gone):
			continue
		_drawn_cars.remove_at(index)
		if is_instance_valid(gone.picture):
			gone.picture.queue_free()
	for car: Car in _cars:
		if car.picture == null:
			car.picture = Node3D.new()
			car.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			_drawn_cars.append(car)
			add_child(car.picture)
			var kind: Array = TOYS[car.kind]
			RoomKit.prop(car.picture, kind[0] as String, Vector3.ZERO, kind[4] as float, kind[1] as float)
			car.shown = car.x
			car.picture.rotation.y = 0.0 if car.speed > 0.0 else PI
		car.shown = lerpf(car.shown + car.speed * delta, car.x, 1.0 - exp(-20.0 * delta))
		var hop: float = absf(sin(car.shown * 1.7)) * 0.10
		car.picture.position = Vector3(car.shown, hop, lane_z(car.lane))
		if car.kind == 3:
			car.picture.rotation.y = 0.0
			(car.picture.get_child(0) as Node3D).position.y = 0.0
		elif absf(car.speed) > 0.5:
			car.picture.rotation.y = lerp_angle(car.picture.rotation.y, 0.0 if car.speed > 0.0 else PI, 1.0 - exp(-10.0 * delta))
	_draw_boxes(time)
	_draw_big(time, delta)
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var now: int = parcels.get(seat, 0)
		var change: int = now - (_seen.get(seat, 0) as int)
		if change != 0:
			_seen[seat] = now
			Fx.popup(self, alien.picture_position() + Vector3(0.0, 1.7, 0.0), "%+d" % change, Brand.TITLE if change > 0 else Color("ff8a7a"), 90)
			Sfx.play("pick" if change > 0 else "smash", -4.0)
		alien.set_tag(str(now), seat_color(seat).lightened(0.35))


func _draw_big(time: float, delta: float) -> void:
	if not _big.is_finite():
		if _big_node != null:
			Fx.burst(self, _big_node.position, Color("ffd07a"), 34, 8.0)
			Fx.ring(self, _big_node.position, Brand.TITLE, 3.0, 0.5)
			Sfx.play("score", -2.0)
			_big_node.queue_free()
			_big_node = null
		return
	if _big_node == null:
		_big_node = _parcel(Color("7d6bff"), Color("ffd84a"))
		_big_node.position = _big
		_big_node.scale = Vector3.ONE * 0.1
		_big_label = Label3D.new()
		_big_label.font = load("res://assets/fonts/fredoka_bold.tres")
		_big_label.font_size = 150
		_big_label.outline_size = 36
		_big_label.pixel_size = 0.0085
		_big_label.modulate = Brand.TITLE
		_big_label.outline_modulate = Brand.OUTLINE
		_big_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_big_label.no_depth_test = true
		_big_label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_big_node.add_child(_big_label)
		Fx.ring(self, _big, Color("ffd84a"), 3.4, 0.6)
		Sfx.play("go", -6.0, 1.3)
	var size: float = 1.5 + 0.22 * float(big_worth() - big_from)
	_big_node.scale = _big_node.scale.lerp(Vector3.ONE * size, 1.0 - exp(-6.0 * delta))
	_big_node.position.y = 0.36 * size + 0.08 * sin(time * 3.0)
	_big_node.rotation.y = time * 0.8
	_big_label.position.y = 0.75
	if _big_label.text != "+%d" % big_worth():
		_big_label.text = "+%d" % big_worth()
		Fx.ring(self, _big, Color("ffd84a"), 1.6, 0.35)


func _parcel(paper: Color, ribbon: Color) -> Node3D:
	var node := Node3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	for part: Array in [[Vector3(0.62, 0.5, 0.62), paper], [Vector3(0.66, 0.52, 0.16), ribbon], [Vector3(0.16, 0.52, 0.66), ribbon]]:
		var box := MeshInstance3D.new()
		box.mesh = Look.rounded_box(part[0] as Vector3, 0.06)
		var paint: StandardMaterial3D = Look.toy_material(part[1] as Color, 0.5)
		paint.emission_enabled = true
		paint.emission = part[1] as Color
		paint.emission_energy_multiplier = 0.35
		box.material_override = paint
		node.add_child(box)
	return node


func _draw_boxes(time: float) -> void:
	for id: int in _box_nodes.keys():
		if not _boxes.has(id):
			Fx.burst(self, _box_nodes[id].position, Color("ffd07a"), 12, 5.0)
			_box_nodes[id].queue_free()
			_box_nodes.erase(id)
	for id: int in _boxes:
		if not _box_nodes.has(id):
			var node: Node3D = _parcel(Color("f2b84b"), Color("e4574f"))
			node.position = _boxes[id]
			Fx.ring(self, _boxes[id], Brand.TITLE, 1.4, 0.4)
			_box_nodes[id] = node
		_box_nodes[id].position.y = 0.45 + sin(time * 3.0 + float(id)) * 0.1
		_box_nodes[id].rotation.y = time * 1.2


func _arrow(at: Vector3) -> Node3D:
	var holder := Node3D.new()
	holder.position = at
	holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(holder)
	for side: float in [-1.0, 1.0]:
		var bar := MeshInstance3D.new()
		bar.mesh = Look.rounded_box(Vector3(0.85, 0.02, 0.2), 0.01)
		var paint := Look.toy_material(Color("8d95b5"), 0.7)
		bar.material_override = paint
		bar.position = Vector3(0.0, 0.0, side * 0.27)
		bar.rotation.y = side * 0.75
		holder.add_child(bar)
	return holder


func _wall(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at
	add_child(body)
