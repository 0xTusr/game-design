class_name Minigame
extends Node3D
## Base class for every minigame. It owns the parts they all share:
## the world look, the aliens, the intro countdown, the timer, the results screen,
## and sending the game state from the host to the clients.
##
## The host (or a local game) runs the rules. A client only draws what the host says.
## A minigame overrides the small functions in the "Override these" block.

signal finished(final_results: Array)

## GUIDE is the how-to-play screen; it comes first, but has the last number.
enum Phase { INTRO, PLAYING, FINISHED, GUIDE }

const LOBBY_PATH: String = "res://scenes/lobby/lobby.tscn"
const MENU_PATH: String = "res://scenes/menu.tscn"
const INTRO_SECONDS: float = 4.0
## After the how-to-play screen everybody knows the game already.
const INTRO_AFTER_GUIDE: float = 3.0
## Online the game starts after this long, also when somebody never presses Ready.
const GUIDE_SECONDS: float = 45.0
const NO_LIMIT: float = 100000.0
const RESULTS_SECONDS: float = 7.0
const STATE_INTERVAL: float = 1.0 / 30.0
const STATE_WHOLE_EVERY: int = 15
const STATE_REPEATS: int = 3
const ORDINALS: PackedStringArray = ["1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th"]

## How many play: 2 to 8. Every map builds itself to fit that number (see by_crowd and ring_of_spots).
var crowd: int = 4
var net_world: NetWorld
var phase: Phase = Phase.INTRO
## Seconds left in the current phase (intro countdown, game time, or results screen).
var time_left: float = INTRO_SECONDS
## Rows of [seat, score, rank, points], best first. Filled when the game finishes.
var results: Array = []
## The seat whose meters and arrows to draw as if it were ours: only for recording the how-to-play films.
static var star: int = -1
## Tests switch this off so the scene is not swapped out from under them.
var auto_leave: bool = true

## False while the scene is still being built, piece by piece (Net.build_in_pieces).
var built: bool = false

## The first one gets this much more than the step from place to place.
const FIRST_EXTRA: int = 2

var _awake: Array[bool] = []
var _skip_asked: bool = false
var _prepared: bool = false
var _guide: HowTo
var _ready_seats: Dictionary = {}  # seat -> true: pressed Ready on the how-to-play screen
var _guide_age: float = 0.0
var _guide_done: float = 0.0
var _playing: Array[int] = []
var _state_clock: float = 0.0
var _state_count: int = 0
var _state_known: bool = false
var _state_bytes: Dictionary = {}  # key -> what we sent (host) or heard (client) last
var _state_repeats: Dictionary = {}
var _camera: Camera3D
var _camera_home: Vector3
## Added to it for a moment: the whole picture leans over (metres, and radians round the way it looks).
var _camera_lean: Vector3 = Vector3.ZERO
var _camera_roll: float = 0.0
var _trauma: float = 0.0
var _noise := FastNoiseLite.new()
var _confetti: GPUParticles3D
var _leaving: bool = false
var _after_text: String = ""
var _controls: ControlsBar
var _shown_sides: Dictionary = {}
var _shapes: Array[Array] = []  # [Label3D, seat]: who owns what, as a shape
var _fenced := Vector2.ZERO  # half the floor inside the fence (keep_inside)
var _said: String = ""
var _title_label: Label
var _timer_label: Label
var _banner_label: Label
var _call_label: Label
var _rules_label: Label
var _you_marks: Dictionary[int, Label3D] = {}  # by seat
var _results_label: RichTextLabel


# ---- Override these ---------------------------------------------------------

func title() -> String:
	return "Minigame"


func rules() -> String:
	return ""


func duration() -> float:
	return 45.0


func spawn_points() -> Array[Vector3]:
	return Session.SPAWNS.duplicate()


## Which light the arena has (see Look.add_lighting).
func mood() -> String:
	return "day"


## Where the camera stands. Further back for a bigger arena.
func camera_from() -> Vector3:
	return Vector3(0.0, 12.0, 18.4)


## The point it looks at.
func camera_target() -> Vector3:
	return Vector3(0.0, 0.2, -0.5)


## How big the room round the map is. A bigger arena gets a bigger room, so the toys stay clear of it.
func room_size() -> float:
	return by_crowd(1.0, 1.0, 1.0, 1.25)


## The buttons to show at the bottom: [[action, what it does], ...].
func controls() -> Array:
	return [["move", "Move"], ["shove", "Shove"], ["lunge", "Dive"], ["jump", "Jump"]]


## Whether L2 makes a bubble that stops shoves. Off where hiding, dodging or driving is the point.
func allows_block() -> bool:
	return true


## Whether R2 picks somebody up. Only where the grab button has no other job.
func allows_catch() -> bool:
	return false


## The game's own buttons, plus block and catch where they work.
func _all_controls() -> Array:
	var list: Array = controls().duplicate()
	var mine: Alien = my_alien()
	if mine == null or mine.is_ghost():
		return list
	if mine.is_held():
		return [["jump", "Press, press, press: wriggle free!"]]
	if allows_catch():
		list.append(["grab", "Throw!" if mine.carrying else "Pick up"])
	if allows_block():
		list.append(["block", "Block"])
	return list


## What the big number at the top says while playing.
func clock_text() -> String:
	return str(maxi(ceili(time_left), 0))


## Whether you get a ring under your own feet all game long (a hiding game says no).
func marks_you() -> bool:
	return true


## A word in big letters in the middle of the screen while playing ("" = nothing). Every machine.
func shout() -> String:
	return ""


## Is this a board and not a minigame?
func is_board() -> bool:
	return false


## How long everybody waits for the start. Longer for a game with a way in of its own.
func intro_seconds(after_guide: bool) -> float:
	return INTRO_AFTER_GUIDE if after_guide else INTRO_SECONDS


## The big text while everybody waits for the start: 3, 2, 1.
func intro_text() -> String:
	return str(maxi(ceili(time_left), 1))


## Build the arena (floor, walls, props). Runs on every machine.
func build_world() -> void:
	pass


## Runs on every machine once the aliens exist: connect signals, set alien knobs.
func on_aliens_ready() -> void:
	pass


## Host only: the game just went live.
func on_playing_started() -> void:
	pass


## Host only: the game rules, every physics tick while playing.
func tick_host(_delta: float) -> void:
	pass


## Host only: seat -> score, higher is better. Called when the game finishes.
func scores() -> Dictionary:
	return {}


## Host only: return true to end the game before the time runs out.
func is_over() -> bool:
	return false


## Races where the others get a little longer once the first one is in: the seconds left, below 0 while nobody is.
## The number on screen and the beeps come from here.
func last_call_left() -> float:
	return -1.0


## A short word over that number ("" = none).
func last_call_note() -> String:
	return ""


## Friends hear about the teams a moment after the map is built: redraw what shows them (shape_of).
func on_teams_changed() -> void:
	pass


## Local games only: what a computer player does each tick (see Bot for the helpers).
## Do nothing unless `phase == Phase.PLAYING`.
func bot_think(_bot: Bot, _alien: Alien, _delta: float) -> void:
	pass


## Host only: small dictionary of whatever clients need to draw the game.
func collect_state() -> Dictionary:
	return {}


## Client only: draw what the host sent.
func apply_state(_game_state: Dictionary) -> void:
	pass

# -----------------------------------------------------------------------------


## The seats that take part, known before the map is built.
func _find_players() -> void:
	_playing.clear()
	if Net.mode == Net.Mode.LOCAL:
		for seat: int in Session.player_count:
			_playing.append(seat)
	else:
		for peer: int in Net.players:
			_playing.append((Net.players[peer] as Array)[0] as int)
		_playing.sort()
	crowd = clampi(_playing.size(), 2, PlayerInput.MAX_PLAYERS)


## 0, 1, 2 ... for the players in this match. Seats can have holes when someone left online.
func slot_of(seat: int) -> int:
	return maxi(_playing.find(seat), 0)


## One value for a duel, one for three, one for four and one for eight players.
## Five, six and seven land evenly between four and eight.
func by_crowd(two: float, three: float, four: float, eight: float) -> float:
	return [two, three, four][crowd - 2] if crowd <= 4 else lerpf(four, eight, float(crowd - 4) / 4.0)


## `crowd` places evenly round a circle, the first one front left.
func ring_of_spots(radius: float) -> Array[Vector3]:
	return oval_of_spots(radius, radius)


## The same on an oval: a wide arena holds more people without the camera going further away.
func oval_of_spots(wide: float, deep: float) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for index: int in crowd:
		var angle: float = PI / 2.0 + PI / float(crowd) - TAU * float(index) / float(crowd)
		spots.append(Vector3(cos(angle) * wide, 0.1, sin(angle) * deep))
	return spots


## `count` of these places, as far from each other as possible, beginning with the first one.
static func far_apart(places: Array[Vector3], count: int) -> Array[Vector3]:
	var picked: Array[Vector3] = [places[0]]
	while picked.size() < count:
		var best: Vector3 = places[0]
		var best_gap: float = -1.0
		for place: Vector3 in places:
			var gap: float = INF
			for other: Vector3 in picked:
				gap = minf(gap, place.distance_squared_to(other))
			if gap > best_gap:
				best_gap = gap
				best = place
		picked.append(best)
	return picked


## Of those who are still here, who is not out yet. Whoever left counts for nothing.
func still_in(out: Dictionary) -> Array[int]:
	return seats().filter(func(seat: int) -> bool: return not out.has(seat))


## Where the last one in wins: one is left, or only one team.
func last_one_left(out: Dictionary) -> bool:
	var left: Array[int] = still_in(out)
	return left.size() <= (1 if seats().size() > 1 else 0) or Teams.settled(left)


## The shape that says whose something is: the team's sign in teams, otherwise the shape of the player's colour.
func shape_of(seat: int) -> String:
	return Teams.sign_of(seat) if Teams.sides.has(seat) else Marks.of_seat(seat)


## That shape, lying flat (Marks.decal), on something that belongs to this player. It follows the teams.
func add_shape(parent: Node3D, seat: int, size: float, color: Color) -> Label3D:
	var made: Label3D = Marks.decal(shape_of(seat), size, color)
	made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(made)
	_shapes.append([made, seat])
	return made


## White or dark, whichever can be read on this colour.
static func ink_on(color: Color) -> Color:
	return Brand.INK if color.get_luminance() > 0.3 else Color.WHITE


## A jump reaches higher than a low fence (RoomKit.fence): invisible boxes on top of it, 3 m high. Every machine builds
## them, so the host and a friend's own steps stop at the same place. Whoever still gets out (thrown from somebody's
## head, say) is put back by the host.
func keep_inside(half_x: float, half_z: float) -> void:
	_fenced = Vector2(half_x, half_z)
	for side: int in 4:
		var turn: float = PI / 2.0 * float(side)
		var along: float = half_x if side % 2 == 0 else half_z
		var away: float = (half_z if side % 2 == 0 else half_x) + 0.25
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(along * 2.0 + 1.0, 3.0, 0.5)
		shape.shape = box
		body.add_child(shape)
		body.rotation.y = turn
		body.position = Vector3(0.0, 2.7, -away).rotated(Vector3.UP, turn)
		add_child(body)


func _put_back_inside() -> void:
	for alien: Alien in net_world.alien_list():
		if alien.is_ghost() or alien.is_held():
			continue
		var at: Vector3 = alien.global_position
		if absf(at.x) > _fenced.x + 0.45 or absf(at.z) > _fenced.y + 0.45:
			alien.global_position = Vector3(clampf(at.x, 0.8 - _fenced.x, _fenced.x - 0.8), maxf(at.y, 0.1), clampf(at.z, 0.8 - _fenced.y, _fenced.y - 0.8))
			alien.velocity = Vector3.ZERO
			alien.reset_physics_interpolation()


func is_authority() -> bool:
	return Net.mode != Net.Mode.CLIENT


func seats() -> Array[int]:
	var result: Array[int] = []
	for seat: int in net_world.aliens:
		result.append(seat)
	result.sort()
	return result


## The alien whose player sits at this screen (the first one, when several share it).
func my_alien() -> Alien:
	return alien_of(Net.local_seat())


## Played by a person at this screen (not a computer player).
func is_me(alien: Alien) -> bool:
	return alien.player_index == star or alien.is_mine() and not Session.is_bot(alien.player_index)


func alien_of(seat: int) -> Alien:
	return net_world.alien_for_seat(seat)


## Ranks seats by score (higher is better). Equal scores share a rank.
static func rank(score_by_seat: Dictionary) -> Array:
	var seat_list: Array = score_by_seat.keys()
	seat_list.sort_custom(func(a: int, b: int) -> bool:
		var score_a: float = score_by_seat[a]
		var score_b: float = score_by_seat[b]
		if is_equal_approx(score_a, score_b):
			return a < b
		return score_a > score_b)
	var rows: Array = []
	var rank_number: int = 1
	for index: int in seat_list.size():
		var seat: int = seat_list[index]
		var score: float = score_by_seat[seat]
		if index > 0:
			var previous: float = score_by_seat[seat_list[index - 1]]
			if not is_equal_approx(score, previous):
				rank_number = index + 1
		rows.append([seat, score, rank_number, points_for(rank_number, seat_list.size())])
	return rows


## The last one gets 1 point, everybody before them one more, and the first three more than the second.
static func points_for(place: int, players: int) -> int:
	return players - place + 1 + (FIRST_EXTRA if place == 1 else 0)


func seat_color(seat: int) -> Color:
	if Net.mode == Net.Mode.LOCAL:
		return Session.color_of(seat)
	for peer: int in Net.players:
		var entry: Array = Net.players[peer]
		if entry[0] == seat:
			return Session.PALETTE[entry[1] as int]
	return Color.WHITE


func _ready() -> void:
	Session.load_cmdline()
	PlayerInput.register_all()
	Net.joinable = false
	_find_players()
	Look.add_lighting(self, mood())
	_camera = Look.add_camera(self, camera_from(), camera_target())
	_camera_home = _camera.position
	_make_room_for_thumbs()
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # CameraHand moves it in every drawn frame
	add_child(CameraHand.new(self))
	var pieces: Array[Callable] = [_add_aliens, _add_map, _add_rest]
	if Net.build_in_pieces(self, pieces):
		_awake = [is_processing(), is_physics_processing(), is_processing_input()]
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
	else:
		for piece: Callable in pieces:
			piece.call()


## Host: two teams, when this game is set to that. On a board, the board has drawn them already.
func _draw_teams() -> void:
	if is_authority() and not BoardMatch.running:
		Teams.clear()
		if Options.team_games.has(scene_file_path.get_file().get_basename()) and Teams.suits(scene_file_path):
			Teams.draw(seats())


## The size of the ring under your feet that shows your team. 0: a game where a ring makes no sense, there the names do it.
func team_ring() -> float:
	return 1.0


## Friends hear about the teams a moment after they are here, and the board draws new ones every time.
func _dress_teams() -> void:
	if is_board() or _shown_sides == Teams.sides:
		return
	_shown_sides = Teams.sides.duplicate()
	for alien: Alien in net_world.alien_list():
		if Teams.sides.has(alien.player_index) and team_ring() > 0.0:
			alien.show_team(Teams.color_of(alien.player_index), team_ring())
	for entry: Array in _shapes:
		if is_instance_valid(entry[0]):
			(entry[0] as Label3D).text = shape_of(entry[1] as int)
	on_teams_changed()


func _add_aliens() -> void:
	net_world = NetWorld.new()
	net_world.name = "NetWorld"
	var spots: Array[Vector3] = spawn_points()
	for seat: int in PlayerInput.MAX_PLAYERS:
		net_world.spawn_points[seat] = spots[slot_of(seat) % spots.size()]
	if not _awake.is_empty():
		net_world.process_mode = Node.PROCESS_MODE_DISABLED  # there is no floor yet: nobody may fall
	add_child(net_world)
	_draw_teams()
	_set_all_frozen(true)


func _add_map() -> void:
	RoomKit.room_size = room_size()
	build_world()


func _add_rest() -> void:
	net_world.process_mode = Node.PROCESS_MODE_INHERIT
	for alien: Alien in net_world.alien_list():
		alien.process_mode = Node.PROCESS_MODE_INHERIT
	net_world.state_received.connect(_on_state)
	net_world.results_received.connect(_on_results)
	_build_hud()
	_build_confetti()
	_set_all_frozen(true)
	if is_authority() and wants_guide():
		phase = Phase.GUIDE
		time_left = NO_LIMIT if Net.mode == Net.Mode.LOCAL else GUIDE_SECONDS
		for alien: Alien in net_world.alien_list():
			alien.pressed.connect(_on_guide_press)
	else:
		time_left = intro_seconds(false)
	on_aliens_ready()
	for alien: Alien in net_world.alien_list():
		alien.was_shoved.connect(func(_who: Alien) -> void: add_shake(0.35))
	_mark_yours()
	built = true
	if not _awake.is_empty():
		set_process(_awake[0])
		set_physics_process(_awake[1])
		set_process_input(_awake[2])
	if _skip_asked:
		skip_intro()


func _physics_process(delta: float) -> void:
	if is_authority():
		_tick_authority(delta)
		if Net.mode == Net.Mode.HOST:
			_state_clock += delta
			if _state_clock >= STATE_INTERVAL:
				_state_clock = 0.0
				_send_state()
	_update_hud()
	for seat: int in _you_marks:
		var alien: Alien = alien_of(seat)
		_you_marks[seat].visible = phase == Phase.INTRO and alien != null
		if alien != null:
			_you_marks[seat].position = alien.picture_position() + Vector3(0.0, 2.05 + 0.12 * sin(time_left * 7.0), 0.0)


## While everybody waits for GO: an arrow over whoever plays at this screen. With eight it is easy to lose yourself.
func _mark_yours() -> void:
	for alien: Alien in net_world.alien_list():
		if not alien.is_mine() or Session.is_bot(alien.player_index):
			continue
		if marks_you():
			alien.show_ring()
		var alone: bool = Net.mode != Net.Mode.LOCAL or Session.human_count() == 1
		var mark := Label3D.new()
		mark.font = load("res://assets/fonts/fredoka_bold.tres")
		mark.text = "%s\n▼" % ("YOU" if alone else "P%d" % (alien.player_index + 1))
		mark.font_size = 96
		mark.outline_size = 28
		mark.line_spacing = -34.0
		mark.pixel_size = 0.0068
		mark.modulate = seat_color(alien.player_index).lightened(0.3)
		mark.outline_modulate = Brand.OUTLINE
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.no_depth_test = true
		mark.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(mark)
		_you_marks[alien.player_index] = mark


func _tick_authority(delta: float) -> void:
	time_left -= delta
	match phase:
		Phase.GUIDE:
			_guide_age += delta
			_guide_done = _guide_done + delta if _everybody_ready() else 0.0
			if time_left <= 0.0 or _guide_done > 0.5:
				phase = Phase.INTRO
				time_left = intro_seconds(true)
		Phase.INTRO:
			if time_left <= 0.0:
				_begin_playing()
		Phase.PLAYING:
			tick_host(delta)
			if _fenced != Vector2.ZERO:
				_put_back_inside()
			if time_left <= 0.0 or is_over():
				_finish()
		Phase.FINISHED:
			if time_left < RESULTS_SECONDS - 2.5 and auto_leave and not _leaving and not _prepared:
				_prepared = true
				Net.prepare_everywhere(_coming_scene())
			if time_left <= 0.0 and auto_leave and not _leaving:
				_leaving = true
				Net.change_scene_everywhere(_next_scene())


## Nobody needs the explanation when only computers play, or when the speed is being measured.
func wants_guide() -> bool:
	return Options.guide and not Session.demo and not OS.get_cmdline_user_args().has("--bench")


func _on_guide_press(alien: Alien, action: String) -> void:
	# The jump that was still going on in the lobby does not count.
	if phase == Phase.GUIDE and action == "jump" and _guide_age > 0.4:
		_ready_seats[alien.player_index] = true


func _everybody_ready() -> bool:
	for seat: int in seats():
		if not Session.is_bot(seat) and not _ready_seats.has(seat):
			return false
	return true


func _begin_playing() -> void:
	phase = Phase.PLAYING
	time_left = duration()
	_set_all_frozen(false)
	on_playing_started()


func _skip() -> void:
	if _leaving:  # already on the way out: never skip the next game of a mix too
		return
	_leaving = true
	if BoardMatch.running and phase != Phase.FINISHED:
		BoardMatch.settle_skipped()
	Net.change_scene_everywhere(_next_scene())


func _to_lobby() -> void:
	Session.stop_mix()
	BoardMatch.stop()
	_leaving = false  # already on the way to the next game? The lobby wins
	_skip()


## Where you go when there is nothing more to play: the lobby, or the menu when you started from there.
static func home() -> String:
	var testing_lobby: bool = OS.get_cmdline_user_args().has("--local")
	return LOBBY_PATH if Net.mode != Net.Mode.LOCAL or testing_lobby or Lobby.walked_in else MENU_PATH


## Where _next_scene will go, without going there.
func _coming_scene() -> String:
	if BoardMatch.running:
		return BoardMatch.board
	return home() if Session.mix.is_empty() else Session.mix[0] as String


func _next_scene() -> String:
	if BoardMatch.running:
		return BoardMatch.board
	if not Session.mix.is_empty():
		return Session.mix.pop_front()
	Session.stop_mix()
	return home()


## What the host can do from the pause menu.
func pause_choices() -> Array:
	var list: Array = [["Skip this minigame", _skip]]
	if home() == LOBBY_PATH:  # alone, "Leave to main menu" does the same
		list.append(["Back to the lobby", _to_lobby])
	return list


func _finish() -> void:
	var lasted: float = duration() - time_left
	var final: Dictionary = scores()
	for seat: int in final.keys():
		if alien_of(seat) == null:  # left before the end
			final.erase(seat)
	var rows: Array = Teams.share(rank(final)) if Teams.are_on() and not is_board() else rank(final)
	if BoardMatch.running and not is_board():
		BoardMatch.settle(rows)
	_apply_results(rows)
	if Session.demo:
		print("DEMO %s lasted %.0f s, [seat, score, place, points]: %s" % [title(), lasted, results])
		if OS.get_cmdline_user_args().has("--once") and (is_board() or not BoardMatch.running):  # measuring: one game and out
			get_tree().quit()
	_after_text = _mix_text()
	if Net.mode == Net.Mode.HOST:
		Net._rpc_results.rpc(net_world.tag, results, _after_text)


## Party mix: what comes next, or who won it all.
func _mix_text() -> String:
	if BoardMatch.running:
		return "" if is_board() else BoardMatch.after_text()
	if not Session.mix_running:
		return ""
	if not Session.mix.is_empty():
		return "Next: %s" % Lobby.GAME_NAMES[Lobby.GAME_PATHS.find(Session.mix[0])]
	var best: Array[int] = Session.leaders(seats())
	if best.size() > 1:
		return "Party mix: it's a tie!"
	var winner: String = Session.seat_name(best[0])
	return "You win the party mix!" if winner == "You" else "%s wins the party mix!" % winner


func _apply_results(final_results: Array) -> void:
	results = final_results
	phase = Phase.FINISHED
	time_left = RESULTS_SECONDS
	_set_all_frozen(true)
	if not BoardMatch.running or is_board():
		Session.add_points(results)
	for row: Array in results:
		var alien: Alien = alien_of(row[0] as int)
		if alien != null:
			alien.set_facing(Vector3.BACK)  # celebrate (or sulk) toward the camera
			alien.rig.mood = AlienRig.Mood.WIN if (row[2] as int) == 1 else AlienRig.Mood.LOSE
	_count_progress()
	Sfx.play("win", -4.0)
	Sfx.play("cheer", -9.0)
	_confetti.restart()
	_confetti.emitting = true
	finished.emit(results)


func _set_all_frozen(value: bool) -> void:
	for alien: Alien in net_world.alien_list():
		alien.frozen = value


## Host: only what changed goes out (three times, in case one gets lost), and everything twice a second.
func _send_state() -> void:
	var state: Dictionary = collect_state()
	if phase == Phase.GUIDE:
		state["ready"] = _ready_seats
	if not is_board():
		state["teams"] = Teams.sides
	var whole: bool = _state_count % STATE_WHOLE_EVERY == 0
	_state_count += 1
	var part: Dictionary = {}
	for key: Variant in state:
		var bytes: PackedByteArray = var_to_bytes(state[key])
		if bytes != _state_bytes.get(key):
			_state_bytes[key] = bytes
			_state_repeats[key] = STATE_REPEATS
		if whole or (_state_repeats[key] as int) > 0:
			_state_repeats[key] = (_state_repeats[key] as int) - 1
			part[key] = state[key]
	Net._rpc_state.rpc(net_world.tag, phase, time_left, whole, part)


## Client: puts the parts together. Games get fresh copies, so nothing they do to them stays in ours.
func _on_state(new_phase: int, new_time_left: float, whole: bool, part: Dictionary) -> void:
	if phase == Phase.FINISHED:
		return
	for key: Variant in part:
		_state_bytes[key] = var_to_bytes(part[key])
	_state_known = _state_known or whole
	if not _state_known:
		return
	if new_phase == Phase.FINISHED:
		return  # the results are on their way (_on_results), by a slower road
	phase = clampi(new_phase, 0, Phase.size() - 1) as Phase
	time_left = new_time_left
	var state: Dictionary = {}
	for key: Variant in _state_bytes:
		state[key] = bytes_to_var(_state_bytes[key] as PackedByteArray)
	_ready_seats = state.get("ready", _ready_seats) as Dictionary
	if not is_board():
		Teams.sides.assign(state.get("teams", {}) as Dictionary)
	apply_state(state)


func _on_results(final_results: Array, after_text: String) -> void:
	if phase == Phase.FINISHED:
		return
	_apply_results(final_results)
	_after_text = after_text


# ---- HUD --------------------------------------------------------------------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	_title_label = _make_label(root, 30, Control.PRESET_CENTER_TOP, Vector2(0.0, 12.0))
	_timer_label = _make_label(root, 54, Control.PRESET_CENTER_TOP, Vector2(0.0, 52.0))
	_banner_label = _make_label(root, 110, Control.PRESET_CENTER, Vector2(0.0, -150.0))
	_rules_label = _make_label(root, 26, Control.PRESET_CENTER_BOTTOM, Vector2(0.0, -178.0))
	_call_label = _make_label(root, 46, Control.PRESET_CENTER_TOP, Vector2(0.0, 122.0))
	_call_label.add_theme_color_override("font_color", Brand.TITLE)
	_call_label.visible = false
	_title_label.text = title()
	_rules_label.text = sentences(rules())[0]  # the rest was on the screen before this
	_rules_label.add_theme_stylebox_override("normal", ControlsBar.chip(10.0))  # readable on a light floor too
	_rules_label.add_theme_constant_override("line_spacing", 5)

	_controls = ControlsBar.new()
	root.add_child(_controls)
	var pause := PauseMenu.new()
	if is_authority():
		pause.choices = pause_choices()
	pause.settings_changed.connect(_controls.refresh)
	add_child(pause)

	_results_label = RichTextLabel.new()
	_results_label.bbcode_enabled = true
	_results_label.fit_content = true
	_results_label.scroll_active = false
	_results_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	var panel := StyleBoxFlat.new()
	panel.bg_color = Brand.PANEL
	panel.set_corner_radius_all(26)
	panel.set_content_margin_all(14.0)
	_results_label.add_theme_stylebox_override("normal", panel)
	_results_label.add_theme_font_size_override("normal_font_size", 24)
	_results_label.add_theme_font_size_override("bold_font_size", 28)
	# A slim bar along the bottom, so everyone can watch the winner dance.
	_results_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 20)
	_results_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_results_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_results_label.visible = false
	root.add_child(_results_label)


## The rules, a sentence at a time: every line says one thing and none breaks in the middle.
static func sentences(text: String) -> PackedStringArray:
	var found := PackedStringArray()
	var now: String = ""
	for word: String in text.replace("\n", " ").split(" ", false):
		now += ("" if now.is_empty() else " ") + word
		if word.right(1) in [".", "!", "?"]:
			found.append(now)
			now = ""
	if not now.is_empty():
		found.append(now)
	return found


func _make_label(parent: Control, font_size: int, preset: Control.LayoutPreset, offset: Vector2) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", maxi(font_size / 6, 3))
	label.add_theme_color_override("font_outline_color", Brand.OUTLINE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(preset)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.position += offset
	parent.add_child(label)
	return label


func _update_hud() -> void:
	_dress_teams()
	_say_countdown()
	var waiting: bool = not is_authority() and not _state_known  # a friend who has heard nothing yet
	_controls.visible = phase in [Phase.INTRO, Phase.PLAYING] and not waiting
	_controls.show_everything = phase == Phase.INTRO
	_controls.show_moves(_all_controls())
	_title_label.visible = phase != Phase.GUIDE
	var called: float = minf(last_call_left(), time_left)
	_call_label.visible = phase == Phase.PLAYING and called > 0.0
	if _call_label.visible:
		var note: String = last_call_note()
		_call_label.text = "%s%d s LEFT" % ["" if note.is_empty() else note + "\n", ceili(called)]
	if phase == Phase.GUIDE and _guide == null:
		_guide = HowTo.new()
		_guide.setup(self, _all_controls())
		add_child(_guide)
	elif phase != Phase.GUIDE and _guide != null:
		_guide.queue_free()
		_guide = null
	match phase:
		Phase.GUIDE:
			_banner_label.text = ""
			_rules_label.visible = false
			_guide.update(_ready_seats, time_left)
		Phase.INTRO:
			_timer_label.text = ""
			_banner_label.text = "" if waiting else intro_text()
			_title_label.text = title() if not Teams.are_on() or is_board() else "%s  -  TEAMS" % title()
			_rules_label.visible = not Touch.on  # the thumbs are there, and it was on the screen before this
			_results_label.visible = false
		Phase.PLAYING:
			_timer_label.text = clock_text()
			_banner_label.text = "GO!" if time_left > duration() - 1.0 and not is_board() else shout()
			_rules_label.visible = false
		Phase.FINISHED:
			_timer_label.text = _after_text
			_banner_label.text = ""
			_rules_label.visible = false
			_results_label.visible = true
			_results_label.text = _results_text()


## A beep for each number, a chord for GO!, and a warning in the last five seconds. After the first one is in: a tick
## every second, and the same warning for the last five.
func _say_countdown() -> void:
	var now: String = ""
	if is_board():
		return  # the board makes its own sounds
	if phase == Phase.INTRO and time_left <= 3.0:
		now = "count %d" % ceili(time_left)
	elif phase == Phase.PLAYING:
		var called: float = last_call_left()
		var left: float = time_left if called < 0.0 else minf(called, time_left)
		if time_left > duration() - 1.0:
			now = "go"
		elif left <= 5.0 and left > 0.0:
			now = "last %d" % ceili(left)
		elif called >= 0.0:
			now = "call %d" % ceili(left)
	if now == _said or time_left <= 0.0:
		return
	_said = now
	if now == "go":
		Sfx.play("go", -5.0)
	elif now.begins_with("call"):
		Sfx.play("tick", -10.0, 1.2)
	elif not now.is_empty():
		Sfx.play("count", -7.0, 1.3 if now.begins_with("last") else 1.0)


## Level and badges of whoever plays at this screen (never of a computer player, and not in a demo).
func _count_progress() -> void:
	var seat: int = 0 if Net.mode == Net.Mode.LOCAL else Net.local_seat()
	if Session.demo or Session.is_bot(seat):
		return
	var place: int = 0
	var worst: int = 1
	for row: Array in results:
		worst = maxi(worst, row[2] as int)
		if (row[0] as int) == seat:
			place = row[2]
	if place == 0:
		return
	var others: Array[int] = seats().filter(func(one: int) -> bool: return one != seat)
	var friends: bool = Net.mode != Net.Mode.LOCAL and others.any(func(one: int) -> bool: return not Session.is_bot(one))
	var news: Progress.News
	if is_board():
		news = Progress.board_over(place, rounds_played(), friends)
	else:
		var hard: int = others.filter(func(one: int) -> bool: return Session.is_bot(one)).size() if Net.mode != Net.Mode.CLIENT and Options.cpu_level == 2 else 0
		news = Progress.game_over(scene_file_path, place, results.size(), worst, Teams.are_on(), hard, friends)
	ProgressToast.say(news, self)


## Only a board has rounds that count for the level.
func rounds_played() -> int:
	return 0


func _results_text() -> String:
	# Up to four in one row, more in two.
	var many: bool = results.size() > 4
	_results_label.add_theme_font_size_override("normal_font_size", 19 if many else 24)
	_results_label.add_theme_font_size_override("bold_font_size", 23 if many else 28)
	var text: String = ""
	if Teams.are_on() and not is_board() and not results.is_empty():
		text = "[center][b]%s[/b][/center]\n" % _winning_teams()
	text += "[table=%d]" % (ceili(float(results.size()) / 2.0) if many else results.size())
	for row: Array in results:
		var seat: int = row[0]
		var rank_number: int = row[2]
		var gained: int = row[3]
		var team: String = ""
		if Teams.sides.has(seat) and not is_board():
			team = " [color=#%s]%s[/color]" % [Teams.color_of(seat).to_html(false), Teams.sign_of(seat)]
		text += "[cell padding=24,2,24,2][center][b]%s  [color=#%s]%s[/color] %s%s[/b]\n%s[/center][/cell]" % [
				ORDINALS[clampi(rank_number - 1, 0, ORDINALS.size() - 1)], seat_color(seat).lightened(0.15).to_html(false),
				Marks.of_seat(seat), Session.seat_name(seat), team, "+%d marbles" % gained if BoardMatch.running else "+%d   total %d" % [gained, Session.points[seat]]]
	text += "[/table]"
	return text


## The first line of the results in teams: who won, with the sign and colour of the team. Several can tie.
func _winning_teams() -> String:
	var playing: Array[int] = []
	var first: Array[int] = []
	for row: Array in results:
		if not Teams.sides.has(row[0]):
			continue
		var side: int = Teams.sides[row[0]]
		if not playing.has(side):
			playing.append(side)
		if (row[2] as int) == 1 and not first.has(side):
			first.append(side)
	if first.size() > 1 and first.size() == playing.size():
		return "[color=#%s]%s[/color]" % [Brand.TITLE.to_html(false), "Both teams win!" if first.size() == 2 else "All three teams win!"]
	first.sort()
	var named := PackedStringArray()
	for side: int in first:
		named.append("[color=#%s]%s %s[/color]" % [Teams.COLORS[side].to_html(false), Teams.SIGNS[side], Teams.NAMES[side].to_lower()])
	return "The %s %s!" % [" and ".join(named), "team wins" if named.size() == 1 else "teams win"]


## Tests use this to jump straight past the intro countdown.
func skip_intro() -> void:
	_skip_asked = not built
	if not built:
		return
	if phase == Phase.GUIDE:
		phase = Phase.INTRO
	if phase == Phase.INTRO:
		time_left = 0.0


## Screen shake: hits add "trauma" (0 to 1) that fades away; the shake grows with its square.
func add_shake(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


## The stick and the buttons lie over the lower corners: with thumbs the camera of an arena stands a step back and looks a bit lower,
## so the corners of the arena are above them. A game that moves its own camera does this itself.
func _make_room_for_thumbs() -> void:
	if not Touch.on:
		return
	var way: Vector3 = camera_from() - camera_target()
	_camera_home = camera_target() + way * 1.07 + Vector3(0.0, 0.0, 0.55)
	_camera.position = _camera_home


## A game only sets _camera_home (glide there with Spring or Glide, never lerp); this adds the shake and the lean.
func place_camera(delta: float) -> void:
	_noise.frequency = 0.25  # the default is so slow that the shake cannot be seen
	_trauma = maxf(_trauma - 1.5 * delta, 0.0)
	var strength: float = _trauma * _trauma * Options.shake
	var t: float = Time.get_ticks_msec() * 0.06
	_camera.position = _camera_home + _camera_lean + Vector3(
			_noise.get_noise_1d(t), _noise.get_noise_1d(t + 100.0), 0.0) * 0.5 * strength
	_camera.rotation.z = _camera_roll + _noise.get_noise_1d(t + 200.0) * deg_to_rad(2.0) * strength


## A one-shot burst of coloured paper over the arena when the game ends.
func _build_confetti() -> void:
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(6.0, 0.1, 4.0)
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = 25.0
	material.initial_velocity_min = 1.0
	material.initial_velocity_max = 4.0
	material.gravity = Vector3(0.0, -3.0, 0.0)
	material.angle_min = -180.0
	material.angle_max = 180.0
	material.angular_velocity_min = -240.0
	material.angular_velocity_max = 240.0
	material.hue_variation_min = -1.0
	material.hue_variation_max = 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.22, 0.14)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(1.0, 0.45, 0.45)
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = paper
	_confetti = GPUParticles3D.new()
	_confetti.process_material = material
	_confetti.draw_pass_1 = quad
	_confetti.amount = 90
	_confetti.lifetime = 2.6
	_confetti.one_shot = true
	_confetti.explosiveness = 0.9
	_confetti.emitting = false
	_confetti.position = Vector3(0.0, 7.0, 0.0)
	_confetti.visibility_aabb = AABB(Vector3(-12.0, -12.0, -12.0), Vector3(24.0, 24.0, 24.0))
	add_child(_confetti)
