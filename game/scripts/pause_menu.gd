class_name PauseMenu
extends CanvasLayer
## Esc or the controller's Options button: settings, skip this minigame, or leave.
## Only a game on one PC really stops; online the others keep playing.

signal settings_changed

const MENU_PATH: String = "res://scenes/menu.tscn"

## Extra buttons above the settings: [[text, what to do], ...].
var choices: Array = []
## Asked each time the menu opens, for choices that come and go. Returns rows like `choices`; a row can also be
## something finished that does not close the menu (a Stepper, a NameBox).
var more_choices: Callable = Callable()

var _root: Control
var _first: Button


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	get_tree().paused = false
	Net.stats.menu_open = false


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var asked: bool = key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE
	# In a browser Esc also ends fullscreen, so there Tab opens the menu too.
	asked = asked or OS.has_feature("web") and _root == null and key != null and key.pressed and not key.echo and key.physical_keycode == KEY_TAB
	asked = asked or pad != null and pad.pressed and pad.button_index == JOY_BUTTON_START
	var back: bool = _root != null and pad != null and pad.pressed and pad.button_index == JOY_BUTTON_B
	if asked or back:
		get_viewport().set_input_as_handled()
		if _root == null:
			open()
		else:
			close()


func open() -> void:
	get_tree().paused = Net.mode == Net.Mode.LOCAL
	Net.stats.menu_open = true
	_root = ColorRect.new()
	(_root as ColorRect).color = Color(0.08, 0.05, 0.18, 0.55)
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel: PanelContainer = UiKit.panel()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(400.0, 0.0)
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Label.new()
	title.text = "Paused" if get_tree().paused else "Menu"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	column.add_child(title)
	_first = UiKit.button("Keep playing", close, Color("3f9e6b"))
	column.add_child(_first)
	var rows: Array = choices.duplicate()
	if more_choices.is_valid():
		rows.append_array(more_choices.call() as Array)
	var list := GridContainer.new()  # two next to each other when there are many (a full lobby)
	list.columns = 2 if rows.size() > 4 else 1
	list.add_theme_constant_override("h_separation", 10)
	list.add_theme_constant_override("v_separation", 8 if rows.size() <= 10 else 5)
	for row: Variant in rows:
		var made := row as Control if row is Control else null
		if made == null:
			var action: Callable = (row as Array)[1]
			made = UiKit.button((row as Array)[0] as String, func() -> void:
				close()
				action.call())
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if rows.size() > 4:
			made.custom_minimum_size.y = 38.0 if rows.size() <= 10 else 32.0  # a full lobby on a screen of 720
			made.add_theme_font_size_override("font_size", 17)
		list.add_child(made)
	column.add_child(list)
	var settings: GridContainer = UiKit.settings_row(func() -> void: settings_changed.emit())
	column.add_child(settings)
	if rows.size() + settings.get_child_count() > 18:  # a full lobby: everything a little closer together, so it fits on a screen of 720
		column.add_theme_constant_override("separation", 6)
		title.add_theme_font_size_override("font_size", 26)
		settings.add_theme_constant_override("v_separation", 5)
		for made: Node in settings.get_children():
			(made as Button).custom_minimum_size.y = 32.0
	if Net.mode != Net.Mode.LOCAL:
		var side: PanelContainer = UiKit.panel()  # next to the menu: with eight players it is a long list
		side.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 12)
		side.grow_vertical = Control.GROW_DIRECTION_BOTH
		_root.add_child(side)
		var people := Label.new()
		people.custom_minimum_size.x = 250.0
		people.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		people.add_theme_font_size_override("font_size", 15)
		people.text = Net.stats.summary()
		var again := Timer.new()
		again.wait_time = 1.0
		again.autostart = true
		again.timeout.connect(func() -> void: people.text = Net.stats.summary())
		people.add_child(again)
		side.add_child(people)
	column.add_child(UiKit.button("Leave to main menu", _leave, Color("a8485a")))
	var stamp := Label.new()
	stamp.text = "Version " + Net.version()
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp.add_theme_font_size_override("font_size", 16)
	column.add_child(stamp)
	_first.grab_focus()


func close() -> void:
	get_tree().paused = false
	Net.stats.menu_open = false
	if _root != null:
		_root.queue_free()
		_root = null


func _leave() -> void:
	close()
	Session.stop_mix()
	Net.leave()
	Net.change_scene(MENU_PATH)
