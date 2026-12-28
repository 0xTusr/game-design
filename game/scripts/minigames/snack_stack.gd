class_name SnackStack
extends Rounds
## Snack Stack: a race to build a sandwich by the recipe. Everybody has the same one. Fetch the food in the right
## order, it lies all over the arena, and bring the finished sandwich to your own plate. Whoever does that first wins
## the round, and two rounds win the game. Bombs fall on their shadow and cost you the top of your stack.

enum Food { BREAD, LETTUCE, TOMATO, CHEESE, HAM, EGG }

const NAMES: Array[String] = ["Bread", "Lettuce", "Tomato", "Cheese", "Ham", "Egg"]
const COLORS: Array[Color] = [Color("e0a964"), Color("8acb66"), Color("ee5a4c"), Color("ffc93c"), Color("f39db0"), Color("fff3d6")]
const HEAD: float = 1.12  # height of the first layer above the feet
const LAYER: float = 0.19
const TAKE: float = 0.95  # this close and you have it
const PLATE: float = 1.15
const FALL_FROM: float = 11.0

@export_group("Snack Stack")
## Layers of the first recipe, with both slices of bread. Every next round has one more.
@export_range(4, 9) var recipe_length: int = 6
## Seconds until a piece of food that was taken lies somewhere else.
@export_range(0.0, 6.0, 0.1) var food_back: float = 1.2
## Seconds between two bombs, at the start of a round and at its end (for four players, more players get more).
@export_range(0.3, 8.0, 0.1) var bomb_every: float = 2.6
@export_range(0.3, 8.0, 0.1) var bomb_every_late: float = 1.3
## Seconds you see its shadow before it lands.
@export_range(0.5, 4.0, 0.1) var bomb_fall: float = 1.6
@export_range(0.8, 4.0, 0.1) var bomb_radius: float = 1.9
## Layers a bomb takes off your sandwich.
@export_range(1, 9) var bomb_takes: int = 2
## Share of the bombs that come down close to somebody. The rest fall anywhere.
@export_range(0.0, 1.0, 0.05) var bomb_aims: float = 0.55
## Every layer on your head makes you this much slower.
@export_range(0.0, 0.08, 0.005) var slow_per_layer: float = 0.012
## How far the camera stands back. 1 = just the arena.
@export_range(0.7, 1.6, 0.02) var camera_out: float = 1.0
@export_group("")


class Piece extends RefCounted:
	var kind: int = 0
	var at: Vector2 = Vector2.ZERO
	var away: float = 0.0  # seconds until it is back
	var node: Node3D
	var halo: MeshInstance3D


class Bomb extends RefCounted:
	var id: int = 0
	var at: Vector2 = Vector2.ZERO
	var age: float = 0.0
	var node: Node3D
	var shadow: MeshInstance3D


class Stack extends RefCounted:
	var count: int = 0  # layers so far: always the first ones of the recipe
	var since: float = 0.0  # when it got its last layer
	var holder: Node3D
	var next: Node3D  # what comes next, floating over your own head
	var shown: int = 0
	var shown_next: int = -1
	var lean: Vector2 = Vector2.ZERO
	var lean_speed: Vector2 = Vector2.ZERO
	var last_velocity: Vector2 = Vector2.ZERO


var recipe := PackedByteArray()
## Whoever brought a whole sandwich to the plate this round, -1 = nobody yet.
var served: int = -1
var _stacks: Dictionary[int, Stack] = {}
var _pieces: Array[Piece] = []
var _bombs: Array[Bomb] = []
var _drawn_bombs: Array[Bomb] = []  # those with a picture, also the ones that just went off
var _things: Array[Array] = []  # what stands in the way: [middle, radius]
var _next_id: int = 0
var _bomb_clock: float = 3.0
var _plates: Array[Vector3] = []
var _card: VBoxContainer
var _card_rows: Array[Label] = []
var _card_shows: String = ""
var _seen_served: int = -1
var _bot_wait: Dictionary = {}


func _init() -> void:
	best_of_three = true
	round_seconds = 50.0


func allows_block() -> bool:
	return false


func title() -> String:
	return "SNACK STACK"


func rules() -> String:
	return "Build the sandwich on the card!\nFetch the food in the right order, then run to your plate.\nA bomb knocks off your top layer.\nBest of three."


func controls() -> Array:
	return [["move", "Move"], ["lunge", "Dive"], ["jump", "Jump"]]


func mood() -> String:
	return "bench"


func camera_from() -> Vector3:
	return Vector3(0.0, 15.4, 17.6) * by_crowd(0.98, 1.02, 1.06, 1.26) * camera_out


func camera_target() -> Vector3:
	return Vector3(0.0, 0.4, 0.5)


func room_size() -> float:
	return by_crowd(1.2, 1.2, 1.25, 1.5)


func start_ring() -> float:
	return by_crowd(1.6, 1.8, 2.0, 3.0)


func spawn_points() -> Array[Vector3]:
	return ring_of_spots(start_ring())


## Half the width and depth of the picnic mat.
func half() -> Vector2:
	return Vector2(by_crowd(9.2, 9.8, 10.4, 12.6), by_crowd(6.6, 7.0, 7.4, 8.8))


func _plate_spots() -> Array[Vector3]:
	if crowd == 2:
		return [Vector3(1.6 - half().x, 0.1, 0.0), Vector3(half().x - 1.6, 0.1, 0.0)]
	if crowd == 4:
		var w: float = half().x - 1.6
		var d: float = half().y - 1.6
		return [Vector3(-w, 0.1, d), Vector3(-w, 0.1, -d), Vector3(w, 0.1, -d), Vector3(w, 0.1, d)]
	return oval_of_spots(half().x - 1.5, half().y - 1.5)


func build_world() -> void:
	RoomKit.corner(self, Look.BEDROOM_FLOOR, RoomKit.WALL_Z - 2.0, [Color("c98f6a"), Color("d39b76"), Color("fff0c8")], [
			["bunny", Vector3(-5.2, 0.0, -10.4), 12.0, 1.4, 0.1], ["duck", Vector3(0.4, 0.0, -10.4), 0.0, 1.4, 0.1],
			["robot", Vector3(5.6, 0.0, -10.6), -12.0, 1.3, 0.1], ["mushroom_lamp", Vector3(10.4, 0.0, -9.6), 0.0, 1.4, 0.0],
			["toy_box", Vector3(-11.6, 0.0, -7.0), 34.0, 1.2, 0.2], ["rings", Vector3(-11.6, 0.0, 0.6), 0.0, 1.1, 0.2],
			["books", Vector3(12.0, 0.0, -2.0), -24.0, 1.1, 0.2], ["ball", Vector3(11.4, 0.0, 3.6), 0.0, 1.0, 0.25]])
	Look.add_mat(self, half().x, Color("fbf0dc"), Color("e98a7d"), 0, Color("d9776b"), half().y)
	RoomKit.fence(self, half().x, "cushions", [Color("f2b84b"), Color("e98a7d"), Color("8fc7a2")] as Array[Color], half().y)
	keep_inside(half().x, half().y)
	_plates = _plate_spots()
	var toys: Array[String] = ["block_star", "tape", "block_dot", "rings", "ball", "die"]
	var many: int = int(by_crowd(2.0, 3.0, 4.0, 6.0))
	for index: int in many:  # things to run round, in an oval between the middle and the plates
		var turn: float = TAU * (float(index) + (0.0 if crowd == 4 else 0.25)) / float(many)
		var at := Vector3(cos(turn) * half().x * 0.52, 0.0, sin(turn) * half().y * 0.52)
		RoomKit.solid_prop(self, toys[index], at, 0.9, 1.7)
		_things.append([at, 0.9])
	_build_card()


func on_aliens_ready() -> void:
	super()
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var stack := Stack.new()
		stack.holder = Node3D.new()
		alien.picture().add_child(stack.holder)
		stack.next = Node3D.new()
		stack.next.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(stack.next)
		alien.set_hat(0)  # the snacks go there
		alien.can_shove = false
		_stacks[seat] = stack
		_build_plate(seat)
	if is_authority():
		begin_round()


# ---- Rules (host) -------------------------------------------------------------------------

func begin_round() -> void:
	served = -1
	_bombs.clear()
	_bomb_clock = 3.0
	for seat: int in _stacks:
		_stacks[seat].count = 0
		_stacks[seat].since = 0.0
	recipe = _new_recipe(clampi(recipe_length + round_now - 1, 4, 10))
	# Food nobody needs would only be in the way.
	var kinds: Array[int] = []
	for kind: int in Food.size():
		for copy: int in mini(recipe.count(kind), 2) * int(by_crowd(2.0, 2.0, 3.0, 4.0)):
			kinds.append(kind)
	for index: int in maxi(kinds.size(), _pieces.size()):
		if index >= _pieces.size():
			_pieces.append(Piece.new())
		var piece: Piece = _pieces[index]
		if index >= kinds.size():
			piece.away = INF
			continue
		if piece.kind != kinds[index] and piece.node != null:
			piece.node.queue_free()
			piece.halo.queue_free()
			piece.node = null
		piece.kind = kinds[index]
		piece.away = 0.0
		piece.at = Vector2.INF
	for piece: Piece in _pieces:
		if piece.away == 0.0:
			piece.at = _free_spot()


## Bread, all kinds of things that are never twice the same in a row, and bread.
func _new_recipe(length: int) -> PackedByteArray:
	var list := PackedByteArray([Food.BREAD])
	var bag: Array[int] = []
	while list.size() < length - 1:
		if bag.is_empty():
			bag = [Food.LETTUCE, Food.TOMATO, Food.CHEESE, Food.HAM, Food.EGG]
			bag.shuffle()
			if bag[-1] == list[-1]:
				bag.reverse()
		list.append(bag.pop_back())
	list.append(Food.BREAD)
	return list


func _free_spot() -> Vector2:
	var best: Vector2 = Vector2.ZERO
	var best_room: float = -INF
	for attempt: int in 14:
		var at := Vector2(randf_range(1.0 - half().x, half().x - 1.0), randf_range(1.0 - half().y, half().y - 1.0))
		var room: float = 3.0
		for piece: Piece in _pieces:
			if piece.away <= 0.0:
				room = minf(room, piece.at.distance_to(at))
		for thing: Array in _things:
			room = minf(room, Vector2((thing[0] as Vector3).x, (thing[0] as Vector3).z).distance_to(at) - 1.0)
		for plate: Vector3 in _plates:
			room = minf(room, Vector2(plate.x, plate.z).distance_to(at) - 0.8)
		for alien: Alien in net_world.alien_list():  # never right under somebody's feet
			room = minf(room, Vector2(alien.global_position.x, alien.global_position.z).distance_to(at) - 0.7)
		if room > best_room:
			best_room = room
			best = at
	return best


func tick_round(delta: float) -> void:
	for piece: Piece in _pieces:
		if piece.away > 0.0:
			piece.away -= delta
			if piece.away <= 0.0:
				piece.away = 0.0
				piece.at = _free_spot()
	for alien: Alien in net_world.alien_list():
		if not alien.is_ghost() and not alien.is_stunned():
			_gather(alien)
	_bomb_clock -= delta
	if _bomb_clock <= 0.0:
		_bomb_clock = lerpf(bomb_every, bomb_every_late, clampf(round_time / round_length(), 0.0, 1.0)) / by_crowd(0.7, 0.85, 1.0, 1.7) * randf_range(0.8, 1.2)
		_drop_bomb()
	for bomb: Bomb in _bombs.duplicate():
		bomb.age += delta
		if bomb.age >= bomb_fall:
			_bombs.erase(bomb)
			_explode(bomb)


func _gather(alien: Alien) -> void:
	var seat: int = alien.player_index
	var stack: Stack = _stacks[seat]
	alien.speed_scale = 1.0 - slow_per_layer * float(stack.count)
	alien.carrying = stack.count > 0
	var at := Vector2(alien.global_position.x, alien.global_position.z)
	if stack.count >= recipe.size():
		var plate: Vector3 = _plates[slot_of(seat)]
		if at.distance_to(Vector2(plate.x, plate.z)) < PLATE and served < 0:
			served = seat
			round_time = round_length()  # that is this round
		return
	for piece: Piece in _pieces:
		if piece.away <= 0.0 and piece.kind == recipe[stack.count] and piece.at.distance_to(at) < TAKE and alien.global_position.y < 1.2:
			piece.away = maxf(food_back, 0.01)
			stack.count += 1
			stack.since = round_time
			return


func _drop_bomb() -> void:
	var bomb := Bomb.new()
	bomb.id = _next_id
	_next_id += 1
	bomb.at = Vector2(randf_range(0.8 - half().x, half().x - 0.8), randf_range(0.8 - half().y, half().y - 0.8))
	if randf() < bomb_aims:
		var near: Alien = net_world.alien_list().pick_random()
		bomb.at = Vector2(near.global_position.x, near.global_position.z) + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 2.2)
		bomb.at = bomb.at.clamp(Vector2(0.8, 0.8) - half(), half() - Vector2(0.8, 0.8))
	_bombs.append(bomb)


func _explode(bomb: Bomb) -> void:
	for alien: Alien in net_world.alien_list():
		var off := Vector2(alien.global_position.x, alien.global_position.z) - bomb.at
		if off.length() > bomb_radius:
			continue
		var way: Vector2 = off.normalized() if off.length() > 0.05 else Vector2.DOWN
		if alien.hit_by_world(Vector3(way.x, 0.0, way.y) * 7.5):
			var stack: Stack = _stacks[alien.player_index]
			stack.count = maxi(stack.count - bomb_takes, 0)
			stack.since = round_time


## Nobody served? The highest sandwich wins, and of two just as high the one that was there first.
func edge_of(seat: int) -> float:
	if seat == served:
		return 0.99
	var stack: Stack = _stacks[seat]
	return 0.9 * float(stack.count) / float(recipe.size() + 1) + 0.04 * (1.0 - clampf(stack.since / (round_length() + 1.0), 0.0, 1.0))


func collect_state() -> Dictionary:
	var state: Dictionary = super()
	var counts := PackedByteArray()
	for seat: int in _stacks:
		counts.append_array([seat, _stacks[seat].count])
	var kinds := PackedByteArray()
	var places := PackedVector2Array()
	for piece: Piece in _pieces:
		kinds.append(piece.kind + (0 if piece.away <= 0.0 else 100))
		places.append(piece.at)
	var falling := PackedVector3Array()
	var ages := PackedFloat32Array()
	for bomb: Bomb in _bombs:
		falling.append(Vector3(bomb.at.x, float(bomb.id), bomb.at.y))
		ages.append(bomb.age)
	state.merge({"r": recipe, "n": counts, "i": kinds, "a": places, "b": falling, "g": ages, "v": served})
	return state


func apply_state(game_state: Dictionary) -> void:
	super(game_state)
	recipe = game_state.get("r", recipe) as PackedByteArray
	served = game_state.get("v", served) as int
	var counts: PackedByteArray = game_state.get("n", PackedByteArray())
	for index: int in range(0, counts.size() - 1, 2):
		if _stacks.has(counts[index] as int):
			_stacks[counts[index] as int].count = counts[index + 1]
	var kinds: PackedByteArray = game_state.get("i", PackedByteArray())
	var places: PackedVector2Array = game_state.get("a", PackedVector2Array())
	for index: int in mini(kinds.size(), places.size()):
		if index >= _pieces.size():
			_pieces.append(Piece.new())
		var piece: Piece = _pieces[index]
		if piece.kind != kinds[index] % 100 and piece.node != null:
			piece.node.queue_free()
			piece.halo.queue_free()
			piece.node = null
		piece.kind = kinds[index] % 100
		piece.away = 1.0 if kinds[index] >= 100 else 0.0
		piece.at = places[index]
	var falling: PackedVector3Array = game_state.get("b", PackedVector3Array())
	var ages: PackedFloat32Array = game_state.get("g", PackedFloat32Array())
	var kept: Array[Bomb] = []
	for index: int in mini(falling.size(), ages.size()):
		var found: Bomb = null
		for bomb: Bomb in _bombs:
			if bomb.id == int(falling[index].y):
				found = bomb
		if found == null:
			found = Bomb.new()
			found.id = int(falling[index].y)
		found.at = Vector2(falling[index].x, falling[index].z)
		found.age = ages[index]
		kept.append(found)
	_bombs = kept


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	if phase != Phase.PLAYING or rest != Rest.NONE:
		return
	var seat: int = alien.player_index
	var stack: Stack = _stacks[seat]
	var at := Vector2(alien.global_position.x, alien.global_position.z)
	bot.effort = bot.by_level(0.72, 0.88, 1.0)
	for bomb: Bomb in _bombs:  # out of the shadow
		var off: Vector2 = at - bomb.at
		if off.length() < bomb_radius + 0.35 and bomb.age > bot.by_level(1.15, 0.7, 0.35):
			if off.length() < bomb_radius * 0.6 and bomb.age > bomb_fall - 0.2 and randf() < bot.by_level(0.0, 0.05, 0.2):
				alien.queue_action("lunge")
			bot.steer(off.normalized() if off.length() > 0.1 else Vector2.RIGHT)
			return
	# Somebody has to read the card first.
	var known: Vector2 = _bot_wait.get(seat, Vector2(-1.0, 0.0))
	if int(known.x) != stack.count + 100 * round_now:
		known = Vector2(float(stack.count + 100 * round_now), randf_range(0.5, 1.0) * bot.by_level(1.1, 0.45, 0.1))
	known.y -= delta
	_bot_wait[seat] = known
	if known.y > 0.0:
		return
	var goal: Vector2 = Vector2(_plates[slot_of(seat)].x, _plates[slot_of(seat)].z)
	if stack.count < recipe.size():
		var best: float = INF
		for piece: Piece in _pieces:
			if piece.away > 0.0 or piece.kind != recipe[stack.count]:
				continue
			var cost: float = piece.at.distance_to(at)
			for other: Alien in net_world.alien_list():  # somebody else will be there first
				var rival: Stack = _stacks[other.player_index]
				if other != alien and rival.count < recipe.size() and recipe[rival.count] == piece.kind \
						and Vector2(other.global_position.x, other.global_position.z).distance_to(piece.at) < cost - 0.5:
					cost += bot.by_level(0.0, 2.0, 5.0)
			if cost < best:
				best = cost
				goal = piece.at
		if best == INF:
			goal = at * 0.6  # all gone: wait near the middle for the next one
	var way := Vector3(goal.x - at.x, 0.0, goal.y - at.y)
	if way.length() < 0.3:
		return
	way = bot.around(way.normalized(), _things)
	bot.steer(Vector2(way.x, way.z))


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_draw_pieces(delta)
	_draw_bombs()
	_draw_card()
	for alien: Alien in net_world.alien_list():
		var stack: Stack = _stacks.get(alien.player_index)
		if stack != null:
			_draw_stack(alien, stack, delta)
	if served != _seen_served:
		_seen_served = served
		if served >= 0:
			var plate: Vector3 = _plates[slot_of(served)]
			Fx.burst(self, plate + Vector3.UP * 0.5, seat_color(served), 40, 9.0)
			Fx.popup(self, plate + Vector3(0.0, 2.0, 0.0), "ORDER UP!", Brand.TITLE, 130)
			Sfx.play("score", 0.0)


## Does somebody at this screen need this kind of food right now?
func _wanted(kind: int) -> bool:
	for alien: Alien in net_world.alien_list():
		if is_me(alien):
			var count: int = _stacks[alien.player_index].count
			if count < recipe.size() and recipe[count] == kind:
				return true
	return false


func _draw_pieces(delta: float) -> void:
	var time: float = Time.get_ticks_msec() * 0.001
	for index: int in _pieces.size():
		var piece: Piece = _pieces[index]
		if piece.node == null:
			piece.node = Node3D.new()
			piece.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(piece.node)
			_food(piece.node, piece.kind, 1.15)
			piece.halo = _halo()
		var here: bool = piece.away <= 0.0 and piece.at.is_finite()
		if piece.node.visible and not here:
			Fx.burst(self, piece.node.position, COLORS[piece.kind], 6, 3.5)
		if here and not piece.node.visible:
			piece.node.scale = Vector3.ONE * 0.05
		piece.node.visible = here
		var wanted: bool = here and _wanted(piece.kind)
		piece.halo.visible = wanted
		if not here:
			continue
		var place := Vector3(piece.at.x, 0.42 + 0.1 * sin(time * 3.0 + float(index)) + (0.18 if wanted else 0.0), piece.at.y)
		piece.node.position = place
		piece.node.rotation = Vector3(0.32, time * (1.6 if wanted else 0.5) + float(index), 0.0)
		piece.node.scale = piece.node.scale.lerp(Vector3.ONE * (1.2 if wanted else 0.85), 1.0 - exp(-9.0 * delta))
		piece.halo.position = Vector3(piece.at.x, 0.05, piece.at.y)
		piece.halo.scale = Vector3.ONE * (1.0 + 0.1 * sin(time * 6.0))


func _halo() -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.92
	var node := MeshInstance3D.new()
	node.mesh = torus
	node.material_override = Look.glow_material(Color("fff0a0"), 1.5)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.visible = false
	add_child(node)
	return node


func _draw_bombs() -> void:
	for bomb: Bomb in _bombs:
		if bomb.node == null:
			bomb.node = _build_bomb()
			_drawn_bombs.append(bomb)
			var disc := CylinderMesh.new()
			disc.top_radius = 1.0
			disc.bottom_radius = 1.0
			disc.height = 0.01
			var paint := StandardMaterial3D.new()
			paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bomb.shadow = MeshInstance3D.new()
			bomb.shadow.mesh = disc
			bomb.shadow.material_override = paint
			bomb.shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bomb.shadow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(bomb.shadow)
		var share: float = clampf(bomb.age / bomb_fall, 0.0, 1.0)
		bomb.node.position = Vector3(bomb.at.x, lerpf(FALL_FROM, 0.5, share * share), bomb.at.y)
		bomb.node.rotation = Vector3(0.0, share * 5.0, share * 2.0)
		bomb.shadow.position = Vector3(bomb.at.x, 0.03, bomb.at.y)
		bomb.shadow.scale = Vector3(1.0, 1.0, 1.0) * bomb_radius * lerpf(0.35, 1.0, share)
		(bomb.shadow.material_override as StandardMaterial3D).albedo_color = Color(0.85, 0.15, 0.2, 0.25 + 0.35 * share)
	for index: int in range(_drawn_bombs.size() - 1, -1, -1):
		var bomb: Bomb = _drawn_bombs[index]
		if _bombs.has(bomb):
			continue
		_drawn_bombs.remove_at(index)
		if rest == Rest.NONE:
			var at := Vector3(bomb.at.x, 0.4, bomb.at.y)
			Fx.burst(self, at, Color("ff8a3a"), 26, 10.0)
			Fx.burst(self, at, Color("4a4458"), 14, 6.0)
			Fx.ring(self, at, Color("ffd08a"), bomb_radius, 0.35)
			Sfx.play("smash", -3.0, 0.7)
			add_shake(0.3)
		bomb.shadow.queue_free()
		bomb.node.queue_free()


func _build_bomb() -> Node3D:
	var node := Node3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	var ball := SphereMesh.new()
	ball.radius = 0.55
	ball.height = 1.1
	var body := MeshInstance3D.new()
	body.mesh = ball
	body.material_override = Look.toy_material(Color("3a3450"), 0.25)
	node.add_child(body)
	_disc(node, 0.2, 0.3, Color("8a83a8"))
	(node.get_child(1) as Node3D).position.y = 0.55
	var spark := SphereMesh.new()
	spark.radius = 0.16
	spark.height = 0.32
	var glow := MeshInstance3D.new()
	glow.mesh = spark
	glow.material_override = Look.glow_material(Color("ffb03a"), 3.0)
	glow.position.y = 0.86
	node.add_child(glow)
	return node


func _draw_stack(alien: Alien, stack: Stack, delta: float) -> void:
	var top: Vector3 = alien.picture_position() + Vector3(0.0, HEAD + 0.4 + LAYER * float(stack.count), 0.0)
	var mine: bool = is_me(alien)
	if stack.count != stack.shown:
		if stack.count > stack.shown:
			Sfx.play("pick", -4.0 if mine else -14.0, 0.9 + 0.06 * float(stack.count))
			if mine:
				Fx.popup(self, top, "%d of %d" % [stack.count, recipe.size()], Color("ffe9a8"), 70)
			stack.lean_speed += Vector2.from_angle(randf() * TAU) * 1.2
		elif stack.count > 0 or rest == Rest.NONE and round_time > 0.5:
			Fx.burst(self, top, Color("f2c98a"), 16, 6.0)
			Fx.popup(self, top, "SPLAT!", Color("ff9a7a"), 90)
			alien.rumble(0.5, 0.6, 0.2)
		stack.shown = stack.count
		for child: Node in stack.holder.get_children():
			child.free()
		for index: int in mini(stack.count, recipe.size()):
			var layer := Node3D.new()
			stack.holder.add_child(layer)
			_food(layer, recipe[index], 1.0)
			layer.rotation.y = float(index) * 1.3
	# It leans when you brake or turn. Only to look at: nothing falls off by itself.
	var flat := Vector2(alien.picture_position().x, alien.picture_position().z)
	var speed: Vector2 = (flat - stack.last_velocity) / maxf(delta, 0.001)
	stack.last_velocity = flat
	stack.lean_speed += (-speed.limit_length(6.0) * 0.55 - stack.lean * 60.0 - stack.lean_speed * 7.0) * delta
	stack.lean = (stack.lean + stack.lean_speed * delta).limit_length(0.5)
	var lean: Vector3 = Vector3(stack.lean.x, 0.0, stack.lean.y).rotated(Vector3.UP, -alien.picture().rotation.y)
	for index: int in stack.holder.get_child_count():
		var share: float = float(index + 1) / 6.0
		(stack.holder.get_child(index) as Node3D).position = Vector3(0.0, HEAD + LAYER * float(index), 0.0) + lean * share * share * 1.6
	_draw_next(alien, stack, mine and phase == Phase.PLAYING and rest == Rest.NONE, top)


## Over your own head: what to fetch now. In the end an arrow to your plate.
func _draw_next(alien: Alien, stack: Stack, wanted: bool, top: Vector3) -> void:
	var full: bool = stack.count >= recipe.size() and not recipe.is_empty()
	var kind: int = -1 if full or recipe.is_empty() else recipe[stack.count]
	stack.next.visible = wanted and kind >= 0
	alien.set_tag("TO YOUR PLATE!" if wanted and full else stars_of(alien.player_index), seat_color(alien.player_index).lightened(0.4), 1.9 + LAYER * float(stack.count))
	if not stack.next.visible:
		return
	if kind != stack.shown_next:
		stack.shown_next = kind
		for child: Node in stack.next.get_children():
			child.free()
		_food(stack.next, kind, 0.8)
	stack.next.position = top + Vector3(0.0, 0.85 + 0.08 * sin(Time.get_ticks_msec() * 0.006), 0.0)
	stack.next.rotation = Vector3(0.5, Time.get_ticks_msec() * 0.002, 0.0)


## One slice of something, about 0.9 m wide.
func _food(parent: Node3D, kind: int, size: float) -> void:
	match kind:
		Food.LETTUCE:
			_slab(parent, Vector3(1.0, 0.09, 1.0) * size, Color("7cc15a"), 0.04, 0.0)
			_slab(parent, Vector3(0.95, 0.08, 0.95) * size, Color("9ad676"), 0.04, 0.6)
		Food.TOMATO:
			_disc(parent, 0.46 * size, 0.15, Color("e4483c"))
			_disc(parent, 0.34 * size, 0.17, Color("f27a62"))
		Food.CHEESE:
			_slab(parent, Vector3(0.95, 0.12, 0.95) * size, Color("ffc93c"), 0.03, 0.3)
		Food.HAM:
			_disc(parent, 0.5 * size, 0.12, Color("f08fa0"))
			_disc(parent, 0.42 * size, 0.14, Color("f7b4be"))
		Food.EGG:
			_disc(parent, 0.5 * size, 0.09, Color("fffaf0"))
			_disc(parent, 0.2 * size, 0.2, Color("ffb52e"))
		_:
			_slab(parent, Vector3(0.98, 0.2, 0.98) * size, Color("d99a55"), 0.09, 0.0)
			_slab(parent, Vector3(0.86, 0.22, 0.86) * size, Color("f6dfb0"), 0.08, 0.0)


func _slab(parent: Node3D, box: Vector3, color: Color, corner: float, turn: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Look.rounded_box(Vector3(box.x, box.y, box.z), corner)
	var paint: StandardMaterial3D = Look.toy_material(color, 0.6)
	node.material_override = paint
	node.rotation.y = turn
	parent.add_child(node)


func _disc(parent: Node3D, wide: float, tall: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = wide
	mesh.bottom_radius = wide
	mesh.height = tall
	mesh.radial_segments = 24
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = Look.toy_material(color, 0.5)
	parent.add_child(node)


func _build_plate(seat: int) -> void:
	var holder := Node3D.new()
	holder.position = _plates[slot_of(seat)] * Vector3(1.0, 0.0, 1.0) + Vector3(0.0, 0.03, 0.0)
	add_child(holder)
	_disc(holder, PLATE, 0.05, seat_color(seat))
	_disc(holder, PLATE * 0.8, 0.07, Color("fffaf0"))
	_disc(holder, PLATE * 0.42, 0.075, seat_color(seat).lightened(0.55))
	# The owner's shape on the near side of the plate, where the sandwich does not hide it.
	add_shape(holder, seat, 0.5, seat_color(seat).darkened(0.35)).position = Vector3(0.0, 0.085, PLATE * 0.61)


## The recipe on the left edge of the screen, from the bottom up like the sandwich itself.
func _build_card() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(1.0, 0.97, 0.88, 0.94)
	paper.set_corner_radius_all(16)
	paper.set_content_margin_all(14.0)
	panel.add_theme_stylebox_override("panel", paper)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 18)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(panel)
	Phone.keep_clear(panel)
	_card = VBoxContainer.new()
	_card.add_theme_constant_override("separation", 5)
	_card.custom_minimum_size.x = 150.0
	panel.add_child(_card)


func _draw_card() -> void:
	var count: int = 0
	for alien: Alien in net_world.alien_list():
		if is_me(alien):
			count = _stacks[alien.player_index].count
			break
	var now: String = "%s %d" % [recipe, count]
	(_card.get_parent() as Control).visible = not recipe.is_empty() and phase in [Phase.INTRO, Phase.PLAYING]
	if now == _card_shows:
		return
	_card_shows = now
	for child: Node in _card.get_children():
		_card.remove_child(child)
		child.queue_free()
	for index: int in range(recipe.size() - 1, -1, -1):
		var row := Label.new()
		var done: bool = index < count
		row.text = "%s  %s" % ["+" if done else str(index + 1), NAMES[recipe[index]]]
		row.add_theme_font_size_override("font_size", 27 if index == count else 21)
		row.add_theme_color_override("font_color", Color("3a2f4a") if not done else Color(0.23, 0.18, 0.29, 0.5))
		var strip := StyleBoxFlat.new()
		strip.bg_color = Color(COLORS[recipe[index]], 0.35 if done else 0.95)
		strip.set_corner_radius_all(9)
		strip.content_margin_left = 12.0
		strip.content_margin_right = 12.0
		strip.content_margin_top = 3.0
		strip.content_margin_bottom = 3.0
		if index == count:
			strip.set_border_width_all(4)
			strip.border_color = Color("3a2f4a")
		row.add_theme_stylebox_override("normal", strip)
		_card.add_child(row)
