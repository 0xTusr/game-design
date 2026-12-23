class_name LavaCarpet
extends Minigame
## Lava Carpet: the floor is lava. Cushions, books and blocks float on it, sink under your
## weight and rise again when you leave. One after another they go under for good.
## Touching the lava costs one of three lives and shoots you into the air, onto a free one.

const GAME_SECONDS: float = 60.0
const LIVES: int = 3
const GRIDS: Array[Vector2i] = [Vector2i(3, 3), Vector2i(4, 3), Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4), Vector2i(6, 5)]  # for 2 to 8 players
const SPACING := Vector2(3.5, 3.1)
const HALF: float = 1.12  # half the width of a stone
const THICK: float = 0.9
const REST: float = 0.95  # height of its top above the lava
const SINK_SPEED: float = 0.34
const SINK_LATE: float = 0.35  # extra by the end
const RISE_SPEED: float = 0.55
const FIRST_DOOM: float = 8.0
const DOOM_WARNING: float = 2.4
const DOOM_LAST: float = 52.0  # by then only the last few are left
## How far apart two middles may be for a plain jump to make it.
const JUMP_REACH: float = 4.9
const STOMP: float = 0.55
const GONE: float = -2.5


class Stone extends RefCounted:
	var home: Vector3
	var sunk: float = 0.0
	var doom: float = -1.0  # seconds since it started shaking, -1 = safe
	var body: AnimatableBody3D
	var skin: StandardMaterial3D
	var picture: Node3D
	var shown: float = 0.0
	var seen_doom: bool = false


var lives: Dictionary = {}
var _stones: Array[Stone] = []
var _elapsed: float = 0.0
var _doom_clock: float = FIRST_DOOM
var _out_at: Dictionary = {}
var _burn_wait: Dictionary = {}
var _seen_lives: Dictionary = {}
var _bot_goal: Dictionary = {}
var _thrown: Dictionary = {}  # seat -> the stone it is flying to after a burn


func allows_catch() -> bool:
	return true


func title() -> String:
	return "LAVA CARPET"


func rules() -> String:
	return "The floor is lava! Everything sinks while you stand on it,\nso keep jumping. Three lives. Last one in wins."


func controls() -> Array:
	var mine: Alien = my_alien()
	if mine != null and mine.is_ghost():
		return [["move", "Fly"], ["shove", "Stomp a cushion down"]]
	return [["move", "Move"], ["jump", "Jump"], ["lunge", "Dive"], ["shove", "Shove"]]


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "lava"


func camera_from() -> Vector3:
	return camera_target() + Vector3(0.0, 12.6, 16.0) * by_crowd(0.84, 0.92, 1.0, 1.26)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.4, 0.4)


func spawn_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	var last: Vector2i = GRIDS[crowd - 2] - Vector2i.ONE
	if crowd > 4:
		for row: int in last.y + 1:
			for column: int in last.x + 1:
				points.append(_place(column, last.y - row) + Vector3(0.0, REST + 0.05, 0.0))
		return far_apart(points, crowd)
	var corners: Array[Vector2i] = [Vector2i(0, last.y), Vector2i(last.x, last.y), Vector2i(0, 0), last * Vector2i(1, 0)]
	if crowd == 2:
		corners = [Vector2i(0, 1), Vector2i(2, 1)]
	elif crowd == 3:
		corners[2] = Vector2i(1, 0)
	for place: Vector2i in corners:
		points.append(_place(place.x, place.y) + Vector3(0.0, REST + 0.05, 0.0))
	return points


## Slightly out of line, the same on every machine.
func _place(column: int, row: int) -> Vector3:
	var nudge := Vector3(sin(float(column * 7 + row * 3)) * 0.25, 0.0, cos(float(column * 5 + row * 11)) * 0.2)
	return Vector3((float(column) - float(GRIDS[crowd - 2].x - 1) / 2.0) * SPACING.x, 0.0, (float(row) - float(GRIDS[crowd - 2].y - 1) / 2.0) * SPACING.y) + nudge


func build_world() -> void:
	RoomKit.lava_room(self)
	var colors: Array[Color] = [Color("5fa8d8"), Color("e9c46a"), Color("7cc48d"), Color("c58bd6"), Color("f0ece2"), Color("e98aa0")]
	for row: int in GRIDS[crowd - 2].y:
		for column: int in GRIDS[crowd - 2].x:
			_build_stone(_place(column, row), colors[(column * 2 + row * 3) % colors.size()], (column + row * 2) % 3)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		lives[alien.player_index] = LIVES
		_seen_lives[alien.player_index] = LIVES
		alien.respawn_on_fall = false
		alien.hit_scale = 0.85
		alien.ghost_height = 3.2
		alien.ghost_action.connect(_on_stomp)
		alien.knocked_out.connect(func(_who: Alien) -> void: add_shake(0.7))


func on_playing_started() -> void:
	for alien: Alien in net_world.alien_list():
		alien.safe_after_hit = 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	if is_authority() and is_inside_tree():
		_move_stones(delta)


func tick_host(delta: float) -> void:
	_elapsed += delta
	_doom_clock -= delta
	if _doom_clock <= 0.0:
		_doom_clock = (DOOM_LAST - FIRST_DOOM) / float(maxi(_stones.size() - _stones_left(), 1))
		_doom_one()
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		_burn_wait[seat] = maxf((_burn_wait.get(seat, 0.0) as float) - delta, 0.0)
		if alien.is_on_floor():
			_thrown.erase(seat)
		if not alien.is_ghost() and alien.global_position.y < 0.12 and (_burn_wait[seat] as float) <= 0.0:
			_burn(alien)


func _move_stones(delta: float) -> void:
	var speed: float = SINK_SPEED + SINK_LATE * clampf(_elapsed / GAME_SECONDS, 0.0, 1.0)
	for stone: Stone in _stones:
		var load: int = 0
		if phase == Phase.PLAYING:
			for alien: Alien in net_world.alien_list():
				load += int(_is_on(alien, stone))
		if stone.doom >= 0.0:
			stone.doom += delta
		if stone.doom > DOOM_WARNING:
			stone.sunk += 1.1 * delta
		elif load > 0:
			stone.sunk += speed * float(load) * delta
		else:
			stone.sunk = maxf(stone.sunk - RISE_SPEED * delta, 0.0)
		stone.sunk = minf(stone.sunk, REST - GONE)
		stone.body.global_position = stone.home + Vector3(0.0, _top_of(stone) - THICK / 2.0, 0.0)


func _top_of(stone: Stone) -> float:
	return REST - stone.sunk


func _is_on(alien: Alien, stone: Stone) -> bool:
	if alien.is_ghost() or not alien.is_on_floor():
		return false
	var offset: Vector3 = alien.global_position - stone.home
	return absf(offset.x) < HALF + 0.4 and absf(offset.z) < HALF + 0.4 and absf(alien.global_position.y - _top_of(stone)) < 0.4


## One more than there are players.
func _stones_left() -> int:
	return crowd + 1


func _usable(stone: Stone) -> bool:
	return stone.doom < 0.0


## Sink one for good, but never one that would leave the rest out of jumping reach.
func _doom_one() -> void:
	var open: Array[Stone] = _stones.filter(_usable)
	if open.size() <= _stones_left():
		return
	open.shuffle()
	for candidate: Stone in open:
		var rest: Array[Stone] = open.duplicate()
		rest.erase(candidate)
		if _all_in_reach(rest):
			candidate.doom = 0.0
			return


func _all_in_reach(group: Array[Stone]) -> bool:
	var found: Array[Stone] = [group[0]]
	var index: int = 0
	while index < found.size():
		for other: Stone in group:
			if not found.has(other) and other.home.distance_to(found[index].home) <= JUMP_REACH:
				found.append(other)
		index += 1
	return found.size() == group.size()


func _burn(alien: Alien) -> void:
	var seat: int = alien.player_index
	lives[seat] = (lives[seat] as int) - 1
	_burn_wait[seat] = 0.8
	if (lives[seat] as int) <= 0:
		_out_at[seat] = _elapsed
		alien.global_position.y = 0.5
		alien.enter_ghost()
		return
	# Up and over to the best free stone: time in the air decides how fast sideways.
	var goal: Stone = _best_landing(alien)
	_thrown[seat] = goal
	var rise: float = 13.0
	var seconds: float = rise / Alien.GRAVITY + sqrt(2.0 * maxf(rise * rise / (2.0 * Alien.GRAVITY) - _top_of(goal), 0.1) / Alien.GRAVITY)
	var way: Vector3 = (goal.home - alien.global_position) * Vector3(1.0, 0.0, 1.0) / seconds
	alien._safe_left = 0.0
	alien.stun_scale = seconds / Alien.STUN_TIME
	alien.global_position.y = 0.15
	alien.receive_shove(way / alien.hit_scale)
	alien.velocity.y = rise
	alien._pause = 0.0
	alien._safe_left = seconds + 0.6
	alien.stun_scale = 1.0


func _best_landing(alien: Alien) -> Stone:
	var best: Stone = _stones[0]
	var best_score: float = INF
	for stone: Stone in _stones:
		if not _usable(stone):
			continue
		var score: float = stone.home.distance_to(alien.global_position) * 0.3 + stone.sunk * 4.0
		for other: Alien in net_world.alien_list():
			# Also the ones still in the air: or everybody lands on the same cushion and sinks it.
			score += 3.0 if other != alien and (_is_on(other, stone) or _thrown.get(other.player_index) == stone) else 0.0
		if score < best_score:
			best_score = score
			best = stone
	return best


## A ghost jumps on the cushion below it.
func _on_stomp(ghost: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	for stone: Stone in _stones:
		var offset: Vector3 = (ghost.global_position - stone.home) * Vector3(1.0, 0.0, 1.0)
		if offset.length() < 1.7:
			stone.sunk += STOMP
			return


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = _out_at[seat] if _out_at.has(seat) else GAME_SECONDS + 10.0 * float(lives.get(seat, 0) as int)
	return result


func is_over() -> bool:
	return seats().size() > 1 and _out_at.size() >= seats().size() - 1


func collect_state() -> Dictionary:
	var sunk := PackedFloat32Array()
	var doomed := PackedByteArray()
	for stone: Stone in _stones:
		sunk.append(stone.sunk)
		doomed.append(int(stone.doom >= 0.0))
	var left := PackedInt32Array()
	for seat: int in seats():
		left.append_array([seat, lives[seat] as int])
	return {"k": sunk, "d": doomed, "l": left}


func apply_state(game_state: Dictionary) -> void:
	var sunk: PackedFloat32Array = game_state.get("k", PackedFloat32Array())
	var doomed: PackedByteArray = game_state.get("d", PackedByteArray())
	for index: int in mini(mini(sunk.size(), doomed.size()), _stones.size()):
		_stones[index].sunk = sunk[index]
		_stones[index].doom = 0.0 if doomed[index] == 1 else -1.0
	var left: PackedInt32Array = game_state.get("l", PackedInt32Array())
	for at: int in range(0, left.size() - 1, 2):
		lives[left[at]] = left[at + 1]


## Computer player: stay while it is safe, then jump to the best neighbour.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	bot.effort = bot.by_level(0.86, 1.0, 1.0)
	var seat: int = alien.player_index
	if alien.is_ghost():
		_bot_haunt(bot, alien)
		return
	var here: Stone = null
	for stone: Stone in _stones:
		if _is_on(alien, stone):
			here = stone
	var goal: Stone = _bot_goal.get(seat)
	if here != null and (goal == null or here == goal or not _usable(goal)):
		var leave_at: float = bot.by_level(0.64, 0.30, 0.22) + 0.08 * float(slot_of(seat) % 4)
		if _usable(here) and here.sunk < leave_at:
			_bot_goal.erase(seat)
			bot.steer_to(here.home, 0.4)
			_bot_shove_guest(bot, alien, here)
			return
		goal = _bot_pick(alien, here, bot.by_level(4.0, 1.2, 0.3))
		_bot_goal[seat] = goal
	if goal == null:
		goal = _best_landing(alien)
	bot.steer_to(goal.home, 0.3)
	if here != null and here != goal:
		var way: Vector3 = ((goal.home - here.home) * Vector3(1.0, 0.0, 1.0)).normalized()
		var out: float = ((alien.global_position - here.home) * Vector3(1.0, 0.0, 1.0)).dot(way)
		var edge: float = HALF / maxf(absf(way.x), absf(way.z))
		if out > edge - 0.35:
			bot.press("jump", 0.1)


## `luck`: how much of the choice is a guess.
func _bot_pick(alien: Alien, here: Stone, luck: float) -> Stone:
	var best: Stone = null
	var best_score: float = INF
	for stone: Stone in _stones:
		var distance: float = stone.home.distance_to(here.home)
		if stone == here or not _usable(stone) or distance > JUMP_REACH:
			continue
		var score: float = distance * 0.5 + stone.sunk * 3.0 + randf() * luck
		for other: Alien in net_world.alien_list():
			score += 1.5 if other != alien and (_is_on(other, stone) or _bot_goal.get(other.player_index) == stone) else 0.0
		if score < best_score:
			best_score = score
			best = stone
	return best


func _bot_shove_guest(bot: Bot, alien: Alien, here: Stone) -> void:
	for other: Alien in net_world.alien_list():
		if other != alien and _is_on(other, here):
			var offset: Vector3 = (other.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
			bot.steer(Vector2(offset.x, offset.z).normalized() * 0.5)
			if alien.facing().dot(offset.normalized()) > 0.6:
				bot.press("shove", 1.3)


func _bot_haunt(bot: Bot, alien: Alien) -> void:
	for stone: Stone in _stones:
		for other: Alien in net_world.alien_list():
			if _is_on(other, stone):
				bot.effort = 0.7
				bot.steer_to(stone.home, 0.3)
				if ((stone.home - alien.global_position) * Vector3(1.0, 0.0, 1.0)).length() < 0.8:
					bot.press("shove", 3.6)
				return


# ---- The picture ---------------------------------------------------------------------

func _process(delta: float) -> void:
	var time: float = Time.get_ticks_msec() * 0.001
	for index: int in _stones.size():
		var stone: Stone = _stones[index]
		stone.shown = lerpf(stone.shown, stone.sunk, 1.0 - exp(-18.0 * delta))
		var shaking: bool = stone.doom >= 0.0
		var bob: float = sin(time * 1.6 + float(index) * 1.9) * 0.035
		var shiver: float = sin(time * 47.0 + float(index)) * 0.05 if shaking else 0.0
		stone.picture.position = stone.home + Vector3(shiver, REST - stone.shown - THICK / 2.0 + bob, 0.0)
		stone.picture.rotation = Vector3(sin(time * 1.1 + float(index)) * 0.02, 0.0, cos(time * 1.3 + float(index)) * 0.02 + shiver * 0.4)
		stone.picture.visible = stone.shown < REST - GONE - 0.1
		stone.skin.emission_energy_multiplier = (0.5 + 0.5 * sin(time * 16.0)) * 1.1 if shaking else 0.0
		if shaking and not stone.seen_doom:
			stone.seen_doom = true
			Sfx.play("tick", -6.0, 0.6)
			Fx.ring(self, stone.home + Vector3(0.0, REST, 0.0), Color("ff7a3a"), 1.8, 0.5)
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var left: int = lives.get(seat, 0)
		if left < (_seen_lives.get(seat, left) as int):
			_seen_lives[seat] = left
			var at: Vector3 = alien.picture_position()
			Sfx.play("smash", -3.0, 1.3)
			Sfx.play("jump", 0.0, 1.6)
			Fx.burst(self, at, Color("ff8a2a"), 26, 9.0)
			Fx.popup(self, at + Vector3(0.0, 1.5, 0.0), "HOT HOT HOT!", Color("ffb04a"), 90)
			add_shake(0.45)
			alien.rumble(0.7, 0.9, 0.25)
		alien.set_tag("" if alien.is_ghost() else "●".repeat(left), seat_color(seat).lightened(0.35))


func _build_stone(home: Vector3, color: Color, style: int) -> void:
	var stone := Stone.new()
	stone.home = home
	stone.picture = Node3D.new()
	stone.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stone.picture.position = home
	add_child(stone.picture)
	stone.skin = Look.toy_material(color, 0.8 if style == 0 else 0.45)
	stone.skin.emission_enabled = true
	stone.skin.emission = Color("ff3a10")
	stone.skin.emission_energy_multiplier = 0.0
	match style:
		0:  # cushion with a button
			_add_part(stone, Vector3(HALF * 2.0, THICK, HALF * 2.0), Vector3.ZERO, 0.36, stone.skin)
			_add_part(stone, Vector3(0.36, 0.1, 0.36), Vector3(0.0, THICK / 2.0, 0.0), 0.05, Look.toy_material(color.darkened(0.25)))
		1:  # thick book
			_add_part(stone, Vector3(HALF * 2.0, 0.2, HALF * 2.0), Vector3(0.0, THICK / 2.0 - 0.1, 0.0), 0.08, stone.skin)
			_add_part(stone, Vector3(HALF * 2.0 - 0.2, 0.5, HALF * 2.0 - 0.2), Vector3.ZERO, 0.04, Look.toy_material(Color("f7efdd"), 0.9))
			_add_part(stone, Vector3(HALF * 2.0, 0.2, HALF * 2.0), Vector3(0.0, 0.1 - THICK / 2.0, 0.0), 0.08, stone.skin)
		_:  # wooden block with a painted square
			_add_part(stone, Vector3(HALF * 2.0, THICK, HALF * 2.0), Vector3.ZERO, 0.14, stone.skin)
			_add_part(stone, Vector3(HALF * 1.3, 0.06, HALF * 1.3), Vector3(0.0, THICK / 2.0, 0.0), 0.03, Look.toy_material(color.lightened(0.45), 0.5))
	if is_authority():
		stone.body = AnimatableBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(HALF * 2.0, THICK, HALF * 2.0)
		shape.shape = box
		stone.body.add_child(shape)
		stone.body.position = home + Vector3(0.0, REST - THICK / 2.0, 0.0)
		add_child(stone.body)
	_stones.append(stone)


func _add_part(stone: Stone, size: Vector3, at: Vector3, corner: float, paint: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Look.rounded_box(size, corner)
	node.material_override = paint
	node.position = at
	stone.picture.add_child(node)
