class_name Lobby
extends Node3D
## The lobby: a walled toy-room where aliens run around and shove each other.
## Where friends meet online. The host opened it for minigames or for a board game, and can change that with one pad.
## Minigames: three games to stand on, a gold pad that plays all chosen games in a row (a party mix), one that
## deals three others and one that opens the list. Board game: one large pad.
## Online the host has one more pad, for computer players in the empty seats.
## When EVERYONE stands on the same game, mix or board pad for a few seconds, it starts. Nobody waits for a computer player.
## Online, the host decides when the countdown ends; clients just see the host's text.

signal start_requested(scene_path: String)

const GAME_NAMES: PackedStringArray = ["SLICK RINK BRAWL", "BATTERY THIEVES", "TRACE RACE", "SOCK BOP", "LAVA CARPET", "SHELF SCRAMBLE", "SLIPPER DERBY",
	"LASER HOP", "BEDROOM DASH", "BISCUIT TOWER", "SNACK STACK", "CARD FLIP", "HOT CORE", "TOY TRAFFIC", "BRICK BREACH", "TUMBLE ROOM", "CLONE AUDIT",
	"ONE PUTT", "BIG CATCH", "LIGHTS OUT", "BATHTIME CROSSING", "MEMORY MAZE"]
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
]
const GAME_COLORS: Array[Color] = [
	Color(0.45, 0.78, 0.98), Color(1.0, 0.55, 0.35), Color(0.4, 0.85, 0.5), Color(0.78, 0.6, 0.98),
	Color(1.0, 0.42, 0.36), Color(0.93, 0.68, 0.45), Color(0.4, 0.82, 0.8),
	Color("ff8fb0"), Color("9fd36a"), Color("e0ac6e"), Color("f7c65a"), Color("86a8f0"),
	Color("ff9a4a"), Color("9aa6c8"), Color("e48ad0"), Color("7fd0b0"), Color("c4c8d8"),
	Color("8ecb86"), Color("5cc0e0"), Color("8a86d8"), Color("7fe0e8"), Color("d890f0"),
	Color(0.93, 0.68, 0.2),
]
## The boards. Not in GAME_PATHS: a board game is chosen by itself, and plays minigames in between.
const BOARD_PATHS: PackedStringArray = ["res://scenes/board/big_little_house.tscn"]
const BOARD_NAMES: PackedStringArray = ["BIG LITTLE HOUSE"]
## The pads: 0 to 2 are games, then these.
const GAME_PADS: int = 3
const MIX_PAD: int = 3
const SHUFFLE_PAD: int = 4
const CHOOSE_PAD: int = 5
const BOARD_PAD: int = 6
const SWAP_PAD: int = 7
const CPU_PAD: int = 8
## Stand on it for another hat. Everybody for themselves, also online.
const HAT_PAD: int = 9
const HAT_SECONDS: float = 0.8
const PAD_SPOTS: Array[Vector3] = [
	Vector3(-4.55, 0.0, -4.5), Vector3(0.0, 0.0, -4.5), Vector3(4.55, 0.0, -4.5),
	Vector3(0.0, 0.0, -0.1), Vector3(-4.75, 0.0, -0.4), Vector3(4.75, 0.0, -0.4),
	Vector3(0.0, 0.0, -1.7), Vector3(5.7, 0.0, 2.35), Vector3(-5.7, 0.0, 2.35), Vector3(-5.7, 0.0, 4.9),
]
const PAD_RADIUS: Array[float] = [2.0, 2.0, 2.0, 2.0, 1.35, 1.35, 3.1, 1.05, 1.05, 1.05]
## Standing on the shuffle or choose pad this long is enough, and one player will do.
const ONE_PLAYER_SECONDS: float = 0.8
const SPAWNS: Array[Vector3] = [
	Vector3(-1.4, 0.1, 3.6), Vector3(1.4, 0.1, 3.6), Vector3(-4.2, 0.1, 3.6), Vector3(4.2, 0.1, 3.6),
	Vector3(-1.4, 0.1, 5.5), Vector3(1.4, 0.1, 5.5), Vector3(-4.2, 0.1, 5.5), Vector3(4.2, 0.1, 5.5),
]
const COUNTDOWN_SECONDS: float = 3.0
const ROOM_HALF: float = 7.0

## Tests switch this off so the scene is not swapped out from under them.
@export var auto_change_scene: bool = true

var net_world: NetWorld
## Is this lobby for a board game? The host decides, and keeps it for the next lobby.
static var board_mode: bool = false
## Which games the three pads offer (indices into GAME_PATHS), how many games the mix has, and 1 for a board game.
var offer: PackedInt32Array = []

## The last ones shown, so a shuffle or the way back from a game brings others.
static var _seen_offer: PackedInt32Array = []

var _picker: GamePicker
var _pad_names: Array[Label3D] = []
var _pad_pictures: Array[MeshInstance3D] = []
var _pad_paints: Array[StandardMaterial3D] = []
var _solo_clock: float = 0.0
var _solo_done: bool = false  # step off the pad first, then it works again
var _pads: Array[Area3D] = []
var _countdown_left: float = -1.0
var _countdown_pad: int = -1
var _starting: bool = false
var _changed_look: bool = false
var _seen_hats: Dictionary[int, int] = {}
var _hat_asked: int = -1  # chosen in the menu; the host's answer takes a moment
var _hat_clocks: Dictionary[int, float] = {}  # seat -> seconds on the hat pad
var _status: Label
var _invite_note: Label
var _invite_address: Label
var _invite_reach: Label


func _ready() -> void:
	Session.load_cmdline()
	PlayerInput.register_all()
	Net.joinable = Net.mode == Net.Mode.HOST
	BoardMatch.stop()
	Look.add_lighting(self)
	Look.add_camera(self)
	_build_room()
	net_world = NetWorld.new()
	net_world.name = "NetWorld"
	net_world.spawn_points = SPAWNS.duplicate()
	add_child(net_world)
	_build_hud()
	for alien: Alien in get_aliens():
		if alien.is_mine() and not Session.is_bot(alien.player_index):
			alien.show_ring()
	if Net.mode == Net.Mode.CLIENT:
		net_world.status_received.connect(func(text: String) -> void: _status.text = text)
		net_world.offer_received.connect(show_offer)
	else:
		deal_games()


func get_aliens() -> Array[Alien]:
	return net_world.alien_list()


func is_counting_down() -> bool:
	return _countdown_left >= 0.0


func _process(_delta: float) -> void:
	_show_new_hats()
	if _picker != null:
		return
	if Net.mode == Net.Mode.LOCAL:
		var aliens: Array[Alien] = get_aliens()
		for index: int in mini(aliens.size(), Session.human_count()):
			if Input.is_action_just_pressed(PlayerInput.action_name(index, "grab")):
				Session.cycle_color(index)
				aliens[index].set_body_color(Session.color_of(index))
			if Input.is_action_just_pressed(PlayerInput.action_name(index, "throw")):
				Session.cycle_character(index)
				aliens[index].set_character(Session.character_indices[index])
				aliens[index].rig.kick(5.0)
		return
	if Input.is_action_just_pressed(PlayerInput.action_name(0, "grab")):
		_changed_look = true
		Net.request_cycle_color()
	if Input.is_action_just_pressed(PlayerInput.action_name(0, "throw")):
		_changed_look = true
		Net.request_cycle_character()


func _physics_process(delta: float) -> void:
	if _starting or Net.mode == Net.Mode.CLIENT or _picker != null:
		return
	_check_solo_pads(delta)
	_check_hat_pad(delta)
	var total: int = _people().size()
	var best_pad: int = -1
	var best_count: int = 0
	for index: int in _start_pads():
		var count: int = _count_on_pad(index)
		if count > best_count:
			best_count = count
			best_pad = index
	if total > 0 and best_count == total and (not board_mode or get_aliens().size() > 1):
		if _countdown_pad != best_pad:
			_countdown_pad = best_pad
			_countdown_left = COUNTDOWN_SECONDS
		_countdown_left -= delta
		_set_status("%s starts in %d..." % [_pad_name(best_pad), ceili(maxf(_countdown_left, 0.0))])
		if _countdown_left <= 0.0:
			_begin_match(best_pad)
	else:
		_countdown_left = -1.0
		_countdown_pad = -1
		_set_status(_waiting_text(best_count, total))


## The pads that start something when everybody stands on them.
func _start_pads() -> Array[int]:
	if board_mode:
		return [BOARD_PAD]
	return [0, 1, 2, MIX_PAD]


## Who has to stand on the pad: everybody but the computer players (all of them when nobody else is here).
func _people() -> Array[Alien]:
	var all: Array[Alien] = get_aliens()
	var found: Array[Alien] = all.filter(func(alien: Alien) -> bool: return not Session.is_bot(alien.player_index))
	return found if not found.is_empty() else all


func _waiting_text(on_pad: int, total: int) -> String:
	if board_mode:
		return "A board game needs 2 to 8 players: invite a friend or add a CPU" if get_aliens().size() < 2 \
				else "Everybody stand on the board to start  (%d / %d)" % [on_pad, total]
	var text: String = "Everybody stand on the SAME pad to pick a game  (%d / %d)\n" % [on_pad, total]
	text += _points_text()
	return text


func _points_text() -> String:
	var parts: PackedStringArray = []
	for alien: Alien in net_world.alien_list():
		parts.append("%s: %d" % [Session.seat_name(alien.player_index, true), Session.points[alien.player_index]])
	var text: String = "Points   " + "    ".join(parts.slice(0, 4))
	return text if parts.size() <= 4 else text + "\n              " + "    ".join(parts.slice(4))


## Three games nobody has just seen, from the ones that are switched on.
func deal_games() -> void:
	var on: PackedStringArray = Options.chosen_games()
	var fresh: Array[int] = []
	var rest: Array[int] = []
	for index: int in GAME_PATHS.size():
		if not on.has(GAME_PATHS[index]) and on.size() >= GAME_PADS:
			continue
		(rest if _seen_offer.has(index) or offer.slice(0, GAME_PADS).has(index) else fresh).append(index)
	fresh.shuffle()
	rest.shuffle()
	fresh.append_array(rest)
	var dealt := PackedInt32Array(fresh.slice(0, GAME_PADS))
	_seen_offer = dealt.duplicate()
	dealt.append(on.size())
	dealt.append(int(board_mode))
	show_offer(dealt)
	net_world.offer = dealt


## Puts these games on the pads. Also what a client does with the host's message.
func show_offer(now: PackedInt32Array) -> void:
	if now.size() <= GAME_PADS or now == offer:
		return
	offer = now
	board_mode = now.size() > GAME_PADS + 1 and now[GAME_PADS + 1] == 1
	_show_pads()
	for pad: int in MIX_PAD + 1:
		_pad_names[pad].text = _pad_name(pad) if pad != MIX_PAD else "PARTY MIX\n%d games" % offer[MIX_PAD]
		if pad == MIX_PAD:
			continue
		_pad_paints[pad].albedo_color = GAME_COLORS[offer[pad]].darkened(0.06)
		_pad_paints[pad].emission = GAME_COLORS[offer[pad]].darkened(0.06)
		var picture: Texture2D = GamePicker.picture_of(GAME_PATHS[offer[pad]])
		_pad_pictures[pad].visible = picture != null
		(_pad_pictures[pad].material_override as StandardMaterial3D).albedo_texture = picture
		if not board_mode:
			Fx.ring(self, PAD_SPOTS[pad], GAME_COLORS[offer[pad]], PAD_RADIUS[pad] * 1.2, 0.4)


## Only the pads that belong to what we are here for.
func _show_pads() -> void:
	for pad: int in _pads.size():
		_pads[pad].visible = pad in [SWAP_PAD, HAT_PAD] or (pad == BOARD_PAD) == board_mode
	_pads[CPU_PAD].visible = Net.mode != Net.Mode.LOCAL
	_pad_names[SWAP_PAD].text = _pad_name(SWAP_PAD)


## Host: a board game instead of minigames, or the other way round.
func swap_mode() -> void:
	if _starting or Net.mode == Net.Mode.CLIENT:
		return
	board_mode = not board_mode
	_countdown_left = -1.0
	deal_games()
	Fx.ring(self, PAD_SPOTS[BOARD_PAD if board_mode else MIX_PAD], Color("ffd35a"), 3.6, 0.5)
	Sfx.play("whoosh", -2.0)


## Shuffle, choose, swap and add a CPU need one player, not everybody.
func _check_solo_pads(delta: float) -> void:
	var pad: int = -1
	for alien: Alien in get_aliens():
		if Session.is_bot(alien.player_index) or not alien.is_on_floor():
			continue
		if _is_on_pad(alien, SHUFFLE_PAD):
			pad = SHUFFLE_PAD
		# Online the list and what we play belong to the host.
		if Net.mode == Net.Mode.LOCAL or alien.player_index == Net.local_seat():
			for own: int in [CHOOSE_PAD, SWAP_PAD, CPU_PAD]:
				if _is_on_pad(alien, own):
					pad = own
	if pad < 0:
		_solo_clock = 0.0
		_solo_done = false
		return
	_solo_clock += delta
	if _solo_done or _solo_clock < ONE_PLAYER_SECONDS:
		return
	_solo_done = true
	if pad == SHUFFLE_PAD:
		deal_games()
		Sfx.play("whoosh", -2.0)
	elif pad == SWAP_PAD:
		swap_mode()
	elif pad == CPU_PAD:
		if Net.add_cpu():
			Fx.ring(self, PAD_SPOTS[CPU_PAD], Color("6fb4e8"), 1.6, 0.4)
			Sfx.play("score", -6.0)
			_solo_done = false  # stay on it and another one comes
			_solo_clock = 0.0
	else:
		open_picker()


func _check_hat_pad(delta: float) -> void:
	for alien: Alien in get_aliens():
		var seat: int = alien.player_index
		if Session.is_bot(seat) or not alien.is_on_floor() or not _is_on_pad(alien, HAT_PAD):
			_hat_clocks.erase(seat)
			continue
		_hat_clocks[seat] = (_hat_clocks.get(seat, 0.0) as float) + delta
		if _hat_clocks[seat] >= HAT_SECONDS:
			_hat_clocks[seat] = 0.0
			_give_hat(alien, AlienHat.next(alien.hat))


func _give_hat(alien: Alien, hat: int) -> void:
	if Net.mode != Net.Mode.LOCAL:
		Net.wear_hat(alien.peer_id, hat)
		return
	Session.hats[alien.player_index] = hat
	alien.set_hat(hat)
	if alien.player_index == 0:
		Options.hat = hat
		Options.save()


## Every screen: a new hat drops onto a head. Ours, on the pad: remember it.
func _show_new_hats() -> void:
	for alien: Alien in get_aliens():
		var seat: int = alien.player_index
		if _seen_hats.has(seat) and _seen_hats[seat] != alien.hat:
			alien.rig.drop_hat()
			if alien.is_mine():
				Sfx.play("select", -4.0)
				_changed_look = _changed_look or _is_on_pad(alien, HAT_PAD)
		_seen_hats[seat] = alien.hat


func _my_hat() -> int:
	for alien: Alien in get_aliens():
		if alien.player_index == Net.local_seat():
			return alien.hat
	return 0


## In the pause menu, for everybody: your own hat.
func _hat_choice() -> Stepper:
	return Stepper.make(func() -> String: return AlienHat.TITLES[_hat_asked if _hat_asked >= 0 else _my_hat()], func(way: int) -> void:
		_hat_asked = AlienHat.next(_hat_asked if _hat_asked >= 0 else _my_hat(), way)
		if Net.mode == Net.Mode.LOCAL:
			_give_hat(get_aliens()[0], _hat_asked)
		else:
			_changed_look = true
			Net.request_hat(_hat_asked))


func _is_on_pad(alien: Alien, pad: int) -> bool:
	return _pads[pad].visible and Vector2(alien.global_position.x - PAD_SPOTS[pad].x, alien.global_position.z - PAD_SPOTS[pad].z).length() < PAD_RADIUS[pad]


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
	_freeze_mine(true)
	add_child(_picker)


func _on_picker_closed() -> void:
	_picker = null
	_freeze_mine(false)
	_seen_offer = []
	deal_games()


## What you changed here (throw and grab buttons) is what you look like from now on.
func _exit_tree() -> void:
	if Net.mode != Net.Mode.LOCAL and _changed_look and Net.players.has(multiplayer.get_unique_id()):
		var mine: Array = Net.players[multiplayer.get_unique_id()]
		Options.color = mine[1]
		Options.alien = mine[2]
		Options.hat = mine[3]
		Options.save()


func _freeze_mine(still: bool) -> void:
	for alien: Alien in get_aliens():
		if alien.is_mine():
			alien.frozen = still


## Computer players walk to the pad where most people are standing, and wait there.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	bot.polite = true
	if _starting:
		return
	var best: int = -1
	var most: int = 0
	for index: int in _start_pads():
		var near: int = 0
		for other: Alien in get_aliens():
			var offset: Vector3 = other.global_position - _pads[index].global_position
			if not Session.is_bot(other.player_index) and Vector2(offset.x, offset.z).length() < PAD_RADIUS[index] + 0.4:
				near += 1
		if near > most:
			most = near
			best = index
	if best < 0:
		return
	# Round the edge of the pad, the people's place is in the middle.
	var angle: float = TAU * float(alien.player_index) / float(PlayerInput.MAX_PLAYERS)
	bot.steer_to(_pads[best].global_position + Vector3(cos(angle), 0.0, sin(angle)) * (PAD_RADIUS[best] - 0.6), 0.3)


func _set_status(text: String) -> void:
	_status.text = text
	net_world.status_text = text


func _count_on_pad(index: int) -> int:
	var count: int = 0
	var counted: Array[Alien] = _people()
	for body: Node3D in _pads[index].get_overlapping_bodies():
		var alien := body as Alien
		if alien != null and not alien.is_ghost() and counted.has(alien):
			count += 1
	return count


func _begin_match(pad: int) -> void:
	if pad == BOARD_PAD:
		Session.reset_points()
		_start(BOARD_PATHS[0], true)
	elif pad == MIX_PAD:
		_start(Session.start_mix(Options.chosen_games()), true)
	else:
		_start(GAME_PATHS[offer[pad]], false)


func _start(path: String, fresh_points: bool) -> void:
	_starting = true
	if not fresh_points or BOARD_PATHS.has(path):
		Session.stop_mix()
	if fresh_points:
		Net.share_points()
	start_requested.emit(path)
	if auto_change_scene:
		Net.change_scene_everywhere(path)


func _pad_name(index: int) -> String:
	if index < GAME_PADS:
		return GAME_NAMES[offer[index]] if offer.size() > index else ""
	return ["PARTY MIX", "SHUFFLE", "CHOOSE\nGAMES", BOARD_NAMES[0], "MINI\nGAMES" if board_mode else "BOARD\nGAME", "ADD\nA CPU", "HATS"][index - GAME_PADS]


func _build_room() -> void:
	Look.add_mat(self, ROOM_HALF, Color("d8c39c"), Color("c9b089"))
	RoomKit.fence(self, ROOM_HALF, "blocks", [Color("8d7bc0"), Color("d9896f"), Color("e3bd6c"), Color("7fb09a"), Color("7fa0c9")] as Array[Color])
	RoomKit.lobby(self, ROOM_HALF)
	for index: int in PAD_SPOTS.size():
		_build_pad(index)


func _build_pad(index: int) -> void:
	var radius: float = PAD_RADIUS[index]
	var area := Area3D.new()
	area.collision_mask = 2  # the aliens' layer
	area.position = PAD_SPOTS[index]
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = 1.0
	shape.shape = cylinder
	shape.position = Vector3(0.0, 0.5, 0.0)
	area.add_child(shape)
	var color: Color = [Color("efb040"), Color("8f7be0"), Color("58b98a"), Color("a884ec"), Color("f08a6a"), Color("6fb4e8"), Color("f2a7c3")][index - GAME_PADS] if index >= GAME_PADS else Color.WHITE
	var paint: StandardMaterial3D = Look.glow_material(color, 0.06)
	_pad_paints.append(paint)
	for layer: Array in [[radius, 0.06, Look.toy_material(Color("fff6e6"), 0.8)], [radius - 0.12, 0.075, paint]]:
		var disc := CylinderMesh.new()
		disc.top_radius = layer[0] as float
		disc.bottom_radius = disc.top_radius
		disc.height = layer[1] as float
		disc.radial_segments = 48
		var visual := MeshInstance3D.new()
		visual.mesh = disc
		visual.material_override = layer[2] as Material
		visual.position.y = disc.height / 2.0
		area.add_child(visual)
	if index < GAME_PADS or index == BOARD_PAD:
		var plane := PlaneMesh.new()
		plane.size = Vector2(2.7, 1.52) if index < GAME_PADS else Vector2(4.4, 2.48)
		var picture := MeshInstance3D.new()
		picture.mesh = plane
		var print_of := StandardMaterial3D.new()
		print_of.roughness = 0.9
		print_of.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		picture.material_override = print_of
		picture.position = Vector3(0.0, 0.085, -0.35)
		if index == BOARD_PAD:
			print_of.albedo_texture = GamePicker.picture_of(BOARD_PATHS[0])
		area.add_child(picture)
		_pad_pictures.append(picture)
	var label := Label3D.new()
	label.text = _pad_name(index)
	label.pixel_size = 0.0030 if index < GAME_PADS or index in [SWAP_PAD, CPU_PAD, HAT_PAD] else 0.0037
	label.font_size = 128
	label.outline_size = 0
	label.line_spacing = -20.0
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS  # solid letters: fog and glow do not wash them out
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.font = load("res://assets/fonts/fredoka_bold.tres")
	label.modulate = Color(0.15, 0.1, 0.3)
	label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	label.position = Vector3(0.0, 0.09, 0.85 if index < GAME_PADS else 1.45 if index == BOARD_PAD else 0.0)
	area.add_child(label)
	_pad_names.append(label)
	add_child(area)
	_pads.append(area)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	_status = Label.new()
	_status.position = Vector2(16.0, 12.0)
	_status.add_theme_font_size_override("font_size", 22)
	_status.add_theme_constant_override("outline_size", 5)
	_status.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.2))
	layer.add_child(_status)
	var bar := ControlsBar.new()
	layer.add_child(bar)
	bar.show_moves([["move", "Move"], ["shove", "Shove"], ["lunge", "Dive"], ["jump", "Jump"], ["block", "Block"], ["throw", "Change alien"], ["grab", "Change colour"], ["pause", "Menu"]])
	bar.show_everything = true
	var pause := PauseMenu.new()
	pause.settings_changed.connect(bar.refresh)
	pause.more_choices = _menu_choices
	if Net.mode == Net.Mode.HOST:
		_build_invite(layer)
	add_child(pause)
	add_child(layer)


func _menu_choices() -> Array:
	_hat_asked = -1
	var rows: Array = _host_choices() if Net.mode != Net.Mode.CLIENT else []
	rows.append(_hat_choice())
	return rows


## What only the host can do: hand out the invite and put someone out.
func _host_choices() -> Array:
	var rows: Array = [["Play minigames instead" if board_mode else "Play a board game instead", swap_mode]]
	if not board_mode:
		rows.append(["Choose games", open_picker])
	if Net.mode != Net.Mode.HOST:
		return rows
	rows.append(["Copy the invite", _copy_invite])
	if Net.people() < PlayerInput.MAX_PLAYERS:  # how many computer players sit in the empty seats
		rows.append(Stepper.make(func() -> String: return "CPU players: %d" % Net.cpu_seats().size(), func(way: int) -> void:
			if way > 0:
				Net.add_cpu()
			else:
				Net.remove_cpu()))
	for alien: Alien in get_aliens():
		var seat: int = alien.player_index
		if seat != Net.local_seat() and not Session.is_bot(seat):
			rows.append(["Remove %s" % Session.seat_name(seat), func() -> void: Net.remove_player(seat)])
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
	var panel: PanelContainer = UiKit.panel()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 14)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	panel.add_child(column)
	_invite_line(column, "INVITE YOUR FRIENDS", 20, Color("ffe08a"))
	_invite_address = _invite_line(column, "", 26, Color.WHITE)
	if Net.room == null or not Net.password.is_empty():
		_invite_line(column, "Password   %s" % (Net.password if not Net.password.is_empty() else "(none)"), 26, Color.WHITE)
	_invite_reach = _invite_line(column, "", 15, Color(1.0, 1.0, 1.0, 0.75))
	_invite_note = _invite_line(column, "", 15, Color("ffe08a"))
	layer.add_child(panel)
	Net.door.changed.connect(_refresh_invite)
	_refresh_invite()


## The router answers a few seconds after the lobby opened, so the card can change.
func _refresh_invite() -> void:
	if Net.room != null:
		_invite_address.text = "Room code   %s" % Net.room.code
		_invite_reach.text = "Works from anywhere. The invite has a\nlink, so friends only have to click."
		_invite_note.text = "Press C to copy the invite"
		return
	var addresses: PackedStringArray = Net.share_addresses()
	var best: String = addresses[0] if not addresses.is_empty() else ""
	_invite_note.text = "Press C to copy the invite"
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
