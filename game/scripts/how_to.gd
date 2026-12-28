class_name HowTo
extends CanvasLayer
## The screen before every minigame: a short film of it, what to do, the buttons, and who is ready.
## Everybody presses the jump button; computer players are always ready.

const FILM := Vector2(560.0, 315.0)
const GOLD := Brand.TITLE
const GREEN := Brand.GOOD

var _game: Minigame
var _column: VBoxContainer
var _chips: Dictionary = {}  # seat -> its Label
var _crowd: VBoxContainer
var _sides: Dictionary = {}
var _clock: Label
var _seen: int = 0
var _question: HBoxContainer
var _keys: GridContainer
var _moves: Array = []


func setup(game: Minigame, moves: Array) -> void:
	_game = game
	layer = 5
	var shade := ColorRect.new()
	shade.color = Brand.SHADE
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
	_column = column
	column.add_child(_text(game.title(), 42, GOLD))
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 28)
	column.add_child(middle)
	var film: GameFilm = GameFilm.make(FILM)
	film.show_game(game.scene_file_path)
	middle.add_child(film)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 440.0
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 18)
	middle.add_child(side)
	# What it is about in large letters, then one line for every other thing to know.
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 7)
	side.add_child(words)
	var said: PackedStringArray = Minigame.sentences(game.rules())
	for index: int in said.size():
		var line: Label = _text(said[index], 27 if index == 0 else 20, Color.WHITE if index == 0 else Brand.SOFT)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(line)
	_moves = moves
	_keys = GridContainer.new()
	_keys.columns = 3
	_keys.add_theme_constant_override("h_separation", 16)
	_keys.add_theme_constant_override("v_separation", 9)
	side.add_child(_keys)
	_crowd = VBoxContainer.new()
	_crowd.add_theme_constant_override("separation", 6)
	column.add_child(_crowd)
	_seat_them()
	_question = HBoxContainer.new()
	_question.alignment = BoxContainer.ALIGNMENT_CENTER
	_question.add_theme_constant_override("separation", 10)
	column.add_child(_question)
	_dress()
	Touch.changed.connect(_dress)
	_clock = _text("", 17, Brand.SOFT)
	column.add_child(_clock)


func update(ready_seats: Dictionary, time_left: float) -> void:
	if _sides != Teams.sides:
		_seat_them()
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


## One line per button: the key, the controller button, what it does.
func _fill_buttons(grid: GridContainer) -> void:
	grid.columns = 1 if Touch.on else 3
	for move: Array in _moves:
		if Touch.on:
			var line: Label = _text(("Left thumb: %s" if move[0] == ControlsBar.MOVE else "Button: %s") % move[1], 22, Color.WHITE)
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			grid.add_child(line)
			continue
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


## Everybody in one row, or a row for each team.
func _seat_them() -> void:
	_sides = Teams.sides.duplicate()
	_chips.clear()
	for child: Node in _crowd.get_children():
		_crowd.remove_child(child)
		child.queue_free()
	# Three rows of teams only fit when everything else moves up a little.
	var tight: bool = Teams.count() == 3 and not _game.is_board()
	_column.add_theme_constant_override("separation", 8 if tight else 16)
	_crowd.add_theme_constant_override("separation", 3 if tight else 6)
	_keys.add_theme_constant_override("v_separation", 3 if tight else 9)
	if not Teams.are_on() or _game.is_board():
		_crowd.add_child(_players(_game.seats()))
		return
	_crowd.add_child(_text("TEAMS: the team that does best wins together. Your own team cannot be shoved.", 18, Brand.SOFT))
	for side: int in Teams.count():
		var row: HFlowContainer = _players(Array(Teams.members(side)))
		var name_tag: Label = _text("%s %s team" % [Teams.SIGNS[side], Teams.NAMES[side]], 18 if tight else 21, Brand.INK)
		var face: StyleBoxFlat = UiKit._face(Teams.COLORS[side])
		face.content_margin_top = 1.0 if tight else 4.0
		face.content_margin_bottom = 1.0 if tight else 4.0
		name_tag.add_theme_stylebox_override("normal", face)
		row.add_child(name_tag)
		row.move_child(name_tag, 0)
		_crowd.add_child(row)


func _players(who: Array) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 8)
	for seat: int in who:
		var chip: Label = _text("", 18, Color.WHITE)
		var face: StyleBoxFlat = UiKit._face(_game.seat_color(seat).darkened(0.45))
		face.set_border_width_all(2)
		face.border_color = _game.seat_color(seat)
		var slim: bool = Teams.count() == 3
		face.content_margin_top = 1.0 if slim else 4.0
		face.content_margin_bottom = 1.0 if slim else 4.0
		chip.add_theme_stylebox_override("normal", face)
		row.add_child(chip)
		_chips[seat] = chip
	return row


## Again when somebody takes up a controller, or touches the screen.
func _dress() -> void:
	for box: Control in [_keys, _question] as Array[Control]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	_fill_buttons(_keys)
	_ask(_question)


func _ask(row: HBoxContainer) -> void:
	if Touch.on:
		var ready_button: Button = UiKit.button("I am ready!", func() -> void: Touch.tap("jump"), Brand.GO)
		ready_button.custom_minimum_size = Vector2(320.0, 74.0)
		ready_button.add_theme_font_size_override("font_size", 30)
		row.add_child(ready_button)
		return
	row.add_child(_text("Ready? Press", 25, GOLD))
	row.add_child(ControlsBar.key_cap("jump", PlayerInput.KEYS_P0))
	if _two_on_keyboard():
		row.add_child(ControlsBar.key_cap("jump", PlayerInput.KEYS_P1))
	row.add_child(_text("or", 25, GOLD))
	row.add_child(PadGlyph.new("jump"))


func _two_on_keyboard() -> bool:
	return Net.mode == Net.Mode.LOCAL and Session.human_count() > 1


func _text(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
