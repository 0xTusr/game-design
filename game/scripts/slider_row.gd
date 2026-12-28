class_name SliderRow
extends Button
## One volume on one row: its name on the left, ten little blocks, and the number on the right (so colour is not the only sign).
## Left and right on the keyboard, d-pad or stick go down and up by 10 %, a click, a drag or a thumb on the blocks sets it.

const STEPS: int = 10
const HIGH: float = 40.0
const NAME_WIDE: float = 128.0
const NUMBER_WIDE: float = 64.0
const EDGE: float = 14.0

var _get: Callable
var _set: Callable
var _bus: String
var _on_change: Callable
var _number: Label
var _dragging: bool = false


## `get_level` and `set_level` speak 0 to 1. `bus` plays the test sound.
static func make(title: String, bus: String, get_level: Callable, set_level: Callable, on_change: Callable = Callable()) -> SliderRow:
	var made := SliderRow.new()
	made._get = get_level
	made._set = set_level
	made._bus = bus
	made._on_change = on_change
	UiKit.dress(made, Brand.CHOICE)
	made.custom_minimum_size = Vector2(380.0, HIGH)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_of: Label = made._words(title, Brand.SOFT, HORIZONTAL_ALIGNMENT_LEFT)
	name_of.offset_left = EDGE
	made._number = made._words("", Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	made._number.offset_right = -EDGE
	made.refresh()
	return made


func refresh() -> void:
	_number.text = "%d %%" % roundi(level() * 100.0)
	queue_redraw()


func level() -> float:
	return _get.call()


func set_level(value: float) -> void:
	var next: float = clampf(snappedf(value, 0.01), 0.0, 1.0)
	if is_equal_approx(next, level()):
		return
	_set.call(next)
	Options.apply_buses()
	refresh()
	Sfx.sample(_bus)
	if _on_change.is_valid():
		_on_change.call()


func _words(text: String, color: Color, side: HorizontalAlignment) -> Label:
	var made: Label = UiKit.label(text, 17, color)
	made.horizontal_alignment = side
	made.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	made.offset_bottom = -5.0
	add_child(made)
	return made


## Where the blocks stand.
func _blocks() -> Rect2:
	var left: float = EDGE + NAME_WIDE
	return Rect2(left, 9.0, maxf(size.x - left - NUMBER_WIDE - EDGE, 10.0 * STEPS), size.y - 23.0)


func _draw() -> void:
	var blocks: Rect2 = _blocks()
	var wide: float = blocks.size.x / float(STEPS)
	var full: float = level() * float(STEPS)
	for index: int in STEPS:
		var one := Rect2(blocks.position + Vector2(float(index) * wide, 0.0), Vector2(wide - 3.0, blocks.size.y))
		draw_rect(one, Brand.WELL)
		var part: float = clampf(full - float(index), 0.0, 1.0)
		if part > 0.01:
			draw_rect(Rect2(one.position, Vector2(one.size.x * part, one.size.y)), Brand.TITLE)


## The level under this point: the end of the block that was touched; left of the first one is silence.
func _level_at(x: float) -> float:
	var blocks: Rect2 = _blocks()
	return ceilf(clampf((x - blocks.position.x) / blocks.size.x, 0.0, 1.0) * float(STEPS)) / float(STEPS)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if click.pressed and click.position.x > _blocks().position.x - EDGE * 2.0 and click.position.x < _blocks().end.x + EDGE:
			_dragging = true
			grab_focus()
			set_level(_level_at(click.position.x))
		elif click.pressed:
			grab_focus()
		elif _dragging:
			_dragging = false
			Options.save()
		return
	var move := event as InputEventMouseMotion
	if move != null and _dragging:
		accept_event()
		set_level(_level_at(move.position.x))
		return
	for side: Array in [["ui_left", -1.0], ["ui_right", 1.0]]:
		if event.is_action_pressed(side[0] as StringName, true):
			accept_event()
			# A stick reports every little movement; once per push is enough.
			if not event is InputEventJoypadMotion or Input.is_action_just_pressed(side[0] as StringName):
				set_level(level() + 0.1 * (side[1] as float))
				Options.save()
