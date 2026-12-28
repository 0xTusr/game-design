class_name PauseMenu
extends CanvasLayer
## Esc or the controller's Options button. The tabs: Menu (skip this minigame, leave ...), Sound (the volumes), Options (all
## other settings) and, online, Connection.
## Only a game on one PC really stops; online the others keep playing.

signal settings_changed

const MENU_PATH: String = "res://scenes/menu.tscn"
const GROUP: StringName = &"pause_menus"

## Extra buttons on the first tab: [[text, what to do], ...].
var choices: Array = []
## Asked each time the menu opens, for choices that come and go. Returns rows like `choices`; a row can also be
## something finished that does not close the menu (a Stepper, a NameBox).
var more_choices: Callable = Callable()

var _root: Control
var _first: Button


func _ready() -> void:
	layer = 50
	add_to_group(GROUP)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	get_tree().paused = false
	Net.stats.menu_open = false
	PlayerInput.menu_closed(self)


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
	if _root != null:
		return
	get_tree().paused = Net.mode == Net.Mode.LOCAL
	Net.stats.menu_open = true
	PlayerInput.menu_opened(self)  # online the game goes on: your alien waits, it does not walk along with the menu
	_root = ColorRect.new()
	(_root as ColorRect).color = Brand.SHADE
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel: PanelContainer = UiKit.panel()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(470.0, 0.0)
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Label.new()
	title.text = "Paused" if get_tree().paused else "Menu"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	column.add_child(title)
	_first = UiKit.button("Keep playing", close, Brand.YES)
	column.add_child(_first)
	var tabs: Tabs = Tabs.make()
	column.add_child(tabs)
	tabs.add_page("Menu", _menu_page())
	tabs.add_page("Sound", UiKit.sound_rows(func() -> void: settings_changed.emit()))
	tabs.add_page("Options", _options_page())
	if Net.mode != Net.Mode.LOCAL:
		tabs.add_page("Connection", _connection_page())
	var stamp := Label.new()
	stamp.text = "Version " + Net.version()
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp.add_theme_font_size_override("font_size", 15)
	stamp.modulate.a = 0.7
	column.add_child(stamp)
	_first.grab_focus()


## What you can do from here: go on, what this scene offers, leave.
func _menu_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	var rows: Array = choices.duplicate()
	if more_choices.is_valid():
		rows.append_array(more_choices.call() as Array)
	for row: Variant in rows:
		var made := row as Control if row is Control else null
		if made == null:
			var action: Callable = (row as Array)[1]
			made = UiKit.button((row as Array)[0] as String, func() -> void:
				close()
				action.call())
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_child(made)
	page.add_child(UiKit.button("Leave to main menu", _leave, Brand.LEAVE))
	return page


## Every setting of the game, and only here: nothing of it is on the screen while you play.
func _options_page() -> Control:
	var page := VBoxContainer.new()
	page.add_child(UiKit.settings_row(func() -> void: settings_changed.emit()))
	return page


## How well everybody is connected.
func _connection_page() -> Control:
	var page := VBoxContainer.new()
	var people := Label.new()
	people.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	people.custom_minimum_size.x = 420.0
	people.add_theme_font_size_override("font_size", 15)
	people.text = Net.stats.summary()
	var again := Timer.new()
	again.wait_time = 1.0
	again.autostart = true
	again.timeout.connect(func() -> void: people.text = Net.stats.summary())
	people.add_child(again)
	page.add_child(people)
	return page


func close() -> void:
	get_tree().paused = false
	Net.stats.menu_open = false
	PlayerInput.menu_closed(self)
	if _root != null:
		_root.queue_free()
		_root = null


func _leave() -> void:
	close()
	Session.stop_mix()
	Net.leave()
	Net.change_scene(MENU_PATH)
