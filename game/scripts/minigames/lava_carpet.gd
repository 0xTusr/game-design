class_name LavaCarpet
extends Minigame
## Lava Carpet: a race over a carpet that falls to pieces. Six parts in a new order every time: loose tiles, a wave of
## falling rows, stripes that take turns, walls with a way through, spouts of lava, and islands to jump. Behind everybody
## the floor goes for good. Touch the lava and it throws you back onto the carpet: that costs time, never the race.
## Every tile follows the clock, so all screens see the same without sending it.

enum Part { LOOSE, WAVE, WALLS, SPOUTS, STRIPES, ISLANDS }

const TILE: float = 2.5
const TOP: float = 0.9  # height of the carpet above the lava
const THICK: float = 0.8
const COLUMNS: Array[int] = [4, 4, 5, 5, 6, 6, 7]  # for 2 to 8 players
const START_ROWS: int = 3
const PART_ROWS: int = 6
const END_ROWS: int = 4
const LAST_CALL: float = 12.0
const WALL_HIGH: float = 2.3  # nobody jumps over that
const DEEP: float = 2.2  # so far down it is out of sight
const PAIRS: Array[Array] = [["5fa8d8", "86c2e6"], ["e9c46a", "f3d892"], ["7cc48d", "a0d8ac"], ["c58bd6", "d8abe4"], ["e98aa0", "f2adbc"], ["e8a06a", "f2bd92"]]

@export_group("Lava Carpet")
## Seconds a tile shakes and glows before it falls.
@export_range(0.3, 3.0, 0.05) var warning: float = 1.0
## Share of the tiles that are loose, in the part full of loose ones.
@export_range(0.0, 0.9, 0.05) var loose_share: float = 0.5
## Metres a second the floor falls away behind everybody, and seconds before that begins.
@export_range(0.0, 5.0, 0.05) var chase_speed: float = 2.9
@export_range(0.0, 20.0, 0.5) var chase_wait: float = 5.0
## Seconds between two bursts of a spout, and how long a burst lasts.
@export_range(1.5, 6.0, 0.1) var spout_every: float = 2.8
@export_range(0.2, 2.0, 0.05) var spout_seconds: float = 0.7
## How high the lava throws you.
@export_range(8.0, 18.0, 0.5) var throw_up: float = 13.0
@export_group("")


class Tile extends RefCounted:
	var row: int = 0
	var column: int = 0
	var color: Color
	var period: float = 0.0  # 0 = never falls by itself
	var offset: float = 0.0
	var down: float = 2.0  # seconds it stays away
	var gone_at: float = INF  # and from then on for ever
	var wall: Node3D
	var shape: CollisionShape3D
	var wall_shape: CollisionShape3D
	var index: int = 0
	var shown: float = -1.0
	var warned: bool = false


class Spout extends RefCounted:
	var at: Vector3
	var offset: float = 0.0
	var tile: Tile
	var jet: MeshInstance3D
	var spot: MeshInstance3D
	var up: bool = false


var clock: float = 0.0
var finish_x: float = 0.0
var order: Array[int] = []
var _seed: int = 0
var _tiles: Array[Tile] = []
var _grid: Dictionary[Vector2i, Tile] = {}
var _spouts: Array[Spout] = []
var _cubes: MultiMesh
var _finish_at: Dictionary = {}
var _call_left: float = -1.0
var _burns: Dictionary = {}  # seat -> how often it touched the lava
var _burn_wait: Dictionary = {}
var _seen_burns: Dictionary = {}
var _seen_in: Dictionary = {}
var _focus: float = 0.0
var _glide := Spring.new()
var _bot_goal: Dictionary = {}


func allows_catch() -> bool:
	return true


func title() -> String:
	return "LAVA CARPET"


func rules() -> String:
	return "First one to the finish wins!\nThe carpet falls apart, and a glowing tile is about to go.\nTouch the lava and it throws you back."


func duration() -> float:
	return 80.0


func mood() -> String:
	return "lava"


func camera_from() -> Vector3:
	return Vector3(2.0, 13.4, 17.6) * by_crowd(1.0, 1.0, 1.04, 1.18)


func camera_target() -> Vector3:
	return Vector3(3.2, 0.6, -0.2)


func shout() -> String:
	return "HURRY!" if _call_left > LAST_CALL - 1.5 else ""


## One number on the screen is enough.
func clock_text() -> String:
	return "" if _call_left >= 0.0 else super()


func last_call_left() -> float:
	return _call_left


func columns() -> int:
	return COLUMNS[crowd - 2]


func half_z() -> float:
	return TILE * float(columns()) / 2.0


func rows() -> int:
	return START_ROWS + Part.size() * (PART_ROWS + 1) + END_ROWS


## The middle of a tile, on top of it.
func place(row: int, column: int) -> Vector3:
	return Vector3((float(row) - 1.0) * TILE, TOP, (float(column) - float(columns() - 1) / 2.0) * TILE)


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var front: int = crowd if crowd <= 4 else ceili(float(crowd) / 2.0)
	for index: int in crowd:
		var line: int = 0 if index < front else 1
		var many: int = front if line == 0 else crowd - front
		var share: float = float(index - line * front) - float(many - 1) / 2.0
		if line == 1 and many == front:
			share += 0.4
		spots.append(Vector3(1.6 - 2.0 * float(line), TOP + 0.05, share * minf(2.2, (half_z() * 2.0 - 1.4) / float(maxi(front - 1, 1)))))
	return spots


## The backdrop is a row of rooms that has to fit together exactly.
func room_size() -> float:
	return 1.0


func build_world() -> void:
	for side: int in 2:
		var holder := Node3D.new()
		holder.position = Vector3(20.0 + 90.0 * float(side), -0.01 * float(side), 0.0)
		add_child(holder)
		RoomKit.lava_room(holder)
	if is_authority():
		_build_course(randi())


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		alien.respawn_on_fall = false
		alien.stun_scale = 0.75
		alien.hit_scale = 0.8
		alien.safe_after_hit = 0.7
		_burns[alien.player_index] = 0
		_seen_burns[alien.player_index] = 0


## The same number builds the same course on every machine.
func _build_course(course_seed: int) -> void:
	_seed = course_seed
	var dice := RandomNumberGenerator.new()
	dice.seed = course_seed
	order.assign(range(Part.size()))
	for index: int in range(order.size() - 1, 0, -1):
		var other: int = dice.randi_range(0, index)
		var kept: int = order[index]
		order[index] = order[other]
		order[other] = kept
	for row: int in rows():
		var inside: int = row - START_ROWS
		var part: int = inside / (PART_ROWS + 1) if inside >= 0 else -1
		var step: int = inside % (PART_ROWS + 1)
		for column: int in columns():
			if part < 0 or part >= order.size() or step == PART_ROWS:  # the start, the finish, and a row to catch your breath
				_add_tile(row, column, Color("f0e2c4") if (row + column) % 2 == 0 else Color("e2cfa8"))
			else:
				var pair: Array = PAIRS[order[part]]
				_plan_tile(order[part] as Part, row, column, step, Color(pair[(row + column) % 2] as String), dice)
	for part: int in order.size():
		var first: int = START_ROWS + part * (PART_ROWS + 1)
		if order[part] == Part.WALLS:
			_plan_walls(first, dice)
		elif order[part] == Part.SPOUTS:
			_plan_spouts(first, dice)
	finish_x = place(rows() - END_ROWS, 0).x - TILE / 2.0
	for tile: Tile in _tiles:
		if tile.row < rows() - END_ROWS:
			tile.gone_at = chase_wait + float(tile.row) * TILE / maxf(chase_speed, 0.01) + absf(float(tile.column) - float(columns() - 1) / 2.0) * 0.12
	_cubes = MultiMesh.new()
	_cubes.transform_format = MultiMesh.TRANSFORM_3D
	_cubes.use_colors = true
	_cubes.use_custom_data = true
	_cubes.mesh = Look.rounded_box(Vector3(TILE - 0.08, THICK, TILE - 0.08), 0.18)
	_cubes.instance_count = _tiles.size()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/cubes.gdshader")
	var node := MultiMeshInstance3D.new()
	node.multimesh = _cubes
	node.material_override = paint
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Worked out once for the whole course: tiles only ever go down from here.
	node.custom_aabb = AABB(Vector3(-6.0, -4.0, -half_z() - 1.0), Vector3(float(rows()) * TILE + 8.0, 8.0, half_z() * 2.0 + 2.0))
	add_child(node)
	RoomKit.finish_arch(self, finish_x, TOP, half_z())
	_draw_tiles()


func _plan_tile(part: Part, row: int, column: int, step: int, color: Color, dice: RandomNumberGenerator) -> void:
	if part == Part.ISLANDS and (row + column) % 2 == 1:
		return  # a hole from the start
	var tile: Tile = _add_tile(row, column, color)
	match part:
		Part.LOOSE:
			if dice.randf() < loose_share:
				tile.period = dice.randf_range(4.6, 6.8)
		Part.ISLANDS:
			if dice.randf() < loose_share * 0.5:
				tile.period = dice.randf_range(5.5, 7.5)
		Part.WAVE:  # comes toward you: one jump over it
			tile.period = 4.6
			tile.down = 1.15
			tile.offset = 0.75 * float(step)
			return
		Part.STRIPES:
			tile.period = 5.2
			tile.down = 1.9
			tile.offset = 2.6 * float(column % 2) + 0.12 * float(step)
			return
	tile.offset = dice.randf() * 10.0


## Three walls with one way through (two in a wide course), each time somewhere else.
func _plan_walls(first: int, dice: RandomNumberGenerator) -> void:
	var gap: int = dice.randi_range(0, columns() - 1)
	for line: int in 3:
		gap = posmod(gap + dice.randi_range(2, columns() - 2), columns())
		var second: int = posmod(gap + columns() / 2, columns()) if columns() >= 5 else gap
		for column: int in columns():
			var tile: Tile = _grid[Vector2i(first + 1 + line * 2, column)]
			if column == gap or column == second:
				tile.period = 5.0
				tile.down = 1.3
				tile.offset = dice.randf() * 5.0
				continue
			tile.wall = Node3D.new()
			tile.wall.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(tile.wall)
			Look.add_box(tile.wall, Vector3(1.1, WALL_HIGH, TILE - 0.12), Vector3(0.0, WALL_HIGH / 2.0, 0.0), tile.color.darkened(0.12), false)
			var body := StaticBody3D.new()
			body.position = place(tile.row, column) + Vector3(0.0, WALL_HIGH / 2.0, 0.0)
			tile.wall_shape = CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.1, WALL_HIGH, TILE)
			tile.wall_shape.shape = box
			body.add_child(tile.wall_shape)
			add_child(body)


func _plan_spouts(first: int, dice: RandomNumberGenerator) -> void:
	for step: int in PART_ROWS:
		var skip: int = dice.randi_range(0, columns() - 1)
		for column: int in columns():
			if column == skip or (column + step) % 2 == 1:
				continue
			var spout := Spout.new()
			spout.tile = _grid[Vector2i(first + step, column)]
			spout.at = place(first + step, column)
			spout.offset = dice.randf() * spout_every
			var ring := CylinderMesh.new()
			ring.top_radius = 0.75
			ring.bottom_radius = 0.75
			ring.height = 0.05
			spout.spot = MeshInstance3D.new()
			spout.spot.mesh = ring
			spout.spot.material_override = Look.glow_material(Color("ff6a1a"), 1.0)
			spout.spot.position = spout.at + Vector3(0.0, 0.01, 0.0)
			add_child(spout.spot)
			var column_of_lava := CylinderMesh.new()
			column_of_lava.top_radius = 0.34
			column_of_lava.bottom_radius = 0.6
			column_of_lava.height = 1.0
			spout.jet = MeshInstance3D.new()
			spout.jet.mesh = column_of_lava
			spout.jet.material_override = Look.glow_material(Color("ff8a2a"), 1.8)
			spout.jet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			spout.jet.visible = false
			add_child(spout.jet)
			_spouts.append(spout)


func _add_tile(row: int, column: int, color: Color) -> Tile:
	var tile := Tile.new()
	tile.row = row
	tile.column = column
	tile.color = color
	tile.index = _tiles.size()
	var body := StaticBody3D.new()
	body.position = place(row, column) - Vector3(0.0, THICK / 2.0, 0.0)
	tile.shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(TILE, THICK, TILE)
	tile.shape.shape = box
	body.add_child(tile.shape)
	add_child(body)
	_tiles.append(tile)
	_grid[Vector2i(row, column)] = tile
	return tile


# ---- Where things are at a given moment ---------------------------------------------------

## How far down this tile is: 0 = you can stand on it. Below 0 = it shakes, and -1 is the last moment.
func depth(tile: Tile, when: float) -> float:
	if when > tile.gone_at:
		return minf((when - tile.gone_at) * 7.0, DEEP)
	if tile.period > 0.0:
		var at: float = fposmod(when + tile.offset, tile.period)
		var falls: float = tile.period - tile.down
		if at > falls:
			return clampf(minf((at - falls) * 7.0, (tile.period - at) * 6.0), 0.01, DEEP)
		if at > falls - warning:
			return -(at - falls + warning) / warning
	if when > tile.gone_at - warning:
		return -(when - tile.gone_at + warning) / warning
	return 0.0


func is_floor(row: int, column: int, when: float) -> bool:
	var tile: Tile = _grid.get(Vector2i(row, column))
	return tile != null and tile.wall == null and depth(tile, when) <= 0.0


func tile_at(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / TILE + 1.0), roundi(at.z / TILE + float(columns() - 1) / 2.0))


## Seconds since this spout began to burst. Below 0 = it bubbles, that many seconds before.
func spout_age(spout: Spout, when: float) -> float:
	var at: float = fposmod(when + spout.offset, spout_every)
	return at if at < spout_seconds else at - spout_every


# ---- Rules (host) -------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if phase == Phase.PLAYING:
		clock += delta
	for tile: Tile in _tiles:
		var away: bool = depth(tile, clock) > 0.12
		if tile.shape.disabled != away:
			tile.shape.disabled = away
			if tile.wall_shape != null:
				tile.wall_shape.disabled = away
	super(delta)


func tick_host(delta: float) -> void:
	if _call_left >= 0.0:
		_call_left = maxf(_call_left - delta, 0.0)
	var front: float = 0.0
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var at: Vector3 = alien.global_position
		front = maxf(front, minf(at.x, finish_x))
		_burn_wait[seat] = maxf((_burn_wait.get(seat, 0.0) as float) - delta, 0.0)
		if at.y < 0.15 and (_burn_wait[seat] as float) <= 0.0:
			_burn(alien)
			continue
		if _finish_at.has(seat):
			alien.global_position.x = maxf(at.x, finish_x + 0.4)
			continue
		if at.x > finish_x + 0.3:
			_finish_at[seat] = duration() - time_left
			if _call_left < 0.0:
				_call_left = LAST_CALL
			continue
		for spout: Spout in _spouts:
			var age: float = spout_age(spout, clock)
			var off := Vector2(at.x - spout.at.x, at.z - spout.at.z)
			if age >= 0.0 and off.length() < 1.0 and at.y < TOP + 2.4 and depth(spout.tile, clock) <= 0.0:
				alien.hit_by_world(Vector3(-6.0, 0.0, signf(off.y + 0.01) * 4.0))
	# On one screen nobody may be left behind the camera.
	if Net.mode == Net.Mode.LOCAL and Session.human_count() > 1 and not Session.demo:
		for alien: Alien in net_world.alien_list():
			if not Session.is_bot(alien.player_index) and alien.global_position.x < front - 15.0:
				_throw(alien, _landing(front - 8.0, alien.global_position.z))


func _burn(alien: Alien) -> void:
	var seat: int = alien.player_index
	_burns[seat] = (_burns.get(seat, 0) as int) + 1
	_burn_wait[seat] = 0.8
	_throw(alien, _landing(alien.global_position.x - TILE, alien.global_position.z))


## The nearest tile to here that will still be there when somebody lands on it, not in front of here if there is a choice.
func _landing(x: float, z: float) -> Vector3:
	var best: Vector3 = place(rows() - END_ROWS, columns() / 2)
	var best_cost: float = INF
	for tile: Tile in _tiles:
		if tile.wall != null or tile.gone_at < clock + 2.6:
			continue
		var at: Vector3 = place(tile.row, tile.column)
		var cost: float = absf(at.x - x) * (2.0 if at.x > x + 0.5 else 1.0) + absf(at.z - z) * 0.6
		if cost >= best_cost:
			continue
		var stays: bool = true
		for step: int in 5:
			stays = stays and depth(tile, clock + 1.0 + 0.3 * float(step)) <= 0.0
		for spout: Spout in _spouts:
			stays = stays and spout.tile != tile
		if stays:
			best_cost = cost
			best = at
	return best


## Up and over: the time in the air decides how fast sideways.
func _throw(alien: Alien, goal: Vector3) -> void:
	var seconds: float = throw_up / Alien.GRAVITY + sqrt(2.0 * maxf(throw_up * throw_up / (2.0 * Alien.GRAVITY) - TOP, 0.1) / Alien.GRAVITY)
	var way: Vector3 = (goal - alien.global_position) * Vector3(1.0, 0.0, 1.0) / seconds
	alien.drop_guard()
	alien.stun_scale = seconds / alien.stun_seconds
	alien.global_position.y = 0.2
	alien.receive_shove(way / alien.hit_scale)
	alien.velocity.y = throw_up
	alien._pause = 0.0
	alien._safe_left = seconds + 0.6
	alien.stun_scale = 0.75


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = 1000.0 - (_finish_at[seat] as float) if _finish_at.has(seat) else maxf(alien_of(seat).global_position.x, 0.0)
	return result


func is_over() -> bool:
	return still_in(_finish_at).is_empty() or _call_left == 0.0


func collect_state() -> Dictionary:
	return {"s": _seed, "c": clock, "k": _call_left, "f": _finish_at, "b": _burns}


func apply_state(game_state: Dictionary) -> void:
	var course_seed: int = game_state.get("s", 0)
	if order.is_empty() and course_seed != 0:
		_build_course(course_seed)
	var said: float = game_state.get("c", clock)
	clock = lerpf(clock, said, 0.2) if absf(clock - said) < 0.5 else said
	_call_left = game_state.get("k", _call_left) as float
	_finish_at = game_state.get("f", _finish_at) as Dictionary
	_burns = game_state.get("b", _burns) as Dictionary


# ---- Computer player -----------------------------------------------------------------------

## Picks a tile a step or two further that will be there when it arrives, goes there, jumps where there is a hole between.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	var at: Vector3 = alien.global_position
	bot.effort = bot.by_level(0.82, 0.93, 1.0)
	if _finish_at.has(seat):
		bot.steer_to(Vector3(finish_x + 5.0, 0.0, spawn_points()[slot_of(seat)].z), 0.4)
		return
	if alien.is_stunned():
		_bot_goal.erase(seat)
		return
	var here: Vector2i = tile_at(at)
	if not alien.is_on_floor():
		if _bot_goal.has(seat):
			var over: Vector2i = _bot_goal[seat]
			bot.steer_to(place(over.x, over.y), 0.15)
		return
	var ahead: float = bot.by_level(0.25, 0.8, 1.0)  # how well it reads the shaking
	var goal: Vector2i = _bot_goal.get(seat, Vector2i(-9, 0))
	if goal.x < 0 or here == goal or not _will_hold(goal, at, ahead):
		goal = _bot_pick(here, at, ahead, bot.by_level(1.4, 0.5, 0.2))
		_bot_goal[seat] = goal
	var spot: Vector3 = place(goal.x, goal.y)
	var way: Vector3 = ((spot - at) * Vector3(1.0, 0.0, 1.0))
	if goal == here:
		bot.steer_to(spot, 0.5)
		return
	bot.steer(Vector2(way.x, way.z).normalized())
	# A hole in front of its feet?
	var foot: Vector2i = tile_at(at + way.normalized() * 0.75)
	if foot != here and not is_floor(foot.x, foot.y, clock + 0.12):
		bot.press("jump", 0.2)


func _will_hold(goal: Vector2i, at: Vector3, ahead: float) -> bool:
	var tile: Tile = _grid.get(goal)
	if tile == null or tile.wall != null:
		return false
	var there: float = clock + place(goal.x, goal.y).distance_to(at) / 4.6 * ahead
	for spout: Spout in _spouts:
		if spout.tile == tile:
			var age: float = spout_age(spout, there)
			if age > -0.45 * ahead or age > -spout_every + spout_seconds and spout_age(spout, clock) >= 0.0:
				return false
	return depth(tile, there) <= 0.0 and depth(tile, there + 0.45 * ahead) <= 0.0


func _bot_pick(here: Vector2i, at: Vector3, ahead: float, luck: float) -> Vector2i:
	var best: Vector2i = here
	var best_cost: float = 3.0 + (8.0 if not _will_hold(here, at, maxf(ahead, 0.6)) else 0.0)
	for row: int in range(-1, 3):
		for side: int in range(-2, 3):
			var goal: Vector2i = here + Vector2i(row, side)
			if goal == here or absi(side) + absi(row) > 3 or not _will_hold(goal, at, ahead):
				continue
			var between: Vector3 = (place(goal.x, goal.y) + at) / 2.0
			var middle: Vector2i = tile_at(between)
			var wall: Tile = _grid.get(middle)
			if wall != null and wall.wall != null:
				continue
			if absi(row) == 2 and side != 0:  # not through the corner of a wall
				var corner: Tile = _grid.get(here + Vector2i(signi(row), side))
				var straight: Tile = _grid.get(here + Vector2i(signi(row), 0))
				if corner != null and corner.wall != null or straight != null and straight.wall != null:
					continue
			var cost: float = 3.0 - float(row) * 2.0 + absf(float(side)) * 0.9 + randf() * luck
			cost += _way_through(goal) * 0.7
			if cost < best_cost:
				best_cost = cost
				best = goal
	return best


## How many tiles sideways the nearest opening is, when the next row is a wall.
func _way_through(goal: Vector2i) -> float:
	var best: float = 9.0
	for line: int in 2:
		var walled: bool = false
		for column: int in columns():
			var tile: Tile = _grid.get(Vector2i(goal.x + 1 + line, column))
			walled = walled or tile != null and tile.wall != null
		if not walled:
			continue
		for column: int in columns():
			var tile: Tile = _grid.get(Vector2i(goal.x + 1 + line, column))
			if tile != null and tile.wall == null:
				best = minf(best, absf(float(column - goal.y)))
		return best
	return 0.0


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_follow(delta)
	_draw_tiles()
	_draw_spouts()
	for seat: int in _finish_at:
		if not _seen_in.has(seat):
			_seen_in[seat] = true
			var alien: Alien = alien_of(seat)
			if alien != null:
				Fx.popup(self, alien.picture_position() + Vector3(0.0, 1.6, 0.0), ORDINALS[clampi(_seen_in.size() - 1, 0, ORDINALS.size() - 1)].to_upper() + "!", seat_color(seat).lightened(0.3), 120)
				Fx.burst(self, alien.picture_position(), seat_color(seat), 30, 8.0)
				Sfx.play("score", -2.0)
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var now: int = _burns.get(seat, 0)
		if now == (_seen_burns.get(seat, 0) as int):
			continue
		_seen_burns[seat] = now
		var at: Vector3 = alien.picture_position()
		var near: float = 0.0 if absf(at.x - _focus) < 14.0 else -14.0
		Sfx.play("smash", -5.0 + near, 1.3)
		Fx.burst(self, at, Color("ff8a2a"), 26, 9.0)
		if is_me(alien) or crowd <= 4:
			Fx.popup(self, at + Vector3(0.0, 1.5, 0.0), "HOT HOT HOT!", Color("ffb04a"), 90)
		if is_me(alien):
			add_shake(0.45)
		alien.rumble(0.7, 0.9, 0.25)


func _draw_tiles() -> void:
	if _cubes == null:
		return
	var time: float = Time.get_ticks_msec() * 0.001
	for tile: Tile in _tiles:
		var deep: float = depth(tile, clock)
		var at: Vector3 = place(tile.row, tile.column) - Vector3(0.0, THICK / 2.0, 0.0)
		var near: bool = absf(at.x - _focus) < 26.0
		if deep == 0.0 and tile.shown == 0.0 or not near and tile.shown == deep:
			continue
		var turn := Basis.IDENTITY
		if deep < 0.0:
			var shiver: float = 0.05 * -deep
			at += Vector3(sin(time * 47.0 + float(tile.index)), 0.0, cos(time * 53.0 + float(tile.index))) * shiver
			turn = Basis(Vector3.RIGHT, sin(time * 41.0 + float(tile.index)) * shiver * 0.7)
			if not tile.warned and near:
				tile.warned = true
				Sfx.play("tick", -20.0, 0.6)
		elif deep > 0.0:
			at.y -= deep
			turn = Basis(Vector3(1.0, 0.0, 0.4).normalized(), deep * 0.16 * (1.0 if tile.index % 2 == 0 else -1.0))
			tile.warned = false
		tile.shown = deep
		_cubes.set_instance_transform(tile.index, Transform3D(turn, at))
		var heat: float = clampf(-deep, 0.0, 1.0) if deep <= 0.0 else 0.8
		_cubes.set_instance_color(tile.index, tile.color.lerp(Color("ff5a1a"), heat * 0.85))
		_cubes.set_instance_custom_data(tile.index, Color(heat * (0.35 + 0.35 * sin(time * 17.0)), 0.0, 0.0, 0.0))
		if tile.wall != null:
			tile.wall.position = at + Vector3(0.0, THICK / 2.0, 0.0)
			tile.wall.visible = deep < DEEP


func _draw_spouts() -> void:
	for spout: Spout in _spouts:
		var there: bool = depth(spout.tile, clock) <= 0.0 and absf(spout.at.x - _focus) < 26.0
		var age: float = spout_age(spout, clock)
		spout.spot.visible = there
		spout.jet.visible = there and age >= 0.0
		if not there:
			continue
		var soon: float = clampf(1.0 + age / 0.95, 0.0, 1.0) if age < 0.0 else 1.0
		spout.spot.scale = Vector3(0.45 + 0.6 * soon, 1.0, 0.45 + 0.6 * soon)
		(spout.spot.material_override as StandardMaterial3D).emission_energy_multiplier = 0.3 + 1.8 * soon
		if age >= 0.0:
			var tall: float = 3.4 * sin(clampf(age / spout_seconds, 0.0, 1.0) * PI) ** 0.5
			spout.jet.scale = Vector3(1.0, maxf(tall, 0.05), 1.0)
			spout.jet.position = spout.at + Vector3(0.0, tall / 2.0, 0.0)
		if spout.up != (age >= 0.0):
			spout.up = age >= 0.0
			if spout.up:
				Fx.burst(self, spout.at + Vector3(0.0, 1.0, 0.0), Color("ff9a3a"), 12, 7.0)
				Sfx.play("jump", -15.0, 0.6)


## Online you follow yourself; on one screen the camera follows the group, near its front.
func _follow(delta: float) -> void:
	var most: float = -INF
	var total: float = 0.0
	var count: int = 0
	for alien: Alien in net_world.alien_list():
		var watched: bool = alien.is_mine() if Net.mode != Net.Mode.LOCAL else (Session.demo or not Session.is_bot(alien.player_index))
		if watched:
			var x: float = minf(alien.picture_position().x, finish_x + 3.0)
			most = maxf(most, x)
			total += x
			count += 1
	if count == 0:
		return
	_focus = _glide.smooth(maxf(total / float(count), most - 5.0), 0.13, delta)
	_camera_home.x = camera_from().x + _focus
	_confetti.position.x = _focus
