class_name Menu
extends Control
## The home screen. Two ways to play. Solo: a board game or minigames right away, or a walk through the lobby first.
## Online: open a room (the lobby has everything) or type a code.
## Every page is a list of buttons that a controller, a keyboard and a mouse can all use.
## Shortcuts for testing: `-- --local`, `-- --host`, `-- --join=ADDRESS`, `-- --board`, `-- --mix`, `-- --page=solo|online|games`.

const LOBBY_PATH: String = "res://scenes/lobby/lobby.tscn"
const LOGO: Texture2D = preload("res://assets/logo.webp")
const GOLD := Color("ffe08a")
const ORANGE := Color("d98a3a")
const GREEN := Color("3f9e6b")
const PURPLE := Color("8a5be0")
const PINK := Color("d1568a")
const QUIET := Color("4a3d86")
## A host that has not answered by now is not going to.
const NO_ANSWER_SECONDS: float = 12.0

## After a game alone you come back to the page you started it from: "" = home, "solo", "games" = the list.
static var come_back_to: String = ""
static var _invite_used: bool = false
static var _args_used: bool = false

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
	var back: String = come_back_to
	come_back_to = ""
	if not Net.last_message.is_empty():
		_status.text = Net.last_message
		Net.last_message = ""
	elif not back.is_empty():
		_show_page(_solo_page)
		if back == "games":
			_open_picker()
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
	_status.add_theme_color_override("font_outline_color", Color("2a1b4a"))
	_status.add_theme_constant_override("outline_size", 6)
	column.add_child(_status)
	_build_own_alien()
	var stamp: Label = UiKit.label("Version " + Net.version(), 16, Color(1.0, 1.0, 1.0, 0.8))
	stamp.add_theme_color_override("font_outline_color", Color("2a1b4a"))
	stamp.add_theme_constant_override("outline_size", 5)
	stamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)
	stamp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stamp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(stamp)
	_show_page(_home_page)


## Under your alien, on every page: your name, which one, its colour and its hat.
func _build_own_alien() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.anchor_left = 0.75
	row.anchor_right = 0.75
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -290.0
	row.offset_right = 290.0
	row.offset_top = -88.0
	row.offset_bottom = -44.0
	row.add_child(Stepper.make(func() -> String: return AlienRig.TITLES[Session.character_indices[0]], _change_alien))
	row.add_child(Stepper.make(func() -> String: return "Colour", _change_color))
	row.add_child(Stepper.make(func() -> String: return AlienHat.TITLES[Session.hats[0]], _change_hat))
	add_child(row)
	var name_box: NameBox = NameBox.make()
	name_box.anchor_left = 0.75
	name_box.anchor_right = 0.75
	name_box.anchor_top = 1.0
	name_box.anchor_bottom = 1.0
	name_box.offset_left = -150.0
	name_box.offset_right = 150.0
	name_box.offset_top = -140.0
	name_box.offset_bottom = -96.0
	add_child(name_box)


func _change_alien(way: int) -> void:
	Options.alien = posmod(Session.character_indices[0] + way, AlienRig.KINDS.size())
	_dress()


func _change_color(way: int) -> void:
	Options.color = posmod(Session.color_indices[0] + way, Session.PALETTE.size())
	_dress()


func _change_hat(way: int) -> void:
	Options.hat = AlienHat.next(Session.hats[0], way)
	_dress()


func _dress() -> void:
	Session.wear_own_look()
	_me.set_kind(Session.character_indices[0])
	_me.set_hat(Session.hats[0])
	_me.set_color(Session.PALETTE[Session.color_indices[0]])
	_me.kick(5.0)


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
	var solo: Button = UiKit.choice("Solo", "You against 1 to 7 computer players", func() -> void: _show_page(_solo_page), ORANGE)
	page.add_child(solo)
	page.add_child(UiKit.choice("Online", "With friends, 2 to 8 players", func() -> void: _show_page(_online()), GREEN))
	var small: Array[Control] = [UiKit.button("Settings", func() -> void: _show_page(_settings_page), QUIET)]
	if not OS.has_feature("web"):  # there you close the tab
		small.append(UiKit.button("Quit", func() -> void: get_tree().quit(), QUIET))
	for made: Control in small:
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(_row(small))
	return solo


## The short way, past the lobby.
func _two_cards(on_board: Callable, on_games: Callable) -> Array[Control]:
	return [
		UiKit.card("Board game", "Dice, rocket parts and minigames", GamePicker.picture_of(Lobby.BOARD_PATHS[0]), on_board, PURPLE),
		UiKit.card("Minigames", "All %d in a row, or pick your own" % Lobby.GAME_PATHS.size(), GamePicker.picture_of(Lobby.GAME_PATHS[1]), on_games, ORANGE),
	]


func _solo_page(page: VBoxContainer) -> Control:
	page.add_child(_heading("Solo"))
	var cards: Array[Control] = _two_cards(func() -> void: _show_page(_boards_page), _open_picker)
	page.add_child(_row(cards))
	page.add_child(_row([
		Stepper.make(func() -> String: return "%d CPU%s" % [Options.cpus, "" if Options.cpus == 1 else "s"], func(way: int) -> void:
			Options.set_players(1, wrapi(Options.cpus + way, 1, PlayerInput.MAX_PLAYERS))),
		Stepper.make(func() -> String: return Options.CPU_NAMES[Options.cpu_level], func(way: int) -> void:
			Options.cpu_level = posmod(Options.cpu_level + way, Options.CPU_NAMES.size())),
	]))
	page.add_child(_row([_back_button(), UiKit.button("Walk into the lobby", _walk_in, GREEN)]))
	return cards[0]


## Which board: the quick one or the big one.
func _boards_page(page: VBoxContainer) -> Control:
	_parent_page = _solo_page
	page.add_child(_heading("Board game"))
	var cards: Array[Control] = []
	for index: int in Lobby.BOARD_PATHS.size():
		cards.append(UiKit.card(Lobby.BOARD_NAMES[index].capitalize(), Lobby.BOARD_LINES[index], GamePicker.picture_of(Lobby.BOARD_PATHS[index]), _play_board.bind(index), [PURPLE, PINK][index] as Color))
	page.add_child(_row(cards))
	page.add_child(_row([
		Stepper.make(func() -> String: return "%d rounds" % Options.rounds, func(way: int) -> void:
			Options.rounds = Options.ROUNDS[posmod(Options.ROUNDS.find(Options.rounds) + way, Options.ROUNDS.size())]),
		Stepper.make(func() -> String: return "Big board: %s" % Options.BOARD_SPEED_NAMES[Options.board_speed].to_lower(), func(way: int) -> void:
			Options.board_speed = posmod(Options.board_speed + way, Options.BOARD_SPEEDS.size())),
	]))
	page.add_child(_back_button())
	return cards[0]


func _open_picker() -> void:
	var picker := GamePicker.new()
	picker.play_asked.connect(_play_games)
	picker.closed.connect(func() -> void: _show_page(_solo_page))
	add_child(picker)


## One game, or several in a row.
func _play_games(paths: PackedStringArray) -> void:
	come_back_to = "games" if paths.size() == 1 else "solo"
	Session.reset_points()
	_go(paths[0] if paths.size() == 1 else Session.start_mix(paths))


## The lobby, alone with the CPUs: choose a game, a hat, how many CPUs.
func _walk_in() -> void:
	Session.reset_points()
	_go(LOBBY_PATH)


func _play_board(which: int) -> void:
	come_back_to = "solo"
	Session.reset_points()
	_go(Lobby.BOARD_PATHS[which])


func _go(path: String) -> void:
	Net.leave()
	Session.set_players(Options.people, Options.cpus)
	PlayerInput.register_all()
	Net.change_scene(path)


## Through our own server with a room code, or straight to an address when this build knows no server.
func _online() -> Callable:
	return _address_page if Net.room_server().is_empty() else _online_page


func _online_page(page: VBoxContainer) -> Control:
	page.add_child(_heading("Play with friends"))
	var open: Button = UiKit.choice("Open a room", "You get a code of four letters for your friends", _on_host_room, PURPLE)
	page.add_child(open)
	page.add_child(_note("In the lobby you walk to what you want to play: board games or minigames."))
	_code = _field("Got a code? Type it here", "")
	_code.text_submitted.connect(func(_text: String) -> void: _on_join_room())
	var join: Button = UiKit.button("Join", _on_join_room, GREEN)
	join.custom_minimum_size.x = 150.0
	page.add_child(_row([_code, join]))
	var last: Array[Control] = [_back_button()]
	if not OS.has_feature("web"):
		last.append(UiKit.button("Without our server", func() -> void: _show_page(_address_page), QUIET))
	for made: Control in last:
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(_row(last))
	return open


## Straight from PC to PC: works without any server, but the host's router has to help.
func _address_page(page: VBoxContainer) -> Control:
	if not Net.room_server().is_empty():
		_parent_page = _online_page
	page.add_child(_heading("Friends by address"))
	if Options.host_password.is_empty():
		Options.host_password = Net.random_password()
	_password = _field("Lobby password (empty = none)", Options.host_password)
	page.add_child(_row([_password, UiKit.button("New", func() -> void: _password.text = Net.random_password(), QUIET)]))
	var anywhere := CheckButton.new()
	anywhere.text = "Friends can join from anywhere"
	anywhere.tooltip_text = "Your router lets the game in while your lobby is open."
	anywhere.button_pressed = Options.open_door
	anywhere.toggled.connect(func(on: bool) -> void:
		Options.open_door = on
		Options.save())
	page.add_child(anywhere)
	var host: Button = UiKit.button("Open my lobby", _on_host_pressed, PURPLE)
	page.add_child(host)
	page.add_child(HSeparator.new())
	_address = _field("Host's address, or paste the invite", Options.friend_address)
	_address.text_changed.connect(_on_address_typed)
	_address.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())
	_join_password = _field("Password", "")
	_join_password.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())
	page.add_child(_address)
	page.add_child(_row([_join_password, UiKit.button("Join", _on_join_pressed, GREEN)]))
	page.add_child(_back_button())
	return host


func _settings_page(page: VBoxContainer) -> Control:
	page.add_child(_heading("Settings"))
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
	var label: Label = UiKit.label(text, 16, Color(1.0, 1.0, 1.0, 0.8))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## The bedroom behind the menu: your own alien in front, the other kinds showing off behind it.
func _build_backdrop() -> void:
	var room := Node3D.new()
	add_child(room)
	Look.add_lighting(room)
	Look.add_camera(room, Vector3(-2.6, 3.0, 11.0), Vector3(-2.2, 1.5, 0.0))
	Look.add_mat(room, 7.0, Color("d8c39c"), Color("c9b089"))
	RoomKit.lobby(room, 7.0)
	_me = _add_dancer(room, Session.character_indices[0], Session.color_indices[0], Vector3(0.2, 0.0, 3.0))
	_me.set_hat(Session.hats[0])
	var spots: Array[Vector3] = [Vector3(-0.95, 0.0, 0.9), Vector3(0.75, 0.0, -0.9), Vector3(3.2, 0.0, 0.6)]
	for step: int in range(1, AlienRig.KINDS.size()):
		_dancers.append(_add_dancer(room, posmod(Session.character_indices[0] + step, AlienRig.KINDS.size()), Session.color_indices[step], spots[step - 1]))
		_dancers[-1].set_hat(AlienHat.for_cpu(step))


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
		all[index].mood = AlienRig.Mood.WIN if fmod(_clock + float(index) * 1.7, 6.8) < 1.7 else AlienRig.Mood.PLAY
		all[index].tick(delta, all[index].position, PI, Alien.State.NORMAL, true, false)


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
		if arg == "--page=solo":
			_show_page(_solo_page)
		elif arg == "--page=online":
			_show_page(_online())
		elif arg == "--page=address":
			_show_page(_address_page)
		elif arg == "--page=settings":
			_show_page(_settings_page)
		elif arg == "--page=games":
			_open_picker()
		elif arg == "--local":
			_on_local_pressed()
		elif arg == "--host":
			_on_host_pressed()
		elif arg.begins_with("--join="):
			_join(arg.substr(7), Net.password)


## Only from the command line: the lobby with computer players, for testing it.
func _on_local_pressed() -> void:
	_walk_in()


func _on_host_pressed() -> void:
	Session.reset_points()
	Session.bot_count = 0
	var by_hand: bool = is_instance_valid(_password)
	if by_hand:  # typed on the online page, so remember it
		Net.password = _password.text
		Options.host_password = Net.password
		Options.save()
	var error: Error = Net.host_game()
	if error != OK:
		_status.text = "Could not host (error %d). Is another copy already hosting?" % error
		return
	if by_hand and Options.open_door and not Net.clean_password(Net.password).is_empty():
		Net.door.open(Net.port)  # never without a password, and never from a test or the command line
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
