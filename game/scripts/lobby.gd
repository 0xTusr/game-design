class_name Lobby
extends Node3D
## The lobby: a big bedroom floor with five buildings you walk into. Behind each door is a room of its own:
## BOARD GAMES, MINIGAMES (SHUFFLE ALL, or choose your own), WARDROBE (alien, colour, hat, glasses, name), SETTINGS (CPUs, players) and TROPHIES.
## The rooms themselves are built in LobbyRooms, what you can choose there stands on LobbyStands, the menus at the side are LobbyPanels.
## In the ring of a stand the jump button chooses it. A click or a tap works from anywhere: on a stand, a building or the mat back.
## When EVERYBODY stands in the ring of the same game for a few seconds, it starts. Nobody waits for a computer player.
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
## The boards. Not in GAME_PATHS: a board game is chosen by itself, and plays minigames in between.
const BOARD_PATHS: PackedStringArray = ["res://scenes/board/big_little_house.tscn", "res://scenes/board/great_bedroom.tscn"]
const BOARD_NAMES: PackedStringArray = ["EXPERIMENTAL BOARD", "THE GREAT BEDROOM"]

## What can be chosen in the rooms.
enum Pad { BOARD, MIX, CHOOSE, LOOK, ADD_CPU, DROP_CPU, LEVEL, SETUP, CALL_BOARD, CALL_GAMES, TREK, STATS }
## These start something when everybody stands in their ring. The others need one player who presses the button.
const TOGETHER: Array[Pad] = [Pad.BOARD, Pad.TREK, Pad.MIX]
## Everybody may use these, also a friend; the rest belongs to the host.
const FOR_ALL: Array[Pad] = [Pad.LOOK, Pad.STATS]
## Which board a stand starts.
const BOARD_OF: Dictionary[Pad, int] = {Pad.BOARD: 0, Pad.TREK: 1}
## Room, middle of the ring, its radius, colour, symbol, name, toy, size, how far behind the ring the stand is.
const PADS: Dictionary[Pad, Array] = {
	Pad.TREK: [LobbyRooms.Room.BOARD, Vector3(0.0, 0.0, -0.9), 2.7, Brand.GO, "board", "THE GREAT BEDROOM", "board", 1.0, 3.9],
	Pad.BOARD: [LobbyRooms.Room.BOARD, Vector3(-6.6, 0.0, -1.7), 1.15, Brand.PICKED, "test", "TEST BOARD", "experiment", 0.42, 2.0],  # the experiment: hardly more than a symbol
	Pad.MIX: [LobbyRooms.Room.GAMES, Vector3(-3.3, 0.0, -0.9), 2.6, Brand.GO, "shuffle", "SHUFFLE ALL", "shuffle", 1.0, 3.9],
	Pad.CHOOSE: [LobbyRooms.Room.GAMES, Vector3(3.1, 0.0, -1.7), 1.7, Brand.FRIENDS, "cards", "CHOOSE GAMES", "games", 0.86, 3.0],
	Pad.LOOK: [LobbyRooms.Room.LOOKS, Vector3(0.0, 0.0, -0.7), 1.9, Brand.PINK, "look", "YOUR LOOK", "look", 1.0, 2.7],
	Pad.STATS: [LobbyRooms.Room.STATS, Vector3(0.0, 0.0, -0.7), 1.9, Brand.PINK, "trophy", "MY BADGES", "stats", 0.8, 2.7],
	Pad.ADD_CPU: [LobbyRooms.Room.SETUP, Vector3(-6.3, 0.0, -1.2), 1.4, Brand.YES, "plus", "ADD CPU", "more", 0.8, 2.4],
	Pad.DROP_CPU: [LobbyRooms.Room.SETUP, Vector3(-2.1, 0.0, -1.2), 1.4, Brand.LEAVE, "minus", "REMOVE CPU", "less", 0.8, 2.4],
	Pad.LEVEL: [LobbyRooms.Room.SETUP, Vector3(2.1, 0.0, -1.2), 1.4, Brand.GO, "level", "CPU LEVEL", "level", 0.8, 2.4],
	Pad.SETUP: [LobbyRooms.Room.SETUP, Vector3(6.3, 0.0, -1.2), 1.4, Brand.PICKED, "gear", "MORE", "gear", 0.8, 2.4],
	Pad.CALL_BOARD: [LobbyRooms.Room.BOARD, Vector3(6.6, 0.0, -1.7), 1.15, Brand.FRIENDS, "call", "CALL ALL", "call", 0.62, 2.0],
	Pad.CALL_GAMES: [LobbyRooms.Room.GAMES, Vector3(7.1, 0.0, -1.7), 1.15, Brand.FRIENDS, "call", "CALL ALL", "call", 0.62, 2.0],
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
## How long everybody has to stand in a ring before it starts.
@export_range(1.0, 8.0, 0.5) var countdown_seconds: float = 3.0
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

var _pads: Dictionary[Pad, LobbyStand] = {}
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
var _near: int = -1  # the stand whose ring my own alien stands in
var _walk := WalkTo.new()
var _prompt: PanelContainer
var _prompt_says: Array = []
var _bar: ControlsBar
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
	Touch.tapped.connect(_click)


func get_aliens() -> Array[Alien]:
	return net_world.alien_list()


func is_counting_down() -> bool:
	return _countdown_left >= 0.0


func _process(delta: float) -> void:
	_age += delta
	_show_new_hats()
	_press_pads(delta)
	_follow_me(delta)
	_check_buttons()
	_walk_on(delta)


func _physics_process(delta: float) -> void:
	if _starting or Net.mode == Net.Mode.CLIENT:
		return
	_walk_through_doors()
	if _picker != null:
		return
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
	return "%d of %d here for %s. It starts when everybody is in the ring" % [on_pad, total, _name_of(pad)]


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
	_pads[Pad.CHOOSE].say("%d of %d are on" % [offer[0], GAME_PATHS.size()])
	_pads[Pad.LEVEL].say(Options.CPU_NAMES[clampi(offer[1], 0, Options.CPU_NAMES.size() - 1)])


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
			Sfx.play("portal", -5.0)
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
			return "Everybody into the gold ring and the board game starts"
		LobbyRooms.Room.GAMES:
			return "Everybody into the gold ring: all games, in a new order"
		LobbyRooms.Room.LOOKS:
			return "Alien, colour, hat, glasses and name"
		LobbyRooms.Room.STATS:
			return "Your level, your badges and your numbers"
		LobbyRooms.Room.SETUP:
			return "Computer players and the rules of the evening" if Net.mode != Net.Mode.CLIENT else "Only the host can change these"
	return "Walk into a building to choose what you play"


func _show_room(room: LobbyRooms.Room) -> void:
	_shown = room
	for index: int in _rooms.size():
		_rooms[index].visible = index == room
	_world.environment = _airs[room]
	Look.breathe(_airs[room], get_viewport())


# ---- choosing ----------------------------------------------------------------------------

## May this screen use that stand? The games and the CPUs belong to the host.
func may_use(pad: Pad) -> bool:
	return FOR_ALL.has(pad) or not TOGETHER.has(pad) and Net.mode != Net.Mode.CLIENT


## In the ring of a stand the jump button (Space, X or A, the big button under your thumb) chooses it.
func _check_buttons() -> void:
	var me: Alien = _mine()
	_near = -1
	if me != null and not Session.is_bot(me.player_index) and not me.is_ghost():
		_near = _stand_of(me)
	var usable: bool = _near >= 0 and may_use(_near as Pad) and _panel == null and _picker == null and not _starting
	_show_prompt(usable)
	if _picker != null or _panel != null or _starting or not PlayerInput.can_press():
		return
	for alien: Alien in get_aliens():
		var seat: int = alien.player_index
		if Session.is_bot(seat) or alien.is_ghost() or Net.mode != Net.Mode.LOCAL and seat != Net.local_seat():
			continue
		var on: int = _stand_of(alien)
		if on >= 0 and Input.is_action_just_pressed(PlayerInput.action_name(alien.input_player, "jump")):
			choose(on as Pad)
			return


func _stand_of(alien: Alien) -> int:
	for pad: Pad in _pads:
		if _pads[pad].has_on_it(alien):
			return pad
	return -1


## Do what this stand is for. The ones for everybody only start when everybody is there.
func choose(pad: Pad) -> void:
	if _panel != null or _picker != null or _starting or not may_use(pad):
		return
	_pads[pad].cheer()
	if _mine() != null:
		_mine().rumble(0.25, 0.0, 0.08)
	match pad:
		Pad.CHOOSE:
			open_picker()
		Pad.SETUP:
			open_settings()
		Pad.LOOK:
			open_wardrobe()
		Pad.STATS:
			open_stats()
		Pad.ADD_CPU, Pad.DROP_CPU:
			Sfx.play("score" if change_cpus(1 if pad == Pad.ADD_CPU else -1) else "bump", -6.0)
		Pad.LEVEL:
			Options.cpu_level = posmod(Options.cpu_level + 1, Options.CPU_NAMES.size())
			Options.save()
			_tell_offer()
			Sfx.play("select", -4.0)
		Pad.CALL_BOARD, Pad.CALL_GAMES:
			call_everybody(PADS[pad][0] as LobbyRooms.Room)
			Sfx.play("score", -4.0)


## What the button does, right under the sign you stand at: the same symbol as on the key, the controller or under your thumb.
func _show_prompt(on: bool) -> void:
	_prompt.visible = on
	_bar.show_moves([["move", "Move"], ["jump", "Choose" if on else "Jump"], ["shove", "Shove"], ["lunge", "Dive"], ["block", "Block"], ["grab", "Grab"], ["pause", "Menu"]])
	if not on:
		return
	var says: Array = [_near, Touch.on, _bar.uses_pad(), Options.ps5_buttons]
	if says != _prompt_says:
		_prompt_says = says
		for child: Node in _prompt.get_children():
			_prompt.remove_child(child)
			child.queue_free()
		var word: String = {Pad.ADD_CPU: "One more", Pad.DROP_CPU: "One less", Pad.LEVEL: "Next", Pad.CALL_BOARD: "Come here!", Pad.CALL_GAMES: "Come here!"}.get(_near, "Open")
		_prompt.add_child(_bar.hint("jump", word))
		_prompt.reset_size()
	var at: Vector2 = _camera.unproject_position(_pads[_near as Pad].global_position + Vector3(0.0, 0.1, _pads[_near as Pad].radius + 0.35))
	_prompt.position = (at - _prompt.size * Vector2(0.5, 0.0)).round()


# ---- click and tap -------------------------------------------------------------------------

## A click or a tap on the picture itself: a stand, a building, or the mat that leads back.
func _click(at: Vector2) -> void:
	var me: Alien = _mine()
	if me == null or PlayerInput.is_typing() or _starting or me.is_ghost() or _dressing:
		return
	if _invite_card != null and _invite_card.visible and _invite_card.get_global_rect().has_point(at):
		return
	var home: Vector3 = LobbyRooms.PLACES[_shown]
	if _shown == LobbyRooms.Room.HALL:
		for room: LobbyRooms.Room in LobbyRooms.HOUSES:
			var door: Transform3D = LobbyRooms.house_transform(room)
			if _is_at(at, door * Vector3(0.0, 2.4, 0.8), 2.5):
				_walk.go([LobbyRooms.before_door(room), door.origin] as Array[Vector3])
				Fx.ring(self, LobbyRooms.before_door(room), LobbyRooms.COLORS[room], 1.0)
				return
		return
	if _is_at(at, home + LobbyRooms.EXIT_AT, 1.6):
		_walk.go([home + LobbyRooms.EXIT_AT] as Array[Vector3])
		return
	for pad: Pad in _pads:
		if PADS[pad][0] != _shown or not (_is_at(at, _pads[pad].middle(), _pads[pad].reach()) or _is_at(at, spot(pad), _pads[pad].radius * 0.8)):
			continue
		if TOGETHER.has(pad):
			var seat: float = float(me.player_index)
			_walk.go([spot(pad) + Vector3(sin(seat * 0.785), 0.0, cos(seat * 0.785)) * (_pads[pad].radius * 0.45)] as Array[Vector3])
			Fx.ring(self, spot(pad), PADS[pad][3] as Color, 1.4)
		else:
			choose(pad)
		return


func _is_at(at: Vector2, place: Vector3, wide: float) -> bool:
	if _camera.is_position_behind(place):
		return false
	var middle: Vector2 = _camera.unproject_position(place)
	return at.distance_to(middle) < middle.distance_to(_camera.unproject_position(place + _camera.global_basis.x * wide))


func _walk_on(delta: float) -> void:
	var me: Alien = _mine()
	if not _walk.is_going():
		return
	if me == null or PlayerInput.is_typing() or _starting or Touch.is_steering():
		_walk.stop()
	else:
		_walk.step(me.global_position, delta)


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and not (click.device == InputEvent.DEVICE_ID_EMULATION and Touch.takes(click.position)):
		_click(click.position)
	elif _walk.is_going() and WalkTo.is_steering(event):
		_walk.stop()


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

## They come along to the room where the people are, stand in the ring where most people stand, and else stroll about.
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
		var button: LobbyStand = _pads[pad]
		if get_aliens().any(func(other: Alien) -> bool: return not Session.is_bot(other.player_index) and button.has_on_it(other)):
			# Round the edge of the ring, the people's place is in the middle; not behind it, where the stand is.
			var angle: float = PI * (0.05 + 0.9 * float(seat) / float(PlayerInput.MAX_PLAYERS - 1))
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
		var made: LobbyStand = LobbyStand.make(plan[1] as Vector3, plan[2] as float, plan[3] as Color, plan[4] as String, plan[5] as String, plan[6] as String, plan[7] as float, plan[8] as float)
		_rooms[plan[0] as int].add_child(made)
		_pads[pad] = made
	for text: Array in [[Pad.BOARD, "an experiment"], [Pad.LOOK, "dress up"], [Pad.STATS, "what you won"], [Pad.SETUP, "rounds, speed"], [Pad.CALL_BOARD, "come here"], [Pad.CALL_GAMES, "come here"]]:
		_pads[text[0] as Pad].say(text[1] as String)
	show_offer(PackedInt32Array([Options.chosen_games().size(), Options.cpu_level]))


## Every screen for itself, from where the aliens stand: the ring lights up, the sign grows, and it says how many are here.
func _press_pads(delta: float) -> void:
	for pad: Pad in _pads:
		if PADS[pad][0] != _shown:
			continue
		var count: int = 0
		for alien: Alien in get_aliens():
			count += int(not alien.is_ghost() and _pads[pad].has_on_it(alien))
		var part: float = 0.0
		if TOGETHER.has(pad):
			var here: int = _count_on_pad(pad)
			part = float(here) / float(maxi(_people().size(), 1))
			if pad != Pad.BOARD:
				_pads[pad].say("%d of %d in the ring" % [here, _people().size()] if here > 0 else "2 to 8 players" if pad == Pad.TREK else "%d games in a row" % all_games.size())
		_pads[pad].press(count, part, delta)
	if _shown == LobbyRooms.Room.SETUP:
		for pad: Pad in [Pad.ADD_CPU, Pad.DROP_CPU] as Array[Pad]:
			_pads[pad].say("%d now" % _cpu_count())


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
	_bar = ControlsBar.new()
	layer.add_child(_bar)
	_prompt = PanelContainer.new()
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_prompt.visible = false
	layer.add_child(_prompt)
	var pause := PauseMenu.new()
	pause.settings_changed.connect(func() -> void:
		_bar.refresh()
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
	Phone.keep_clear(_people_list)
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
	var scored: bool = all.any(func(alien: Alien) -> bool: return Session.points[alien.player_index] != 0)
	var apart: bool = all.any(func(alien: Alien) -> bool: return LobbyRooms.room_of(alien.global_position) != LobbyRooms.room_of(all[0].global_position))
	for index: int in all.size():
		var alien: Alien = all[index]
		var seat: int = alien.player_index
		var row: HBoxContainer = _people_list.get_child(index).get_child(0)
		(row.get_child(0) as Label).text = Marks.of_seat(seat)
		(row.get_child(0) as Label).add_theme_color_override("font_color", alien.body_color)
		var room: LobbyRooms.Room = LobbyRooms.room_of(alien.global_position)
		(row.get_child(1) as Label).text = Session.seat_name(seat)
		(row.get_child(2) as Label).text = str(Session.points[seat])
		(row.get_child(3) as Label).text = LobbyRooms.NAMES[room]
		(row.get_child(2) as Label).visible = scored  # eight zeros, or eight times the same room, say nothing
		(row.get_child(3) as Label).visible = apart
		(row.get_child(3) as Label).add_theme_color_override("font_color", LobbyRooms.COLORS[room].lightened(0.25))


func _person_row() -> PanelContainer:
	var back := PanelContainer.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", ControlsBar.chip())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	back.add_child(row)
	var dot: Label = Marks.label("", 16, Color.WHITE)
	dot.custom_minimum_size.x = 14.0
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
	Phone.keep_clear(panel)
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
