class_name BiscuitTower
extends Minigame
## Biscuit Tower: three floors of biscuits, one above the other. The first visit cracks a
## biscuit, the second one (or standing still) breaks it, and you drop to the floor below. Out of the last floor and you are out.
## A sugar star makes a whole patch crumble under the rival you are looking at.

const GAME_SECONDS: float = 75.0
const FLOORS: int = 3
const DROP: float = 3.4  # height between floors
const SIZE: float = 0.98  # middle to corner of a biscuit
const THICK: float = 0.34
const CRUMBLE: float = 0.5  # from the second visit until it falls
const STAND: float = 1.1  # standing still this long breaks a whole one
const STAR_EVERY: float = 7.0
const PATCH_WARNING: float = 1.0
const PATCH: float = 1.8  # how far the patch reaches
const COLORS: Array[Color] = [Color("f0b877"), Color("e58fa6"), Color("8fc7a2")]


class Biscuit extends RefCounted:
	var home: Vector3
	var storey: int = 0
	var cracked: bool = false
	var stood: float = 0.0
	var touched: float = -1.0  # seconds since it started to break, -1 = holds
	var doom: float = -1.0  # seconds until a star patch takes it, -1 = no
	var gone: bool = false
	var star: bool = false
	var body: StaticBody3D
	var picture: Node3D
	var star_picture: Node3D
	var seen: int = 0
	var fall: float = 0.0


var _biscuits: Array[Biscuit] = []
var _elapsed: float = 0.0
var _star_clock: float = 4.0
var _out_at: Dictionary = {}
var _paints: Array[StandardMaterial3D] = []
var _hot: StandardMaterial3D
var _look_storey: int = 0
var _bot_goal: Dictionary = {}
var _under: Dictionary = {}  # seat -> the biscuit it stood on last


func allows_catch() -> bool:
	return true


func title() -> String:
	return "BISCUIT TOWER"


func rules() -> String:
	return "Keep moving! A cracked biscuit breaks under your feet.\nThree floors down and you're out. Stars break a rival's floor."


func controls() -> Array:
	var mine: Alien = my_alien()
	if mine != null and mine.is_ghost():
		return [["move", "Fly"], ["shove", "Crack a biscuit"]]
	return [["move", "Move"], ["jump", "Jump"], ["shove", "Shove"], ["lunge", "Dive"]]


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "day"


## Rows of biscuits: rings round the middle one.
func rings() -> int:
	return [3, 3, 4, 4, 5, 5, 5][crowd - 2]


func camera_from() -> Vector3:
	return Vector3(0.0, 13.4, 14.2) * (0.38 + 0.18 * float(rings()))


func camera_target() -> Vector3:
	return Vector3(0.0, -0.3, 0.3)


func spawn_points() -> Array[Vector3]:
	return ring_of_spots(SIZE * 1.732 * (float(rings()) - 1.0))


func build_world() -> void:
	RoomKit.corner(self, -DROP * 3.0, -20.0, [Color("7a9ccc"), Color("86a8d6"), Color("f3dfae")], [
			["bed", Vector3(-7.0, 0.0, -14.0), 0.0, 2.2, 0.3], ["bunny", Vector3(9.0, 0.0, -13.0), -14.0, 2.6, 0.25],
			["mushroom_lamp", Vector3(16.0, 0.0, -10.0), 0.0, 2.6, 0.0], ["toy_box", Vector3(-16.0, 0.0, -8.0), 30.0, 2.2, 0.25],
			["ball", Vector3(-13.0, 0.0, 2.0), 0.0, 2.0, 0.25], ["robot", Vector3(14.0, 0.0, 1.0), -40.0, 1.9, 0.25]])
	for index: int in FLOORS * 2:
		var paint: StandardMaterial3D = Look.toy_material(COLORS[index % FLOORS] if index < FLOORS else COLORS[index % FLOORS].darkened(0.22), 0.75)
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		_paints.append(paint)
	_hot = Look.toy_material(Color("ff6a4a"), 0.7)
	_hot.emission_enabled = true
	_hot.emission = Color("ff3a10")
	for storey: int in FLOORS:
		var many: int = rings()
		for q: int in range(-many, many + 1):
			for r: int in range(maxi(-many, -q - many), mini(many, -q + many) + 1):
				_build_biscuit(Vector3(SIZE * 1.732 * (float(q) + float(r) / 2.0), -DROP * float(storey), SIZE * 1.5 * float(r)), storey)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		alien.respawn_on_fall = false
		alien.hit_scale = 0.8
		alien.stun_scale = 0.7
		alien.safe_after_hit = 0.8
		alien.ghost_action.connect(_on_crack)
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
	# Less patience as the game goes on, so it always comes to an end.
	var patience: float = lerpf(CRUMBLE, CRUMBLE * 0.62, clampf(_elapsed / 45.0, 0.0, 1.0))
	for biscuit: Biscuit in _biscuits:
		if biscuit.gone:
			continue
		if biscuit.touched >= 0.0:
			biscuit.touched += delta
		if biscuit.doom >= 0.0:
			biscuit.doom -= delta
		if biscuit.touched > patience or (biscuit.doom < 0.0 and biscuit.doom > -0.5):
			biscuit.gone = true
			biscuit.body.process_mode = Node.PROCESS_MODE_DISABLED


func _step_on(alien: Alien, below: Biscuit, delta: float) -> void:
	if _under.get(alien.player_index) != below:
		_under[alien.player_index] = below
		if below.cracked and below.touched < 0.0:
			below.touched = 0.0
		below.cracked = true
	below.stood += delta
	if below.stood > lerpf(STAND, STAND * 0.6, clampf(_elapsed / 45.0, 0.0, 1.0)) and below.touched < 0.0:
		below.touched = 0.0


## The biscuit someone stands on (or hangs just above).
func biscuit_under(at: Vector3) -> Biscuit:
	var best: Biscuit = null
	var best_away: float = SIZE * 1.15
	for biscuit: Biscuit in _biscuits:
		if biscuit.gone or absf(at.y - biscuit.home.y) > 0.6:
			continue
		var away: float = Vector2(at.x - biscuit.home.x, at.z - biscuit.home.z).length()
		if away < best_away:
			best_away = away
			best = biscuit
	return best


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
		if other == alien or other.is_ghost():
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


func _on_crack(ghost: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	var best: Biscuit = null
	var best_away: float = 1.6
	for biscuit: Biscuit in _biscuits:
		var away: float = Vector2(ghost.global_position.x - biscuit.home.x, ghost.global_position.z - biscuit.home.z).length()
		if not biscuit.gone and biscuit.storey == _lowest_in_use() and away < best_away:
			best_away = away
			best = biscuit
	if best != null and best.touched < 0.0:
		if best.cracked:
			best.touched = 0.0
		best.cracked = true


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = _out_at[seat] if _out_at.has(seat) else GAME_SECONDS + 100.0 + alien_of(seat).global_position.y
	return result


func is_over() -> bool:
	return seats().size() > 1 and _out_at.size() >= seats().size() - 1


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
		_biscuits[index].gone = mark == 3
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
		bot.effort = 0.7
		for other: Alien in net_world.alien_list():
			if not other.is_ghost():
				bot.steer_to(other.global_position, 0.3)
				bot.press("shove", 4.0)
				return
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
	if gap > SIZE * 1.732 + 0.2 and _nothing_ahead(alien, goal):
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
		if away < 0.8 or away > SIZE * 3.7:
			continue
		var score: float = -away * 2.2 + randf() * luck + (3.0 if biscuit.star else 0.0) - (1.5 if biscuit.cracked else 0.0)
		for other: Biscuit in _biscuits:
			if other != biscuit and other.storey == storey and not other.gone and other.touched < 0.0 and other.home.distance_to(biscuit.home) < SIZE * 1.9:
				score += bot_care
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
				Fx.burst(self, biscuit.home, COLORS[biscuit.storey], 7, 3.0)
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
			var paint: Material = _hot if mark == 2 else _paints[biscuit.storey + (FLOORS if mark == 1 or mark == 4 else 0)]
			(biscuit.picture.get_child(0) as MeshInstance3D).material_override = paint
			if mark == 1:
				Sfx.play("tick", -16.0, 1.5)
			if mark == 2:
				Sfx.play("tick", -4.0, 0.6)
		biscuit.star_picture.visible = biscuit.star
		if biscuit.star:
			biscuit.star_picture.rotation.y = time * 2.0
			biscuit.star_picture.position.y = 0.75 + sin(time * 3.0) * 0.12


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
	_camera_home.y = lerpf(_camera_home.y, camera_from().y + middle, 1.0 - exp(-5.0 * delta))
	_confetti.position.y = _camera_home.y - 5.0
	for storey: int in FLOORS:
		var solid: float = 1.0 if storey >= lowest else (0.0 if storey < highest else 0.35)
		for index: int in 2:
			var paint: StandardMaterial3D = _paints[storey + FLOORS * index]
			paint.albedo_color.a = move_toward(paint.albedo_color.a, solid, delta * 2.5)


func _build_biscuit(home: Vector3, storey: int) -> void:
	var biscuit := Biscuit.new()
	biscuit.home = home
	biscuit.storey = storey
	biscuit.picture = Node3D.new()
	biscuit.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	biscuit.picture.position = home
	add_child(biscuit.picture)
	var mesh := CylinderMesh.new()
	mesh.top_radius = SIZE * 0.95
	mesh.bottom_radius = SIZE * 0.88
	mesh.height = THICK
	mesh.radial_segments = 6
	mesh.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _paints[storey]
	node.position.y = -THICK / 2.0
	biscuit.picture.add_child(node)
	biscuit.star_picture = Node3D.new()
	biscuit.star_picture.visible = false
	biscuit.picture.add_child(biscuit.star_picture)
	RoomKit.prop(biscuit.star_picture, "star_light", Vector3(0.0, -0.4, 0.0), 0.0, 0.5, 0.0, Vector3.ZERO, 0.9)
	if is_authority():
		biscuit.body = StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var hexagon := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for corner: int in 6:
			var turn: float = TAU * (float(corner) + 0.5) / 6.0
			for height: float in [0.0, -THICK]:
				points.append(Vector3(cos(turn) * SIZE * 1.02, height, sin(turn) * SIZE * 1.02))
		hexagon.points = points
		shape.shape = hexagon
		biscuit.body.add_child(shape)
		biscuit.body.position = home
		add_child(biscuit.body)
	_biscuits.append(biscuit)
