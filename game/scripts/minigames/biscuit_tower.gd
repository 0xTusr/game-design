class_name BiscuitTower
extends Minigame
## Biscuit Tower: five floors of iced triangles, one above the other, each floor another flavour. The first visit cracks a
## biscuit, the second one (or standing still) breaks it, and you drop to the floor below. Out of the last floor and you are out.
## A sugar star makes a whole patch crumble under the rival you are looking at.

const GAME_SECONDS: float = 100.0
const FLOORS: int = 5
const DROP: float = 3.2  # height between floors
const SIDE: float = 2.2  # length of one side of a triangle
const TALL: float = SIDE * 0.8660254  # from a side to the corner across
const INSIDE: float = TALL / 3.0  # from the middle to a side
const THICK: float = 0.36
const STAR_EVERY: float = 7.0
const PATCH_WARNING: float = 1.0
const PATCH: float = 1.8  # how far the patch reaches
## Icing and dots of every floor: blueberry, strawberry, lemon, mint, chocolate.
const ICING: Array[Color] = [Color("7f8fe8"), Color("f0719a"), Color("f7c948"), Color("4fc3a5"), Color("8a5a44")]
const DOTS: Array[Color] = [Color("ffe27a"), Color("fff4e6"), Color("ff7f6e"), Color("fff3b0"), Color("ffc4d6")]
const DOUGH := Color("f0c287")

@export_group("Breaking")
## Seconds from the second visit until a biscuit falls.
@export_range(0.1, 3.0, 0.05) var crumble_seconds: float = 0.95
## Standing still on a whole one breaks it after this long.
@export_range(0.3, 5.0, 0.05) var stand_seconds: float = 1.9
## At the end of the game both take only this share of the time, so it always comes to an end.
@export_range(0.2, 1.0, 0.05) var patience_at_end: float = 0.55
## Seconds until that is reached.
@export_range(10.0, 100.0, 5.0) var hurry_after: float = 70.0
@export_group("")


class Biscuit extends RefCounted:
	var home: Vector3
	var points_back: bool = true  # the corner of the triangle points away from the camera
	var storey: int = 0
	var cracked: bool = false
	var stood: float = 0.0
	var touched: float = -1.0  # seconds since it started to break, -1 = holds
	var doom: float = -1.0  # seconds until a star patch takes it, -1 = no
	var gone: bool = false
	var star: bool = false
	var body: StaticBody3D
	var picture: Node3D
	var face: MeshInstance3D
	var seen: int = 0
	var fall: float = 0.0


var _biscuits: Array[Biscuit] = []
var _elapsed: float = 0.0
var _sinks := Spring.new()
var _star_clock: float = 4.0
var _out_at: Dictionary = {}
var _paints: Array[StandardMaterial3D] = []
var _hot: StandardMaterial3D
var _whole: Array[ArrayMesh] = []
var _broken: Array[ArrayMesh] = []
var _star_pictures: Dictionary = {}  # biscuit -> the star over it
var _look_storey: int = 0
var _bot_goal: Dictionary = {}
var _under: Dictionary = {}  # seat -> the biscuit it stood on last


func allows_catch() -> bool:
	return true


func title() -> String:
	return "BISCUIT TOWER"


func rules() -> String:
	return "Be the last one on the tower!\nA cracked biscuit breaks under your feet, so keep moving. Five floors down and you are out. A star breaks a rival's floor."


func controls() -> Array:
	var mine: Alien = my_alien()
	if mine != null and mine.is_ghost():
		return [["move", "Fly"]]
	return [["move", "Move"], ["jump", "Jump"], ["shove", "Shove"], ["lunge", "Dive"]]


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "day"


## Triangles along one side of the floor, which is a hexagon.
func rings() -> int:
	return [3, 3, 3, 4, 4, 4, 4][crowd - 2]


func camera_from() -> Vector3:
	return Vector3(0.0, 13.6, 13.4) * (0.44 + 0.20 * float(rings()))


func camera_target() -> Vector3:
	return Vector3(0.0, -0.3, 0.3)


func spawn_points() -> Array[Vector3]:
	return ring_of_spots(SIDE * (float(rings()) - 0.95))


func build_world() -> void:
	RoomKit.corner(self, -DROP * float(FLOORS), -20.0, [Color("7a9ccc"), Color("86a8d6"), Color("f3dfae")], [
			["bed", Vector3(-7.0, 0.0, -14.0), 0.0, 2.2, 0.3], ["bunny", Vector3(9.0, 0.0, -13.0), -14.0, 2.6, 0.25],
			["mushroom_lamp", Vector3(16.0, 0.0, -10.0), 0.0, 2.6, 0.0], ["toy_box", Vector3(-16.0, 0.0, -8.0), 30.0, 2.2, 0.25],
			["ball", Vector3(-13.0, 0.0, 2.0), 0.0, 2.0, 0.25], ["robot", Vector3(14.0, 0.0, 1.0), -40.0, 1.9, 0.25]])
	for storey: int in FLOORS:
		var paint: StandardMaterial3D = Look.toy_material(Color.WHITE, 0.5)
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		_paints.append(paint)
		_whole.append(_biscuit_mesh(ICING[storey], DOTS[storey], false))
		_broken.append(_biscuit_mesh(ICING[storey].darkened(0.12), DOTS[storey], true))
	_hot = Look.toy_material(Color("ff6a4a"), 0.7)
	_hot.emission_enabled = true
	_hot.emission = Color("ff3a10")
	for storey: int in FLOORS:
		# Rows of triangles, taking turns which way they point, as far as they lie inside the hexagon.
		var many: int = rings()
		for row: int in range(-many, many):
			for column: int in range(-many * 2, many * 2 + 1):
				var back: bool = posmod(row + column, 2) == 0
				var middle := Vector2(float(column) * SIDE / 2.0, float(row) * TALL + (TALL - INSIDE if back else INSIDE))
				if _in_hexagon(middle, SIDE * float(many)):
					_build_biscuit(Vector3(middle.x, -DROP * float(storey), middle.y), storey, back)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		alien.respawn_on_fall = false
		alien.hit_scale = 0.8
		alien.stun_scale = 0.7
		alien.safe_after_hit = 0.8
		alien.knocked_out.connect(func(_who: Alien) -> void: add_shake(0.6))


func tick_host(delta: float) -> void:
	_elapsed += delta
	_star_clock -= delta
	if _star_clock <= 0.0:
		_star_clock = STAR_EVERY
		_place_star()
	for alien: Alien in net_world.alien_list():
		if alien.is_ghost():
			alien.ghost_height = -DROP * float(_lowest_in_use()) + 3.0
			continue
		if alien.global_position.y < -DROP * float(FLOORS - 1) - 2.0:
			_out_at[alien.player_index] = _elapsed
			alien.enter_ghost()
			continue
		var below: Biscuit = biscuit_under(alien.global_position)
		if below != null and alien.is_on_floor():
			if below.star:
				below.star = false
				_strike(alien)
			_step_on(alien, below, delta)
	var patience: float = crumble_seconds * _patience()
	for biscuit: Biscuit in _biscuits:
		if biscuit.gone:
			continue
		if biscuit.touched >= 0.0:
			biscuit.touched += delta
		if biscuit.doom >= 0.0:
			biscuit.doom -= delta
		if biscuit.touched > patience or (biscuit.doom < 0.0 and biscuit.doom > -0.5):
			_take_away(biscuit)


func _take_away(biscuit: Biscuit) -> void:
	biscuit.gone = true
	biscuit.body.process_mode = Node.PROCESS_MODE_DISABLED


## Less patience as the game goes on, so it always comes to an end.
func _patience() -> float:
	return lerpf(1.0, patience_at_end, clampf(_elapsed / hurry_after, 0.0, 1.0))


static func _in_hexagon(at: Vector2, side: float) -> bool:
	for turn: int in 3:
		if absf(at.dot(Vector2.from_angle(PI / 2.0 + PI / 3.0 * float(turn)))) > side * 0.8660254:
			return false
	return true


func _step_on(alien: Alien, below: Biscuit, delta: float) -> void:
	if _under.get(alien.player_index) != below:
		_under[alien.player_index] = below
		if below.cracked and below.touched < 0.0:
			below.touched = 0.0
		below.cracked = true
	below.stood += delta
	if below.stood > stand_seconds * _patience() and below.touched < 0.0:
		below.touched = 0.0


## The biscuit someone stands on (or hangs just above).
func biscuit_under(at: Vector3) -> Biscuit:
	var best: Biscuit = null
	var best_away: float = 0.3  # a little past the side still counts: feet are wide
	for biscuit: Biscuit in _biscuits:
		if biscuit.gone or absf(at.y - biscuit.home.y) > 0.6:
			continue
		var away: float = past_side(biscuit, at)
		if away < best_away:
			best_away = away
			best = biscuit
	return best


## Metres outside the nearest side of the triangle, below zero when inside.
static func past_side(biscuit: Biscuit, at: Vector3) -> float:
	var off := Vector2(at.x - biscuit.home.x, at.z - biscuit.home.z) * (1.0 if biscuit.points_back else -1.0)
	return maxf(off.y, maxf(off.dot(Vector2(-0.8660254, -0.5)), off.dot(Vector2(0.8660254, -0.5)))) - INSIDE


static func storey_of(at: Vector3) -> int:
	return clampi(roundi(-at.y / DROP + 0.12), 0, FLOORS - 1)


func _lowest_in_use() -> int:
	var lowest: int = 0
	for alien: Alien in net_world.alien_list():
		if not alien.is_ghost():
			lowest = maxi(lowest, storey_of(alien.global_position))
	return lowest


## A star appears on a floor where somebody can reach it.
func _place_star() -> void:
	var used: Array[int] = []
	for alien: Alien in net_world.alien_list():
		if not alien.is_ghost():
			used.append(storey_of(alien.global_position))
	var open: Array[Biscuit] = _biscuits.filter(func(biscuit: Biscuit) -> bool:
		return not biscuit.gone and biscuit.touched < 0.0 and biscuit.doom < 0.0 and used.has(biscuit.storey))
	if not open.is_empty():
		open.pick_random().star = true


## The floor under the rival you look at starts to glow, and then it goes.
func _strike(alien: Alien) -> void:
	var best: Alien = null
	var best_score: float = -INF
	for other: Alien in net_world.alien_list():
		if other == alien or other.is_ghost() or Teams.together(alien.player_index, other.player_index):
			continue
		var offset: Vector3 = (other.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		var score: float = alien.facing().dot(offset.normalized())
		if score > best_score:
			best_score = score
			best = other
	if best == null:
		return
	var storey: int = storey_of(best.global_position)
	for biscuit: Biscuit in _biscuits:
		var away := Vector2(best.global_position.x - biscuit.home.x, best.global_position.z - biscuit.home.z)
		if biscuit.storey == storey and not biscuit.gone and away.length() < PATCH:
			biscuit.doom = PATCH_WARNING


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = _out_at[seat] if _out_at.has(seat) else GAME_SECONDS + 100.0 + alien_of(seat).global_position.y
	return result


func is_over() -> bool:
	return seats().size() > 1 and _out_at.size() >= seats().size() - 1 or Teams.settled(seats().filter(func(seat: int) -> bool: return not _out_at.has(seat)))


## One small number per biscuit: whole, cracked, glowing, gone, plus a star.
func collect_state() -> Dictionary:
	var marks := PackedByteArray()
	for biscuit: Biscuit in _biscuits:
		marks.append(_mark(biscuit) + (8 if biscuit.star else 0))
	return {"b": marks, "t": _elapsed}


func _mark(biscuit: Biscuit) -> int:
	return 3 if biscuit.gone else (2 if biscuit.doom >= 0.0 else (4 if biscuit.touched >= 0.0 else int(biscuit.cracked)))


func apply_state(game_state: Dictionary) -> void:
	_elapsed = game_state.get("t", _elapsed) as float
	var marks: PackedByteArray = game_state.get("b", PackedByteArray())
	for index: int in mini(marks.size(), _biscuits.size()):
		var mark: int = marks[index] & 7
		_biscuits[index].star = marks[index] & 8 != 0
		if mark == 3 and not _biscuits[index].gone:
			_take_away(_biscuits[index])
		_biscuits[index].doom = 1.0 if mark == 2 else -1.0
		_biscuits[index].touched = 0.0 if mark == 4 else -1.0
		_biscuits[index].cracked = mark == 1 or mark == 4


# ---- Computer player ----------------------------------------------------------------------

## Always walk to the neighbour with the most whole biscuits around it.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	bot.effort = bot.by_level(0.62, 0.82, 0.95)
	if alien.is_ghost():
		return
	var here: Biscuit = biscuit_under(alien.global_position)
	var goal: Biscuit = _bot_goal.get(seat)
	if goal == null or goal.gone or goal.touched >= 0.0 or goal.doom >= 0.0 or goal == here or goal.storey != storey_of(alien.global_position):
		goal = _bot_pick(alien, bot.by_level(5.0, 1.6, 0.4), bot.by_level(0.1, 0.5, 0.8))
		_bot_goal[seat] = goal
	if goal == null:
		return
	# Easy CPUs dawdle on a breaking biscuit; hard ones are gone before it matters.
	if here != null and here != goal and here.doom < 0.0 and ((here.touched >= 0.0 and here.touched < bot.by_level(0.30, 0.10, 0.0)) or (here.touched < 0.0 and here.stood < bot.by_level(0.8, 0.35, 0.15))):
		bot.steer_to(here.home, 0.2)
		return
	bot.steer_to(goal.home, 0.1)
	var gap: float = Vector2(goal.home.x - alien.global_position.x, goal.home.z - alien.global_position.z).length()
	if gap > INSIDE * 2.0 + 0.2 and _nothing_ahead(alien, goal):
		bot.press("jump", 0.4)


func _nothing_ahead(alien: Alien, goal: Biscuit) -> bool:
	var way: Vector3 = ((goal.home - alien.global_position) * Vector3(1.0, 0.0, 1.0)).normalized()
	return biscuit_under(alien.global_position + way * 0.75) == null or biscuit_under(alien.global_position + way * 1.3) == null


func _bot_pick(alien: Alien, luck: float, bot_care: float) -> Biscuit:
	var best: Biscuit = null
	var best_score: float = -INF
	var storey: int = storey_of(alien.global_position)
	for biscuit: Biscuit in _biscuits:
		if biscuit.gone or biscuit.touched >= 0.0 or biscuit.doom >= 0.0 or biscuit.storey != storey:
			continue
		var away: float = Vector2(biscuit.home.x - alien.global_position.x, biscuit.home.z - alien.global_position.z).length()
		if away < 0.8 or away > SIDE * 1.7:
			continue
		var score: float = -away * 2.2 + randf() * luck + (3.0 if biscuit.star else 0.0) - (1.5 if biscuit.cracked else 0.0)
		for other: Biscuit in _biscuits:
			if other != biscuit and other.storey == storey and not other.gone and other.touched < 0.0 and other.home.distance_to(biscuit.home) < SIDE * 1.02:
				score += bot_care * 0.6
		if score > best_score:
			best_score = score
			best = biscuit
	return best


# ---- The picture --------------------------------------------------------------------------

func _process(delta: float) -> void:
	_follow(delta)
	var time: float = Time.get_ticks_msec() * 0.001
	_hot.emission_energy_multiplier = 0.6 + 0.6 * sin(time * 18.0)
	for index: int in _biscuits.size():
		var biscuit: Biscuit = _biscuits[index]
		var mark: int = _mark(biscuit)
		if mark == 3:
			if biscuit.seen != 3:
				Fx.burst(self, biscuit.home, DOUGH, 7, 3.0)
				Sfx.play("smash", -15.0, 1.7)
			biscuit.fall += delta
			biscuit.picture.position.y = biscuit.home.y - 9.0 * biscuit.fall * biscuit.fall
			biscuit.picture.rotation.x += delta * 2.5
			biscuit.picture.scale = Vector3.ONE * maxf(1.0 - biscuit.fall * 2.0, 0.01)
			biscuit.picture.visible = biscuit.fall < 0.5
		elif mark == 2 or mark == 4:
			biscuit.picture.position = biscuit.home + Vector3(sin(time * 50.0 + float(index)) * 0.035, -0.05, 0.0)
		if mark != biscuit.seen:
			biscuit.seen = mark
			biscuit.face.material_override = _hot if mark == 2 else _paints[biscuit.storey]
			biscuit.face.mesh = _broken[biscuit.storey] if mark == 1 or mark == 4 else _whole[biscuit.storey]
			if mark == 1:
				Sfx.play("tick", -16.0, 1.5)
			if mark == 2:
				Sfx.play("tick", -4.0, 0.6)
		if biscuit.star or _star_pictures.has(biscuit):
			_draw_star(biscuit, time)


func _draw_star(biscuit: Biscuit, time: float) -> void:
	if not biscuit.star or biscuit.gone:
		(_star_pictures[biscuit] as Node3D).queue_free()
		_star_pictures.erase(biscuit)
		return
	if not _star_pictures.has(biscuit):
		var holder := Node3D.new()
		holder.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(holder)
		RoomKit.prop(holder, "star_light", Vector3(0.0, -0.4, 0.0), 0.0, 0.5, 0.0, Vector3.ZERO, 0.9)
		_star_pictures[biscuit] = holder
	var star: Node3D = _star_pictures[biscuit]
	star.rotation.y = time * 2.0
	star.position = biscuit.home + Vector3(0.0, 0.75 + sin(time * 3.0) * 0.12, 0.0)


## The camera goes down with you. Floors above the lowest watched player turn see-through.
func _follow(delta: float) -> void:
	var highest: int = FLOORS
	var lowest: int = 0
	for alien: Alien in net_world.alien_list():
		var watched: bool = alien.is_mine() if Net.mode != Net.Mode.LOCAL else (Session.demo or not Session.is_bot(alien.player_index))
		if watched and not alien.is_ghost():
			highest = mini(highest, storey_of(alien.picture_position()))
			lowest = maxi(lowest, storey_of(alien.picture_position()))
	if highest == FLOORS:  # nobody of ours is left: watch the others
		for alien: Alien in net_world.alien_list():
			if not alien.is_ghost():
				highest = mini(highest, storey_of(alien.picture_position()))
				lowest = maxi(lowest, storey_of(alien.picture_position()))
	if highest == FLOORS:
		return
	var middle: float = -DROP * (float(highest) + float(lowest)) / 2.0
	_camera_home.y = camera_from().y + _sinks.smooth(middle, 0.16, delta)
	_confetti.position.y = _camera_home.y - 5.0
	for storey: int in FLOORS:
		var solid: float = 1.0 if storey >= lowest else (0.0 if storey < highest else 0.35)
		var paint: StandardMaterial3D = _paints[storey]
		paint.albedo_color.a = move_toward(paint.albedo_color.a, solid, delta * 2.5)
	# Far below nobody sees much, and a slow computer does not have to draw it.
	for biscuit: Biscuit in _biscuits:
		biscuit.face.visible = biscuit.storey <= lowest + 2 and _paints[biscuit.storey].albedo_color.a > 0.01


## An iced biscuit: dough with rounded corners, icing on top, three dots. `cracked`: in three pieces that have slipped apart.
static func _biscuit_mesh(icing: Color, dots: Color, cracked: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: Array[Vector2] = [Vector2(0.0, -INSIDE * 2.0), Vector2(SIDE / 2.0, INSIDE), Vector2(-SIDE / 2.0, INSIDE)]
	var pieces: Array = []
	if cracked:
		for index: int in 3:  # from the middle to two sides, with a corner in between
			var corner: Vector2 = corners[index]
			var left: Vector2 = (corner + corners[(index + 2) % 3]) / 2.0
			var right: Vector2 = (corner + corners[(index + 1) % 3]) / 2.0
			pieces.append([PackedVector2Array([corner, right, Vector2.ZERO, left]), corner.normalized() * 0.03, [-0.05, -0.02, -0.075][index]])
	else:
		pieces.append([PackedVector2Array(corners), Vector2.ZERO, 0.0])
	for piece: Array in pieces:
		var shape: PackedVector2Array = piece[0]
		var off := Vector3((piece[1] as Vector2).x, piece[2] as float, (piece[1] as Vector2).y)
		_slab(tool, _rounded(shape, 0.02 if cracked else 0.045, 0.09 if cracked else 0.2), off, -THICK, -0.07, DOUGH.darkened(0.18), DOUGH)
		_slab(tool, _rounded(shape, 0.075 if cracked else 0.15, 0.09 if cracked else 0.17), off, -0.08, 0.0, icing.darkened(0.1), icing)
	for corner: Vector2 in corners:
		var dot := PackedVector2Array()
		for step: int in 8:
			dot.append(corner * 0.47 + Vector2.from_angle(TAU * float(step) / 8.0) * 0.12)
		_slab(tool, dot, Vector3(0.0, -0.05 if cracked else 0.0, 0.0), -0.02, 0.045, dots.darkened(0.1), dots)
	return tool.commit()


## The outline moved in by `inset`, every corner rounded off. The points go round clockwise, seen from above.
static func _rounded(shape: PackedVector2Array, inset: float, bend: float) -> PackedVector2Array:
	const STEPS: int = 4
	var result := PackedVector2Array()
	var count: int = shape.size()
	for index: int in count:
		var here: Vector2 = shape[index]
		var in_way: Vector2 = (here - shape[index - 1]).normalized()
		var out_way: Vector2 = (shape[(index + 1) % count] - here).normalized()
		var from := Vector2(in_way.y, -in_way.x)  # outward, for a shape that goes round clockwise
		var to := Vector2(out_way.y, -out_way.x)
		var middle: Vector2 = here - (from + to).normalized() * (inset + bend) / cos(from.angle_to(to) / 2.0)
		for step: int in STEPS + 1:
			result.append(middle + from.rotated(from.angle_to(to) * float(step) / float(STEPS)) * bend)
	return result


## A flat shape with a height: its top, a bevel and its sides.
static func _slab(tool: SurfaceTool, shape: PackedVector2Array, off: Vector3, bottom: float, top: float, side_color: Color, top_color: Color) -> void:
	var middle := Vector2.ZERO
	for point: Vector2 in shape:
		middle += point / float(shape.size())
	var count: int = shape.size()
	var bevel: float = minf(0.05, (top - bottom) * 0.5)
	for index: int in count:
		var a: Vector2 = shape[index]
		var b: Vector2 = shape[(index + 1) % count]
		var a_in: Vector2 = a.move_toward(middle, bevel)
		var b_in: Vector2 = b.move_toward(middle, bevel)
		var out_a: Vector3 = Vector3(a.x - middle.x, 0.0, a.y - middle.y).normalized()
		var out_b: Vector3 = Vector3(b.x - middle.x, 0.0, b.y - middle.y).normalized()
		var rows: Array = [
			[Vector3(a.x, bottom, a.y), Vector3(b.x, bottom, b.y), Vector3(a.x, top - bevel, a.y), Vector3(b.x, top - bevel, b.y), out_a, out_b, out_a, out_b, side_color],
			[Vector3(a.x, top - bevel, a.y), Vector3(b.x, top - bevel, b.y), Vector3(a_in.x, top, a_in.y), Vector3(b_in.x, top, b_in.y), out_a, out_b, Vector3.UP, Vector3.UP, top_color]]
		for row: Array in rows:
			for corner: int in [0, 1, 2, 2, 1, 3]:
				_point(tool, (row[corner] as Vector3) + off, row[4 + corner] as Vector3, row[8] as Color)
		for spot: Vector2 in [middle, a_in, b_in]:
			_point(tool, Vector3(spot.x, top, spot.y) + off, Vector3.UP, top_color)


static func _point(tool: SurfaceTool, at: Vector3, normal: Vector3, color: Color) -> void:
	tool.set_color(color)
	tool.set_normal(normal)
	tool.add_vertex(at)


func _build_biscuit(home: Vector3, storey: int, points_back: bool) -> void:
	var biscuit := Biscuit.new()
	biscuit.home = home
	biscuit.points_back = points_back
	biscuit.storey = storey
	biscuit.picture = Node3D.new()
	biscuit.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	biscuit.picture.position = home
	add_child(biscuit.picture)
	biscuit.face = MeshInstance3D.new()
	biscuit.face.mesh = _whole[storey]
	biscuit.face.material_override = _paints[storey]
	biscuit.face.rotation.y = 0.0 if points_back else PI
	biscuit.picture.add_child(biscuit.face)
	# On a friend's screen too: their own alien goes ahead of the host and has to stand on something.
	biscuit.body = StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var solid := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for corner: Vector2 in [Vector2(0.0, -INSIDE * 2.0), Vector2(SIDE / 2.0, INSIDE), Vector2(-SIDE / 2.0, INSIDE)] as Array[Vector2]:
		var at: Vector2 = corner * (1.02 if points_back else -1.02)
		for height: float in [0.0, -THICK]:
			points.append(Vector3(at.x, height, at.y))
	solid.points = points
	shape.shape = solid
	biscuit.body.add_child(shape)
	biscuit.body.position = home
	add_child(biscuit.body)
	_biscuits.append(biscuit)
