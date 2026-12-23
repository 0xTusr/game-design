class_name ControlsBar
extends VBoxContainer
## The strip of buttons at the bottom of the screen: what each one does right now.
## While playing it shows the keyboard or the controller, whichever was touched last.
## With `show_everything` (lobby, countdown) it shows both. Two people on one keyboard get a row each.

const MOVE: String = "move"

var show_everything: bool = false:
	set(value):
		if value != show_everything:
			show_everything = value
			_rebuild()

var _moves: Array = []
var _pad: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 5)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 8)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN


## `moves` is a list of [action, what it does], for example [["shove", "Shove"], ["grab", "Take"]].
func show_moves(moves: Array) -> void:
	if moves == _moves:
		return
	_moves = moves.duplicate(true)
	_rebuild()


func refresh() -> void:
	_rebuild()


func _input(event: InputEvent) -> void:
	var pad: bool = _pad
	var motion := event as InputEventJoypadMotion
	if event is InputEventKey:
		pad = false
	elif event is InputEventJoypadButton or motion != null and motion.axis <= JOY_AXIS_LEFT_Y and absf(motion.axis_value) > 0.5:
		pad = true
	if pad != _pad:
		_pad = pad
		_rebuild()


func _rebuild() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	if _moves.is_empty():
		return
	var two_on_keyboard: bool = Net.mode == Net.Mode.LOCAL and Session.human_count() > 1
	if show_everything or not _pad:
		_add_row(PlayerInput.KEYS_P0, "P1" if two_on_keyboard else "")
		if two_on_keyboard:
			_add_row(PlayerInput.KEYS_P1, "P2")
	if show_everything or _pad:
		_add_row({}, "")


## One strip. No `keys` means: draw controller buttons.
func _add_row(keys: Dictionary[String, Key], who: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	var back := PanelContainer.new()
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.add_theme_stylebox_override("panel", _box(Color(0.22, 0.16, 0.40, 0.80), 16, 13.0, 5.0))
	back.add_child(row)
	add_child(back)
	if not who.is_empty():
		row.add_child(_text(who, Color("ffd98a")))
	if show_everything and who.is_empty():
		row.add_child(_text("Keyboard" if not keys.is_empty() else ("PS5" if Options.ps5_buttons else "Xbox"), Color("ffd98a")))
	for move: Array in _moves:
		var action: String = move[0]
		if keys.is_empty():
			row.add_child(PadGlyph.new(action))
		else:
			row.add_child(key_cap(action, keys))
		row.add_child(_text((move[1] as String) + "  ", Color.WHITE))


## One key of the keyboard, drawn as a key.
static func key_cap(action: String, keys: Dictionary[String, Key]) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.add_theme_stylebox_override("panel", _box(Color("fff6e6"), 8, 9.0, 1.0))
	cap.add_child(_text(_key_name(action, keys), Color("2b2050")))
	return cap


static func _key_name(action: String, keys: Dictionary[String, Key]) -> String:
	if action == MOVE:
		return "WASD" if keys == PlayerInput.KEYS_P0 else "Arrows"
	if action == "pause":
		return "Esc"
	var key: String = OS.get_keycode_string(keys[action])
	return {"Comma": ",", "Period": ".", "Slash": "/"}.get(key, key)


static func _text(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", color)
	return label


static func _box(color: Color, corner: int, side: float, top: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(corner)
	box.content_margin_left = side
	box.content_margin_right = side
	box.content_margin_top = top
	box.content_margin_bottom = top
	return box
