class_name HowTo
extends CanvasLayer
## The screen before every minigame: a short film of it, what to do, the buttons, and who is ready.
## Everybody presses the jump button; computer players are always ready.

const FILMS: String = "res://assets/clips/%s.ogv"
const FILM := Vector2(560.0, 315.0)
const GOLD := Color("ffe08a")
const GREEN := Color("8fe08a")

var _game: Minigame
var _chips: Dictionary = {}  # seat -> its Label
var _clock: Label
var _seen: int = 0


func setup(game: Minigame, moves: Array) -> void:
	_game = game
	layer = 5
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.18, 0.62)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel: PanelContainer = UiKit.panel()
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a = 0.96
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	column.add_child(_text(game.title(), 42, GOLD))
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 28)
	column.add_child(middle)
	middle.add_child(_film(game.scene_file_path))
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 440.0
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 18)
	middle.add_child(side)
	var goal: Label = _text(game.rules().replace("\n", " "), 23, Color.WHITE)
	goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(goal)
	side.add_child(_buttons(moves))
	column.add_child(_players())
	column.add_child(_ask())
	_clock = _text("", 17, Color(1.0, 1.0, 1.0, 0.7))
	column.add_child(_clock)


func update(ready_seats: Dictionary, time_left: float) -> void:
	for seat: int in _chips:
		var on: bool = Session.is_bot(seat) or ready_seats.has(seat)
		var chip: Label = _chips[seat]
		chip.text = "%s  %s" % [Session.seat_name(seat), "Ready!" if on else "..."]
		chip.add_theme_color_override("font_color", GREEN if on else Color.WHITE)
	if ready_seats.size() > _seen:
		_seen = ready_seats.size()
		Sfx.play("select", -5.0)
	_clock.visible = time_left < 1000.0
	_clock.text = "Starts by itself in %d" % maxi(ceili(time_left), 0)


## A loop of a few seconds from the real game. Without one: its picture.
func _film(scene_path: String) -> Control:
	var file: String = FILMS % scene_path.get_file().get_basename()
	if ResourceLoader.exists(file) and DisplayServer.get_name() != "headless":
		return _player(load(file) as VideoStream)
	var picture := TextureRect.new()
	picture.texture = GamePicker.picture_of(scene_path)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.custom_minimum_size = FILM
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if OS.has_feature("web"):
		_fetch_film(picture, scene_path.get_file().get_basename())
	return picture


func _player(stream: VideoStream) -> VideoStreamPlayer:
	var film := VideoStreamPlayer.new()
	film.stream = stream
	film.expand = true
	film.loop = true
	film.autoplay = true
	film.volume_db = -80.0
	film.custom_minimum_size = FILM
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return film


## In the browser the films are files of their own, so the game starts without them. The page usually has this one
## already (game/web/boot.js); until it is here the picture stands in for it, and stays when it never comes.
func _fetch_film(picture: TextureRect, game_name: String) -> void:
	var file: String = "/tmp/%s.ogv" % game_name  # in memory only, gone with the tab
	if not is_inside_tree():
		await tree_entered
	if not FileAccess.file_exists(file):
		var address: String = str(JavaScriptBridge.eval("window.partyFilm ? partyFilm('%s') : ''" % game_name, true))
		if address.is_empty():
			return
		var request := HTTPRequest.new()
		add_child(request)
		if request.request(address) != OK:
			return
		var answer: Array = await request.request_completed
		request.queue_free()
		if (answer[0] as int) != HTTPRequest.RESULT_SUCCESS or (answer[1] as int) != 200:
			return
		var out := FileAccess.open(file, FileAccess.WRITE)
		if out == null:
			return
		out.store_buffer(answer[3] as PackedByteArray)
		out.close()
	if not is_instance_valid(picture):
		return
	var stream := VideoStreamTheora.new()
	stream.file = file
	var film: VideoStreamPlayer = _player(stream)
	picture.add_child(film)
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## One line per button: the key, the controller button, what it does.
func _buttons(moves: Array) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 9)
	for move: Array in moves:
		var keys := HBoxContainer.new()
		keys.alignment = BoxContainer.ALIGNMENT_END
		keys.add_child(ControlsBar.key_cap(move[0] as String, PlayerInput.KEYS_P0))
		if _two_on_keyboard():
			keys.add_child(ControlsBar.key_cap(move[0] as String, PlayerInput.KEYS_P1))
		grid.add_child(keys)
		grid.add_child(PadGlyph.new(move[0] as String))
		var what: Label = _text(move[1] as String, 20, Color.WHITE)
		what.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		grid.add_child(what)
	return grid


func _players() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 8)
	for seat: int in _game.seats():
		var chip: Label = _text("", 18, Color.WHITE)
		var face: StyleBoxFlat = UiKit._face(_game.seat_color(seat).darkened(0.45))
		face.set_border_width_all(2)
		face.border_color = _game.seat_color(seat)
		face.content_margin_top = 4.0
		face.content_margin_bottom = 4.0
		chip.add_theme_stylebox_override("normal", face)
		row.add_child(chip)
		_chips[seat] = chip
	return row


func _ask() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.add_child(_text("Ready? Press", 25, GOLD))
	row.add_child(ControlsBar.key_cap("jump", PlayerInput.KEYS_P0))
	if _two_on_keyboard():
		row.add_child(ControlsBar.key_cap("jump", PlayerInput.KEYS_P1))
	row.add_child(_text("or", 25, GOLD))
	row.add_child(PadGlyph.new("jump"))
	return row


func _two_on_keyboard() -> bool:
	return Net.mode == Net.Mode.LOCAL and Session.human_count() > 1


func _text(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
