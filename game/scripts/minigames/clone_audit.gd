class_name CloneAudit
extends Minigame
## Clone Audit: hide and seek in a crowd. Everybody turns into the same grey alien and mixes with the clones.
## Find the other players and shove them: +3 for you, -1 for them, and they vanish and turn up somewhere else in the
## crowd. Shove a clone and you stand there stunned for half a second, a point poorer. Now and then a bell rings and all
## clones hop. Hop too, or everybody sees that you are no clone. Only you see your own marker.

const GREY := Color("b9bccb")
const KIND: int = 1
const REACH: float = 1.5  # how far a shove looks for a clone
const DOWN: float = 1.1
const HOP: float = 3.9  # how fast up. Slow enough to kick up no dust: a clone does not either
const BELL_FIRST: float = 7.0

@export_group("Clone Audit")
@export_range(30.0, 150.0, 5.0) var game_seconds: float = 75.0
## Clones at the start: x for two players, y for three, z for four, w for eight.
@export var clone_counts: Vector4 = Vector4(15.0, 17.0, 19.0, 22.0)
## Everybody caught takes the place of a clone, so the crowd gets thinner. Never fewer than this.
@export_range(3, 20) var fewest_clones: int = 8
@export_range(1, 10) var catch_points: int = 3
@export_range(0, 10) var caught_costs: int = 1
@export_range(0, 10) var wrong_costs: int = 1
## Seconds you are stunned after shoving a clone.
@export_range(0.1, 3.0, 0.05) var wrong_stun: float = 0.5
## Seconds nobody can see somebody who was caught.
@export_range(0.5, 6.0, 0.1) var hidden_seconds: float = 2.2
## Seconds between two bells.
@export_range(3.0, 30.0, 0.5) var bell_every: float = 9.0
## The clones hop this long after the bell: the quickest and the slowest of them.
@export var hop_after: Vector2 = Vector2(0.3, 1.15)
@export_group("")


class Clone extends RefCounted:
	var at: Vector3 = Vector3.ZERO
	var speed: Vector3 = Vector3.ZERO
	var goal: Vector3 = Vector3.ZERO
	var wait: float = 0.0
	var down: float = 0.0
	var hop_in: float = -1.0  # seconds until it hops, below 0 = not now
	var up: float = 0.0
	var holder: Node3D
	var rig: AlienRig


var points: Dictionary = {}
## seat -> seconds nobody else can see this one.
var hidden: Dictionary = {}
var _elapsed: float = 0.0
var _bell_clock: float = BELL_FIRST
var _bells: int = 0
var _seen_bells: int = 0
var _bell_age: float = 99.0
var _hopped: Dictionary = {}  # seat -> hopped after this bell
var _clones: Array[Clone] = []
var _landed: Dictionary = {}
var _seen_points: Dictionary = {}
var _seen_hidden: Dictionary = {}
var _painted: Dictionary = {}
var _board: Dictionary = {}
var _bot_plan: Dictionary = {}


func allows_block() -> bool:
	return false


func title() -> String:
	return "CLONE AUDIT"


func rules() -> String:
	return "Find the other players in the crowd of clones!\nShove a player and you get %d.\nShove a clone and you lose %d, and stand there stunned.\nWhen the bell rings, hop like the clones do." % [catch_points, wrong_costs]


func controls() -> Array:
	return [["move", "Move"], ["shove", "Catch"], ["jump", "Hop"]]


func marks_you() -> bool:
	return false  # it would give you away to whoever looks at the same screen


func duration() -> float:
	return game_seconds


func shout() -> String:
	return "HOP!" if _bell_age < 0.7 and _bells > 0 else ""


func mood() -> String:
	return "bench"


func camera_from() -> Vector3:
	return Vector3(0.0, 13.0, 13.4) * by_crowd(1.0, 1.0, 1.06, 1.26)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.2, 0.2)


## Half the width and depth of the sheet of paper.
func half() -> Vector2:
	return Vector2(by_crowd(7.4, 7.6, 8.0, 9.6), by_crowd(5.2, 5.3, 5.6, 6.9))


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
	keep_inside(half().x, half().y)
	for index: int in int(by_crowd(clone_counts.x, clone_counts.y, clone_counts.z, clone_counts.w)):
		_build_clone(index)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		points[seat] = 0
		hidden[seat] = 0.0
		_seen_points[seat] = 0
		_seen_hidden[seat] = false
		_painted[seat] = true  # own colours until the clock starts
		alien.set_character(KIND)
		alien.set_hat(0)
		alien.set_glasses(0)
		alien.nameless = true  # a name would give you away
		alien.jump_scale = HOP / alien.jump_speed
		alien.hit_scale = 0.6
		alien.flash_strength = 0.0  # and so would a flash
		if alien._trail != null:
			alien._trail.visible = false  # clones kick up no dust
		alien.hit_landed.connect(_on_hit)
		alien.swung.connect(_on_swing)
	_build_board()


func tick_host(delta: float) -> void:
	_elapsed += delta
	_bell_age += delta
	_bell_clock -= delta
	if _bell_clock <= 0.0:
		_ring()
	for seat: int in hidden:
		if (hidden[seat] as float) > 0.0:
			hidden[seat] = maxf((hidden[seat] as float) - delta, 0.0)
			if (hidden[seat] as float) <= 0.0:
				_turn_up(alien_of(seat))
	for clone: Clone in _clones:
		_wander(clone, delta)
	for alien: Alien in net_world.alien_list():
		if not alien.is_on_floor():
			_hopped[alien.player_index] = true


func _ring() -> void:
	_bells += 1
	_bell_clock = bell_every * randf_range(0.8, 1.25)
	_bell_age = 0.0
	_hopped.clear()
	for clone: Clone in _clones:
		clone.hop_in = randf_range(hop_after.x, hop_after.y)


## Clones run, stop and turn like people do.
func _wander(clone: Clone, delta: float) -> void:
	if clone.hop_in >= 0.0:
		clone.hop_in -= delta
		if clone.hop_in < 0.0 and clone.down <= 0.0:
			clone.up = HOP * randf_range(0.8, 1.0)
	if clone.up != 0.0 or clone.at.y > 0.0:
		clone.up -= Alien.GRAVITY * delta
		clone.at.y = maxf(clone.at.y + clone.up * delta, 0.0)
		if clone.at.y <= 0.0:
			clone.up = 0.0
	if clone.down > 0.0:
		clone.down -= delta
		clone.speed = clone.speed.move_toward(Vector3.ZERO, 14.0 * delta)
		clone.at = _inside(clone.at + clone.speed * delta)
		return
	clone.wait -= delta
	var offset: Vector3 = (clone.goal - clone.at) * Vector3(1.0, 0.0, 1.0)
	var wanted: Vector3 = Vector3.ZERO
	if offset.length() > 0.35 and clone.wait <= 0.0:
		wanted = offset.normalized() * Alien.MOVE_SPEED
	elif clone.wait <= 0.0:
		# Wait here a little, or go straight on somewhere else.
		clone.wait = randf_range(0.2, 2.2) if randf() < 0.75 else 0.0
		clone.goal = _somewhere()
	for other: Clone in _clones:  # nobody walks through anybody
		var gap: Vector3 = clone.at - other.at
		if other != clone and gap.length() < 0.85:
			wanted += gap.normalized() * 3.0
	for alien: Alien in net_world.alien_list():
		var gap: Vector3 = (clone.at - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if gap.length() < 0.85 and (hidden[alien.player_index] as float) <= 0.0:
			wanted += gap.normalized() * 5.0
	wanted.y = 0.0
	clone.speed = clone.speed.move_toward(wanted.limit_length(Alien.MOVE_SPEED), Alien.ACCEL * delta)
	clone.at = _inside(clone.at + clone.speed * delta)


func _somewhere() -> Vector3:
	return Vector3(randf_range(0.8 - half().x, half().x - 0.8), 0.0, randf_range(0.8 - half().y, half().y - 0.8))


func _inside(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, 0.5 - half().x, half().x - 0.5), at.y, clampf(at.z, 0.5 - half().y, half().y - 0.5))


func _on_hit(alien: Alien, victim: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	_landed[alien.player_index] = true
	if (hidden[victim.player_index] as float) > 0.0:
		return
	points[alien.player_index] = (points[alien.player_index] as int) + catch_points
	points[victim.player_index] = maxi((points[victim.player_index] as int) - caught_costs, 0)
	hidden[victim.player_index] = hidden_seconds
	victim.protect(hidden_seconds + 1.0)


## Whoever was caught is back: exactly where a clone just was, so nobody sees anything happen.
func _turn_up(alien: Alien) -> void:
	if alien == null:
		return
	var best: Clone = null
	var best_room: float = -INF
	for clone: Clone in _clones:
		if clone.down > 0.0 or clone.at.y > 0.0:
			continue
		var room: float = randf() * 4.0
		for other: Alien in net_world.alien_list():
			if other != alien:
				room = minf(room + 100.0, room + clampf(clone.at.distance_to(other.global_position), 0.0, 6.0))
		if room > best_room:
			best_room = room
			best = clone
	if best == null:
		return
	alien.global_position = best.at + Vector3(0.0, 0.02, 0.0)
	alien.velocity = best.speed
	alien.set_facing(Vector3.FORWARD.rotated(Vector3.UP, best.holder.rotation.y))
	alien.reset_physics_interpolation()
	if _clones.size() > fewest_clones:
		best.holder.queue_free()
		_clones.erase(best)
	else:  # enough have gone: this one starts again in a far corner
		best.at = _inside(Vector3(-signf(alien.global_position.x + 0.01) * half().x, 0.0, randf_range(-half().y, half().y)))
		best.holder.position = best.at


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
	points[seat] = maxi((points[seat] as int) - wrong_costs, 0)
	alien.drop_guard()
	alien.stun_scale = wrong_stun / alien.stun_seconds
	alien.receive_shove.call_deferred(-alien.facing() * 3.0)
	alien.set_deferred("stun_scale", 1.0)


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(points.get(seat, 0) as int)
	return result


func collect_state() -> Dictionary:
	var places := PackedVector3Array()
	var down := PackedByteArray()
	for clone: Clone in _clones:
		places.append(clone.at)
		down.append(int(clone.down > 0.0))
	return {"c": places, "d": down, "p": points, "w": hidden, "b": _bells}


func apply_state(game_state: Dictionary) -> void:
	points = game_state.get("p", points) as Dictionary
	hidden = game_state.get("w", hidden) as Dictionary
	_bells = game_state.get("b", _bells) as int
	var places: PackedVector3Array = game_state.get("c", PackedVector3Array())
	var down: PackedByteArray = game_state.get("d", PackedByteArray())
	while _clones.size() > places.size() and not places.is_empty():
		# One of them became a player: the one that is nowhere near any place we heard.
		var lost: Clone = _clones[-1]
		var most: float = -1.0
		for index: int in _clones.size():
			var gap: float = INF
			for place: Vector3 in places:
				gap = minf(gap, place.distance_to(_clones[index].at))
			if gap > most:
				most = gap
				lost = _clones[index]
		lost.holder.queue_free()
		_clones.erase(lost)
	for index: int in mini(places.size(), _clones.size()):
		_clones[index].at = places[index]
		_clones[index].down = float(down[index])


# ---- Computer player -----------------------------------------------------------------------

## CPUs behave like clones most of the time. Now and then they suspect somebody.
func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	var plan: Dictionary = _bot_plan.get_or_add(seat, {"wait": randf_range(0.3, 1.5), "goal": alien.global_position, "hunt": randf_range(3.0, 8.0), "bell": 0, "hop": -1.0})
	bot.effort = 1.0
	if (plan["bell"] as int) != _bells:
		plan["bell"] = _bells
		# Some forget to hop, and the good ones look who does not.
		plan["hop"] = randf_range(0.25, 1.1) if randf() < bot.by_level(0.6, 0.85, 0.95) else -1.0
		plan["look"] = 1.45
	if (plan["hop"] as float) >= 0.0:
		plan["hop"] = (plan["hop"] as float) - delta
		if (plan["hop"] as float) < 0.0:
			alien.queue_action("jump")
	if plan.has("look"):
		plan["look"] = (plan["look"] as float) - delta
		if (plan["look"] as float) < 0.0:
			plan.erase("look")
			for other: Alien in net_world.alien_list():
				if other != alien and not _hopped.has(other.player_index) and (hidden[other.player_index] as float) <= 0.0 and randf() < bot.by_level(0.15, 0.45, 0.75):
					plan["hunt"] = -1.0
					plan.erase("clone")
					plan["rival"] = other
					plan["give_up"] = 4.0
					break
	plan["hunt"] = (plan["hunt"] as float) - delta
	if (plan["hunt"] as float) < 0.0:
		_bot_hunt(bot, alien, plan, delta)
		return
	plan["wait"] = (plan["wait"] as float) - delta
	if (plan["wait"] as float) > 0.0:
		return
	var goal: Vector3 = plan["goal"]
	if ((goal - alien.global_position) * Vector3(1.0, 0.0, 1.0)).length() < 0.4 or (plan["wait"] as float) < -3.5:
		plan["wait"] = randf_range(0.2, 1.8)
		plan["goal"] = _somewhere()
		return
	bot.steer_to(goal, 0.3)


## Runs up to whoever it suspects. Good CPUs guess right more often, but never always.
func _bot_hunt(bot: Bot, alien: Alien, plan: Dictionary, delta: float) -> void:
	if not plan.has("rival") and not plan.has("clone"):
		var rivals: Array[Alien] = net_world.alien_list().filter(func(other: Alien) -> bool: return other != alien and (hidden[other.player_index] as float) <= 0.0)
		if not rivals.is_empty() and randf() < bot.by_level(0.15, 0.35, 0.55):
			plan["rival"] = rivals.pick_random()
		else:
			plan["clone"] = _clones.pick_random()
		plan["give_up"] = 4.0
	plan["give_up"] = (plan["give_up"] as float) - delta
	var rival: Alien = plan.get("rival")
	var goal: Vector3 = rival.global_position if rival != null else (plan["clone"] as Clone).at
	var offset: Vector3 = (goal - alien.global_position) * Vector3(1.0, 0.0, 1.0)
	bot.steer(Vector2(offset.x, offset.z).normalized())
	var swung: bool = offset.length() < 1.2 and alien.facing().dot(offset.normalized()) > 0.6 and bot.press("shove", 1.0)
	if swung or (plan["give_up"] as float) < 0.0 or rival != null and (hidden[rival.player_index] as float) > 0.0:
		plan.erase("rival")
		plan.erase("clone")
		plan["hunt"] = randf_range(5.0, 10.0)
		plan["wait"] = 0.0
		plan["goal"] = _somewhere()


# ---- The picture ---------------------------------------------------------------------------

## With one person at this PC, that person gets a marker. Two on one screen have to work it out.
func _one_of_us() -> bool:
	return Net.mode != Net.Mode.LOCAL or Session.human_count() == 1


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_authority():
		_bell_age += delta
	for clone: Clone in _clones:
		var from: Vector3 = clone.holder.position
		clone.holder.position = clone.at if is_authority() else from.lerp(clone.at, clampf(18.0 * delta, 0.0, 1.0))
		var moved: Vector3 = (clone.holder.position - from) * Vector3(1.0, 0.0, 1.0)
		var state: Alien.State = Alien.State.STUNNED if clone.down > 0.0 else Alien.State.NORMAL
		if moved.length() > 0.02 and clone.down <= 0.0:
			clone.holder.rotation.y = lerp_angle(clone.holder.rotation.y, atan2(-moved.x, -moved.z), 1.0 - exp(-14.0 * delta))
		clone.rig.tick(delta, clone.holder.position, clone.holder.rotation.y, state, clone.holder.position.y < 0.05, false)


func _process(_delta: float) -> void:
	if _bells != _seen_bells:
		_seen_bells = _bells
		_bell_age = 0.0
		Sfx.play("go", -6.0, 1.5)
		Sfx.play("tick", 0.0, 1.6)
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var known: bool = phase != Phase.PLAYING
		if known != (_painted[seat] as bool):
			_painted[seat] = known
			alien.set_body_color(seat_color(seat) if known else GREY)
			Fx.burst(self, alien.picture_position() + Vector3(0.0, 0.6, 0.0), seat_color(seat) if known else GREY, 14 if known else 4, 5.0)
		var mine: bool = is_me(alien) and _one_of_us()
		var gone: bool = (hidden.get(seat, 0.0) as float) > 0.0 and not known
		alien.picture().visible = not gone or mine
		if gone != (_seen_hidden[seat] as bool):
			_seen_hidden[seat] = gone
			var at: Vector3 = alien.picture_position() + Vector3(0.0, 0.6, 0.0)
			if gone:  # a puff, and gone. What it turns into, nobody sees
				Fx.burst(self, at, Color("e9ebf5"), 26, 7.0)
				Fx.popup(self, at + Vector3(0.0, 1.0, 0.0), "FOUND!", Brand.TITLE, 110)
				Sfx.play("pop", -1.0)
				add_shake(0.35)
			elif mine:  # only for your own eyes
				Fx.ring(self, alien.global_position + Vector3(0.0, 0.1, 0.0), seat_color(seat), 2.4, 0.7)
		var words: String = ""
		if mine and not known:
			words = "NOBODY SEES YOU" if gone else "YOU"
		alien.set_tag(words, seat_color(seat).lightened(0.35), 1.7)
		var now: int = points.get(seat, 0)
		if now != (_seen_points[seat] as int):
			var change: int = now - (_seen_points[seat] as int)
			_seen_points[seat] = now
			if mine:
				Fx.popup(self, alien.picture_position() + Vector3(0.0, 1.8, 0.0), "%+d" % change, Brand.TITLE if change > 0 else Color("ff8a7a"), 100)
				Sfx.play("score" if change > 0 else "clack", -2.0)
			(_board[seat] as Label).text = str(now)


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


## The score in the corner: over the heads it would give everybody away.
func _build_board() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.position = Vector2(28.0, 18.0)
	layer.add_child(row)
	Phone.keep_clear(row)
	for seat: int in seats():
		var label := Label.new()
		label.text = "0"
		label.add_theme_font_size_override("font_size", 52)
		label.add_theme_constant_override("outline_size", 12)
		label.add_theme_color_override("font_color", seat_color(seat).lightened(0.2))
		label.add_theme_color_override("font_outline_color", Brand.OUTLINE)
		row.add_child(label)
		_board[seat] = label
