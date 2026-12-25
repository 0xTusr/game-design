class_name PauseMenu
extends CanvasLayer
## Esc or the controller's Options button: settings, skip this minigame, or leave.
## Only a game on one PC really stops; online the others keep playing.

signal settings_changed

const MENU_PATH: String = "res://scenes/menu.tscn"

## Extra buttons above the settings: [[text, what to do], ...].
var choices: Array = []
## Asked each time the menu opens, for choices that come and go. Returns rows like `choices`; a row can also be
## a finished button that does not close the menu (a Stepper).
var more_choices: Callable = Callable()

var _root: Control
var _first: Button


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	get_tree().paused = false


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
		var made := row as Button if row is Button else null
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
	column.add_child(UiKit.settings_row(func() -> void: settings_changed.emit()))
	column.add_child(UiKit.button("Leave to main menu", _leave, Color("a8485a")))
	var stamp := Label.new()
	stamp.text = "Version " + Net.version()
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp.add_theme_font_size_override("font_size", 16)
	column.add_child(stamp)
	_first.grab_focus()


func close() -> void:
	get_tree().paused = false
	if _root != null:
		_root.queue_free()
		_root = null


func _leave() -> void:
	close()
	Session.stop_mix()
	Net.leave()
	Net.change_scene(MENU_PATH)
