class_name Stepper
extends Button
## A choice on one button: "<  3 CPUs  >". Left and right on the keyboard or controller go down and up,
## a click on the left or right half does the same, and pressing it goes up.

var _say: Callable
var _step: Callable


## `say` gives the text for now, `step` gets -1 or 1.
static func make(say: Callable, step: Callable, color: Color = Color("4a3d86")) -> Stepper:
	var made := Stepper.new()
	made._say = say
	made._step = step
	UiKit.dress(made, color)
	made.custom_minimum_size = Vector2(0.0, 44.0)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.add_theme_font_size_override("font_size", 19)
	made.pressed.connect(made._go.bind(1))
	made.refresh()
	return made


func refresh() -> void:
	text = "‹   %s   ›" % str(_say.call())


func _go(way: int) -> void:
	_step.call(way)
	Options.save()
	refresh()
	Sfx.play("select", -6.0)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if click.pressed:
			grab_focus()
			_go(-1 if click.position.x < size.x * 0.5 else 1)
		return
	for side: Array in [["ui_left", -1], ["ui_right", 1]]:
		if event.is_action_pressed(side[0] as StringName):
			accept_event()
			# A stick reports every little movement; once per push is enough.
			if not event is InputEventJoypadMotion or Input.is_action_just_pressed(side[0] as StringName):
				_go(side[1] as int)
