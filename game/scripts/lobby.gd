class_name Lobby
extends Node3D
## The lobby: a big bedroom floor with four buildings you walk into. Behind each door is a room of its own:
## BOARD GAMES, MINIGAMES (SHUFFLE ALL, or choose your own), WARDROBE (alien, colour, hat, glasses, name) and SETTINGS (CPUs, players).
## The experimental board has a small button of its own among the board games.
## The rooms themselves are built in LobbyRooms, the round buttons on the floor are LobbyPads, the menus at the side LobbyPanels.
## When EVERYBODY stands on the same gold or purple button for a few seconds, it starts. Nobody waits for a computer player.
## Online the host decides where everybody is and when the countdown ends; every screen shows the room its own player is in.

signal start_requested(scene_path: String)

const GAME_NAMES: PackedStringArray = ["SLICK RINK BRAWL", "BATTERY THIEVES", "TRACE RACE", "SOCK BOP", "LAVA CARPET", "SHELF SCRAMBLE", "SLIPPER DERBY",
	"LASER HOP", "BEDROOM DASH", "BISCUIT TOWER", "SNACK STACK", "CARD FLIP", "HOT CORE", "TOY TRAFFIC", "BRICK BREACH", "TUMBLE ROOM", "CLONE AUDIT",
	"ONE PUTT", "BIG CATCH", "LIGHTS OUT", "BATHTIME CROSSING", "MEMORY MAZE", "PAPER PILOTS",
	"HIGH TIDE", "ROLLAWAY", "BLASTER COASTER"]
const GAME_PATHS: PackedStringArray = [
	"res://scenes/minigames/slick_rink.tscn",
	"res://scenes/minigames/battery_thieves.tscn",
	"res://scenes/minigames/trace_race.tscn",
	"res://scenes/minigames/sock_bop.tscn",
	"res://scenes/minigames/lava_carpet.tscn",
	"res://scenes/minigames/shelf_scramble.tscn",
	"res://scenes/minigames/slipper_derby.tscn",
	"res://scenes/minigames/laser_hop.tscn",
	"res://scenes/minigames/bedroom_dash.tscn",
	"res://scenes/minigames/biscuit_tower.tscn",
	"res://scenes/minigames/snack_stack.tscn",
	"res://scenes/minigames/card_flip.tscn",
	"res://scenes/minigames/hot_core.tscn",
	"res://scenes/minigames/toy_traffic.tscn",
	"res://scenes/minigames/brick_breach.tscn",
	"res://scenes/minigames/tumble_room.tscn",
	"res://scenes/minigames/clone_audit.tscn",
	"res://scenes/minigames/one_putt.tscn",
	"res://scenes/minigames/big_catch.tscn",
	"res://scenes/minigames/lights_out.tscn",
	"res://scenes/minigames/bath_crossing.tscn",
	"res://scenes/minigames/memory_maze.tscn",
	"res://scenes/minigames/paper_pilots.tscn",
	"res://scenes/minigames/high_tide.tscn",
	"res://scenes/minigames/rollaway.tscn",
	"res://scenes/minigames/blaster_coaster.tscn",
]
const GAME_COLORS: Array[Color] = [
	Color(0.45, 0.78, 0.98), Color(1.0, 0.55, 0.35), Color(0.4, 0.85, 0.5), Color(0.78, 0.6, 0.98),
	Color(1.0, 0.42, 0.36), Color(0.93, 0.68, 0.45), Color(0.4, 0.82, 0.8),
	Color("ff8fb0"), Color("9fd36a"), Color("e0ac6e"), Color("f7c65a"), Color("86a8f0"),
	Color("ff9a4a"), Color("9aa6c8"), Color("e48ad0"), Color("7fd0b0"), Color("c4c8d8"),
	Color("8ecb86"), Color("5cc0e0"), Color("8a86d8"), Color("7fe0e8"), Color("d890f0"),
	Color("ff8f6b"),
	Color("74bff5"),
	Color(0.93, 0.68, 0.2),
	Color("45c4dc"),
]
## The boards. Not in GAME_PATHS: a board game is chosen by itself, and plays minigames in between.
const BOARD_PATHS: PackedStringArray = ["res://scenes/board/big_little_house.tscn", "res://scenes/board/great_bedroom.tscn"]
const BOARD_NAMES: PackedStringArray = ["EXPERIMENTAL BOARD", "THE GREAT BEDROOM"]

## The buttons on the floor of the rooms.
enum Pad { BOARD, MIX, CHOOSE, LOOK, ADD_CPU, DROP_CPU, LEVEL, SETUP, CALL_BOARD, CALL_GAMES, TREK, STATS }
## These start something when everybody stands on them. The others need one player.
const TOGETHER: Array[Pad] = [Pad.BOARD, Pad.TREK, Pad.MIX]
## Which board a button starts.
const BOARD_OF: Dictionary[Pad, int] = {Pad.BOARD: 0, Pad.TREK: 1}
## Room, place in the room, half its width, colour.
const PADS: Dictionary[Pad, Array] = {
	Pad.BOARD: [LobbyRooms.Room.BOARD, Vector3(-6.5, 0.0, 3.2), 1.45, Brand.PICKED],  # the experiment: a small one in the corner
	Pad.TREK: [LobbyRooms.Room.BOARD, Vector3(0.0, 0.0, -1.7), 3.4, Brand.GO],
	Pad.MIX: [LobbyRooms.Room.GAMES, Vector3(-3.0, 0.0, -1.7), 3.3, Brand.GO],
	Pad.CHOOSE: [LobbyRooms.Room.GAMES, Vector3(4.6, 0.0, -1.9), 2.4, Brand.PICKED],
	Pad.LOOK: [LobbyRooms.Room.LOOKS, Vector3(0.0, 0.0, -1.7), 2.4, Brand.PINK],
	Pad.STATS: [LobbyRooms.Room.STATS, Vector3(0.0, 0.0, -1.7), 2.4, Brand.PINK],
	Pad.ADD_CPU: [LobbyRooms.Room.SETUP, Vector3(-6.3, 0.0, -1.7), 1.6, Brand.YES],
	Pad.DROP_CPU: [LobbyRooms.Room.SETUP, Vector3(-2.1, 0.0, -1.7), 1.6, Brand.LEAVE],
	Pad.LEVEL: [LobbyRooms.Room.SETUP, Vector3(2.1, 0.0, -1.7), 1.6, Brand.PICKED],
	Pad.SETUP: [LobbyRooms.Room.SETUP, Vector3(6.3, 0.0, -1.7), 1.6, Brand.PICKED],
	Pad.CALL_BOARD: [LobbyRooms.Room.BOARD, Vector3(6.4, 0.0, 3.4), 1.35, Brand.FRIENDS],
	Pad.CALL_GAMES: [LobbyRooms.Room.GAMES, Vector3(7.0, 0.0, 3.6), 1.35, Brand.FRIENDS],
}
const SPAWNS: Array[Vector3] = [
	Vector3(-1.6, 0.1, 3.4), Vector3(1.6, 0.1, 3.4), Vector3(-4.7, 0.1, 3.4), Vector3(4.7, 0.1, 3.4),
	Vector3(-1.6, 0.1, 6.2), Vector3(1.6, 0.1, 6.2), Vector3(-4.7, 0.1, 6.2), Vector3(4.7, 0.1, 6.2),
]
## Where the camera stands and what it looks at, for the hall and for a room.
const HALL_VIEW: Array[Vector3] = [Vector3(0.0, 15.6, 25.6), Vector3(0.0, 3.0, -1.4)]
const ROOM_VIEW: Array[Vector3] = [Vector3(0.0, 13.6, 20.4), Vector3(0.0, 0.9, -0.7)]
## In the wardrobe, seen from your own alien: right in front of it, with room for the panel at the side.
const LOOK_VIEW: Array[Vector3] = [Vector3(1.62, 1.95, 6.4), Vector3(1.62, 0.95, 0.0)]

## What SHUFFLE ALL plays. Tests make it shorter.
var all_games: PackedStringArray = GAME_PATHS
## Tests switch this off so the scene is not swapped out from under them.
@export var auto_change_scene: bool = true
## How long everybody has to stand on a button before it starts.
@export_range(1.0, 8.0, 0.5) var countdown_seconds: float = 3.0
## How long one player has to stand on one of the other buttons.
@export_range(0.2, 2.0, 0.1) var press_seconds: float = 0.8
## How far the camera walks along with you in the big lobby (1 = all the way).
@export_range(0.0, 1.0, 0.05) var camera_follow: float = 0.55
## How long the screen is dark when you walk through a door.
@export_range(0.05, 1.0, 0.05) var door_seconds: float = 0.22

## Where everybody comes in: the room the last game was started from. The menu sets it back to the big lobby.
static var come_back_to: LobbyRooms.Room = LobbyRooms.Room.HALL
## Alone at this PC: did we walk in here from the menu? Then a game ends here again.
static var walked_in: bool = false

var net_world: NetWorld
## What friends need to know from the host: how many games are switched on, and how good the CPUs are.
var offer: PackedInt32Array = []

var _pads: Dictionary[Pad, LobbyPad] = {}
var _rooms: Array[Node3D] = []
var _airs: Array[Environment] = []
var _shown: LobbyRooms.Room = LobbyRooms.Room.HALL
var _world: WorldEnvironment
var _camera: Camera3D
var _view: Array[Vector3] = HALL_VIEW.duplicate()
var _glides: Array[Glide] = [Glide.new(), Glide.new()]
var _curtain: ColorRect
var _age: float = 0.0
var _picker: GamePicker
var _panel: LobbyPanel
var _dressing: bool = false  # the wardrobe panel is open
var _plate: Node3D  # turns under whoever dresses up
var _look_done: bool = false  # step off the button first, then it works again
var _press_clocks: Dictionary[int, float] = {}  # seat -> seconds on a button, below zero = done
var _countdown_left: float = -1.0
var _countdown_pad: int = -1
var _starting: bool = false
var _changed_look: bool = false
var _seen_hats: Dictionary[int, int] = {}
var _asked_look: Array[int] = []  # the host's answer takes a moment
var _bot_spots: Dictionary[int, Vector3] = {}
var _tour: int = -1
var _status: Label
## What the host says to everybody: who stands where, the countdown. Blank = each screen gives a hint for its own room.
var _host_says: String = ""
var _people_list: VBoxContainer
var _invite_note: Label
var _invite_card: Control
var _invite_address: Label
var _invite_reach: Label


static func spot(pad: Pad) -> Vector3:
	return LobbyRooms.PLACES[PADS[pad][0] as int] + (PADS[pad][1] as Vector3)


func _ready() -> void:
	Session.load_cmdline()
	PlayerInput.register_all()
	Net.joinable = Net.mode == Net.Mode.HOST
	BoardMatch.stop()
	walked_in = true
	_build_rooms()
	net_world = NetWorld.new()
	net_world.name = "NetWorld"
	net_world.spawn_points = SPAWNS.duplicate()
	if come_back_to != LobbyRooms.Room.HALL:
		for seat: int in net_world.spawn_points.size():
			net_world.spawn_points[seat] = LobbyRooms.way_in(come_back_to, seat)
	_show_room(come_back_to)
	come_back_to = LobbyRooms.Room.HALL
	add_child(net_world)
	_build_hud()
	for alien: Alien in get_aliens():
		if alien.is_mine() and not Session.is_bot(alien.player_index):
			alien.show_ring()
	if Net.mode == Net.Mode.CLIENT:
		net_world.status_received.connect(func(text: String) -> void: _host_says = text)
		net_world.offer_received.connect(show_offer)
	else:
		_tell_offer()


func get_aliens() -> Array[Alien]:
	return net_world.alien_list()


func is_counting_down() -> bool:
	return _countdown_left >= 0.0


func _process(delta: float) -> void:
	_age += delta
	_show_new_hats()
	_press_pads(delta)
	_follow_me(delta)
	_check_look_pad(delta)


func _physics_process(delta: float) -> void:
	if _starting or Net.mode == Net.Mode.CLIENT:
		return
	_walk_through_doors()
	if _picker != null:
		return
	_check_pads(delta)
	var total: int = _people().size()
	var best_pad: int = -1
	var best_count: int = 0
	for pad: Pad in TOGETHER:
		var count: int = _count_on_pad(pad)
		if count > best_count:
			best_count = count
			best_pad = pad
	if total > 0 and best_count == total and (not BOARD_OF.has(best_pad) or get_aliens().size() > 1):
		if _countdown_pad != best_pad:
			_countdown_pad = best_pad
			_countdown_left = countdown_seconds
		_countdown_left -= delta
		_set_status("%s in %d ..." % [_name_of(best_pad) + (" starts" if BOARD_OF.has(best_pad) else " start"), ceili(maxf(_countdown_left, 0.0))])
		if _countdown_left <= 0.0:
			_begin_match(best_pad as Pad)
	else:
		_countdown_left = -1.0
		_countdown_pad = -1
		_set_status(_waiting_text(best_pad, best_count, total))


## Who has to stand on the pad: everybody but the computer players (all of them when nobody else is here).
func _people() -> Array[Alien]:
	var all: Array[Alien] = get_aliens()
	var found: Array[Alien] = all.filter(func(alien: Alien) -> bool: return not Session.is_bot(alien.player_index))
	return found if not found.is_empty() else all


func _waiting_text(pad: int, on_pad: int, total: int) -> String:
	if pad < 0:
		return " "  # nothing at all would not be sent to friends
	if BOARD_OF.has(pad) and get_aliens().size() < 2:
		return "A board game needs 2 to 8 players: invite a friend, or add a CPU in the settings"
	return "%d of %d ready for %s. Everybody on the same button to start" % [on_pad, total, _name_of(pad)]


func _name_of(pad: int) -> String:
	return BOARD_NAMES[BOARD_OF[pad]].capitalize() if BOARD_OF.has(pad) else "Shuffle all games"


## The host's numbers for the buttons, also for friends.
func _tell_offer() -> void:
	show_offer(PackedInt32Array([Options.chosen_games().size(), Options.cpu_level]))
	net_world.offer = offer


func show_offer(now: PackedInt32Array) -> void:
	if now.size() < 2:
		return
	offer = now
	_pads[Pad.CHOOSE].say("CHOOSE\nGAMES\n%d picked" % offer[0])
	_pads[Pad.LEVEL].say("CPU LEVEL\n%s" % Options.CPU_NAMES[clampi(offer[1], 0, Options.CPU_NAMES.size() - 1)])


# ---- doors -----------------------------------------------------------------------------

func _walk_through_doors() -> void:
	for alien: Alien in get_aliens():
		if alien.is_ghost() or alien.is_held():
			continue
		var at: Vector3 = alien.global_position
		var room: LobbyRooms.Room = LobbyRooms.room_of(at)
		if room == LobbyRooms.Room.HALL:
			var door: LobbyRooms.Room = LobbyRooms.door_at(at)
			if door != LobbyRooms.Room.HALL:
				_bring(alien, LobbyRooms.way_in(door, alien.player_index))
		elif LobbyRooms.on_exit(at):
			_bring(alien, LobbyRooms.way_out(room, alien.player_index))


## Host: put somebody somewhere else. Friends' screens jump along by themselves, because it is too far to walk.
func _bring(alien: Alien, to: Vector3) -> void:
	alien.global_position = to
	alien.spawn_position = to
	alien.velocity = Vector3.ZERO
	alien.reset_physics_interpolation()
	alien.rig.snap()


## The host calls everybody into one room, so nobody has to look for it.
func call_everybody(room: LobbyRooms.Room) -> void:
	if Net.mode == Net.Mode.CLIENT or _starting:
		return
	for alien: Alien in get_aliens():
		if LobbyRooms.room_of(alien.global_position) != room:
			_bring(alien, LobbyRooms.way_in(room, alien.player_index))


## The alien this screen follows.
func _mine() -> Alien:
	for alien: Alien in get_aliens():
		if alien.player_index == (0 if Net.mode == Net.Mode.LOCAL else Net.local_seat()):
			return alien
	return null


## Only for web/shaders.mjs: every second another room, wherever we stand.
func show_rooms_in_turn() -> void:
	_tour = (_tour + 1) % LobbyRooms.PLACES.size()


func _follow_me(delta: float) -> void:
	var me: Alien = _mine()
	if me == null:
		return
	var room: LobbyRooms.Room = LobbyRooms.room_of(me.global_position) if _tour < 0 else _tour as LobbyRooms.Room
	if room != _shown:
		_show_room(room)
		if _age > 0.5:
			Sfx.play("whoosh", -5.0)
			_curtain.modulate.a = 1.0
	_curtain.modulate.a = move_toward(_curtain.modulate.a, 0.0, delta / maxf(door_seconds, 0.05))
	var middle: Vector3 = LobbyRooms.PLACES[_shown]
	var goal: Array[Vector3] = HALL_VIEW if _shown == LobbyRooms.Room.HALL else ROOM_VIEW
	var side := Vector3.ZERO
	if _dressing:
		goal = LOOK_VIEW
		middle = me.picture_position()
	if _shown == LobbyRooms.Room.HALL:
		side.x = clampf(me.picture_position().x * camera_follow, -7.0, 7.0)
	for index: int in 2:
		var there: Vector3 = middle + goal[index] + side
		_view[index] = _glides[index].jump(there) if _curtain.modulate.a > 0.9 or _age < 0.2 else _glides[index].to(there, 0.14, delta)
	_camera.look_at_from_position(_view[0], _view[1])
	Look.focus_at(_view[0].distance_to(_view[1]))
	_status.text = _host_says if not _host_says.strip_edges().is_empty() else _hint()
	(_status.get_parent() as Control).visible = _panel == null
	_people_list.visible = not _dressing
	if _dressing and _panel is Wardrobe:
		var turned: float = (_panel as Wardrobe).turn
		me.pose_for(me.global_position + LOOK_VIEW[0].rotated(Vector3.UP, turned))
		_plate.global_position = me.global_position
		_plate.rotation.y = turned
	if _invite_card != null:
		_invite_card.visible = _panel == null


## What to do in the room this screen shows.
func _hint() -> String:
	match _shown:
		LobbyRooms.Room.BOARD:
			return "Everybody on the button: The Great Bedroom starts"
		LobbyRooms.Room.GAMES:
			return "Everybody on SHUFFLE ALL: every game once, in a new order"
		LobbyRooms.Room.LOOKS:
			return "Step on the button to change your look"
		LobbyRooms.Room.STATS:
			return "Your level and your badges. Step on the button to see more"
		LobbyRooms.Room.SETUP:
			return "Step on a button" if Net.mode != Net.Mode.CLIENT else "Only the host can change these"
	return "Walk into a building to choose what you play"


func _show_room(room: LobbyRooms.Room) -> void:
	_shown = room
	for index: int in _rooms.size():
		_rooms[index].visible = index == room
	_world.environment = _airs[room]
	Look.breathe(_airs[room], get_viewport())


# ---- the buttons -------------------------------------------------------------------------

## Host (or this PC alone): choose, CPUs, settings and calling everybody need one player, not everybody.
func _check_pads(delta: float) -> void:
	for alien: Alien in get_aliens():
		var seat: int = alien.player_index
		if Session.is_bot(seat) or not Net.mode == Net.Mode.LOCAL and seat != Net.local_seat():
			continue  # online the games and the CPUs belong to the host
		var on: int = -1
		for pad: Pad in _pads:
			if not TOGETHER.has(pad) and pad != Pad.LOOK and pad != Pad.STATS and alien.is_on_floor() and _pads[pad].has_on_it(alien):
				on = pad
		if on < 0:
			_press_clocks.erase(seat)
			continue
		var clock: float = _press_clocks.get(seat, 0.0)
		if clock < 0.0 or _panel != null:
			continue
		clock += delta
		_press_clocks[seat] = clock
		if clock >= press_seconds:
			_press_clocks[seat] = 0.0 if _press(on as Pad) else -1.0


## True: stay on it and it happens again.
func _press(pad: Pad) -> bool:
	match pad:
		Pad.CHOOSE:
			open_picker()
		Pad.SETUP:
			open_settings()
		Pad.ADD_CPU, Pad.DROP_CPU:
			if change_cpus(1 if pad == Pad.ADD_CPU else -1):
				Fx.ring(self, spot(pad), PADS[pad][3] as Color, 2.0, 0.4)
				Sfx.play("score", -6.0)
			return true
		Pad.LEVEL:
			Options.cpu_level = posmod(Options.cpu_level + 1, Options.CPU_NAMES.size())
			Options.save()
			_tell_offer()
			Sfx.play("select", -4.0)
			return true
		Pad.CALL_BOARD, Pad.CALL_GAMES:
			call_everybody(PADS[pad][0] as LobbyRooms.Room)
			Sfx.play("score", -4.0)
	return false


## One computer player more or less. False when that is not possible.
func change_cpus(way: int) -> bool:
	if Net.mode == Net.Mode.HOST:
		return Net.add_cpu() if way > 0 else Net.remove_cpu()
	var before: int = Session.bot_count
	Session.set_players(Session.human_count(), before + way)
	if Session.human_count() == 1:
		Options.set_players(1, Session.bot_count)
		Options.save()
	net_world.sync_aliens()
	return Session.bot_count != before


func _cpu_count() -> int:
	return Session.bot_count if Net.mode == Net.Mode.LOCAL else Net.cpu_seats().size()


## The list of all games. The host's (or this PC's) players stand still meanwhile.
func open_picker() -> void:
	if _picker != null or _starting or Net.mode == Net.Mode.CLIENT:
		return
	_picker = GamePicker.new()
	_picker.closed.connect(_on_picker_closed)
	_picker.play_asked.connect(func(paths: PackedStringArray) -> void:
		var picker: GamePicker = _picker
		_picker = null
		picker.queue_free()
		_start(paths[0] if paths.size() == 1 else Session.start_mix(paths), paths.size() > 1))
	add_child(_picker)


func _on_picker_closed() -> void:
	_picker = null
	_tell_offer()


func _open_panel(title: String, line: String, rows: Array) -> void:
	if _panel != null or _picker != null or _starting:
		return
	_panel = LobbyPanel.open(title, line, rows)
	_panel.closed.connect(func() -> void: _panel = null)
	add_child(_panel)


## What the host can set. Room for more: every row is a button of its own.
func open_settings() -> void:
	_open_panel("Lobby settings", "", settings_rows())


func settings_rows() -> Array:
	var rows: Array = [
		Stepper.make(func() -> String: return "CPU players: %d" % _cpu_count(), func(way: int) -> void: change_cpus(way), func() -> Vector2i: return Vector2i(_cpu_count(), PlayerInput.MAX_PLAYERS)),
		Stepper.make(func() -> String: return "CPU level: %s" % Options.CPU_NAMES[Options.cpu_level], func(way: int) -> void:
			Options.cpu_level = posmod(Options.cpu_level + way, Options.CPU_NAMES.size())
			_tell_offer(), func() -> Vector2i: return Vector2i(Options.cpu_level, Options.CPU_NAMES.size())),
		Stepper.make(func() -> String: return "Board game: %d rounds" % Options.rounds, func(way: int) -> void:
			Options.rounds = Options.ROUNDS[posmod(Options.ROUNDS.find(Options.rounds) + way, Options.ROUNDS.size())], func() -> Vector2i: return Vector2i(Options.ROUNDS.find(Options.rounds), Options.ROUNDS.size())),
		Stepper.make(func() -> String: return "Board speed: %s" % Options.BOARD_SPEED_NAMES[Options.board_speed], func(way: int) -> void:
			Options.board_speed = posmod(Options.board_speed + way, Options.BOARD_SPEEDS.size()), func() -> Vector2i: return Vector2i(Options.board_speed, Options.BOARD_SPEEDS.size())),
		Stepper.make(func() -> String: return "How to play: %s" % ("Show" if Options.guide else "Skip"), func(_way: int) -> void: Options.guide = not Options.guide, func() -> Vector2i: return Vector2i(int(Options.guide), 2)),
		["Choose games", open_picker],
	]
	if Net.mode == Net.Mode.HOST:
		rows.append(["Copy the invite", _copy_invite])
		for alien: Alien in _people():
			var seat: int = alien.player_index
			if seat != Net.local_seat():
				rows.append(["Remove %s" % Session.seat_name(seat), func() -> void: Net.remove_player(seat)])
	return rows


# ---- the wardrobe ---------------------------------------------------------------------------

## Every screen for itself: you step on the button, your own panel opens.
func _check_look_pad(delta: float) -> void:
	var me: Alien = _mine()
	if me == null or Session.is_bot(me.player_index) or _panel != null or _starting:
		return
	var on_stats: bool = _pads[Pad.STATS].has_on_it(me)
	if not _pads[Pad.LOOK].has_on_it(me) and not on_stats:
		_look_done = false
		_press_clocks.erase(-1)
		return
	if _look_done:
		return
	_press_clocks[-1] = (_press_clocks.get(-1, 0.0) as float) + delta
	if _press_clocks[-1] >= press_seconds:
		_look_done = true
		if on_stats:
			open_stats()
		else:
			open_wardrobe()


## Your level, badges and numbers. Only on your own screen.
func open_stats() -> void:
	if _panel != null or _picker != null or _starting:
		return
	_panel = ProgressPanel.show_me()
	_panel.closed.connect(func() -> void: _panel = null)
	add_child(_panel)


func open_wardrobe() -> void:
	if _panel != null or _picker != null or _starting:
		return
	var me: Alien = _mine()
	_panel = Wardrobe.dress_up(func(what: int) -> int: return _look()[what], _change_look, _taken_colors)
	_dressing = true
	if _plate == null:
		_plate = LobbyRooms.turntable()
		add_child(_plate)
	_plate.visible = true
	_pads[Pad.LOOK].hush(true)
	_alone(true)
	_panel.closed.connect(func() -> void:
		_panel = null
		_dressing = false
		_plate.visible = false
		_pads[Pad.LOOK].hush(false)
		_alone(false)
		me.stop_posing())
	add_child(_panel)


## While you dress nobody stands between you and the camera. Only on your own screen, the others notice nothing.
func _alone(yes: bool) -> void:
	for alien: Alien in get_aliens():
		alien.visible = not yes or alien == _mine()


## What we wear, or just asked the host for: colour, alien, hat, glasses.
func _look() -> Array[int]:
	if not _asked_look.is_empty():
		return _asked_look
	if Net.mode == Net.Mode.LOCAL:
		return [Session.color_indices[0], Session.character_indices[0], Session.hats[0], Session.glasses[0]]
	var mine: Array = Net.players.get(multiplayer.get_unique_id(), [0, 0, 0, 0, "", 0])
	return [mine[1] as int, mine[2] as int, mine[3] as int, mine[5] as int]


## `what`: the place in _look().
func _change_look(what: int, value: int) -> void:
	var look: Array[int] = _look().duplicate()
	look[what] = value
	if Net.mode == Net.Mode.LOCAL:
		Options.color = look[0]
		Options.alien = look[1]
		Options.hat = look[2]
		Options.glasses = look[3]
		Options.save()
		Session.wear_own_look()
		net_world.sync_aliens()
	else:
		_changed_look = true
		_asked_look = look
		Net.request_look(look[1], look[0], look[2], look[3])
		get_tree().create_timer(1.0).timeout.connect(func() -> void: _asked_look = [])
	var me: Alien = _mine()
	if me != null:
		me.rig.kick(4.0)


func _taken_colors() -> Array:
	var taken: Array = []
	if Net.mode == Net.Mode.LOCAL:
		return taken  # the others swap with you
	for id: int in Net.players:
		if id != multiplayer.get_unique_id() and not Net.is_cpu((Net.players[id] as Array)[0] as int):
			taken.append((Net.players[id] as Array)[1])
	return taken


## Every screen: a new hat drops onto a head.
func _show_new_hats() -> void:
	for alien: Alien in get_aliens():
		var seat: int = alien.player_index
		if _seen_hats.has(seat) and _seen_hats[seat] != alien.hat:
			alien.rig.drop_hat()
			if alien.is_mine():
				Sfx.play("select", -4.0)
		_seen_hats[seat] = alien.hat


## What you changed here is what you look like from now on.
func _exit_tree() -> void:
	if Net.mode != Net.Mode.LOCAL and _changed_look and Net.players.has(multiplayer.get_unique_id()):
		var mine: Array = Net.players[multiplayer.get_unique_id()]
		Options.color = mine[1]
		Options.alien = mine[2]
		Options.hat = mine[3]
		Options.glasses = mine[5]
		Options.save()


# ---- computer players --------------------------------------------------------------------

## They come along to the room where the people are, stand on the button where most people stand, and else stroll about.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	bot.polite = true
	if _starting:
		return
	var seat: int = alien.player_index
	var here: LobbyRooms.Room = LobbyRooms.room_of(alien.global_position)
	var crowd: Array[int] = [0, 0, 0, 0, 0, 0]
	for other: Alien in get_aliens():
		if not Session.is_bot(other.player_index):
			crowd[LobbyRooms.room_of(other.global_position)] += 1
	var there: LobbyRooms.Room = (crowd.find(crowd.max()) if crowd.max() > 0 else here) as LobbyRooms.Room
	if here != there:
		if here != LobbyRooms.Room.HALL:
			bot.steer_to(LobbyRooms.PLACES[here] + LobbyRooms.EXIT_AT, 0.1)
			return
		var front: Vector3 = LobbyRooms.before_door(there)
		var door: Vector3 = LobbyRooms.house_transform(there).origin
		var way: Vector3 = (front - door).normalized()
		var off: Vector3 = alien.global_position - door
		var beside: float = absf(off.dot(way.cross(Vector3.UP)))
		bot.steer_to(door if beside < 0.6 and off.dot(way) > 0.0 else front, 0.1)
		return
	for pad: Pad in TOGETHER:
		var button: LobbyPad = _pads[pad]
		if get_aliens().any(func(other: Alien) -> bool: return not Session.is_bot(other.player_index) and button.has_on_it(other)):
			# Round the edge of the pad, the people's place is in the middle.
			var angle: float = TAU * float(seat) / float(PlayerInput.MAX_PLAYERS)
			bot.steer_to(button.global_position + Vector3(cos(angle), 0.0, sin(angle)) * (button.radius - 0.6), 0.3)
			return
	if not _bot_spots.has(seat) or randf() < 0.004:
		var wide: float = 11.0 if here == LobbyRooms.Room.HALL else 7.0
		_bot_spots[seat] = Vector3(randf_range(-wide, wide), 0.0, randf_range(1.4, 7.0 if here == LobbyRooms.Room.HALL else 4.4))
	bot.effort = 0.55
	bot.steer_to(LobbyRooms.PLACES[here] + _bot_spots[seat], 0.5)


# ---- start -----------------------------------------------------------------------------------

func _set_status(text: String) -> void:
	_host_says = text
	net_world.status_text = text


func _count_on_pad(pad: Pad) -> int:
	return _people().filter(func(alien: Alien) -> bool: return not alien.is_ghost() and _pads[pad].has_on_it(alien)).size()


func _begin_match(pad: Pad) -> void:
	if BOARD_OF.has(pad):
		Session.reset_points()
		_start(BOARD_PATHS[BOARD_OF[pad]], true)
	else:
		_start(Session.start_mix(all_games), true)


func _start(path: String, fresh_points: bool) -> void:
	_starting = true
	come_back_to = LobbyRooms.Room.BOARD if BOARD_PATHS.has(path) else LobbyRooms.Room.GAMES
	if not fresh_points or BOARD_PATHS.has(path):
		Session.stop_mix()
	if fresh_points:
		Net.share_points()
	start_requested.emit(path)
	if auto_change_scene:
		Net.change_scene_everywhere(path)


# ---- building ---------------------------------------------------------------------------------

func _build_rooms() -> void:
	for index: int in LobbyRooms.PLACES.size():
		var room := Node3D.new()
		room.name = LobbyRooms.NAMES[index].to_pascal_case()
		room.position = LobbyRooms.PLACES[index]
		add_child(room)
		_rooms.append(room)
		Look.add_lighting(room, LobbyRooms.MOODS[index])
		var world: WorldEnvironment = room.find_children("*", "WorldEnvironment", true, false)[0]
		_airs.append(world.environment)
		if index == 0:
			_world = world
		else:
			world.free()
		LobbyRooms.build(index as LobbyRooms.Room, room)
		Look.set_home(room, LobbyRooms.PLACES[index])
	_camera = Look.add_camera(self, HALL_VIEW[0], HALL_VIEW[1])
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for pad: Pad in PADS:
		var plan: Array = PADS[pad]
		var picture: Texture2D = GamePicker.picture_of(BOARD_PATHS[BOARD_OF[pad]]) if BOARD_OF.has(pad) else null
		var made: LobbyPad = LobbyPad.make(plan[1] as Vector3, plan[2] as float, plan[3] as Color, picture)
		_rooms[plan[0] as int].add_child(made)
		_pads[pad] = made
	for text: Array in [[Pad.BOARD, "EXPERIMENTAL\nBOARD"], [Pad.TREK, "THE GREAT\nBEDROOM"], [Pad.MIX, "SHUFFLE\nALL"], [Pad.LOOK, "YOUR\nLOOK"], [Pad.STATS, "MY\nBADGES"], [Pad.ADD_CPU, "ADD\nA CPU"], [Pad.DROP_CPU, "ONE CPU\nLESS"],
			[Pad.SETUP, "MORE\nSETTINGS"], [Pad.CALL_BOARD, "CALL\nEVERYBODY"], [Pad.CALL_GAMES, "CALL\nEVERYBODY"]]:
		_pads[text[0] as Pad].say(text[1] as String)
	show_offer(PackedInt32Array([Options.chosen_games().size(), Options.cpu_level]))


## Every screen for itself, from where the aliens stand: the cap goes down, the rim lights up.
func _press_pads(delta: float) -> void:
	for pad: Pad in _pads:
		if PADS[pad][0] != _shown:
			continue
		var count: int = 0
		for alien: Alien in get_aliens():
			count += int(not alien.is_ghost() and _pads[pad].has_on_it(alien))
		_pads[pad].press(count, TOGETHER.has(pad) and _count_on_pad(pad) >= _people().size(), delta)


func _build_hud() -> void:
	var dark := CanvasLayer.new()
	dark.layer = 30
	_curtain = ColorRect.new()
	_curtain.color = Color(0.09, 0.07, 0.18)
	_curtain.modulate.a = 0.0
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.add_child(_curtain)
	add_child(dark)
	var layer := CanvasLayer.new()
	_status = UiKit.label("", 19, Color.WHITE)
	_status.add_theme_constant_override("outline_size", 7)
	_status.add_theme_color_override("font_outline_color", Brand.OUTLINE)
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", ControlsBar.chip())
	chip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	chip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	chip.add_child(_status)
	layer.add_child(chip)
	_build_people(layer)
	var bar := ControlsBar.new()
	layer.add_child(bar)
	bar.show_moves([["move", "Move"], ["jump", "Jump"], ["shove", "Shove"], ["lunge", "Dive"], ["block", "Block"], ["grab", "Grab"], ["pause", "Menu"]])
	var pause := PauseMenu.new()
	pause.settings_changed.connect(func() -> void:
		bar.refresh()
		if Net.mode != Net.Mode.CLIENT:
			_tell_offer())
	pause.more_choices = _menu_choices
	if Net.mode == Net.Mode.HOST:
		_build_invite(layer)
	add_child(pause)
	add_child(layer)
	if Net.mode != Net.Mode.LOCAL and Options.nick.is_empty():
		add_child(NameBox.ask())


## Top left: who is here, how many points they have, and in which room they are.
func _build_people(layer: CanvasLayer) -> void:
	_people_list = VBoxContainer.new()
	_people_list.add_theme_constant_override("separation", 4)
	_people_list.position = Vector2(14.0, 12.0)
	_people_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_people_list)
	var clock := Timer.new()
	clock.wait_time = 0.25
	clock.autostart = true
	clock.timeout.connect(_refresh_people)
	layer.add_child(clock)
	_refresh_people.call_deferred()


func _refresh_people() -> void:
	var all: Array[Alien] = get_aliens()
	while _people_list.get_child_count() < all.size():
		_people_list.add_child(_person_row())
	while _people_list.get_child_count() > all.size():
		var last: Node = _people_list.get_child(-1)
		_people_list.remove_child(last)
		last.queue_free()
	for index: int in all.size():
		var alien: Alien = all[index]
		var seat: int = alien.player_index
		var row: HBoxContainer = _people_list.get_child(index).get_child(0)
		(row.get_child(0) as ColorRect).color = alien.body_color
		var room: LobbyRooms.Room = LobbyRooms.room_of(alien.global_position)
		(row.get_child(1) as Label).text = Session.seat_name(seat)
		(row.get_child(2) as Label).text = str(Session.points[seat])
		(row.get_child(3) as Label).text = LobbyRooms.NAMES[room]
		(row.get_child(3) as Label).add_theme_color_override("font_color", LobbyRooms.COLORS[room].lightened(0.25))


func _person_row() -> PanelContainer:
	var back := PanelContainer.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", ControlsBar.chip())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	back.add_child(row)
	var dot := ColorRect.new()
	dot.custom_minimum_size = Vector2(12.0, 12.0)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(dot)
	for wide: float in [116.0, 28.0, 90.0]:
		var words: Label = UiKit.label("", 16, Color.WHITE if wide > 100.0 else Brand.TITLE)
		words.custom_minimum_size.x = wide
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if wide < 40.0 else HORIZONTAL_ALIGNMENT_LEFT
		words.clip_text = wide > 100.0
		row.add_child(words)
	return back


## Esc or Options: the shortest way to every room, for whoever does not feel like walking.
func _menu_choices() -> Array:
	var rows: Array = []
	if Net.mode != Net.Mode.CLIENT:
		rows.append(["Lobby settings", open_settings])
		rows.append(["Choose games", open_picker])
		rows.append(["Everybody to the board games", call_everybody.bind(LobbyRooms.Room.BOARD)])
		rows.append(["Everybody to the minigames", call_everybody.bind(LobbyRooms.Room.GAMES)])
	if Net.mode == Net.Mode.HOST:
		rows.append(["Copy the invite", _copy_invite])
	return rows


func _copy_invite() -> void:
	if Net.door.state == FrontDoor.State.OPENING:
		return  # the address is not known yet
	DisplayServer.clipboard_set(Net.invite_text())
	_invite_note.text = "Copied! Paste it to your friend."
	Sfx.play("score", -6.0)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if _invite_note != null and key != null and key.pressed and not key.echo and key.keycode == KEY_C:
		_copy_invite()


## The card top right: address and password, big enough to read out over a call.
func _build_invite(layer: CanvasLayer) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ControlsBar.chip(9.0))
	_invite_card = panel
	panel.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			_copy_invite())
	Touch.changed.connect(_refresh_invite)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	panel.add_child(column)
	_invite_line(column, "INVITE YOUR FRIENDS", 14, Brand.TITLE)
	_invite_address = _invite_line(column, "", 20, Color.WHITE)
	if Net.room == null or not Net.password.is_empty():
		_invite_line(column, "Password   %s" % (Net.password if not Net.password.is_empty() else "(none)"), 20, Color.WHITE)
	_invite_reach = _invite_line(column, "", 13, Brand.SOFT)
	_invite_note = _invite_line(column, "", 13, Brand.TITLE)
	layer.add_child(panel)
	Net.door.changed.connect(_refresh_invite)
	_refresh_invite()


## The router answers a few seconds after the lobby opened, so the card can change.
func _refresh_invite() -> void:
	if Net.room != null:
		_invite_address.text = "Room code   %s" % Net.room.code
		_invite_reach.text = "Works from anywhere. The invite has a\nlink, so friends only have to click."
		_invite_note.text = "%s to copy the invite" % ("Tap here" if Touch.on else "Press C")
		return
	var addresses: PackedStringArray = Net.share_addresses()
	var best: String = addresses[0] if not addresses.is_empty() else ""
	_invite_note.text = "%s to copy the invite" % ("Tap here" if Touch.on else "Press C")
	if Net.door.state == FrontDoor.State.OPENING:
		_invite_address.text = "Address   one moment..."
		_invite_reach.text = "Asking your router to let friends in."
		_invite_note.text = ""
		return
	_invite_address.text = "Address   %s" % (best if not best.is_empty() else "no network found")
	if Net.door.state == FrontDoor.State.OPEN:
		_invite_reach.text = "Works from anywhere. Friends only need\nthe game. Share it with friends only."
	else:
		_invite_reach.text = "Works for friends on the same Wi-Fi."
	if Net.door.state == FrontDoor.State.FAILED:
		_invite_reach.text = "%s\nOnly friends on your Wi-Fi can join.\nFor friends elsewhere: switch UPnP on in\nyour router, or let another friend host." % Net.door.reason


func _invite_line(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
