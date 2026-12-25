class_name SnackStack
extends Minigame
## Snack Stack: food rains down; catch it on your head. The taller the sandwich the more it
## wobbles: stop too suddenly or get shoved and the top slides off. Bring it to your own plate
## to serve it. One tall sandwich is worth far more than two small ones. Do not catch the sock.

enum Food { LETTUCE, TOMATO, CHEESE, HAM, EGG, GOLD, SOCK }

const GAME_SECONDS: float = 65.0
const FALL_FROM: float = 9.5
const FALL_SPEED: float = 4.2
const FALL_LATE: float = 1.8  # faster by the end
const HEAD: float = 1.12  # height of the first layer above the feet
const LAYER: float = 0.19
const CATCH: float = 0.78
const PLATE: float = 1.05
const MOST: int = 14
const TIPS: float = 0.42  # leaning further than this, the top slides off
const SERVE_WAIT: float = 0.25


class Drop extends RefCounted:
	var id: int = 0
	var kind: int = 0
	var at: Vector3 = Vector3.ZERO
	var picture: Node3D
	var mark: MeshInstance3D


class Stack extends RefCounted:
	var layers := PackedByteArray()
	var lean: Vector2 = Vector2.ZERO
	var lean_speed: Vector2 = Vector2.ZERO
	var last_velocity: Vector2 = Vector2.ZERO
	var points: int = 0
	var at_plate: float = 0.0
	var holder: Node3D
	var shown := PackedByteArray()
	var shown_lean: Vector2 = Vector2.ZERO
	var shown_points: int = 0


var _stacks: Dictionary[int, Stack] = {}
var _drops: Array[Drop] = []
var _next_id: int = 0
var _clock: float = 0.6
var _elapsed: float = 0.0
var _plates: Array[Vector3] = []
var _plate_labels: Dictionary[int, Label3D] = {}
var _marks_paint: Array[StandardMaterial3D] = []


func allows_catch() -> bool:
	return true


func title() -> String:
	return "SNACK STACK"


func rules() -> String:
	return "Catch food on your head, then take it to YOUR plate.\nTaller is worth much more, but it wobbles. Not the sock!"


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "bench"


func camera_from() -> Vector3:
	return Vector3(0.0, 11.6, 16.6) * by_crowd(1.0, 1.0, 1.0, 1.24)


func camera_target() -> Vector3:
	return Vector3(0.0, 1.0, -0.2)


func spawn_points() -> Array[Vector3]:
	return _plate_spots()


## Half the width and depth of the kitchen floor.
func half() -> Vector2:
	return Vector2(by_crowd(6.6, 6.6, 6.6, 8.6), by_crowd(4.8, 4.8, 4.8, 6.4))


func _plate_spots() -> Array[Vector3]:
	if crowd > 4:  # all round the edge, so everybody has two neighbours
		return oval_of_spots(half().x - 1.4, half().y - 1.4)
	var spots: Array[Vector3] = [Vector3(-5.3, 0.1, 3.5), Vector3(5.3, 0.1, 3.5), Vector3(-5.3, 0.1, -3.5), Vector3(5.3, 0.1, -3.5)]
	if crowd == 2:
		return [Vector3(-5.3, 0.1, 0.0), Vector3(5.3, 0.1, 0.0)]
	if crowd == 3:
		return [Vector3(-5.3, 0.1, 3.0), Vector3(5.3, 0.1, 3.0), Vector3(0.0, 0.1, -3.6)]
	return spots


## What a sandwich of so many layers is worth.
static func worth(layers: int) -> int:
	return layers + layers * layers / 6


func build_world() -> void:
	RoomKit.corner(self, Look.BEDROOM_FLOOR, RoomKit.WALL_Z, [Color("c98f6a"), Color("d39b76"), Color("fff0c8")], [
			["bunny", Vector3(-5.2, 0.0, -10.0), 12.0, 1.3, 0.1], ["duck", Vector3(0.4, 0.0, -10.0), 0.0, 1.3, 0.1],
			["robot", Vector3(5.6, 0.0, -10.2), -12.0, 1.2, 0.1], ["mushroom_lamp", Vector3(10.4, 0.0, -9.2), 0.0, 1.4, 0.0],
			["toy_box", Vector3(-11.6, 0.0, -7.0), 34.0, 1.2, 0.2], ["rings", Vector3(-10.6, 0.0, 0.6), 0.0, 1.1, 0.2],
			["books", Vector3(11.0, 0.0, -2.0), -24.0, 1.1, 0.2], ["ball", Vector3(10.4, 0.0, 3.6), 0.0, 1.0, 0.25]])
	Look.add_mat(self, half().x, Color("fbf0dc"), Color("e98a7d"), 0, Color("d9776b"), half().y)
	RoomKit.fence(self, half().x, "cushions", [Color("f2b84b"), Color("e98a7d"), Color("8fc7a2")] as Array[Color], half().y)
	for bad: int in 2:
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.albedo_color = Color(0.85, 0.2, 0.25, 0.55) if bad == 1 else Color(0.25, 0.15, 0.1, 0.4)
		_marks_paint.append(paint)


func on_aliens_ready() -> void:
	_plates = _plate_spots()
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var stack := Stack.new()
		stack.holder = Node3D.new()
		alien.picture().add_child(stack.holder)
		alien.set_hat(0)  # the snacks go there
		_stacks[seat] = stack
		alien.safe_after_hit = 2.2
		alien.hit_scale = 0.8
		alien.was_shoved.connect(_on_shoved)
		_build_plate(seat)


func tick_host(delta: float) -> void:
	_elapsed += delta
	_clock -= delta
	if _clock <= 0.0:
		_clock = lerpf(0.52, 0.30, _elapsed / GAME_SECONDS) * by_crowd(1.5, 1.2, 1.0, 0.55)
		_drop_one()
	_move_drops(delta)
	for alien: Alien in net_world.alien_list():
		_wobble(alien, delta)
		_serve(alien, delta)


func _drop_one() -> void:
	var drop := Drop.new()
	drop.id = _next_id
	_next_id += 1
	var pick: float = randf()
	drop.kind = Food.SOCK if pick < 0.16 else (Food.GOLD if pick < 0.24 else randi() % 5)
	drop.at = Vector3(randf_range(1.0 - half().x, half().x - 1.0), FALL_FROM, randf_range(0.9 - half().y, half().y - 0.9))
	_drops.append(drop)


func _move_drops(delta: float) -> void:
	var speed: float = FALL_SPEED + FALL_LATE * _elapsed / GAME_SECONDS
	for drop: Drop in _drops.duplicate():
		drop.at.y -= speed * delta
		for alien: Alien in net_world.alien_list():
			var stack: Stack = _stacks[alien.player_index]
			var top: float = alien.global_position.y + HEAD + LAYER * float(stack.layers.size())
			var away: float = Vector2(drop.at.x - alien.global_position.x, drop.at.z - alien.global_position.z).length()
			if not alien.is_stunned() and away < CATCH and drop.at.y < top and drop.at.y > top - 0.7:
				_catch(stack, drop.kind)
				_drops.erase(drop)
				break
		if drop.at.y < 0.05:
			_drops.erase(drop)


func _catch(stack: Stack, kind: int) -> void:
	if kind == Food.SOCK:
		stack.layers.resize(maxi(stack.layers.size() - 3, 0))
	elif stack.layers.size() < MOST:
		stack.layers.append(kind)
	stack.lean_speed += Vector2.from_angle(randf() * TAU) * 0.7


## The top lags behind when you speed up, stop or turn, and more so with every layer.
func _wobble(alien: Alien, delta: float) -> void:
	var stack: Stack = _stacks[alien.player_index]
	var flat := Vector2(alien.velocity.x, alien.velocity.z)
	var jolt: Vector2 = (flat - stack.last_velocity).limit_length(2.0)
	stack.last_velocity = flat
	var tall: float = float(stack.layers.size())
	alien.carrying = tall > 0.0
	alien.speed_scale = 1.0 - 0.018 * tall
	stack.lean_speed -= jolt * (0.08 + 0.026 * tall)
	stack.lean_speed += (-stack.lean * 42.0 - stack.lean_speed * 3.4) * delta
	stack.lean += stack.lean_speed * delta
	if tall >= 4.0 and stack.lean.length() > TIPS:
		_topple(alien, ceili(tall / 3.0))


func _topple(alien: Alien, count: int) -> void:
	var stack: Stack = _stacks[alien.player_index]
	stack.layers.resize(maxi(stack.layers.size() - count, 0))
	stack.lean = Vector2.ZERO
	stack.lean_speed = Vector2.ZERO


func _on_shoved(alien: Alien) -> void:
	if is_authority() and phase == Phase.PLAYING:
		_topple(alien, ceili(float((_stacks[alien.player_index] as Stack).layers.size()) * 0.4))


func _serve(alien: Alien, delta: float) -> void:
	var seat: int = alien.player_index
	var stack: Stack = _stacks[seat]
	var away: Vector3 = (alien.global_position - _plates[slot_of(seat)]) * Vector3(1.0, 0.0, 1.0)
	if away.length() > PLATE or stack.layers.is_empty() or alien.is_stunned():
		stack.at_plate = 0.0
		return
	stack.at_plate += delta
	if stack.at_plate > SERVE_WAIT:
		stack.points += worth(_layers_of(stack))
		stack.layers.clear()
		stack.at_plate = 0.0


## Golden bread counts as three layers.
func _layers_of(stack: Stack) -> int:
	return stack.layers.size() + stack.layers.count(Food.GOLD) * 2


## What is still on your head counts too, one point a layer.
func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(_stacks[seat].points + _stacks[seat].layers.size())
	return result


func collect_state() -> Dictionary:
	var heads: Dictionary = {}
	for seat: int in _stacks:
		var stack: Stack = _stacks[seat]
		heads[seat] = [stack.layers, stack.lean, stack.points]
	var ids := PackedInt32Array()
	var places := PackedVector3Array()
	for drop: Drop in _drops:
		ids.append(drop.id * 8 + drop.kind)
		places.append(drop.at)
	return {"h": heads, "i": ids, "d": places, "t": _elapsed}


func apply_state(game_state: Dictionary) -> void:
	_elapsed = game_state.get("t", _elapsed) as float
	var heads: Dictionary = game_state.get("h", {})
	for seat: int in heads:
		if _stacks.has(seat):
			var row: Array = heads[seat]
			_stacks[seat].layers = row[0] as PackedByteArray
			_stacks[seat].lean = row[1] as Vector2
			_stacks[seat].points = row[2] as int
	var ids: PackedInt32Array = game_state.get("i", PackedInt32Array())
	var places: PackedVector3Array = game_state.get("d", PackedVector3Array())
	var kept: Array[Drop] = []
	for index: int in mini(ids.size(), places.size()):
		var found: Drop = null
		for drop: Drop in _drops:
			if drop.id == ids[index] / 8:
				found = drop
		if found == null:
			found = Drop.new()
			found.id = ids[index] / 8
			found.kind = ids[index] % 8
		found.at = places[index]
		kept.append(found)
	_drops = kept


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	var stack: Stack = _stacks[seat]
	var tall: int = stack.layers.size()
	# Careful with a tall one: that is the whole skill of this game.
	bot.effort = lerpf(0.95, bot.by_level(0.95, 0.72, 0.66), clampf(float(tall) / 8.0, 0.0, 1.0)) * bot.by_level(0.8, 0.95, 1.0)
	var plate: Vector3 = _plates[slot_of(seat)]
	var way_home: float = alien.global_position.distance_to(plate) / 4.0
	if tall >= int(bot.by_level(2.0, 4.0, 6.0)) or (tall > 0 and time_left < way_home + 2.5):
		bot.steer_to(plate, 0.3)
		return
	for other: Alien in net_world.alien_list():
		var offset: Vector3 = (other.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if other != alien and _stacks[other.player_index].layers.size() >= 4 and offset.length() < bot.by_level(1.4, 2.0, 2.6) and tall <= 2 and other.can_be_hit() and bot.is_ready("shove"):
			bot.steer(Vector2(offset.x, offset.z).normalized())
			if offset.length() < 1.5 and alien.facing().dot(offset.normalized()) > 0.6:
				bot.press("shove", 6.0)
			return
	var best: Drop = null
	var best_score: float = INF
	for drop: Drop in _drops:
		var away: float = Vector2(drop.at.x - alien.global_position.x, drop.at.z - alien.global_position.z).length()
		var seconds: float = maxf(drop.at.y - HEAD - LAYER * float(tall), 0.0) / FALL_SPEED
		if drop.kind == Food.SOCK:
			if away < 1.3 and seconds < bot.by_level(0.25, 0.6, 0.9):  # step aside
				bot.steer(Vector2(alien.global_position.x - drop.at.x + 0.01, alien.global_position.z - drop.at.z))
				return
			continue
		if away / 4.6 > seconds + 0.15:
			continue
		var crowded: float = 0.0
		for other: Alien in net_world.alien_list():
			if other != alien and Vector2(drop.at.x - other.global_position.x, drop.at.z - other.global_position.z).length() < away:
				crowded += bot.by_level(0.2, 1.2, 2.0)  # somebody else is closer
		var score: float = seconds + away * 0.35 + crowded - (1.2 if drop.kind == Food.GOLD else 0.0)
		if score < best_score:
			best_score = score
			best = drop
	if best != null:
		bot.steer_to(best.at, 0.3)
	else:
		bot.steer_to(plate * 0.3, 0.6)


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_draw_drops()
	for alien: Alien in net_world.alien_list():
		var stack: Stack = _stacks.get(alien.player_index)
		if stack != null:
			_draw_stack(alien, stack, delta)


func _draw_drops() -> void:
	var alive: Dictionary = {}
	for drop: Drop in _drops:
		alive[drop] = true
		if drop.picture == null:
			drop.picture = Node3D.new()
			drop.picture.set_meta("drop", drop)
			drop.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(drop.picture)
			drop.picture.add_to_group("snack_drops")
			_food(drop.picture, drop.kind, 1.25)
			var plane := PlaneMesh.new()
			plane.size = Vector2.ONE
			drop.mark = MeshInstance3D.new()
			var round_mark := CylinderMesh.new()
			round_mark.top_radius = 0.6
			round_mark.bottom_radius = 0.6
			round_mark.height = 0.01
			drop.mark.mesh = round_mark
			drop.mark.material_override = _marks_paint[int(drop.kind == Food.SOCK)]
			drop.mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			drop.mark.position = Vector3(drop.at.x, 0.03, drop.at.z)
			drop.mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(drop.mark)
		drop.picture.position = drop.at
		drop.picture.rotation.y = drop.at.y * 0.8
		drop.mark.scale = Vector3.ONE * lerpf(1.15, 0.45, clampf(drop.at.y / FALL_FROM, 0.0, 1.0))
	for node: Node in get_tree().get_nodes_in_group("snack_drops"):
		var drop: Drop = node.get_meta("drop")
		if node.get_parent() == self and not alive.has(drop) and not node.is_queued_for_deletion():
			if drop.at.y < 0.4:
				Fx.burst(self, Vector3(drop.at.x, 0.1, drop.at.z), Color("e8b48a"), 6, 2.5)
				Sfx.play("land", -14.0, 0.8)
			drop.mark.queue_free()
			node.queue_free()


func _draw_stack(alien: Alien, stack: Stack, delta: float) -> void:
	var top: Vector3 = alien.picture_position() + Vector3(0.0, HEAD + 0.4 + LAYER * float(stack.layers.size()), 0.0)
	if stack.layers != stack.shown:
		var grew: bool = stack.layers.size() > stack.shown.size()
		if grew:
			Sfx.play("pick", -5.0, 0.9 + 0.06 * float(stack.layers.size()))
			Fx.popup(self, top, str(stack.layers.size()), Color("ffe9a8"), 70)
		elif stack.points == stack.shown_points and not stack.shown.is_empty():
			Fx.burst(self, top, Color("f2c98a"), 16, 6.0)
			Fx.popup(self, top, "SPLAT!", Color("ff9a7a"), 90)
			Sfx.play("smash", -4.0, 0.9)
			alien.rumble(0.4, 0.4, 0.15)
		stack.shown = stack.layers.duplicate()
		for child: Node in stack.holder.get_children():
			child.free()
		for index: int in stack.layers.size():
			var layer := Node3D.new()
			stack.holder.add_child(layer)
			_food(layer, stack.layers[index], 1.0)
			layer.rotation.y = float(index) * 1.3
	if stack.points != stack.shown_points:
		var gained: int = stack.points - stack.shown_points
		stack.shown_points = stack.points
		var plate: Vector3 = _plates[slot_of(alien.player_index)]
		Fx.popup(self, plate + Vector3(0.0, 1.6, 0.0), "+%d" % gained, seat_color(alien.player_index).lightened(0.3), 100 + gained * 3)
		Fx.burst(self, plate, seat_color(alien.player_index), 12 + gained, 6.0)
		Sfx.play("score", -2.0)
	_plate_labels[alien.player_index].text = str(stack.points)
	stack.shown_lean = stack.shown_lean.lerp(stack.lean, 1.0 - exp(-25.0 * delta))
	var turn: float = -alien.picture().rotation.y
	var lean: Vector3 = Vector3(stack.shown_lean.x, 0.0, stack.shown_lean.y).rotated(Vector3.UP, turn)
	var count: int = stack.holder.get_child_count()
	for index: int in count:
		var share: float = float(index + 1) / float(maxi(count, 4))
		var layer := stack.holder.get_child(index) as Node3D
		layer.position = Vector3(0.0, HEAD + LAYER * float(index), 0.0) + lean * share * share * (1.0 + 0.16 * float(count))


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
		Food.GOLD:
			_slab(parent, Vector3(0.95, 0.19, 0.95) * size, Color("f0a83c"), 0.09, 0.0, 0.7)
		_:
			RoomKit.prop(parent, "slipper", Vector3(0.0, -0.2, 0.0), 0.0, 0.62)


func _slab(parent: Node3D, box: Vector3, color: Color, corner: float, turn: float, glow: float = 0.0) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Look.rounded_box(Vector3(box.x, box.y, box.z), corner)
	var paint: StandardMaterial3D = Look.toy_material(color, 0.6)
	if glow > 0.0:
		paint.emission_enabled = true
		paint.emission = color
		paint.emission_energy_multiplier = glow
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
	var label := Label3D.new()
	label.font = load("res://assets/fonts/fredoka_bold.tres")
	label.font_size = 150
	label.pixel_size = 0.006
	label.outline_size = 0
	label.modulate = seat_color(seat).darkened(0.35)
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	label.position.y = 0.06
	label.text = "0"
	holder.add_child(label)
	_plate_labels[seat] = label
