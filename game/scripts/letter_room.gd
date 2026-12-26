class_name LetterRoom
extends Node
## In the app: moves the page up while somebody types, so the phone's letters never cover the box. Lives inside Touch.

var _raised: CanvasLayer  # the layer we moved, null = the page itself
var _lift: float = 0.0


func _process(_delta: float) -> void:
	var view: Viewport = get_viewport()
	var field := view.gui_get_focus_owner() as LineEdit
	var pixels: int = DisplayServer.virtual_keyboard_get_height() if field != null and field.is_editing() else 0
	if pixels <= 0:
		_raise(view, null, 0.0)
		return
	var high: float = view.get_visible_rect().size.y
	var unit: float = high / maxf(float(DisplayServer.window_get_size().y), 1.0)
	var bottom: float = (field.get_global_transform_with_canvas() * Vector2(0.0, field.size.y)).y + _lift
	_raise(view, field.get_canvas_layer_node(), Phone.lift(bottom, float(pixels) * unit, high))


func _raise(view: Viewport, layer: CanvasLayer, amount: float) -> void:
	if is_equal_approx(amount, _lift) and (amount == 0.0 or layer == _raised):
		return
	_move(view, _raised, _lift)
	_raised = layer
	_lift = amount
	_move(view, layer, -amount)


func _move(view: Viewport, layer: CanvasLayer, by: float) -> void:
	if is_instance_valid(layer):
		layer.offset.y += by
	elif layer == null:
		view.canvas_transform.origin.y += by
