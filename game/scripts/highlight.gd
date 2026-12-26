extends CanvasLayer
## Autoload "Highlight": the one frame that shows where you are in every menu. It glides from choice to choice and is the same for
## a controller, the keyboard and the mouse (what the mouse is on is what you are on). A thumb needs no frame, so there it is gone.
## No button draws a mark of its own: a new screen gets this for free.

## Seconds the frame needs for the way to the next choice.
@export_range(0.02, 0.4, 0.01) var glide_seconds: float = 0.09
## How far it stands off the button, how thick it is, and how much it breathes.
@export var gap: float = 5.0
@export var thick: float = 5.0
@export var breath: float = 1.6

## The last step was made with the mouse: then a list does not scroll by itself.
var by_mouse: bool = false

var _paper: Control
var _on: Control
var _where: Rect2
var _corner: float = 14.0
var _age: float = 0.0
var _hit: float = 0.0  # a small bounce after a press
var _line := StyleBoxFlat.new()
var _dark := StyleBoxFlat.new()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_paper = Control.new()
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.draw.connect(_draw_frame)
	add_child(_paper)
	for box: StyleBoxFlat in [_line, _dark] as Array[StyleBoxFlat]:
		box.draw_center = false
	_line.border_color = Brand.CREAM
	_dark.border_color = Brand.INK
	visible = false


func _input(event: InputEvent) -> void:
	var move := event as InputEventMouseMotion
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
		by_mouse = false
	elif event is InputEventMouseButton and event.is_pressed():
		by_mouse = true
	if event.is_action_pressed("ui_accept"):
		_hit = 1.0
	if move == null or Touch.on or move.relative.is_zero_approx():
		return
	var under := get_viewport().gui_get_hovered_control() as BaseButton
	var now: Control = get_viewport().gui_get_focus_owner()
	if under != null and under != now and now != null and not now is LineEdit and under.focus_mode == Control.FOCUS_ALL and not under.disabled:
		by_mouse = true
		under.grab_focus()


func _process(delta: float) -> void:
	var now: Control = get_viewport().gui_get_focus_owner()
	visible = now != null and now.is_visible_in_tree() and not Touch.on
	if not visible:
		_on = null
		return
	var goal: Rect2 = _place_of(now)
	if goal.size.x < 8.0 or goal.size.y < 8.0:  # scrolled out of sight
		visible = false
		return
	if _on == null:
		_where = goal
	_age = 0.0 if now != _on else _age + delta
	_on = now
	var part: float = 1.0 - exp(-delta * 3.0 / glide_seconds)
	_where.position = _where.position.lerp(goal.position, part)
	_where.size = _where.size.lerp(goal.size, part)
	_corner = lerpf(_corner, _corner_of(now), part)
	_hit = move_toward(_hit, 0.0, delta * 5.0)
	_paper.queue_redraw()


## Where on the screen it is; inside a list only the part of it that shows.
func _place_of(what: Control) -> Rect2:
	var bar := what as TabBar
	var own := Rect2(Vector2.ZERO, what.size)
	if bar != null and bar.current_tab >= 0:
		own = bar.get_tab_rect(bar.current_tab)
	var place: Rect2 = what.get_global_transform_with_canvas() * own
	var above: Node = what.get_parent()
	while above != null and not above is ScrollContainer:
		above = above.get_parent()
	if above != null:
		var list := above as ScrollContainer
		place = place.intersection((list.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, list.size)).grow(2.0))
	return place


func _corner_of(what: Control) -> float:
	var face := what.get_theme_stylebox("normal") as StyleBoxFlat if what.has_theme_stylebox("normal") else null
	return float(face.corner_radius_top_left) if face != null else 12.0


func _draw_frame() -> void:
	var wave: float = breath * (0.5 - 0.5 * cos(_age * 4.4)) - 4.0 * _hit
	for ring: Array in [[_dark, gap + thick + 2.5 + wave, 4.0], [_line, gap + thick + wave, thick]]:
		var box: StyleBoxFlat = ring[0]
		var out: float = ring[1]
		box.set_border_width_all(ceili(ring[2] as float))
		box.set_corner_radius_all(int(_corner + out))
		_paper.draw_style_box(box, _where.grow(out - (ring[2] as float) * 0.5))
