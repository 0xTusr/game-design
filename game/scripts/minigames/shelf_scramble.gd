class_name ShelfScramble
extends Minigame
## Shelf Scramble: climb a giant bookcase while the view rises. Drop out of the bottom and
## you are out. Boards can be jumped through from below. Pillows bounce you, crackers crumble,
## rulers slide. The higher the leader is on the screen, the faster the view climbs, and the last
## stretch ("HURRY!") is a sprint. Ghosts drop bouncing dice.

enum Kind { BOOK, PILLOW, CRACKER, RULER }

const GAME_SECONDS: float = 70.0
const ROW: float = 1.6  # height between rows
const ROWS: int = 110  # more than anyone can climb in time
const JUMP_SCALE: float = 1.35 * Alien.LOW_JUMP  # 2.1 m up: one row with some room to spare
const SIDE: float = 7.4
const LANE: float = 0.55  # how far toward or away from the camera you can be
const DEPTH: float = 2.0
const VIEW_START: float = 4.0
const CAMERA_BACK: float = 20.6
const OUT_BELOW: float = 6.3  # this far under the middle of the view is out
# How fast the view climbs, in metres per second. A perfect climber makes about 2.5.
const RISE_FROM: float = 0.5
const RISE_TO: float = 1.05
const RISE_LAST: float = 2.1  # at the very end
const RISE_WAIT: float = 3.0
const HURRY_SECONDS: float = 20.0  # the sprint at the end
const PULL_ABOVE: float = 0.9  # the leader pulls from this far above the middle
const PULL_STRENGTH: float = 1.1
const PULL_MOST: float = 3.6
const BOUNCE: float = 15.5
const CRUMBLE_AFTER: float = 0.75
const GROW_BACK: float = 3.0  # or a broken one could block the only way up
const SLIDE_WIDTH: float = 1.5
const GHOST_ABOVE: float = 3.9
const DIE_RADIUS: float = 0.5
const DIE_LIFE: float = 6.0


class Board extends RefCounted:
	var kind: Kind
	var home: Vector3  # middle of the top side
	var half: float
	var phase: float = 0.0
	var on_path: bool = true
	var stepped: float = -1.0  # crackers: seconds since someone stood on it
	var gone: bool = false
	var body: AnimatableBody3D
	var picture: Node3D
	var press: Spring = Spring.new()
	var open_for: Dictionary[Alien, bool] = {}  # who may pass through right now
	var seen_stepped: bool = false
	var seen_gone: bool = false


class Die extends RefCounted:
	var id: int
	var position: Vector3
	var velocity: Vector3
	var sender: int
	var age: float = 0.0


var view: float = VIEW_START
var _seed: int = 0
var _boards: Array[Board] = []
var _elapsed: float = 0.0
var _rise: float = 0.0
var _danger: TextureRect
var _hurry_said: bool = false
var _out_at: Dictionary = {}
var _dice: Array[Die] = []
var _next_die: int = 0
var _die_places: Dictionary[int, Vector3] = {}
var _die_nodes: Dictionary[int, MeshInstance3D] = {}
var _passing: Dictionary[Vector2i, bool] = {}
var _bot_goal: Dictionary = {}
var _bot_wait: Dictionary = {}


func title() -> String:
	return "SHELF SCRAMBLE"


func rules() -> String:
	return "Keep jumping up! Fall out of the bottom of the screen\nand you're out. The higher you get, the faster it climbs."


func controls() -> Array:
	var mine: Alien = my_alien()
	if mine != null and mine.is_ghost():
		return [["move", "Fly"], ["shove", "Drop a die"]]
	return [["move", "Move"], ["jump", "Jump (hold: higher)"], ["shove", "Shove"], ["lunge", "Dive"]]


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "shelf"


## Nearly from the side, so heights are easy to judge.
func camera_from() -> Vector3:
	return Vector3(0.0, VIEW_START + 1.9, CAMERA_BACK)


func camera_target() -> Vector3:
	return Vector3(0.0, VIEW_START, 0.0)


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var apart: float = minf(2.8, 13.2 / float(crowd - 1))
	for index: int in crowd:
		spots.append(Vector3((float(index) - float(crowd - 1) / 2.0) * apart, 0.1, 0.0))
	return spots


func build_world() -> void:
	RoomKit.bookcase(self, float(ROWS) * ROW + 12.0)
	Look.add_box(self, Vector3(18.0, 0.8, 3.4), Vector3(0.0, -0.4, 0.0), Color("a9794f"))
	if is_authority():
		_build_boards(randi())
	_build_danger_glow()


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		alien.respawn_on_fall = false
		alien.jump_scale = JUMP_SCALE
		alien.hit_scale = 0.8
		alien.stun_scale = 0.7
		alien.safe_after_hit = 0.8
		alien.ghost_action.connect(_on_ghost_action)
		alien.knocked_out.connect(func(_who: Alien) -> void: add_shake(0.6))


## The same number gives the same shelf on every machine.
func _build_boards(shelf_seed: int) -> void:
	_seed = shelf_seed
	var dice := RandomNumberGenerator.new()
	dice.seed = shelf_seed
	var path: Array[float] = [0.0]
	for row: int in ROWS + 1:
		var next: float = path[-1] + dice.randf_range(1.6, 3.4) * (1.0 if dice.randf() < 0.5 else -1.0)
		if absf(next) > 5.0:
			next = path[-1] - signf(path[-1]) * dice.randf_range(1.6, 3.4)
		path.append(next)
	for row: int in range(1, ROWS + 1):
		var height: float = float(row) * ROW
		# Fewer players get narrower boards and fewer other ways up, so they still meet.
		var half: float = lerpf(1.75, 1.2, clampf(float(row) / 40.0, 0.0, 1.0)) * by_crowd(0.82, 0.91, 1.0, 1.12)
		var kind: Kind = Kind.BOOK
		if row > 3:
			var pick: float = dice.randf()
			# More pillows higher up, to keep up with the sprint.
			kind = Kind.PILLOW if pick < (0.12 if row < 30 else 0.18) else (Kind.CRACKER if pick < 0.30 else (Kind.RULER if pick < 0.44 else Kind.BOOK))
		_build_board(kind, Vector3(path[row], height, 0.0), half, dice.randf() * TAU, true)
		# A second way up, where it can still reach the next row. With five or more also a third.
		var ways: Array[float] = [path[row]]
		for way: int in 2 if crowd > 4 else 1:
			if dice.randf() > (by_crowd(0.45, 0.7, 1.0 if row < 5 else 0.75, 1.0) if way == 0 else by_crowd(0.0, 0.0, 0.0, 0.9)):
				continue
			for attempt: int in 12:
				var x: float = dice.randf_range(-5.6, 5.6)
				var free: bool = ways.all(func(taken: float) -> bool: return absf(x - taken) > half * 2.0 + (1.6 if way == 0 else 0.7))
				if free and absf(x - path[row + 1]) < (4.6 if way == 0 else 6.0):
					ways.append(x)
					var other: Kind = Kind.PILLOW if dice.randf() < 0.2 else (Kind.CRACKER if dice.randf() < 0.45 and row > 3 else Kind.BOOK)
					_build_board(other, Vector3(x, height, 0.0), half * 0.9, 0.0, false)
					break


# ---- Rules (host) ----------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	super(delta)
	if is_authority() and is_inside_tree():
		_move_boards(delta)
		_open_boards_from_below()
		_let_through()


func tick_host(delta: float) -> void:
	_elapsed += delta
	_raise_view(delta)
	_move_dice(delta)
	for alien: Alien in net_world.alien_list():
		alien.ghost_height = view + GHOST_ABOVE
		alien.global_position.z = clampf(alien.global_position.z, -LANE, LANE)
		alien.global_position.x = clampf(alien.global_position.x, -SIDE, SIDE)
		if alien.is_ghost():
			continue
		var board: Board = board_under(alien)
		if board != null and board.kind == Kind.PILLOW and alien.state_id() == Alien.State.NORMAL:
			alien.launch(BOUNCE)
			board.stepped = 0.0
		elif board != null and board.kind == Kind.CRACKER and board.stepped < 0.0:
			board.stepped = 0.0
		if alien.global_position.y < view - OUT_BELOW:
			_out_at[alien.player_index] = _elapsed
			alien.enter_ghost()


func _raise_view(delta: float) -> void:
	if _elapsed < RISE_WAIT:
		return
	var leader: float = -INF
	for alien: Alien in net_world.alien_list():
		if not alien.is_ghost() and alien.is_on_floor():  # a pillow bounce does not count
			leader = maxf(leader, alien.global_position.y)
	var pull: float = clampf((leader - view - PULL_ABOVE) * PULL_STRENGTH, 0.0, PULL_MOST)
	# Speeds up quickly and slows down gently, so the picture never jerks.
	var wanted: float = base_rise(_elapsed) + pull
	_rise = lerpf(_rise, wanted, 1.0 - exp((-5.0 if wanted > _rise else -2.5) * delta))
	view += _rise * delta


## The climb without anybody pulling: slowly faster, then a sprint in the last seconds.
static func base_rise(elapsed: float) -> float:
	var sprint_from: float = GAME_SECONDS - HURRY_SECONDS
	if elapsed < sprint_from:
		return lerpf(RISE_FROM, RISE_TO, elapsed / sprint_from)
	return lerpf(RISE_TO, RISE_LAST, clampf((elapsed - sprint_from) / HURRY_SECONDS, 0.0, 1.0))


func shout() -> String:
	var into: float = _elapsed - (GAME_SECONDS - HURRY_SECONDS)
	return "HURRY!" if into > 0.0 and into < 1.6 else ""


func _move_boards(delta: float) -> void:
	for board: Board in _boards:
		if board.kind == Kind.RULER:
			board.body.position.x = _ruler_x(board)
		elif board.kind == Kind.CRACKER and board.stepped >= 0.0:
			board.stepped += delta
			board.gone = board.stepped > CRUMBLE_AFTER
			if board.stepped > CRUMBLE_AFTER + GROW_BACK:
				board.stepped = -1.0
				board.gone = false
			board.body.collision_layer = 0 if board.gone else 1


func _ruler_x(board: Board) -> float:
	return board.home.x + sin(_elapsed * 1.1 + board.phase) * SLIDE_WIDTH


func _x_of(board: Board) -> float:
	return _ruler_x(board) if board.kind == Kind.RULER else board.home.x


## A board only holds you when your feet are above it; from below you pass through.
func _open_boards_from_below() -> void:
	for alien: Alien in net_world.alien_list():
		if alien.is_ghost():
			continue
		var feet: float = alien.global_position.y
		for board: Board in _boards:
			if absf(board.home.y - feet) > 4.0 or board.gone:
				continue
			var open: bool = not (feet >= board.home.y - 0.02 or (alien.velocity.y <= 0.0 and feet >= board.home.y - 0.15))
			if open == board.open_for.has(alien):
				continue  # the engine counts repeats, so only tell it about changes
			if open:
				board.open_for[alien] = true
				alien.add_collision_exception_with(board.body)
			else:
				board.open_for.erase(alien)
				alien.remove_collision_exception_with(board.body)


## Nobody blocks a jump by standing on the board above: only aliens at the same height touch.
func _let_through() -> void:
	var aliens: Array[Alien] = net_world.alien_list()
	for first: int in aliens.size():
		for second: int in range(first + 1, aliens.size()):
			var one: Alien = aliens[first]
			var two: Alien = aliens[second]
			var pair := Vector2i(one.player_index, two.player_index)
			var apart: bool = absf(one.global_position.y - two.global_position.y) > 0.45
			if apart == _passing.has(pair):
				continue
			if apart:
				_passing[pair] = true
				one.add_collision_exception_with(two)
				two.add_collision_exception_with(one)
			else:
				_passing.erase(pair)
				one.remove_collision_exception_with(two)
				two.remove_collision_exception_with(one)


func board_under(alien: Alien) -> Board:
	if not alien.is_on_floor():
		return null
	for board: Board in _boards:
		if not board.gone and absf(alien.global_position.y - board.home.y) < 0.25 and absf(alien.global_position.x - _x_of(board)) < board.half + 0.4:
			return board
	return null


func _on_ghost_action(ghost: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	var die := Die.new()
	_next_die += 1
	die.id = _next_die
	die.position = ghost.global_position
	die.velocity = Vector3(signf(ghost.facing().x) * 1.8, 0.0, 0.0)
	die.sender = ghost.player_index
	_dice.append(die)


## Dice bounce down the shelf like a ball down the stairs.
func _move_dice(delta: float) -> void:
	for die: Die in _dice.duplicate():
		die.age += delta
		die.velocity.y -= 16.0 * delta
		var before: float = die.position.y - DIE_RADIUS
		die.position += die.velocity * delta
		var after: float = die.position.y - DIE_RADIUS
		if absf(die.position.x) > SIDE:
			die.velocity.x = -signf(die.position.x) * absf(die.velocity.x)
		for board: Board in _boards:
			if not board.gone and before >= board.home.y and after < board.home.y and absf(die.position.x - _x_of(board)) < board.half:
				die.position.y = board.home.y + DIE_RADIUS
				die.velocity.y = 4.5
				if board.kind == Kind.CRACKER and board.stepped < 0.0:
					board.stepped = 0.0
		var hit: bool = false
		for alien: Alien in net_world.alien_list():
			var offset: Vector3 = alien.global_position + Vector3(0.0, 0.6, 0.0) - die.position
			if not alien.is_ghost() and offset.length() < DIE_RADIUS + 0.5:
				alien.receive_shove.call_deferred(Vector3(signf(offset.x + 0.01) * 5.0, 0.0, 0.0))
				hit = true
		if hit or die.age > DIE_LIFE or die.position.y < view - 8.0:
			_dice.erase(die)


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = _out_at[seat] if _out_at.has(seat) else GAME_SECONDS + 100.0 + alien_of(seat).global_position.y
	return result


func is_over() -> bool:
	return _out_at.size() >= maxi(seats().size() - 1, 1)


func collect_state() -> Dictionary:
	var stepped := PackedInt32Array()
	var gone := PackedInt32Array()
	for index: int in _boards.size():
		var board: Board = _boards[index]
		if board.kind == Kind.CRACKER and board.stepped >= 0.0:
			(gone if board.gone else stepped).append(index)
	var ids := PackedInt32Array()
	var places := PackedVector3Array()
	for die: Die in _dice:
		ids.append(die.id)
		places.append(die.position)
	return {"s": _seed, "t": _elapsed, "v": view, "c": stepped, "g": gone, "i": ids, "d": places}


func apply_state(game_state: Dictionary) -> void:
	var shelf_seed: int = game_state.get("s", 0)
	if _boards.is_empty() and shelf_seed != 0:
		_build_boards(shelf_seed)
	_elapsed = game_state.get("t", _elapsed) as float
	view = game_state.get("v", view) as float
	for board: Board in _boards:
		board.stepped = -1.0
		board.gone = false
	for index: int in game_state.get("c", PackedInt32Array()) as PackedInt32Array:
		_boards[index].stepped = 0.0
	for index: int in game_state.get("g", PackedInt32Array()) as PackedInt32Array:
		_boards[index].stepped = 0.0
		_boards[index].gone = true
	var ids: PackedInt32Array = game_state.get("i", PackedInt32Array())
	var places: PackedVector3Array = game_state.get("d", PackedVector3Array())
	_die_places.clear()
	for index: int in mini(ids.size(), places.size()):
		_die_places[ids[index]] = places[index]


# ---- Computer player -------------------------------------------------------------------

## Pick a board one row up, line up under its near edge, jump, and steer onto it.
func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	bot.effort = 0.95
	var seat: int = alien.player_index
	if alien.is_ghost():
		_bot_ghost(bot, alien)
		return
	var me: Vector3 = alien.global_position
	var on_floor: bool = alien.is_on_floor()
	var goal: Board = _bot_goal.get(seat)
	if on_floor:
		if goal == null or goal.gone or goal.home.y < me.y + 0.3 or goal.home.y > me.y + 2.0:
			goal = _bot_pick(alien, bot.by_level(2.2, 1.0, 0.2))
			_bot_goal[seat] = goal
			_bot_wait[seat] = randf_range(0.15, 0.6) * bot.by_level(2.2, 1.0, 0.5) if me.y > view - 2.5 else bot.by_level(0.4, 0.05, 0.0)
	elif alien.velocity.y < 0.0 and (goal == null or me.y < goal.home.y - 0.2 or me.y > goal.home.y + 2.4):
		goal = _bot_below(me)  # missed it, or bounced far past it: pick a landing
		_bot_goal[seat] = goal
	if goal == null:
		return
	_bot_wait[seat] = (_bot_wait.get(seat, 0.0) as float) - delta
	var x: float = _x_of(goal)
	var away: float = clampf(me.x, x - goal.half + 0.5, x + goal.half - 0.5) - me.x
	var step: float = clampf(away * 2.5, -1.0, 1.0)
	var here: Board = board_under(alien)
	if here != null and signf(step) * (me.x - _x_of(here)) > here.half - 0.35:
		step = 0.0  # wait at the edge, do not walk off it
	bot.steer(Vector2(step, clampf(-me.z, -0.3, 0.3)))
	if on_floor and me.y < view + bot.by_level(0.6, 1.2, 1.9) - 0.5 * float(slot_of(seat)) and absf(away) < bot.by_level(3.1, 2.6, 2.1) and (_bot_wait[seat] as float) <= 0.0:
		bot.press("jump", 0.35)
	for other: Alien in net_world.alien_list():
		var offset: Vector3 = other.global_position - me
		if on_floor and other != alien and not other.is_ghost() and offset.length() < 1.4 and randf() < bot.by_level(0.004, 0.012, 0.012):
			alien.set_facing(offset * Vector3(1.0, 0.0, 0.0))
			bot.press("shove", 2.5)


## `luck`: how much of the choice is a guess.
func _bot_pick(alien: Alien, luck: float) -> Board:
	var best: Board = null
	var best_score: float = INF
	for board: Board in _boards:
		var up: float = board.home.y - alien.global_position.y
		if board.gone or up < 0.3 or up > 2.0:
			continue
		var gap: float = maxf(absf(_x_of(board) - alien.global_position.x) - board.half, 0.0)
		var score: float = gap + randf() * luck - (0.8 if board.on_path else 0.0) + (0.7 if board.kind == Kind.CRACKER else 0.0)
		if score < best_score:
			best_score = score
			best = board
	return best


func _bot_below(me: Vector3) -> Board:
	var best: Board = null
	var best_score: float = INF
	for board: Board in _boards:
		var down: float = me.y - board.home.y
		if board.gone or down < -0.1 or down > 5.0:
			continue
		var gap: float = maxf(absf(_x_of(board) - me.x) - board.half + 0.3, 0.0)
		var reach: float = sqrt(maxf(down, 0.0) * 2.0 / Alien.GRAVITY) * Alien.MOVE_SPEED
		var score: float = down + maxf(gap - reach, 0.0) * 6.0
		if score < best_score:
			best_score = score
			best = board
	return best


func _bot_ghost(bot: Bot, alien: Alien) -> void:
	bot.effort = 0.7
	for other: Alien in net_world.alien_list():
		if not other.is_ghost():
			bot.steer(Vector2(clampf(other.global_position.x - alien.global_position.x, -1.0, 1.0), 0.0))
			if absf(other.global_position.x - alien.global_position.x) < 1.2:
				bot.press("shove", 3.8)
			return


# ---- The picture -----------------------------------------------------------------------

func _process(delta: float) -> void:
	var smooth: float = lerpf(_camera_home.y - 1.9, view, 1.0 - exp(-8.0 * delta))
	_camera_home = Vector3(0.0, smooth + 1.9, CAMERA_BACK)
	_confetti.position.y = view + 6.0
	_show_danger(delta)
	var time: float = Time.get_ticks_msec() * 0.001
	for board: Board in _boards:
		if absf(board.home.y - view) > 12.0:
			board.picture.visible = false
			continue
		board.picture.visible = not board.gone
		if board.kind == Kind.PILLOW:
			var squash: float = board.press.wobble(0.0, 3.2, 0.2, delta)
			board.picture.scale = Vector3(1.0 - squash * 0.4, 1.0 + squash, 1.0)
		elif board.kind == Kind.RULER:
			board.picture.position.x = lerpf(board.picture.position.x, _ruler_x(board), 1.0 - exp(-20.0 * delta))
		elif board.kind == Kind.CRACKER and board.stepped < 0.0:
			if board.seen_gone:
				board.picture.scale = Vector3.ONE * 0.05
				Sfx.play("pop", -14.0, 1.3)
			board.seen_stepped = false
			board.seen_gone = false
			board.picture.scale = board.picture.scale.lerp(Vector3.ONE, 1.0 - exp(-12.0 * delta))
		elif board.kind == Kind.CRACKER:
			board.picture.position.x = board.home.x + sin(time * 60.0) * 0.045
			if not board.seen_stepped:
				board.seen_stepped = true
				Sfx.play("tick", -5.0, 0.7)
				Fx.dust(self, board.home, Color("d9a86a"), 8)
			if board.gone and not board.seen_gone:
				board.seen_gone = true
				Sfx.play("smash", -6.0, 1.4)
				Fx.burst(self, board.home, Color("d9a86a"), 18, 5.0)
	_show_bounces()
	_draw_dice(delta)


## A red glow along the bottom of the screen when you are about to drop out.
func _build_danger_glow() -> void:
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.16, 0.10, 0.0))
	fade.set_color(1, Color(1.0, 0.16, 0.10, 0.75))
	var picture := GradientTexture2D.new()
	picture.gradient = fade
	picture.fill_from = Vector2(0.0, 0.0)
	picture.fill_to = Vector2(0.0, 1.0)
	_danger = TextureRect.new()
	_danger.texture = picture
	_danger.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_danger.offset_top = -190.0
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger.modulate.a = 0.0
	var layer := CanvasLayer.new()
	layer.layer = 0
	layer.add_child(_danger)
	add_child(layer)


func _show_danger(delta: float) -> void:
	var lowest: float = INF
	for alien: Alien in net_world.alien_list():
		var here: bool = alien.is_mine() if Net.mode != Net.Mode.LOCAL else not Session.is_bot(alien.player_index)
		if here and not alien.is_ghost():
			lowest = minf(lowest, alien.global_position.y - (view - OUT_BELOW))
	var worry: float = clampf(1.0 - (lowest - 0.6) / 2.6, 0.0, 1.0) if phase == Phase.PLAYING and _elapsed > RISE_WAIT else 0.0
	_danger.modulate.a = lerpf(_danger.modulate.a, worry, 1.0 - exp(-8.0 * delta))
	if not _hurry_said and not shout().is_empty():
		_hurry_said = true
		Sfx.play("go", -4.0, 1.25)
		add_shake(0.5)


## Seen from the aliens themselves, so it works on a friend's screen too.
func _show_bounces() -> void:
	for alien: Alien in net_world.alien_list():
		var at: Vector3 = alien.picture_position()
		var last: float = alien.get_meta("last_y", at.y)
		var climbing: bool = at.y > last + 0.001 and not alien.is_ghost()
		if climbing and not (alien.get_meta("climbing", false) as bool):
			for board: Board in _boards:
				if board.kind == Kind.PILLOW and absf(at.y - board.home.y) < 0.6 and absf(at.x - board.home.x) < board.half + 0.5:
					board.press.v = -9.0
					Sfx.play("jump", 1.0, 0.7)
					Fx.ring(self, board.home + Vector3(0.0, 0.05, 0.0), Color("ffd1e0"), 1.6)
					alien.rumble(0.5, 0.2, 0.12)
		alien.set_meta("climbing", climbing)
		alien.set_meta("last_y", at.y)


func _draw_dice(delta: float) -> void:
	if is_authority():
		_die_places.clear()
		for die: Die in _dice:
			_die_places[die.id] = die.position
	for id: int in _die_places:
		if not _die_nodes.has(id):
			_die_nodes[id] = RoomKit.prop(self, "die", _die_places[id])
			_die_nodes[id].physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var node: MeshInstance3D = _die_nodes[id]
		node.position = node.position.lerp(_die_places[id], 1.0 - exp(-25.0 * delta))
		node.rotate(Vector3(0.3, 0.2, 1.0).normalized(), -5.0 * delta)
	for id: int in _die_nodes.keys():
		if not _die_places.has(id):
			Sfx.play("clack", -4.0)
			Fx.burst(self, _die_nodes[id].position, Color("fff4e0"), 14, 6.0)
			_die_nodes[id].queue_free()
			_die_nodes.erase(id)


func _build_board(kind: Kind, home: Vector3, half: float, phase_at: float, on_path: bool) -> void:
	var board := Board.new()
	board.kind = kind
	board.home = home
	board.half = half
	board.phase = phase_at
	board.on_path = on_path
	board.picture = Node3D.new()
	board.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	board.picture.position = home
	add_child(board.picture)
	var covers: Array[Color] = [Color("4f8fc0"), Color("d8695a"), Color("5fae7a"), Color("8d74c4"), Color("e0a33f")]
	var cover: Color = covers[_boards.size() % covers.size()]
	var wide: float = half * 2.0
	match kind:
		Kind.BOOK:
			_part(board, Vector3(wide, 0.13, DEPTH), Vector3(0.0, -0.065, 0.0), 0.05, Look.toy_material(cover, 0.5))
			_part(board, Vector3(wide - 0.16, 0.3, DEPTH - 0.16), Vector3(0.0, -0.27, 0.0), 0.03, Look.toy_material(Color("fbf3e0"), 0.9))
			_part(board, Vector3(wide, 0.13, DEPTH), Vector3(0.0, -0.48, 0.0), 0.05, Look.toy_material(cover, 0.5))
			_part(board, Vector3(0.14, 0.54, DEPTH), Vector3(-half + 0.06, -0.27, 0.0), 0.05, Look.toy_material(cover.darkened(0.1), 0.5))
		Kind.PILLOW:
			_part(board, Vector3(wide, 0.62, DEPTH), Vector3(0.0, -0.27, 0.0), 0.3, RoomKit.cloth(Color("f58fb0")))
			_part(board, Vector3(0.3, 0.08, 0.3), Vector3(0.0, 0.05, 0.0), 0.04, Look.toy_material(Color("fff0f4")))
		Kind.CRACKER:
			_part(board, Vector3(wide, 0.24, DEPTH), Vector3(0.0, -0.12, 0.0), 0.08, Look.toy_material(Color("dba765"), 0.95))
			for hole: int in 5:
				_part(board, Vector3(0.14, 0.14, 0.03), Vector3((float(hole) - 2.0) * wide * 0.18, -0.12, DEPTH / 2.0), 0.02, Look.toy_material(Color("8f5f30"), 1.0))
		Kind.RULER:
			_part(board, Vector3(wide, 0.2, DEPTH), Vector3(0.0, -0.1, 0.0), 0.04, Look.toy_material(Color("ffd23f"), 0.35))
			for mark: int in 9:
				_part(board, Vector3(0.05, 0.13 if mark % 2 == 0 else 0.08, 0.03), Vector3((float(mark) - 4.0) * wide * 0.11, -0.08, DEPTH / 2.0), 0.01, Look.toy_material(Color("5a4312"), 1.0))
	if is_authority():
		board.body = AnimatableBody3D.new()
		board.body.sync_to_physics = kind == Kind.RULER
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(wide, 0.3, DEPTH + 1.0)
		shape.shape = box
		shape.position.y = -0.15
		board.body.add_child(shape)
		board.body.position = home
		add_child(board.body)
	_boards.append(board)


func _part(board: Board, size: Vector3, at: Vector3, corner: float, paint: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Look.rounded_box(size, corner)
	node.material_override = paint
	node.position = at
	board.picture.add_child(node)
