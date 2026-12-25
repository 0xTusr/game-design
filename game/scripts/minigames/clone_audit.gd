class_name CloneAudit
extends Minigame
## Clone Audit: everybody turns into the same grey alien and hides in a crowd of clones.
## Stand on a glowing stamp for a point; clones do that too. Shove a rival you have spotted for
## three points. Shove a clone and everyone sees who you are. Only you see your own marker.

const GAME_SECONDS: float = 60.0
const GREY := Color("b9bccb")
const KIND: int = 1
const RUN: float = 6.0
const CATCH: int = 3
const STAMP_HOLD: float = 0.8
const CLONE_HOLD: float = 1.7
const STAMP_SIZE: float = 0.8
const REACH: float = 1.5  # how far a shove looks for a clone
const SHOWN_WRONG: float = 2.6
const SHOWN_CAUGHT: float = 1.6
const DOWN: float = 1.1


class Clone extends RefCounted:
	var at: Vector3 = Vector3.ZERO
	var speed: Vector3 = Vector3.ZERO
	var goal: Vector3 = Vector3.ZERO
	var wait: float = 0.0
	var down: float = 0.0
	var holder: Node3D
	var rig: AlienRig


var points: Dictionary = {}
var _elapsed: float = 0.0
var _clones: Array[Clone] = []
var _stamps: Array[Vector3] = []
var _holding: Array[Dictionary] = []  # per stamp: who (seat, or 100 + clone) -> seconds on it
var _stamp_nodes: Array[Node3D] = []
var _stamp_paint: Array[StandardMaterial3D] = []
var _shown: Dictionary = {}  # seat -> seconds everybody still sees who it is
var _landed: Dictionary = {}
var _seen_points: Dictionary = {}
var _painted: Dictionary = {}
var _board: Dictionary = {}
var _bot_plan: Dictionary = {}


func allows_block() -> bool:
	return false


func title() -> String:
	return "CLONE AUDIT"


func rules() -> String:
	return "Everyone looks the same! Stand on the stamps for points.\nShove a rival: +3. Shove a clone: everybody sees who you are."


func controls() -> Array:
	return [["move", "Move"], ["shove", "Accuse"]]


func marks_you() -> bool:
	return false  # it would give you away to whoever looks at the same screen


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "bench"


func camera_from() -> Vector3:
	return Vector3(0.0, 13.0, 13.4) * by_crowd(1.0, 1.0, 1.0, 1.22)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.2, 0.2)


## Half the width and depth of the sheet of paper.
func half() -> Vector2:
	return Vector2(by_crowd(7.4, 7.4, 7.4, 9.2), by_crowd(5.2, 5.2, 5.2, 6.6))


func spawn_points() -> Array[Vector3]:
	if crowd > 4:
		return oval_of_spots(half().x * 0.62, half().y * 0.55)
	return [Vector3(-3.4, 0.1, 2.0), Vector3(3.4, 0.1, 2.0), Vector3(-3.4, 0.1, -2.0), Vector3(3.4, 0.1, -2.0)]


func build_world() -> void:
	RoomKit.corner(self, Look.BEDROOM_FLOOR, RoomKit.WALL_Z, [Color("6d8a94"), Color("78959f"), Color("ffd98f")], [
			["books", Vector3(-6.4, 0.0, -9.8), 12.0, 1.5, 0.1], ["pencil", Vector3(-1.6, 0.0, -9.4), 70.0, 1.4, 0.1],
			["crayon", Vector3(2.0, 0.0, -9.6), 100.0, 1.4, 0.1], ["tape", Vector3(5.8, 0.0, -9.6), 0.0, 1.5, 0.1],
			["mushroom_lamp", Vector3(10.6, 0.0, -9.0), 0.0, 1.4, 0.0], ["toy_box", Vector3(-12.2, 0.0, -6.4), 34.0, 1.2, 0.2],
			["die", Vector3(-11.6, 0.0, 1.2), 24.0, 1.2, 0.2], ["block_star", Vector3(12.0, 0.0, 0.6), -20.0, 1.2, 0.2]])
	Look.add_mat(self, half().x, Color("f1ead9"), Color("e2d9c4"), 0, Color("b9ac90"), half().y)
	RoomKit.fence(self, half().x, "blocks", [Color("7f95a8"), Color("e0b45c"), Color("a9b7c4")] as Array[Color], half().y)
	for index: int in int(by_crowd(2.0, 3.0, 3.0, 5.0)):
		_stamps.append([Vector3(-4.6, 0.0, -2.6), Vector3(4.6, 0.0, -2.6), Vector3(0.0, 0.0, 2.8), Vector3(-6.2, 0.0, 2.6), Vector3(6.2, 0.0, 2.6)][index] as Vector3)
		_holding.append({})
		_build_stamp(index)
	# With more players there are more to hide among anyway, and every clone costs the computer some work.
	for index: int in int(by_crowd(13.0, 15.0, 17.0, 20.0)):
		_build_clone(index)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		points[seat] = 0
		_seen_points[seat] = 0
		_shown[seat] = 0.0
		_painted[seat] = true  # own colours until the clock starts
		alien.set_character(KIND)
		alien.set_hat(0)
		alien.nameless = true  # a name would give you away
		alien.jump_scale = 0.0
		alien.hit_scale = 0.6
		alien.safe_after_hit = 3.0
		if alien._trail != null:
			alien._trail.visible = false  # clones kick up no dust
		alien.hit_landed.connect(_on_hit)
		alien.swung.connect(_on_swing)
	_build_board()


func tick_host(delta: float) -> void:
	_elapsed += delta
	for seat: int in _shown:
		_shown[seat] = maxf((_shown[seat] as float) - delta, 0.0)
	for index: int in _clones.size():
		_wander(_clones[index], delta)
	for index: int in _stamps.size():
		_tick_stamp(index, delta)


## Clones run, stop and turn like people do.
func _wander(clone: Clone, delta: float) -> void:
	if clone.down > 0.0:
		clone.down -= delta
		clone.speed = clone.speed.move_toward(Vector3.ZERO, 14.0 * delta)
		clone.at = _inside(clone.at + clone.speed * delta)
		return
	clone.wait -= delta
	var offset: Vector3 = (clone.goal - clone.at) * Vector3(1.0, 0.0, 1.0)
	var wanted: Vector3 = Vector3.ZERO
	if offset.length() > 0.35 and clone.wait <= 0.0:
		wanted = offset.normalized() * RUN
	elif clone.wait <= -4.0 or offset.length() <= 0.35:
		if clone.wait <= 0.0:
			# Wait here a little, or go straight on somewhere else.
			clone.wait = randf_range(0.2, 1.9) if randf() < 0.75 else 0.0
			clone.goal = _somewhere()
			for stamp: Vector3 in _stamps:
				if (stamp - clone.at).length() < STAMP_SIZE:
					clone.wait = randf_range(0.7, 2.2)
	for other: Clone in _clones:  # nobody walks through anybody
		var gap: Vector3 = clone.at - other.at
		if other != clone and gap.length() < 0.85:
			wanted += gap.normalized() * 3.0
	for alien: Alien in net_world.alien_list():
		var gap: Vector3 = (clone.at - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if gap.length() < 0.85:
			wanted += gap.normalized() * 5.0
	clone.speed = clone.speed.move_toward(wanted.limit_length(RUN), 40.0 * delta)
	clone.at = _inside(clone.at + clone.speed * delta)


func _somewhere() -> Vector3:
	if randf() < 0.3:
		return (_stamps.pick_random() as Vector3) + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
	return Vector3(randf_range(0.8 - half().x, half().x - 0.8), 0.0, randf_range(0.8 - half().y, half().y - 0.8))


func _inside(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, 0.5 - half().x, half().x - 0.5), 0.0, clampf(at.z, 0.5 - half().y, half().y - 0.5))


func _tick_stamp(index: int, delta: float) -> void:
	var here: Dictionary = {}
	var before: Dictionary = _holding[index]
	for alien: Alien in net_world.alien_list():
		if not alien.is_stunned() and _on_stamp(index, alien.global_position):
			here[alien.player_index] = (before.get(alien.player_index, 0.0) as float) + delta
	for number: int in _clones.size():
		if _clones[number].down <= 0.0 and _on_stamp(index, _clones[number].at):
			here[100 + number] = (before.get(100 + number, 0.0) as float) + delta
	_holding[index] = here
	for who: int in here:
		if (here[who] as float) < (STAMP_HOLD if who < 100 else CLONE_HOLD):
			continue
		if who < 100:
			points[who] = (points[who] as int) + 1
		_holding[index] = {}
		_stamps[index] = _new_stamp(index)
		return


func _on_stamp(index: int, at: Vector3) -> bool:
	return ((at - _stamps[index]) * Vector3(1.0, 0.0, 1.0)).length() < STAMP_SIZE


func _new_stamp(index: int) -> Vector3:
	var best: Vector3 = Vector3.ZERO
	for attempt: int in 12:
		best = Vector3(randf_range(1.4 - half().x, half().x - 1.4), 0.0, randf_range(1.3 - half().y, half().y - 1.3))
		var clear: bool = true
		for other: int in _stamps.size():
			clear = clear and best.distance_to(_stamps[other]) > (3.0 if other != index else 4.0)
		if clear:
			break
	return best


func _on_hit(alien: Alien, victim: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	_landed[alien.player_index] = true
	points[alien.player_index] = (points[alien.player_index] as int) + CATCH
	_shown[alien.player_index] = SHOWN_CAUGHT
	_shown[victim.player_index] = SHOWN_CAUGHT
	# The clones nearby crowd round, so the caught one can disappear among them again.
	var near: Array[Clone] = _clones.duplicate()
	near.sort_custom(func(first: Clone, second: Clone) -> bool:
		return first.at.distance_squared_to(victim.global_position) < second.at.distance_squared_to(victim.global_position))
	for index: int in mini(5, near.size()):
		near[index].goal = _inside(victim.global_position + Vector3.RIGHT.rotated(Vector3.UP, float(index) * TAU / 5.0) * 1.3)
		near[index].wait = 0.0


## The alien says who it hit first, then that it swung. Nobody there? Maybe it was a clone.
func _on_swing(alien: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	if _landed.erase(seat):
		return
	var victim: Clone = null
	var best: float = REACH
	for clone: Clone in _clones:
		var offset: Vector3 = (clone.at - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if clone.down <= 0.0 and offset.length() < best and offset.normalized().dot(alien.facing()) > 0.35:
			best = offset.length()
			victim = clone
	if victim == null:
		return
	victim.down = DOWN
	victim.speed = alien.facing() * 8.0
	_shown[seat] = SHOWN_WRONG
	points[seat] = maxi((points[seat] as int) - 1, 0)


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(points.get(seat, 0) as int)
	return result


func collect_state() -> Dictionary:
	var places := PackedVector2Array()
	var down := PackedByteArray()
	for clone: Clone in _clones:
		places.append(Vector2(clone.at.x, clone.at.z))
		down.append(int(clone.down > 0.0))
	return {"c": places, "d": down, "s": _stamps, "p": points, "w": _shown, "t": _elapsed}


func apply_state(game_state: Dictionary) -> void:
	_elapsed = game_state.get("t", _elapsed) as float
	points = game_state.get("p", points) as Dictionary
	_shown = game_state.get("w", _shown) as Dictionary
	_stamps.assign(game_state.get("s", _stamps) as Array)
	var places: PackedVector2Array = game_state.get("c", PackedVector2Array())
	var down: PackedByteArray = game_state.get("d", PackedByteArray())
	for index: int in mini(places.size(), _clones.size()):
		_clones[index].at = Vector3(places[index].x, 0.0, places[index].y)
		_clones[index].down = float(down[index])


# ---- Computer player -----------------------------------------------------------------------

## CPUs behave like clones most of the time. Now and then they suspect somebody.
func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	var plan: Dictionary = _bot_plan.get_or_add(seat, {"wait": randf_range(0.3, 1.5), "goal": alien.global_position, "hunt": randf_range(4.0, 9.0)})
	bot.effort = 1.0
	plan["hunt"] = (plan["hunt"] as float) - delta
	if (plan["hunt"] as float) < 0.0:
		_bot_hunt(bot, alien, plan)
		return
	plan["wait"] = (plan["wait"] as float) - delta
	var at: Vector3 = alien.global_position
	for index: int in _stamps.size():
		if _on_stamp(index, at):
			return  # stay for the point
	var goal: Vector3 = plan["goal"]
	if (plan["wait"] as float) > 0.0:
		return
	if ((goal - at) * Vector3(1.0, 0.0, 1.0)).length() < 0.4 or (plan["wait"] as float) < -3.5:
		plan["wait"] = randf_range(0.2, 1.2) * bot.by_level(1.6, 1.0, 0.6)
		var stamp: Vector3 = _stamps.pick_random()
		plan["goal"] = stamp if randf() < bot.by_level(0.4, 0.65, 0.85) else _somewhere()
		return
	bot.steer_to(goal, 0.3)


## Runs up to whoever it suspects. Good CPUs guess right more often, but never always.
func _bot_hunt(bot: Bot, alien: Alien, plan: Dictionary) -> void:
	if not plan.has("rival") and not plan.has("clone"):
		var rivals: Array[Alien] = net_world.alien_list().filter(func(other: Alien) -> bool: return other != alien and other.can_be_hit())
		if not rivals.is_empty() and randf() < bot.by_level(0.15, 0.38, 0.6):
			plan["rival"] = rivals.pick_random()
		else:
			plan["clone"] = randi() % _clones.size()
		plan["give_up"] = 4.0
	plan["give_up"] = (plan["give_up"] as float) - 1.0 / 60.0
	var goal: Vector3 = (plan["rival"] as Alien).global_position if plan.has("rival") else _clones[plan["clone"]].at
	var offset: Vector3 = (goal - alien.global_position) * Vector3(1.0, 0.0, 1.0)
	bot.steer(Vector2(offset.x, offset.z).normalized())
	var swung: bool = offset.length() < 1.2 and alien.facing().dot(offset.normalized()) > 0.6 and bot.press("shove", 1.0)
	if swung or (plan["give_up"] as float) < 0.0:
		plan.erase("rival")
		plan.erase("clone")
		plan["hunt"] = randf_range(6.0, 11.0)
		plan["wait"] = 0.0
		plan["goal"] = _somewhere()


# ---- The picture ---------------------------------------------------------------------------

## With one person at this PC, that person gets a marker. Two on one screen have to work it out.
func _one_of_us() -> bool:
	return Net.mode != Net.Mode.LOCAL or Session.human_count() == 1


func _physics_process(delta: float) -> void:
	super(delta)
	var state: Alien.State = Alien.State.NORMAL
	for clone: Clone in _clones:
		var from: Vector3 = clone.holder.position
		clone.holder.position = clone.at if is_authority() else from.lerp(clone.at, clampf(18.0 * delta, 0.0, 1.0))
		var moved: Vector3 = clone.holder.position - from
		state = Alien.State.STUNNED if clone.down > 0.0 else Alien.State.NORMAL
		if moved.length() > 0.02 and clone.down <= 0.0:
			clone.holder.rotation.y = lerp_angle(clone.holder.rotation.y, atan2(-moved.x, -moved.z), 1.0 - exp(-14.0 * delta))
		clone.rig.tick(delta, clone.holder.position, clone.holder.rotation.y, state, true, false)


func _process(delta: float) -> void:
	var time: float = Time.get_ticks_msec() * 0.001
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var known: bool = phase != Phase.PLAYING or (_shown.get(seat, 0.0) as float) > 0.0
		if known != (_painted[seat] as bool):
			_painted[seat] = known
			alien.set_body_color(seat_color(seat) if known else GREY)
			Fx.burst(self, alien.picture_position() + Vector3(0.0, 0.6, 0.0), seat_color(seat) if known else GREY, 14 if known else 4, 5.0)
			if known:
				Sfx.play("steal", -4.0, 0.8)
		var mine: bool = alien.is_mine() and not Session.is_bot(seat) and _one_of_us()
		alien.set_tag("YOU" if mine and not known else "", seat_color(seat).lightened(0.35), 1.7)
		var now: int = points.get(seat, 0)
		if now != (_seen_points[seat] as int):
			var change: int = now - (_seen_points[seat] as int)
			_seen_points[seat] = now
			if change >= CATCH:
				Fx.popup(self, alien.picture_position() + Vector3(0.0, 1.8, 0.0), "CAUGHT! +%d" % CATCH, Color("ffe08a"), 100)
				Sfx.play("score", -1.0)
				add_shake(0.4)
			elif change < 0:
				Fx.popup(self, alien.picture_position() + Vector3(0.0, 1.8, 0.0), "WRONG ONE!", Color("ff8a7a"), 90)
			elif mine:
				Fx.popup(self, alien.picture_position() + Vector3(0.0, 1.8, 0.0), "+1", Color("ffe08a"), 80)
			(_board[seat] as Label).text = str(now)
	for index: int in _stamp_nodes.size():
		var node: Node3D = _stamp_nodes[index]
		if node.position.distance_to(_stamps[index]) > 0.5:
			Fx.ring(self, node.position, Color("ffd76a"), 1.6, 0.4)  # looks the same for clones
			Sfx.play("pick", -8.0)
			node.position = _stamps[index]
			node.scale = Vector3.ONE * 0.05
		node.scale = node.scale.lerp(Vector3.ONE, 1.0 - exp(-9.0 * delta))
		_stamp_paint[index].emission_energy_multiplier = 0.7 + 0.35 * sin(time * 5.0 + float(index))


func _build_clone(index: int) -> void:
	var clone := Clone.new()
	clone.at = Vector3(randf_range(0.9 - half().x, half().x - 0.9), 0.0, randf_range(0.9 - half().y, half().y - 0.9))
	clone.goal = _somewhere()
	clone.wait = randf_range(0.0, 1.6)
	clone.holder = Node3D.new()
	clone.holder.position = clone.at
	clone.holder.rotation.y = float(index) * 1.7
	add_child(clone.holder)
	clone.rig = AlienRig.new()
	clone.holder.add_child(clone.rig)
	clone.rig.set_kind(KIND)
	clone.rig.set_color(GREY)
	_clones.append(clone)


func _build_stamp(index: int) -> void:
	var node := Node3D.new()
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.position = _stamps[index]
	add_child(node)
	var paint: StandardMaterial3D = Look.glow_material(Color("ffc84a"), 0.8)
	_stamp_paint.append(paint)
	for part: Array in [[STAMP_SIZE, 0.04, paint], [STAMP_SIZE * 0.78, 0.055, Look.toy_material(Color("fff6dc"), 0.7)], [STAMP_SIZE * 0.4, 0.07, paint]]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = part[0] as float
		mesh.bottom_radius = part[0] as float
		mesh.height = part[1] as float
		var disc := MeshInstance3D.new()
		disc.mesh = mesh
		disc.material_override = part[2] as Material
		disc.position.y = 0.02
		node.add_child(disc)
	_stamp_nodes.append(node)


## The score in the corner: over the heads it would give everybody away.
func _build_board() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.position = Vector2(28.0, 18.0)
	layer.add_child(row)
	for seat: int in seats():
		var label := Label.new()
		label.text = "0"
		label.add_theme_font_size_override("font_size", 52)
		label.add_theme_constant_override("outline_size", 12)
		label.add_theme_color_override("font_color", seat_color(seat).lightened(0.2))
		label.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.22))
		row.add_child(label)
		_board[seat] = label
