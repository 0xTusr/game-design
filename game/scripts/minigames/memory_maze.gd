class_name MemoryMaze
extends Minigame
## Memory Maze: a path lights up on a dark tray of jelly tiles, for five seconds. Then it goes dark and everybody
## has to walk it from memory. A wrong tile wobbles and drops you: back to the start. The tiles you found stay lit
## for you alone: on everybody else's screen they are dark. Three rounds, each path longer.

enum Step { SHOW, RUN, REST }

const ROUNDS: int = 3
const COLUMNS: int = 9  # times seven rows: just fits in the 63 bits of `_walked`
const TILE: float = 1.7
const SHOW_SECONDS: float = 5.0
const RUN_SECONDS: float = 24.0
const LAST_CALL: float = 6.0
const SHELF: float = 3.1
const WOBBLE: float = 0.28
const GONE: float = 1.6
const TURNS: Array[int] = [2, 4, 7]  # steps sideways, per round
const PIECE: float = 4.5  # last round: so many tiles of the path are visible at once
const PRIZES: Array[int] = [5, 3, 2, 1]

@export var rest_seconds: float = 1.2  ## between two rounds
@export_range(0.0, 0.5, 0.01) var forgive: float = 0.16  ## a wrong tile only counts this far in from its edge

var points: Dictionary = {}
var round_now: int = 0
var step: Step = Step.SHOW
var _step_age: float = 0.0
var _call: float = -1.0  # seconds left once the first one is across
var _seed: int = 0
var _built_for: int = -1
var _paths: Array[Array] = []  # each a list of Vector2i(column, row)
var _right: Dictionary = {}  # cell -> true
var _walked: Dictionary = {}  # seat -> one bit for every tile it found this round
var _loose: PackedFloat32Array = []  # seconds since somebody stepped on a wrong tile, -1 = firm
var _across: Array[int] = []  # seats, in order
var _tiles: Array[MeshInstance3D] = []
var _paint: Array[StandardMaterial3D] = []
var _solid: Array[CollisionShape3D] = []
var _gate: CollisionShape3D
var _gate_picture: Node3D
var _falls: Dictionary = {}
var _seen_falls: Dictionary = {}
var _seen_points: Dictionary = {}
var _bot_mind: Dictionary = {}


func allows_catch() -> bool:
	return true


func title() -> String:
	return "MEMORY MAZE"


func rules() -> String:
	return "Remember the path, then walk it in the dark!\nIt lights up for five seconds.\nOne wrong tile and you start again.\n%s" % ("Only your team sees the tiles you have found." if Teams.are_on() else "Only you can see the tiles you have found.")


func controls() -> Array:
	return [["move", "Walk"], ["shove", "Shove them off the path"]]


func duration() -> float:
	return float(ROUNDS) * (SHOW_SECONDS + RUN_SECONDS + rest_seconds) + 3.0


func clock_text() -> String:
	if step == Step.SHOW:
		return str(ceili(maxf(SHOW_SECONDS - _step_age, 0.0)))
	return str(ceili(_time_to_run())) if step == Step.RUN else ""


func _time_to_run() -> float:
	return maxf(_call if _call >= 0.0 else RUN_SECONDS - _step_age, 0.0)


func shout() -> String:
	if step == Step.SHOW and _step_age < 1.2:
		return "ROUND %d" % (round_now + 1)
	if step == Step.RUN and _step_age < 0.7:
		return "GO!"
	return "HURRY!" if _call > LAST_CALL - 1.0 else ""


func mood() -> String:
	return "night"


func rows() -> int:
	return int(by_crowd(4.0, 5.0, 5.0, 7.0))


func half_x() -> float:
	return float(COLUMNS) * TILE / 2.0


func half_z() -> float:
	return float(rows()) * TILE / 2.0


func camera_from() -> Vector3:
	return Vector3(0.0, 14.2, 11.4) * by_crowd(1.08, 1.09, 1.1, 1.22)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.0, 0.2)


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var columns: int = 1 if crowd <= 4 else 2
	var many: int = ceili(float(crowd) / float(columns))
	for index: int in crowd:
		var row: float = float(index / columns) - float(many - 1) / 2.0 + (0.25 if index % columns == 1 else -0.25) * float(columns - 1)
		spots.append(Vector3(-half_x() - 0.75 - 1.4 * float(index % columns), 0.1, row * minf(1.9, (half_z() * 2.0 - 1.4) / float(maxi(many - 1, 1)))))
	return spots


func build_world() -> void:
	RoomKit.corner(self, -3.6, RoomKit.WALL_Z, [Color("3f3a70"), Color("48427e"), Color("e7b8ff")], [
			["bunny", Vector3(-7.6, 0.0, -10.4), 12.0, 1.9, 0.25], ["books", Vector3(6.8, 0.0, -10.2), -16.0, 1.8, 0.25],
			["mushroom_lamp", Vector3(13.4, 0.0, -9.0), 0.0, 1.9, 0.0], ["snow_globe", Vector3(-14.2, 0.0, -6.4), 0.0, 1.7, 0.1],
			["star_light", Vector3(10.3, 0.0, -10.6), 0.0, 1.7, 0.1], ["rings", Vector3(14.4, 0.0, 0.8), 0.0, 1.5, 0.25]])
	for side: float in [-1.0, 1.0]:
		Look.add_box(self, Vector3(SHELF, 0.9, half_z() * 2.0 + 0.8), Vector3(side * (half_x() + SHELF / 2.0), -0.45, 0.0), Color("ffd9a0") if side > 0.0 else Color("a9c8f4"))
		_wall(Vector3(0.6, 8.0, half_z() * 2.0 + 4.0), Vector3(side * (half_x() + SHELF + 0.3), 3.0, 0.0))
		_wall(Vector3(half_x() * 2.0 + SHELF * 2.0, 8.0, 0.6), Vector3(0.0, 3.0, side * (half_z() + 0.3)))
		Look.add_box(self, Vector3(half_x() * 2.0, 0.5, 0.3), Vector3(0.0, -0.25, side * (half_z() + 0.18)), Color("8a7fd0"), false)
	for stripe: int in 6:  # the goal
		var place: float = (float(stripe) - 2.5) * half_z() * 0.33
		Look.add_box(self, Vector3(0.5, 0.05, half_z() * 0.33), Vector3(half_x() + 0.55, 0.01, place), Color("2b2050") if stripe % 2 == 0 else Color("ffffff"), false)
	_gate_picture = Look.add_box(self, Vector3(0.22, 0.6, half_z() * 2.0 + 0.6), Vector3(-half_x() - 0.1, 0.3, 0.0), Color("ffcf5a"), false)
	_gate = _wall(Vector3(0.3, 8.0, half_z() * 2.0 + 2.0), Vector3(-half_x() - 0.05, 3.0, 0.0))
	for index: int in COLUMNS * rows():
		_build_tile(index)
	if is_authority():
		_new_round(randi() % 1000000 + 1)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		points[seat] = 0
		_seen_points[seat] = 0
		_falls[seat] = 0
		_seen_falls[seat] = 0
		alien.jump_scale = 0.0
		alien.speed_scale = 0.8
		alien.hit_scale = 0.62
		alien.stun_scale = 0.7
		alien.safe_after_hit = 0.9
		alien.respawn_on_fall = false


func _wall(size: Vector3, at: Vector3) -> CollisionShape3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.add_child(shape)
	add_child(body)
	return shape


# ---- The path ------------------------------------------------------------------------------

func cell_at(at: Vector3) -> Vector2i:
	return Vector2i(floori((at.x + half_x()) / TILE), floori((at.z + half_z()) / TILE))


func middle_of(cell: Vector2i) -> Vector3:
	return Vector3((float(cell.x) + 0.5) * TILE - half_x(), 0.0, (float(cell.y) + 0.5) * TILE - half_z())


func _index_of(cell: Vector2i) -> int:
	return cell.x * rows() + cell.y if cell.x >= 0 and cell.x < COLUMNS and cell.y >= 0 and cell.y < rows() else -1


## The same number lays the same path on every machine. From five players on there are two.
## It keeps trying until no four right tiles lie in a square: there the path would be a guess.
func _lay_paths() -> void:
	_built_for = _seed
	_walked.clear()
	_loose.resize(COLUMNS * rows())
	_loose.fill(-1.0)
	var dice := RandomNumberGenerator.new()
	dice.seed = _seed
	for attempt: int in 400:
		_try_paths(dice)
		if not doubled():
			return


## Do four right tiles lie in a square somewhere?
func doubled() -> bool:
	for cell: Vector2i in _right:
		if _right.has(cell + Vector2i(1, 0)) and _right.has(cell + Vector2i(0, 1)) and _right.has(cell + Vector2i(1, 1)):
			return true
	return false


func _try_paths(dice: RandomNumberGenerator) -> void:
	_paths.clear()
	_right.clear()
	for number: int in (1 if crowd <= 4 else 2):
		var path: Array[Vector2i] = []
		var row: int = dice.randi_range(0, rows() - 1) if crowd <= 4 else dice.randi_range(0, rows() / 2 - 1) + number * (rows() - rows() / 2)
		var turns: int = TURNS[round_now]
		for column: int in COLUMNS:
			path.append(Vector2i(column, row))
			# Spread the steps sideways over the columns that are left.
			var here: int = clampi(roundi(float(turns) / float(COLUMNS - column) + dice.randf_range(-0.7, 0.9)), 0, turns)
			if column == COLUMNS - 1:
				here = 0  # straight on to the shelf
			var way: int = 1 if dice.randf() < 0.5 else -1
			if row + way * here < 0 or row + way * here >= rows():
				way = -way
			for sideways: int in here:
				if row + way < 0 or row + way >= rows():
					break
				row += way
				turns -= 1
				path.append(Vector2i(column, row))
		_paths.append(path)
		for cell: Vector2i in path:
			_right[cell] = true


## Did this seat find that tile already? In teams: did anybody of the team?
func knows(seat: int, index: int) -> bool:
	return index >= 0 and found_by(seat) >> index & 1 == 1


## One bit for every tile this seat or a team mate found: what lights up for them.
func found_by(seat: int) -> int:
	var found: int = _walked.get(seat, 0) as int
	for other: int in _walked:
		if Teams.together(seat, other):
			found |= _walked[other] as int
	return found


## Is this tile lit by the show right now?
func _shown(cell: Vector2i) -> bool:
	if step != Step.SHOW or phase != Phase.PLAYING:
		return false
	for path: Array in _paths:
		var index: int = path.find(cell)
		if index < 0:
			continue
		if round_now < ROUNDS - 1:
			if _step_age > float(index) * 0.13:
				return true
		else:
			var head: float = _step_age / (SHOW_SECONDS - 0.4) * (float(path.size()) + PIECE)
			if float(index) <= head and float(index) > head - PIECE:
				return true
	return false


# ---- Rules (host) -------------------------------------------------------------------------

func _new_round(new_seed: int) -> void:
	_seed = new_seed
	step = Step.SHOW
	_step_age = 0.0
	_call = -1.0
	_across.clear()
	_bot_mind.clear()
	_lay_paths()


func tick_host(delta: float) -> void:
	_step_age += delta
	for index: int in _loose.size():
		if _loose[index] >= 0.0:
			_loose[index] += delta
			if _loose[index] > GONE:
				_loose[index] = -1.0
	match step:
		Step.SHOW:
			if _step_age >= SHOW_SECONDS:
				step = Step.RUN
				_step_age = 0.0
		Step.RUN:
			if _call >= 0.0:
				_call = maxf(_call - delta, 0.0)
			for alien: Alien in net_world.alien_list():
				_walk(alien)
			if _step_age > RUN_SECONDS or _call == 0.0 or seats().all(func(seat: int) -> bool: return _across.has(seat)):
				step = Step.REST
				_step_age = 0.0
				_call = -1.0
		Step.REST:
			if _step_age > rest_seconds and round_now < ROUNDS - 1:
				round_now += 1
				_new_round(randi() % 1000000 + 1)
				for alien: Alien in net_world.alien_list():
					_to_start(alien)
	for alien: Alien in net_world.alien_list():
		_into_the_hole(alien)
		if alien.global_position.y < -2.2:
			_falls[alien.player_index] = (_falls[alien.player_index] as int) + 1
			_to_start(alien)


func _walk(alien: Alien) -> void:
	var at: Vector3 = alien.global_position
	var seat: int = alien.player_index
	if _across.has(seat):
		alien.global_position.x = maxf(at.x, half_x() + 0.3)
		return
	if not alien.is_on_floor():
		return
	if at.x > half_x() + 0.1:
		points[seat] = (points[seat] as int) + PRIZES[mini(_across.size(), PRIZES.size() - 1)]
		_across.append(seat)
		if _call < 0.0:
			_call = LAST_CALL
		return
	var cell: Vector2i = cell_at(at)
	var index: int = _index_of(cell)
	if index < 0:
		return
	if _right.has(cell):
		_walked[seat] = (_walked.get(seat, 0) as int) | (1 << index)
		return
	var in_from_edge: Vector3 = (at - middle_of(cell)).abs()
	if _loose[index] < 0.0 and maxf(in_from_edge.x, in_from_edge.z) < TILE / 2.0 - forgive:
		_loose[index] = 0.0


## Over a hole you fall. Without this the shoulders of an alien would rest on the tile next to it.
func _into_the_hole(alien: Alien) -> void:
	var cell: Vector2i = cell_at(alien.global_position)
	var index: int = _index_of(cell)
	if index < 0 or _loose[index] <= WOBBLE or alien.global_position.y > 0.3:
		return
	var way: Vector3 = (middle_of(cell) - alien.global_position) * Vector3(1.0, 0.0, 1.0)
	alien.velocity.x = way.x * 6.0
	alien.velocity.z = way.z * 6.0


func _to_start(alien: Alien) -> void:
	alien.global_position = alien.spawn_position + Vector3(0.0, 0.6, 0.0)
	alien.velocity = Vector3.ZERO
	alien.set_facing(Vector3.RIGHT)
	alien.reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	super(delta)
	if not is_inside_tree() or _loose.is_empty():  # a friend's screen, before the host sent the path
		return
	_gate.disabled = step != Step.SHOW and phase == Phase.PLAYING
	for index: int in _solid.size():
		_solid[index].disabled = _loose[index] > WOBBLE


func is_over() -> bool:
	return round_now == ROUNDS - 1 and step == Step.REST and _step_age > rest_seconds * 0.6


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(points.get(seat, 0) as int)
	return result


func collect_state() -> Dictionary:
	var tiles := PackedByteArray()  # 0 firm, 2 wobbling, 3 gone
	for index: int in _loose.size():
		tiles.append(3 if _loose[index] > WOBBLE else (2 if _loose[index] >= 0.0 else 0))
	return {"s": _seed, "r": round_now, "e": step, "a": _step_age, "l": _call, "p": points, "f": _falls, "t": tiles, "w": _walked}


func apply_state(game_state: Dictionary) -> void:
	round_now = clampi(game_state.get("r", round_now) as int, 0, ROUNDS - 1)
	step = game_state.get("e", step) as Step
	_step_age = game_state.get("a", _step_age) as float
	_call = game_state.get("l", _call) as float
	points = game_state.get("p", points) as Dictionary
	_falls = game_state.get("f", _falls) as Dictionary
	_seed = game_state.get("s", _seed) as int
	if _seed != _built_for:
		_lay_paths()
	var tiles: PackedByteArray = game_state.get("t", PackedByteArray())
	_walked = game_state.get("w", _walked) as Dictionary
	for index: int in mini(tiles.size(), _loose.size()):
		_loose[index] = -1.0 if tiles[index] < 2 else (WOBBLE / 2.0 if tiles[index] == 2 else WOBBLE + 0.1)


# ---- Computer player -----------------------------------------------------------------------

## Remembers the path with a few holes in it. A tile it got wrong once, it knows the next time.
func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	var at: Vector3 = alien.global_position
	bot.effort = bot.by_level(0.7, 0.85, 1.0)
	if step != Step.RUN or _across.has(seat):
		return
	if not _bot_mind.has(seat):
		var path: Array = _paths[slot_of(seat) % _paths.size()]
		var wrong: Dictionary = {}
		for index: int in path.size():
			if randf() < bot.by_level(0.17, 0.08, 0.03):
				wrong[index] = _wrong_tile(path, index)
		_bot_mind[seat] = {"path": path, "at": 0, "wrong": wrong, "wait": randf() * bot.by_level(3.5, 2.0, 1.0), "falls": _falls[seat]}
	var mind: Dictionary = _bot_mind[seat]
	if (mind["falls"] as int) != (_falls[seat] as int):
		mind["falls"] = _falls[seat]
		(mind["wrong"] as Dictionary).erase(mind["at"])
		mind["at"] = 0
		mind["wait"] = randf_range(0.2, 0.8) * bot.by_level(2.0, 1.2, 0.8)
	mind["wait"] = (mind["wait"] as float) - delta
	if (mind["wait"] as float) > 0.0 or at.y < -0.3 or alien.is_stunned():
		return
	var way: Array = mind["path"]
	var index: int = mind["at"]
	if index >= way.size():
		bot.steer_to(Vector3(half_x() + 1.5, 0.0, at.z), 0.1)
		return
	# Pushed off the line? Look for the nearest tile of the path again.
	var here: Vector2i = cell_at(at)
	var found: int = way.find(here)
	if found >= 0 and absi(found - index) > 1:
		index = found
		mind["at"] = index
	var next: Vector2i = way[index]
	var goal: Vector3 = middle_of(next)
	var lit: bool = knows(seat, _index_of(next))
	for other: Alien in net_world.alien_list():  # somebody stands there: then it must be right
		lit = lit or other != alien and other.is_on_floor() and cell_at(other.global_position) == next and _loose[_index_of(next)] < 0.0
	if (mind["wrong"] as Dictionary).has(index) and not lit:
		goal = middle_of((mind["wrong"] as Dictionary)[index] as Vector2i)
	if ((goal - at) * Vector3(1.0, 0.0, 1.0)).length() < 0.42:
		if here == next:
			mind["at"] = index + 1
			if randf() < bot.by_level(0.3, 0.15, 0.05):
				mind["wait"] = randf_range(0.2, 0.7)  # let me think
		return
	bot.steer_to(goal, 0.1)
	for other: Alien in net_world.alien_list():
		var gap: Vector3 = other.global_position - at
		if other != alien and gap.length() < 1.4 and at.x > -half_x() and alien.facing().dot(gap.normalized()) > 0.6 and randf() < bot.by_level(0.005, 0.015, 0.03):
			bot.press("shove", 2.5)


## A tile next to the way it came that is not on the path.
func _wrong_tile(path: Array, index: int) -> Vector2i:
	var from: Vector2i = path[index - 1] if index > 0 else (path[0] as Vector2i) + Vector2i(-1, 0)
	for side: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)] as Array[Vector2i]:
		if _index_of(from + side) >= 0 and not _right.has(from + side):
			return from + side
	return path[index]


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _built_for < 0:
		return
	_gate_picture.position.y = lerpf(_gate_picture.position.y, 0.3 if step == Step.SHOW or phase != Phase.PLAYING else -0.8, 1.0 - exp(-9.0 * delta))
	var time: float = Time.get_ticks_msec() * 0.001
	var mine: int = 0  # what the people at this screen found themselves
	for alien: Alien in net_world.alien_list():
		if is_me(alien):
			mine |= found_by(alien.player_index)
	for index: int in _tiles.size():
		var cell := Vector2i(index / rows(), index % rows())
		var show_now: bool = _shown(cell) or (step == Step.REST and _right.has(cell))
		var bright: float = 1.0 if show_now else (0.7 if mine >> index & 1 == 1 else 0.0)
		var paint: StandardMaterial3D = _paint[index]
		var loose: bool = _loose[index] >= 0.0
		var color: Color = Color("ff6a5a") if loose else (Color("7dffc0") if show_now else Brand.TITLE)
		paint.emission = paint.emission.lerp(color, 1.0 - exp(-20.0 * delta))
		paint.emission_energy_multiplier = lerpf(paint.emission_energy_multiplier, 0.8 if loose else bright * 0.95, 1.0 - exp(-14.0 * delta))
		var tile: MeshInstance3D = _tiles[index]
		var down: bool = _loose[index] > WOBBLE
		tile.position.y = lerpf(tile.position.y, -3.4 if down else -0.2, 1.0 - exp(-(7.0 if down else 9.0) * delta))
		tile.rotation.z = 0.09 * sin(time * 60.0) if loose and not down else 0.0
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var fell: int = _falls.get(seat, 0)
		if fell != (_seen_falls[seat] as int):
			_seen_falls[seat] = fell
			Fx.popup(self, alien.picture_position() + Vector3(0.0, 1.4, 0.0), "WRONG!", Color("ff9a8a"), 80)
			Sfx.play("dive", -5.0, 0.7)
		var now: int = points.get(seat, 0)
		if now != (_seen_points[seat] as int):
			Fx.popup(self, alien.picture_position() + Vector3(0.0, 1.7, 0.0), "+%d" % (now - (_seen_points[seat] as int)), Brand.TITLE, 110)
			Fx.burst(self, alien.picture_position() + Vector3(0.0, 0.7, 0.0), seat_color(seat), 18, 6.0)
			_seen_points[seat] = now
			Sfx.play("score", -3.0)
		alien.set_tag(str(now) if now > 0 else "", seat_color(seat).lightened(0.35))


func _build_tile(index: int) -> void:
	var cell := Vector2i(index / rows(), index % rows())
	var paint: StandardMaterial3D = Look.toy_material(Color("5b4fa0") if (cell.x + cell.y) % 2 == 0 else Color("53489a"), 0.22)
	paint.emission_enabled = true
	paint.emission = Color("7dffc0")
	paint.emission_energy_multiplier = 0.0
	var tile := MeshInstance3D.new()
	tile.mesh = Look.rounded_box(Vector3(TILE - 0.1, 0.4, TILE - 0.1), 0.14)
	tile.material_override = paint
	tile.position = middle_of(cell) + Vector3(0.0, -0.2, 0.0)
	tile.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(tile)
	_tiles.append(tile)
	_paint.append(paint)
	_solid.append(_wall(Vector3(TILE, 0.4, TILE), middle_of(cell) + Vector3(0.0, -0.2, 0.0)))
