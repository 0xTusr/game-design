class_name Menu
extends Control
## Start screen: play locally, host an online game, or join one by address.
## Shortcuts for testing: `-- --local`, `-- --host`, `-- --join=ADDRESS`, with `--password=WORD`.

const LOBBY_PATH: String = "res://scenes/lobby/lobby.tscn"

var _status: Label
## A host that has not answered by now is not going to.
const NO_ANSWER_SECONDS: float = 12.0

var _tries: int = 0
var _address: LineEdit
var _password: LineEdit
var _join_password: LineEdit
var _code: LineEdit
var _holder: VBoxContainer
var _on_main_page: bool = true
var _dancers: Array[AlienRig] = []
var _clock: float = 0.0
static var _invite_used: bool = false


func _ready() -> void:
	Session.load_cmdline()
	Session.stop_mix()
	PlayerInput.register_all()
	_build_ui()
	Net.players_changed.connect(_on_players_changed)
	Net.join_failed.connect(_on_join_failed)
	Net.room_opened.connect(func() -> void: Net.change_scene(LOBBY_PATH))
	if not Net.last_message.is_empty():
		_status.text = Net.last_message
		Net.last_message = ""
		return
	_handle_cmdline.call_deferred()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_backdrop()
	var side := MarginContainer.new()
	side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	side.add_theme_constant_override("margin_left", 46)
	add_child(side)
	var center := CenterContainer.new()
	side.add_child(center)
	var panel: PanelContainer = UiKit.panel()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(520.0, 0.0)
	column.add_theme_constant_override("separation", 9)
	panel.add_child(column)

	var title := Label.new()
	title.text = "PARTY INVADERS"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color("ffe08a"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_holder = VBoxContainer.new()
	column.add_child(_holder)
	_status = _note("")
	_status.add_theme_font_size_override("font_size", 17)
	_status.add_theme_color_override("font_color", Color("ffe08a"))
	column.add_child(_status)
	var stamp := Label.new()
	stamp.text = "Version " + Net.version()
	stamp.add_theme_font_size_override("font_size", 20)
	stamp.add_theme_color_override("font_outline_color", Color("2a1b4a"))
	stamp.add_theme_constant_override("outline_size", 6)
	stamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 12)
	stamp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	stamp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(stamp)
	_show_page(_main_page)


## One page at a time: main, online, settings.
func _show_page(build: Callable) -> void:
	_on_main_page = build.get_method() == &"_main_page"
	for child: Node in _holder.get_children():
		child.queue_free()
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 9)
	_holder.add_child(page)
	var first: Control = build.call(page)
	first.grab_focus.call_deferred()


## Circle, B or Esc: back to the first page.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _on_main_page:
		get_viewport().set_input_as_handled()
		_show_page(_main_page)


## Short on purpose: everything about which games lives on its own screen (GamePicker).
func _main_page(page: VBoxContainer) -> Control:
	var gold := Color("d98a3a")
	var first: Button = UiKit.button(_mix_text(), func() -> void: _play_games(Options.chosen_games()), gold)
	first.custom_minimum_size.y = 62.0
	first.add_theme_font_size_override("font_size", 26)
	page.add_child(first)
	page.add_child(UiKit.button("Choose games", _open_picker, gold.darkened(0.22)))
	page.add_child(UiKit.button("Lobby on this PC", _on_local_pressed, gold.darkened(0.22)))
	page.add_child(GamePicker.players_row())
	page.add_child(UiKit.button("Play online with friends", func() -> void: _show_page(_online_page if Net.room_server().is_empty() else _rooms_page), Color("3f9e6b")))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var small: Array[Button] = [UiKit.button("Settings", func() -> void: _show_page(_settings_page), Color("4a3d86"))]
	if not OS.has_feature("web"):  # there you close the tab
		small.append(UiKit.button("Quit", func() -> void: get_tree().quit(), Color("a8485a")))
	for made: Button in small:
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(made)
	page.add_child(row)
	return first


func _mix_text() -> String:
	var count: int = Options.chosen_games().size()
	return "Play:  %s" % ("party mix, all %d games" % count if count == Lobby.GAME_PATHS.size()
			else ("party mix, your %d games" % count if count > 1 else Lobby.GAME_NAMES[Lobby.GAME_PATHS.find(Options.chosen_games()[0])].capitalize()))


func _open_picker() -> void:
	var picker := GamePicker.new()
	picker.play_asked.connect(_play_games)
	picker.closed.connect(func(_who_changed: bool) -> void: _show_page(_main_page))
	add_child(picker)


## Skip the lobby and play: one game, or several in a row.
func _play_games(paths: PackedStringArray) -> void:
	Session.reset_points()
	_go(paths[0] if paths.size() == 1 else Session.start_mix(paths))


func _go(path: String) -> void:
	Net.leave()
	PlayerInput.register_all()
	Session.set_players(Options.people, Options.cpus)
	Net.change_scene(path)


## Online through our own server: a code of four letters, nothing else to know.
func _rooms_page(page: VBoxContainer) -> Control:
	page.add_child(_heading("Host a room"))
	page.add_child(_note("You get a code of four letters. Friends join with it from anywhere."))
	var host: Button = UiKit.button("Host", _on_host_room, Color("3f9e6b"))
	page.add_child(host)
	page.add_child(HSeparator.new())
	page.add_child(_heading("Join a friend"))
	_code = _field("Room code, or paste the invite", "")
	_code.text_submitted.connect(func(_text: String) -> void: _on_join_room())
	page.add_child(_row([_code, UiKit.button("Join", _on_join_room, Color("3f9e6b"))]))
	if not OS.has_feature("web"):
		page.add_child(UiKit.button("Without our server: by address", func() -> void: _show_page(_online_page), Color("4a3d86")))
	page.add_child(UiKit.button("Back", func() -> void: _show_page(_main_page), Color("4a3d86")))
	return host


## Straight from PC to PC: works without any server, but the host's router has to help.
func _online_page(page: VBoxContainer) -> Control:
	page.add_child(_heading("Host a lobby"))
	if Options.host_password.is_empty():
		Options.host_password = Net.random_password()
	_password = _field("Lobby password (empty = none)", Options.host_password)
	var dice: Button = UiKit.button("New", func() -> void: _password.text = Net.random_password(), Color("4a3d86"))
	page.add_child(_row([_password, dice]))
	var anywhere := CheckButton.new()
	anywhere.text = "Friends can join from anywhere"
	anywhere.button_pressed = Options.open_door
	anywhere.toggled.connect(func(on: bool) -> void:
		Options.open_door = on
		Options.save())
	page.add_child(anywhere)
	page.add_child(_note("Your router lets the game in while your lobby is open. Friends need this game and your invite."))
	var host: Button = UiKit.button("Host", _on_host_pressed, Color("3f9e6b"))
	page.add_child(host)
	page.add_child(HSeparator.new())
	page.add_child(_heading("Join a friend"))
	page.add_child(_note("Copied an invite? Paste it into the address box."))
	_address = _field("Host's address (203.0.113.7)", Options.friend_address)
	_address.text_changed.connect(_on_address_typed)
	_address.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())
	_join_password = _field("Password", "")
	_join_password.text_submitted.connect(func(_text: String) -> void: _on_join_pressed())
	page.add_child(_row([_address]))
	page.add_child(_row([_join_password, UiKit.button("Join", _on_join_pressed, Color("3f9e6b"))]))
	page.add_child(UiKit.button("Back", func() -> void: _show_page(_main_page), Color("4a3d86")))
	return host


func _settings_page(page: VBoxContainer) -> Control:
	page.add_child(_heading("Settings"))
	var grid: GridContainer = UiKit.settings_row()
	page.add_child(grid)
	page.add_child(UiKit.button("Back", func() -> void: _show_page(_main_page), Color("4a3d86")))
	return grid.get_child(0) as Control


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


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
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.75))
	return label


## The bedroom behind the menu, with the four aliens showing off.
func _build_backdrop() -> void:
	var room := Node3D.new()
	add_child(room)
	Look.add_lighting(room)
	Look.add_camera(room, Vector3(-2.6, 3.4, 11.0), Vector3(-2.2, 1.5, 0.0))
	Look.add_mat(room, 7.0, Color("d8c39c"), Color("c9b089"))
	RoomKit.lobby(room, 7.0)
	for index: int in AlienRig.KINDS.size():
		var rig := AlienRig.new()
		room.add_child(rig)
		rig.set_kind(index)
		rig.set_color(Session.PALETTE[index])
		rig.position = Vector3(-1.25 + 1.05 * index, 0.0, 2.2 + 0.8 * float(index % 2))
		rig.rotation.y = 0.0  # face the camera, not the game's "forward"
		_dancers.append(rig)


func _process(delta: float) -> void:
	_clock += delta
	for index: int in _dancers.size():
		var rig: AlienRig = _dancers[index]
		rig.mood = AlienRig.Mood.WIN if fmod(_clock + float(index) * 1.7, 6.8) < 1.7 else AlienRig.Mood.PLAY
		rig.tick(delta, rig.position, PI, Alien.State.NORMAL, true, false)


func _handle_cmdline() -> void:
	if not _invite_used and not Net.invited_room().is_empty():
		_invite_used = true  # only once, or leaving the lobby would bring us right back
		_join_room(Net.invited_room())
		return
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
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--page=online":
			_show_page(_online_page if Net.room_server().is_empty() else _rooms_page)
		elif arg == "--page=games":
			_open_picker()
		elif arg == "--local":
			_on_local_pressed()
		elif arg == "--host":
			_on_host_pressed()
		elif arg.begins_with("--join="):
			_join(arg.substr(7), Net.password)


func _on_local_pressed() -> void:
	Session.reset_points()
	_go(LOBBY_PATH)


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
