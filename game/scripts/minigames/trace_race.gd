class_name TraceRace
extends Minigame
## Trace Race. The whole floor is cubes. Every cube you run over takes your colour, also when it
## was somebody else's. Trace a closed ring of your own cubes and everything inside flips to you,
## unless a rival is standing in there. Most cubes when the time is up wins.
## Paint buckets drop in and splash a whole patch.

const GAME_SECONDS: float = 55.0
const CELL: float = 1.1
const GRIDS: Array[Vector2i] = [Vector2i(9, 7), Vector2i(11, 8), Vector2i(13, 9), Vector2i(14, 9), Vector2i(15, 10), Vector2i(16, 10), Vector2i(17, 11)]  # for 2 to 8 players
const NOBODY: int = 255
const RING_CHECK: float = 0.25  # a ring that was blocked closes this soon after the rival leaves
const BUCKET_FIRST: float = 6.0
const BUCKET_EVERY: float = 8.0
const START_PACE: float = 0.92
const SPLASH: float = 2.1  # radius in cubes
const BARE := Color("77727c")  # no player is grey
const STEPS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

@export_group("Speed")
## Everybody gets faster until the end, up to this many times the speed of the start.
@export_range(1.0, 2.5, 0.05) var speed_at_end: float = 1.5
@export_group("Trail")
## Seconds until the ribbon behind you has faded away.
@export_range(1.0, 15.0, 0.5) var trail_seconds: float = 6.0
@export_range(0.1, 1.0, 0.02) var trail_width: float = 0.36
@export_group("")

var grid: Vector2i = GRIDS[2]
## Whose every cube is, row by row (NOBODY = still bare).
var owners: PackedByteArray = []
## The cube the paint bucket stands on, -1 = none.
var bucket: int = -1

var _elapsed: float = 0.0
var _trails: Dictionary = {}  # seat -> its ribbon on the floor
var _ring_clock: float = 0.0
var _bucket_clock: float = BUCKET_FIRST
var _cubes: MultiMesh
var _bounce: PackedFloat32Array = []
var _was_owned: PackedByteArray = []
var _bucket_node: Node3D
var _bucket_shown: int = -1
var _bar: Dictionary = {}  # seat -> its piece of the bar
var _bot_plan: Dictionary = {}  # seat -> cubes still to walk over
var _bot_patience: Dictionary = {}


func allows_catch() -> bool:
	return true


func title() -> String:
	return "TRACE RACE"


func rules() -> String:
	return "Paint the most cubes!\nRun over cubes to paint them, even %s cubes.\nClose a ring and all inside is yours, if no rival stands in it.\nYou get faster and faster." % ("your rivals'" if Teams.are_on() else "other players'")


func duration() -> float:
	return GAME_SECONDS


func controls() -> Array:
	return [["move", "Paint"], ["lunge", "Dive: paint wide"], ["shove", "Shove"], ["jump", "Jump over cubes"]]


func mood() -> String:
	return "fort"


func camera_from() -> Vector3:
	return camera_target() + (super() - camera_target()) * by_crowd(0.76, 0.86, 0.95, 1.17)


func half() -> Vector2:
	return Vector2(GRIDS[crowd - 2]) * CELL / 2.0


func spawn_points() -> Array[Vector3]:
	return oval_of_spots(half().x * 0.7, half().y * 0.66)


# ---- The floor ----------------------------------------------------------------------------

func build_world() -> void:
	grid = GRIDS[crowd - 2]
	owners.resize(grid.x * grid.y)
	owners.fill(NOBODY)
	_was_owned = owners.duplicate()
	_bounce.resize(owners.size())
	RoomKit.fence(self, half().x, "cushions", [Color("8a6fa8"), Color("6a74a8")] as Array[Color], half().y)
	keep_inside(half().x, half().y)
	RoomKit.blanket_fort(self, half().x)
	Look.add_box(self, Vector3(half().x * 2.0 + 0.6, 1.0, half().y * 2.0 + 0.6), Vector3(0.0, -0.53, 0.0), Color("3a3560"))
	var body := StaticBody3D.new()  # the cubes themselves are only a picture, or feet would catch on them
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half().x * 2.0, 0.5, half().y * 2.0)
	shape.shape = box
	shape.position.y = -0.25
	body.add_child(shape)
	add_child(body)
	_cubes = MultiMesh.new()
	_cubes.transform_format = MultiMesh.TRANSFORM_3D
	_cubes.use_colors = true
	_cubes.use_custom_data = true
	_cubes.mesh = Look.rounded_box(Vector3(CELL - 0.07, 0.8, CELL - 0.07), 0.13)
	_cubes.instance_count = owners.size()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://shaders/cubes.gdshader")
	var node := MultiMeshInstance3D.new()
	node.multimesh = _cubes
	node.material_override = paint
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	for index: int in owners.size():
		_draw_cube(index)
	_build_bucket()
	_build_bar()


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		alien.speed_scale = START_PACE
		var trail: FloorTrail = FloorTrail.make(Color(seat_color(alien.player_index).lightened(0.34), 0.95), trail_seconds, trail_width)
		add_child(trail)
		_trails[alien.player_index] = trail


func place_of(index: int) -> Vector3:
	return Vector3((float(index % grid.x) + 0.5) * CELL - half().x, 0.0, (float(index / grid.x) + 0.5) * CELL - half().y)


## Which cube is under this point, -1 = none.
func cube_at(at: Vector3) -> int:
	var cell := Vector2i(floori((at.x + half().x) / CELL), floori((at.z + half().y) / CELL))
	return _index(cell) if _inside(cell) else -1


func _inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid.x and cell.y < grid.y


func _index(cell: Vector2i) -> int:
	return cell.y * grid.x + cell.x


func _cell(index: int) -> Vector2i:
	return Vector2i(index % grid.x, index / grid.x)


func count_of(seat: int) -> int:
	return owners.count(seat)


# ---- Rules (host) -------------------------------------------------------------------------

func tick_host(delta: float) -> void:
	_elapsed += delta
	var painted: Array[int] = []
	for alien: Alien in net_world.alien_list():
		alien.speed_scale = START_PACE * lerpf(1.0, speed_at_end, clampf(_elapsed / GAME_SECONDS, 0.0, 1.0))
	for alien: Alien in net_world.alien_list():
		if _paint_under(alien):
			painted.append(alien.player_index)
	_ring_clock -= delta
	if _ring_clock <= 0.0:
		_ring_clock = RING_CHECK
		painted = seats()
	for seat: int in painted:
		_close_rings(seat)
	_bucket_clock -= delta
	if bucket < 0 and _bucket_clock <= 0.0:
		bucket = _bucket_place()
	elif bucket >= 0:
		for alien: Alien in net_world.alien_list():
			if (alien.global_position - place_of(bucket)).length() < 0.85:
				_splash(alien.player_index)
				break


## True when a cube changed colour.
func _paint_under(alien: Alien) -> bool:
	if alien.is_stunned() or not alien.is_on_floor() and alien.state_id() != Alien.State.LUNGING:
		return false
	var changed: bool = _take(cube_at(alien.global_position), alien.player_index)
	if alien.state_id() == Alien.State.LUNGING:  # a dive paints three wide
		var side: Vector3 = alien.facing().cross(Vector3.UP).normalized() * CELL
		changed = _take(cube_at(alien.global_position + side), alien.player_index) or changed
		changed = _take(cube_at(alien.global_position - side), alien.player_index) or changed
	return changed


func _take(index: int, seat: int) -> bool:
	if index < 0 or owners[index] == seat or Teams.together(seat, owners[index]):  # a team mate's paint stays
		return false
	owners[index] = seat
	return true


## Everything that cannot walk to the edge of the floor without crossing this seat's cubes becomes theirs.
func _close_rings(seat: int) -> void:
	var seen := PackedByteArray()
	seen.resize(owners.size())
	for index: int in owners.size():
		var cell: Vector2i = _cell(index)
		if cell.x == 0 or cell.y == 0 or cell.x == grid.x - 1 or cell.y == grid.y - 1:
			_flood(index, seat, seen)
	for index: int in owners.size():
		if owners[index] == seat or seen[index] == 1:
			continue
		var patch: Array[int] = _flood(index, seat, seen)
		var guarded: bool = false
		for rival: Alien in net_world.alien_list():
			guarded = guarded or rival.player_index != seat and patch.has(cube_at(rival.global_position))
		if not guarded:
			for inner: int in patch:
				_take(inner, seat)


## All cubes connected to this one that are not the seat's. Marks them in `seen`.
func _flood(from: int, seat: int, seen: PackedByteArray) -> Array[int]:
	var found: Array[int] = []
	if owners[from] == seat or seen[from] == 1:
		return found
	seen[from] = 1
	found.append(from)
	var next: int = 0
	while next < found.size():
		var cell: Vector2i = _cell(found[next])
		next += 1
		for step: Vector2i in STEPS:
			if not _inside(cell + step):
				continue
			var other: int = _index(cell + step)
			if owners[other] != seat and seen[other] == 0:
				seen[other] = 1
				found.append(other)
	return found


## Where the player with the fewest cubes has a fair chance: among the cubes nearest to them.
func _bucket_place() -> int:
	var last: Alien = net_world.alien_list()[0]
	for alien: Alien in net_world.alien_list():
		if count_of(alien.player_index) < count_of(last.player_index):
			last = alien
	var best: int = randi() % owners.size()
	for attempt: int in 12:
		var pick: int = randi() % owners.size()
		var gap: float = place_of(pick).distance_to(last.global_position)
		if gap > 2.5 and gap < place_of(best).distance_to(last.global_position) or place_of(best).distance_to(last.global_position) <= 2.5:
			best = pick
	return best


func _splash(seat: int) -> void:
	for index: int in owners.size():
		if Vector2(_cell(index) - _cell(bucket)).length() <= SPLASH:
			_take(index, seat)
	bucket = -1
	_bucket_clock = BUCKET_EVERY * by_crowd(1.0, 1.0, 1.0, 0.6)


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(count_of(seat))
	return result


func collect_state() -> Dictionary:
	return {"o": owners, "b": bucket}


func apply_state(game_state: Dictionary) -> void:
	var now: PackedByteArray = game_state.get("o", PackedByteArray())
	if now.size() == owners.size():
		owners = now
	bucket = game_state.get("b", -1)


# ---- Computer players ---------------------------------------------------------------------

## They think in rings: pick a rectangle worth having, walk its edge, and it fills by itself.
func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	bot.effort = bot.by_level(0.74, 0.88, 0.97)
	if bucket >= 0 and place_of(bucket).distance_to(alien.global_position) < bot.by_level(2.5, 4.5, 6.5):
		bot.steer_to(place_of(bucket), 0.1)
		return
	for rival: Alien in net_world.alien_list():
		var gap: Vector3 = (rival.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if rival != alien and gap.length() < 1.3 and alien.facing().dot(gap.normalized()) > 0.6:
			bot.press("shove", 1.6)
	_bot_patience[seat] = (_bot_patience.get(seat, 0.0) as float) - delta
	var plan: Array = _bot_plan.get(seat, [])
	while not plan.is_empty() and (owners[plan[0] as int] == seat or Teams.together(seat, owners[plan[0] as int])):
		plan.pop_front()
	if plan.is_empty() or (_bot_patience[seat] as float) < 0.0:
		plan = _plan_ring(seat, cube_at(alien.global_position), int(bot.by_level(2.0, 5.0, 14.0)), int(bot.by_level(3.0, 4.0, 5.0)))
		_bot_patience[seat] = 7.0
	_bot_plan[seat] = plan
	if plan.is_empty():
		return
	var goal: Vector3 = place_of(plan[0] as int)
	bot.steer_to(goal, 0.05)
	# A dive down a straight edge is quicker, and three wide.
	if plan.size() > 3 and _cell(plan[0] as int).distance_squared_to(_cell(plan[3] as int)) == 9 and alien.facing().dot((place_of(plan[3] as int) - alien.global_position).normalized()) > 0.95:
		if Session.cpu_level(seat) > 0:
			bot.press("lunge", 2.5)


## The edge of the best of `tries` random rectangles, starting at the corner nearest to `from`.
func _plan_ring(seat: int, from: int, tries: int, widest: int) -> Array:
	var here: Vector2i = _cell(maxi(from, 0))
	var best: Array = []
	var best_worth: float = -INF
	for attempt: int in tries:
		var size := Vector2i(randi_range(3, widest), randi_range(3, widest))
		var corner := Vector2i(randi_range(0, grid.x - size.x), randi_range(0, grid.y - size.y))
		var area := Rect2i(corner, size)
		var gain: float = 0.0
		for y: int in size.y:
			for x: int in size.x:
				var holder: int = owners[_index(corner + Vector2i(x, y))]
				gain += 0.0 if holder == seat or Teams.together(seat, holder) else (1.0 if holder == NOBODY else 1.35)
		for rival: Alien in net_world.alien_list():
			if rival.player_index != seat and area.has_point(_cell(maxi(cube_at(rival.global_position), 0))):
				gain -= 4.0
		var edge: Array = _edge_of(area, here)
		var walk: float = 1.0
		for index: int in edge:
			walk += float(owners[index] != seat and not Teams.together(seat, owners[index]))
		var worth: float = gain / (walk + Vector2(_cell(edge[0] as int) - here).length() * 0.8)
		if worth > best_worth:
			best_worth = worth
			best = edge
	return best


func _edge_of(area: Rect2i, near: Vector2i) -> Array:
	var cells: Array[Vector2i] = []
	var last: Vector2i = area.end - Vector2i.ONE
	for x: int in range(area.position.x, last.x):
		cells.append(Vector2i(x, area.position.y))
	for y: int in range(area.position.y, last.y):
		cells.append(Vector2i(last.x, y))
	for x: int in range(last.x, area.position.x, -1):
		cells.append(Vector2i(x, last.y))
	for y: int in range(last.y, area.position.y, -1):
		cells.append(Vector2i(area.position.x, y))
	var first: int = 0
	for index: int in cells.size():
		if cells[index].distance_squared_to(near) < cells[first].distance_squared_to(near):
			first = index
	var edge: Array = []
	for index: int in cells.size():
		edge.append(_index(cells[(first + index) % cells.size()]))
	return edge


# ---- What you see (every machine) ----------------------------------------------------------

func _process(delta: float) -> void:
	var gained: Dictionary = {}  # seat -> cubes that turned this frame
	for index: int in owners.size():
		if owners[index] != _was_owned[index]:
			_was_owned[index] = owners[index]
			_bounce[index] = 1.0
			if owners[index] != NOBODY:
				var list: Array = gained.get_or_add(owners[index], [])
				list.append(index)
		if _bounce[index] > 0.0:
			_bounce[index] = maxf(_bounce[index] - delta * 2.6, 0.0)
			_draw_cube(index)
	for seat: int in gained:
		_celebrate(seat, gained[seat] as Array)
	_show_bucket(delta)
	for seat: int in _trails:
		var runner: Alien = alien_of(seat)
		if runner != null and phase == Phase.PLAYING:
			(_trails[seat] as FloorTrail).add(runner.picture_position() * Vector3(1.0, 0.0, 1.0) + Vector3(0.0, 0.07 + 0.004 * float(seat), 0.0), delta)
	for seat: int in _bar:
		var piece: Label = _bar[seat]
		var share: float = float(count_of(seat)) / float(owners.size())
		piece.size_flags_stretch_ratio = maxf(share, 0.035)
		piece.text = "%s %d" % [shape_of(seat), count_of(seat)] if seat != NOBODY else ""


## One cube ticks, a patch bangs.
func _celebrate(seat: int, cubes: Array) -> void:
	var mine: bool = seat == Net.local_seat()
	if cubes.size() < 4:
		if mine:
			Sfx.play("tick", -14.0, 0.9 + 0.5 * randf())
		return
	var middle := Vector3.ZERO
	for index: int in cubes:
		middle += place_of(index) / float(cubes.size())
	Fx.popup(self, middle + Vector3(0.0, 1.3, 0.0), "+%d" % cubes.size(), seat_color(seat).lightened(0.35), 90 + 6 * mini(cubes.size(), 14))
	Fx.burst(self, middle + Vector3(0.0, 0.4, 0.0), seat_color(seat).lightened(0.15), 10 + mini(cubes.size(), 16), 6.0)
	Sfx.play("score" if mine else "pop", -2.0 if mine else -7.0)
	if mine:
		add_shake(minf(0.02 * float(cubes.size()), 0.4))


func _draw_cube(index: int) -> void:
	var fresh: float = _bounce[index]
	var lift: float = 0.42 * sin(fresh * PI) * fresh
	_cubes.set_instance_transform(index, Transform3D(Basis.IDENTITY, place_of(index) + Vector3(0.0, lift - 0.4, 0.0)))
	var color: Color = BARE.lightened(0.05 if (_cell(index).x + _cell(index).y) % 2 == 0 else 0.0)
	color.a = 0.0
	if owners[index] != NOBODY:
		color = seat_color(owners[index])
	_cubes.set_instance_color(index, color)
	# The owner's shape on top of the cube (0: none), drawn by the shader.
	var shape: float = 0.0 if owners[index] == NOBODY else float(Marks.SHAPES.find(shape_of(owners[index])) + 1)
	_cubes.set_instance_custom_data(index, Color(fresh * fresh, shape, 0.0))


func on_teams_changed() -> void:
	for index: int in owners.size():
		_draw_cube(index)


func _build_bucket() -> void:
	_bucket_node = Node3D.new()
	_bucket_node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_bucket_node.visible = false
	add_child(_bucket_node)
	for part: Array in [[0.44, 0.34, 0.72, 0.36, Look.toy_material(Color("f7f2e6"), 0.4)], [0.47, 0.47, 0.1, 0.72, Look.toy_material(Color("c9d2e4"), 0.35)],
			[0.40, 0.40, 0.04, 0.77, Look.glow_material(Color("ffd76a"), 1.6)]]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = part[0] as float
		mesh.bottom_radius = part[1] as float
		mesh.height = part[2] as float
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position.y = part[3] as float
		node.material_override = part[4] as Material
		_bucket_node.add_child(node)


func _show_bucket(delta: float) -> void:
	if bucket != _bucket_shown:
		_bucket_shown = bucket
		if bucket >= 0:
			_bucket_node.position = place_of(bucket) + Vector3(0.0, 7.0, 0.0)
			_bucket_node.visible = true
			Sfx.play("whoosh", -8.0)
		else:
			_bucket_node.visible = false
			Fx.ring(self, _bucket_node.position + Vector3(0.0, 0.1, 0.0), Color.WHITE, 3.4, 0.45)
			Sfx.play("smash", -4.0)
	if _bucket_node.visible:
		var up: float = _bucket_node.position.y
		_bucket_node.position.y = maxf(up - delta * 14.0, 0.0)
		if up > 0.0 and _bucket_node.position.y == 0.0:
			Fx.dust(self, _bucket_node.position)
			Sfx.play("land", -4.0)
		_bucket_node.rotation.y += delta * 1.2
		_bucket_node.scale = Vector3.ONE * (1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.008))


## The whole floor as one bar: every colour as long as its share.
func _build_bar() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.position = Vector2(20.0, 18.0)
	row.custom_minimum_size = Vector2(430.0, 34.0)
	layer.add_child(row)
	Phone.keep_clear(row)
	for seat: int in _playing + ([NOBODY] as Array[int]):
		var color: Color = seat_color(seat) if seat != NOBODY else BARE
		var face := StyleBoxFlat.new()
		face.bg_color = color
		face.set_corner_radius_all(7)
		var piece := Label.new()
		piece.add_theme_stylebox_override("normal", face)
		piece.add_theme_font_size_override("font_size", 19)
		piece.add_theme_color_override("font_color", Brand.INK if color.get_luminance() > 0.3 else Color.WHITE)
		piece.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		piece.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		piece.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piece.clip_text = true
		if seat != NOBODY:  # room for the shape and the number, however small the share
			piece.custom_minimum_size.x = 46.0
		row.add_child(piece)
		_bar[seat] = piece
	(_bar[NOBODY] as Label).size_flags_stretch_ratio = 1.0
