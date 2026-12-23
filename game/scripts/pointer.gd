extends Node
## Autoload "Pointer": hides the mouse pointer from whoever plays with a controller or the keyboard, and in a game also when the
## mouse just lies there. A real move or a click brings it back.

## Seconds without the mouse in a game before the pointer goes.
const PATIENCE: float = 2.0
## A controller that rumbles on the table shakes the mouse a little. That is not somebody reaching for it.
const REAL_MOVE: float = 12.0
const FORGET_AFTER: float = 0.4
const STICK: float = 0.4

var shown: bool = true

var _still: float = 0.0
var _moved: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_still += delta
	if _still > FORGET_AFTER:
		_moved = 0.0
	if _still > PATIENCE and shown and not get_tree().paused and get_tree().current_scene is Minigame:
		_show(false)


func _input(event: InputEvent) -> void:
	var move := event as InputEventMouseMotion
	var stick := event as InputEventJoypadMotion
	if move != null:
		if move.relative.is_zero_approx():  # browsers send one when the pointer changes
			return
		_still = 0.0
		_moved += move.relative.length()
		if _moved >= REAL_MOVE:
			_show(true)
	elif event is InputEventMouseButton:
		_still = 0.0
		_show(true)
	elif event.is_pressed() and (event is InputEventKey or event is InputEventJoypadButton) or stick != null and absf(stick.axis_value) > STICK:
		_moved = 0.0
		_show(false)


func _show(on: bool) -> void:
	if on != shown:
		shown = on
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN
