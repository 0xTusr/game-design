class_name Stepper
extends Button
## A choice on one button: its name on the left, "‹  3  ›" on the right and a dot for every possible value under it.
## Left and right on the keyboard or controller go down and up, a click on the left or right arrow does the same, and pressing it goes up.

const ARROW: float = 44.0

var _say: Callable
var _step: Callable
var _dots: Callable
var _name: Label
var _value: Label
var _pushed: float = 0.0  # the arrow that was just used, -1 or 1, fading


## `say` gives the text for now ("Name: value"), `step` gets -1 or 1, `dots` (if it is a short list) gives Vector2i(which one, how many).
static func make(say: Callable, step: Callable, dots: Callable = Callable(), color: Color = Brand.CHOICE) -> Stepper:
	var made := Stepper.new()
	made._say = say
	made._step = step
	made._dots = dots
	UiKit.dress(made, color)
	made.custom_minimum_size = Vector2(0.0, 50.0)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made._name = UiKit.label("", 19, Brand.SOFT)
	made._name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	made._name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	made._name.offset_left = 16.0
	made._name.offset_bottom = -5.0
	made._name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.add_child(made._name)
	made._value = UiKit.label("", 20, Color.WHITE)
	made._value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	made._value.offset_bottom = -5.0
	made._value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.add_child(made._value)
	made.pressed.connect(made._go.bind(1))
	made.resized.connect(made.refresh)
	made.refresh()
	return made


func refresh() -> void:
	var pieces: PackedStringArray = str(_say.call()).split(": ", true, 1)
	var both: bool = pieces.size() > 1
	_name.text = pieces[0] if both else ""
	_value.text = pieces[-1]
	_value.offset_left = _left() + ARROW * 0.7
	_value.offset_right = -ARROW * 0.8
	_value.offset_bottom = -12.0 if _dots.is_valid() else -5.0
	queue_redraw()


## Where the value begins: with a name in front of it, in the right half.
func _left() -> float:
	return size.x * 0.46 if not _name.text.is_empty() else 0.0


func _process(delta: float) -> void:
	if _pushed != 0.0:
		_pushed = move_toward(_pushed, 0.0, delta * 5.0)
		queue_redraw()


func _draw() -> void:
	var middle: float = size.y * 0.5 - 3.0
	for side: int in [-1, 1]:
		var at := Vector2(_left() + ARROW * 0.5 if side < 0 else size.x - ARROW * 0.55, middle)
		var push: float = absf(_pushed) if signf(_pushed) == float(side) else 0.0
		at.x += float(side) * push * 5.0
		draw_polyline(PackedVector2Array([at + Vector2(-float(side) * 4.0, -8.0), at + Vector2(float(side) * 4.0, 0.0), at + Vector2(-float(side) * 4.0, 8.0)]), Brand.TITLE.lerp(Color.WHITE, push), 4.0, true)
	if _dots.is_valid():
		var now: Vector2i = _dots.call()
		var center: float = (_left() + ARROW * 0.7 + size.x - ARROW * 0.8) * 0.5
		for index: int in now.y:
			var at := Vector2(center + (float(index) - float(now.y - 1) * 0.5) * 13.0, size.y - 14.0)
			draw_circle(at, 4.0 if index == now.x else 2.8, Brand.TITLE if index == now.x else Color(1.0, 1.0, 1.0, 0.32), true, -1.0, true)


func _go(way: int) -> void:
	_step.call(way)
	_pushed = float(way)
	Options.save()
	refresh()
	Sfx.play("select", -6.0)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if click.pressed:
			grab_focus()
			_go(-1 if click.position.x > _left() and click.position.x < (_left() + size.x) * 0.5 else 1)
		return
	for side: Array in [["ui_left", -1], ["ui_right", 1]]:
		if event.is_action_pressed(side[0] as StringName):
			accept_event()
			# A stick reports every little movement; once per push is enough.
			if not event is InputEventJoypadMotion or Input.is_action_just_pressed(side[0] as StringName):
				_go(side[1] as int)
