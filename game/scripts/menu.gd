class_name Menu
extends Control
## The home screen. Single Player and Multiplayer both lead straight into the lobby; what you play, how you look and
## against how many CPUs is chosen there, by walking into its buildings. Friends type the code of a room here.
## Every page is a list of buttons that a controller, a keyboard and a mouse can all use.
## Shortcuts for testing: `-- --local`, `-- --host`, `-- --join=ADDRESS`, `-- --board`, `-- --mix`, `-- --page=options|address|games`.

const LOBBY_PATH: String = "res://scenes/lobby/lobby.tscn"
const LOGO: Texture2D = preload("res://assets/logo.webp")
const GOLD := Brand.TITLE
const START := Brand.GO
const FRIENDS := Brand.FRIENDS
const QUIET := Brand.CHOICE
## A host that has not answered by now is not going to.
const NO_ANSWER_SECONDS: float = 12.0

static var _invite_used: bool = false
static var _args_used: bool = false

@export_group("Showing off", "dance_")
## The aliens behind the menu show off one after the other. How long after one the next begins (seconds).
@export_range(0.2, 6.0, 0.1) var dance_stagger: float = 1.7
## How long one alien is at it, and how long all stand still before the first begins again.
@export_range(0.5, 8.0, 0.1) var dance_length: float = 2.6
@export_range(0.0, 10.0, 0.1) var dance_rest: float = 1.5
## How many hops in that time, and how high (metres).
@export_range(0, 6) var dance_hops: int = 2
@export_range(0.0, 0.6, 0.01) var dance_height: float = 0.15
## How far it turns left and right (degrees).
@export_range(0.0, 60.0, 1.0) var dance_turn: float = 14.0
## How gently it begins and ends (part of the time, each side).
@export_range(0.05, 0.5, 0.01) var dance_ease: float = 0.28

var _status: Label
var _tries: int = 0
var _address: LineEdit
var _password: LineEdit
var _join_password: LineEdit
var _code: LineEdit
var _holder: VBoxContainer
var _logo: TextureRect
var _parent_page: Callable = Callable()  # where Back goes; nothing on the home page
var _me: AlienRig
var _dancers: Array[AlienRig] = []
var _clock: float = 0.0


func _ready() -> void:
	Session.load_cmdline()
	Session.stop_mix()
	BoardMatch.stop()
	Session.wear_own_look()
	Lobby.walked_in = false
	Lobby.come_back_to = LobbyRooms.Room.HALL
	PlayerInput.register_all()
	_build_ui()
	Net.players_changed.connect(_on_players_changed)
	Net.join_failed.connect(_on_join_failed)
	Net.room_opened.connect(func() -> void: Net.change_scene(LOBBY_PATH))
	if not Net.last_message.is_empty():
		_status.text = Net.last_message
		Net.last_message = ""
	else:
		_handle_cmdline.call_deferred()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_backdrop()
	var side := MarginContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	side.add_theme_constant_override("margin_left", 52)
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.custom_minimum_size = Vector2(500.0, 0.0)
	column.add_theme_constant_override("separation", 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(column)
	_logo = TextureRect.new()
	_logo.texture = LOGO
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_logo)
	_holder = VBoxContainer.new()
	column.add_child(_holder)
	_status = UiKit.label("", 18, GOLD)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override("font_outline_color", Brand.OUTLINE)
	_status.add_theme_constant_override("outline_size", 6)
	column.add_child(_status)
	var stamp: Label = UiKit.label("Version " + Net.version(), 16, Brand.SOFT)
	stamp.add_theme_color_override("font_outline_color", Brand.OUTLINE)
	stamp.add_theme_constant_override("outline_size", 5)
	stamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
	stamp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stamp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(stamp)
	_show_page(_home_page)


## One page at a time. The home page has the big logo and no box round it.
func _show_page(build: Callable) -> void:
	var home: bool = build.get_method() == &"_home_page"
	_parent_page = Callable() if home else _home_page
	_logo.custom_minimum_size = Vector2(500.0, 246.0) if home else Vector2(300.0, 128.0)
	for child: Node in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	if home:
		_holder.add_child(page)
	else:
		var panel: PanelContainer = UiKit.panel()
		panel.add_child(page)
		_holder.add_child(panel)
	var first: Control = build.call(page)
	first.grab_focus.call_deferred()


## Circle, B or Esc: one page back.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _parent_page.is_valid():
		get_viewport().set_input_as_handled()
		_show_page(_parent_page)


func _back_button() -> Button:
	return UiKit.button("Back", func() -> void: _show_page(_parent_page), QUIET)


func _home_page(page: VBoxContainer) -> Control:
	var solo: Button = UiKit.choice("Single Player", "Into the lobby, against 1 to 7 computer players", _walk_in, START)
	page.add_child(solo)
	page.add_child(UiKit.choice("Multiplayer", "Opens a lobby, friends come in with a code" if _has_rooms() else "Opens a lobby, friends come in with your invite", _on_multiplayer, FRIENDS))
	_code = _field("Got a code? Type it here" if _has_rooms() else "Got an invite? Paste it here", "")
	UiKit.dress_field(_code)
	var enter: Callable = _on_join_room if _has_rooms() else _on_join_invite
	_code.text_submitted.connect(func(_text: String) -> void: enter.call())
	var join: Button = UiKit.button("Join", enter, FRIENDS)
	join.custom_minimum_size.x = 150.0
	page.add_child(_row([_code, join]))
	var small: Array[Control] = [UiKit.button("Options", func() -> void: _show_page(_options_page), QUIET)]
	if not OS.has_feature("web"):  # there you close the tab
		small.append(UiKit.button("By address", func() -> void: _show_page(_address_page), QUIET))
		small.append(UiKit.button("Quit", func() -> void: get_tree().quit(), QUIET))
	for made: Control in small:
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(_row(small))
	return solo


## Only from the command line (--page=games): the list of games without the lobby.
func _open_picker() -> void:
	var picker := GamePicker.new()
	picker.play_asked.connect(_play_games)
	picker.closed.connect(func() -> void: _show_page(_home_page))
	add_child(picker)


## One game, or several in a row.
func _play_games(paths: PackedStringArray) -> void:
	Session.reset_points()
	_go(paths[0] if paths.size() == 1 else Session.start_mix(paths))


## The lobby, alone with the CPUs.
func _walk_in() -> void:
	Session.reset_points()
	_go(LOBBY_PATH)


func _play_board(which: int) -> void:
	Session.reset_points()
	_go(Lobby.BOARD_PATHS[which])


func _go(path: String) -> void:
	Net.leave()
	Session.set_players(Options.people, Options.cpus)
	PlayerInput.register_all()
	Net.change_scene(path)


## Does this build know a server that opens rooms with a code?
func _has_rooms() -> bool:
	return not Net.room_server().is_empty()


## A room on our server; a build that knows no server asks for the address first.
func _on_multiplayer() -> void:
	if _has_rooms():
		_on_host_room()
	else:
		_open_lobby(_kept_password())


## The password of the lobby on this PC: the one chosen last time, or a new one.
func _kept_password() -> String:
	if Options.host_password.is_empty():
		Options.host_password = Net.random_password()
		Options.save()
	return Options.host_password


## Straight from PC to PC: works without any server, but the host's router has to help.
func _address_page(page: VBoxContainer) -> Control:
	page.add_child(_heading("Friends by address"))
	_password = _field("Lobby password (empty = none)", _kept_password())
	page.add_child(_row([_password, UiKit.button("New", func() -> void: _password.text = Net.random_password(), QUIET)]))
	var anywhere: Button = UiKit.button("", Callable(), QUIET)
	var say: Callable = func() -> void: anywhere.text = "Friends can join from anywhere: %s" % ("On" if Options.open_door else "Off")
	say.call()
	anywhere.tooltip_text = "Your router lets the game in while your lobby is open."
	anywhere.pressed.connect(func() -> void:
		Options.open_door = not Options.open_door
		Options.save()
		say.call())
	page.add_child(anywhere)
	var host: Button = UiKit.button("Open my lobby", _on_host_pressed, FRIENDS)
	page.add_child(host)
	page.add_child(HSeparator.new())
	_address = _field("Host's address, or paste the invite", Options.friend_address)
	_address.text_changed.connect(_on_address_typed)
	_address.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())
	_join_password = _field("Password", "")
	_join_password.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())
	page.add_child(_address)
	page.add_child(_row([_join_password, UiKit.button("Join", _on_join_pressed, FRIENDS)]))
	page.add_child(_back_button())
	return host


func _options_page(page: VBoxContainer) -> Control:
	page.add_child(_heading("Options"))
	var grid: GridContainer = UiKit.settings_row()
	grid.custom_minimum_size.x = 480.0
	page.add_child(grid)
	page.add_child(_back_button())
	return grid.get_child(0) as Control


func _heading(text: String) -> Label:
	return UiKit.label(text, 30, GOLD)


func _field(hint: String, text: String) -> LineEdit:
	var field := LineEdit.new()
	field.placeholder_text = hint
	field.text = text
	field.custom_minimum_size = Vector2(0.0, 44.0)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiKit.dress_field(field)
	return field


func _row(parts: Array[Control]) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for part: Control in parts:
		row.add_child(part)
	return row


## A pasted invite fills in both boxes.
func _on_address_typed(text: String) -> void:
	if text.to_lower().contains("password") or text.to_lower().contains("address"):
		var found: PackedStringArray = Net.read_invite(text)
		_address.text = found[0]
		if not found[1].is_empty():
			_join_password.text = found[1]


func _note(text: String) -> Label:
	var label: Label = UiKit.label(text, 16, Brand.SOFT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## The bedroom behind the menu: your own alien in front, all other kinds showing off behind it.
func _build_backdrop() -> void:
	var room := Node3D.new()
	add_child(room)
	Look.add_lighting(room)
	Look.add_camera(room, Vector3(-2.6, 3.0, 11.0), Vector3(-2.2, 1.5, 0.0))
	Look.add_mat(room, 7.0, Color("d8c39c"), Color("c9b089"))
	RoomKit.lobby(room, 7.0)
	_me = _add_dancer(room, Session.character_indices[0], Session.color_indices[0], Vector3(0.2, 0.0, 3.0))
	_me.set_hat(Session.hats[0])
	_me.set_glasses(Session.glasses[0])
	var spots: Array[Vector3] = [Vector3(-1.15, 0.0, 1.2), Vector3(1.85, 0.0, 1.5), Vector3(0.45, 0.0, -0.6), Vector3(3.3, 0.0, 0.2), Vector3(-1.5, 0.0, -2.0), Vector3(2.75, 0.0, -2.2), Vector3(4.75, 0.0, -1.3)]
	for step: int in range(1, AlienRig.KINDS.size()):
		_dancers.append(_add_dancer(room, posmod(Session.character_indices[0] + step, AlienRig.KINDS.size()), Session.color_indices[step], spots[step - 1]))
		_dancers[-1].set_hat(AlienHat.for_cpu(step) if _dancers[-1].kind < 4 else 0)  # the medieval four came with their own
		_dancers[-1].set_glasses(AlienGlasses.for_cpu(step))


func _add_dancer(room: Node3D, kind: int, color: int, at: Vector3) -> AlienRig:
	var rig := AlienRig.new()
	room.add_child(rig)
	rig.set_kind(kind)
	rig.set_color(Session.PALETTE[color])
	rig.position = at
	rig.rotation.y = 0.0  # face the camera, not the game's "forward"
	return rig


func _process(delta: float) -> void:
	_clock += delta
	_logo.visible = not _parent_page.is_valid() or _status.text.is_empty()  # room for what we have to say
	var all: Array[AlienRig] = [_me]
	all.append_array(_dancers)
	for index: int in all.size():
		_show_off(all[index], index, all.size())
		all[index].tick(delta, all[index].position, PI, Alien.State.NORMAL, true, false)


## One after the other, with a soft beginning and end: every number starts and stops at zero, so nothing jumps.
func _show_off(rig: AlienRig, index: int, crowd: int) -> void:
	var whole: float = dance_stagger * float(crowd) + maxf(dance_rest, dance_length - dance_stagger)
	var part: float = fposmod(_clock - 0.8 - dance_stagger * float(index), whole) / dance_length
	if _clock < 0.8 + dance_stagger * float(index) or part >= 1.0:
		rig.cheer = 0.0
		return
	rig.cheer = smoothstep(0.0, dance_ease, part) * smoothstep(1.0, 1.0 - dance_ease, part)
	rig.cheer_hop = rig.cheer * dance_height * (0.5 - 0.5 * cos(part * TAU * float(dance_hops)))
	rig.cheer_turn = rig.cheer * deg_to_rad(dance_turn) * sin(part * TAU)


func _handle_cmdline() -> void:
	if not _invite_used and not Net.invited_room().is_empty():
		_invite_used = true  # only once, or leaving the lobby would bring us right back
		_join_room(Net.invited_room())
		return
	if _args_used:
		return
	_args_used = true
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--password="):
			Net.password = arg.substr(11)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--players="):
			Options.set_players(Session.player_count, 0)
	if Session.bot_count > 0:  # `--bots=N` on the command line, for this run only
		Options.set_players(1, Session.bot_count)
	if OS.get_cmdline_user_args().has("--mix"):
		_play_games(Lobby.GAME_PATHS)
		return
	if OS.get_cmdline_user_args().has("--board") and not OS.get_cmdline_user_args().has("--host"):
		_play_board(1 if OS.get_cmdline_user_args().has("--big") else 0)
		return
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--page=address":
			_show_page(_address_page)
		elif arg == "--page=options":
			_show_page(_options_page)
		elif arg == "--page=games":
			_open_picker()
		elif arg == "--local":
			_on_local_pressed()
		elif arg == "--host":
			_open_lobby(Net.password, false)  # a test never opens the router
		elif arg.begins_with("--join="):
			_join(arg.substr(7), Net.password)


## Only from the command line: the lobby with computer players, for testing it.
func _on_local_pressed() -> void:
	_walk_in()


## The button on the page "By address": with the password typed there, which is kept for next time.
func _on_host_pressed() -> void:
	Options.host_password = _password.text
	Options.save()
	_open_lobby(_password.text)


## A lobby on this PC. With `door` the router is asked to let friends in, never without a password.
func _open_lobby(secret: String, door: bool = true) -> void:
	Session.reset_points()
	Session.bot_count = 0
	Net.password = secret
	var error: Error = Net.host_game()
	if error != OK:
		_status.text = "Could not host (error %d). Is another copy already hosting?" % error
		return
	if door and Options.open_door and not Net.clean_password(secret).is_empty():
		Net.door.open(Net.port)
	Net.change_scene(LOBBY_PATH)


func _on_host_room() -> void:
	Session.reset_points()
	Session.bot_count = 0
	Net.password = ""  # the code is the secret
	if Net.host_room() != OK:
		_status.text = "Could not open a room."
		return
	_status.text = "Opening a room ..."
	_wait_for_answer()


func _on_join_room() -> void:
	var code: String = Net.read_code(_code.text)
	if code.is_empty():
		_status.text = "A room code has four letters."
		return
	_join_room(code)


## The whole message of a friend, pasted: address and password in one.
func _on_join_invite() -> void:
	var found: PackedStringArray = Net.read_invite(_code.text)
	if found[0].is_empty():
		_status.text = "Copy your friend's whole invite and paste it here."
		return
	_join(found[0], found[1])


func _join_room(code: String) -> void:
	Net.password = ""
	if Net.join_room(code) != OK:
		_status.text = "Could not start joining."
		return
	_status.text = "Joining room %s ..." % code
	_wait_for_answer()


func _on_join_pressed() -> void:
	if _address != null:
		if _address.text.strip_edges().is_empty():
			_status.text = "Type the host's address first."
			return
		_join(_address.text.strip_edges(), _join_password.text)


func _join(address: String, secret: String) -> void:
	Net.password = secret
	var error: Error = Net.join_game(address)
	if error != OK:
		_status.text = "Could not start joining (error %d)." % error
		return
	if is_instance_valid(_address):
		Options.friend_address = address
		Options.save()
	_status.text = "Connecting to %s ..." % address
	_wait_for_answer()


func _wait_for_answer() -> void:
	_tries += 1
	var this_try: int = _tries
	# Without this a friend stares at "Connecting" for half a minute and learns nothing.
	await get_tree().create_timer(NO_ANSWER_SECONDS).timeout
	if this_try == _tries:
		Net.give_up()


func _on_players_changed() -> void:
	if is_inside_tree() and Net.mode == Net.Mode.CLIENT and Net.players.has(multiplayer.get_unique_id()):
		Net.change_scene(LOBBY_PATH)


func _on_join_failed() -> void:
	_status.text = Net.last_message
