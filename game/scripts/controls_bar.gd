class_name ControlsBar
extends VBoxContainer
## The strip of buttons at the bottom of the screen: what each one does right now.
## Every move has a chip of its own. It shows the keyboard or the controller, whichever was touched last (before that:
## the controller, when there is one). With `show_everything` (countdown) it shows both. Two people on one keyboard get a row each.

const MOVE: String = "move"

var show_everything: bool = false:
	set(value):
		if value != show_everything:
			show_everything = value
			_rebuild()

var _moves: Array = []
var _pad: bool = not Input.get_connected_joypads().is_empty()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 5)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 8)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN


func _enter_tree() -> void:
	Touch.listen_to(self)
	Touch.changed.connect(_rebuild)


func _exit_tree() -> void:
	Touch.forget(self)
	Touch.changed.disconnect(_rebuild)


## What counts right now, for the buttons on a touch screen.
func moves() -> Array:
	return _moves


## `moves` is a list of [action, what it does], for example [["shove", "Shove"], ["grab", "Take"]].
func show_moves(moves: Array) -> void:
	if moves == _moves:
		return
	_moves = moves.duplicate(true)
	_rebuild()


## Was the last thing touched a controller?
func uses_pad() -> bool:
	return _pad


## One chip that says what one button does, for the place where it counts. With thumbs: the sign that is on the button.
func hint(action: String, what: String) -> PanelContainer:
	if Touch.on:
		return _chip_of([Touch.sign_of(action, what), _text(what, Color.WHITE)])
	return _chip_of([PadGlyph.new(action) if _pad else key_cap(action, PlayerInput.KEYS_P0), _text(what, Color.WHITE)])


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
	if _moves.is_empty() or Touch.on:  # with thumbs the buttons themselves say it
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
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	if show_everything and who.is_empty():
		who = "Keyboard" if not keys.is_empty() else ("PS5" if Options.ps5_buttons else "Xbox")
	if not who.is_empty():
		var name_chip: PanelContainer = _chip_of([_text(who, Brand.TITLE)])
		row.add_child(name_chip)
	for move: Array in _moves:
		var action: String = move[0]
		var button: Control = PadGlyph.new(action) if keys.is_empty() else key_cap(action, keys)
		row.add_child(_chip_of([button, _text(move[1] as String, Color.WHITE)]))


func _chip_of(parts: Array[Control]) -> PanelContainer:
	var back := PanelContainer.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_theme_stylebox_override("panel", chip())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	for part: Control in parts:
		row.add_child(part)
	back.add_child(row)
	return back


## The dark glass every small thing on the screen stands on.
static func chip(margin: float = 4.0) -> StyleBoxFlat:
	var box: StyleBoxFlat = _box(Brand.PLATE, 11, margin + 6.0, margin)
	box.border_color = Color(1.0, 1.0, 1.0, 0.14)
	box.set_border_width_all(1)
	return box


## One key of the keyboard, drawn as a key.
static func key_cap(action: String, keys: Dictionary[String, Key]) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.add_theme_stylebox_override("panel", _box(Brand.CREAM, 8, 9.0, 1.0))
	cap.add_child(_text(_key_name(action, keys), Brand.INK))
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
