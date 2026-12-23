class_name PadGlyph
extends Control
## One controller button, drawn in code: PS5 shapes or Xbox letters (Options.ps5_buttons).

const PS5: Dictionary[String, String] = {
	"jump": "cross", "lunge": "circle", "shove": "square", "grab": "R2",
	"throw": "R1", "block": "L2", "move": "L stick", "pause": "Options",
}
const XBOX: Dictionary[String, String] = {
	"jump": "A", "lunge": "B", "shove": "X", "grab": "RT", "throw": "RB", "block": "LT", "move": "L stick", "pause": "Menu",
}
const COLORS: Dictionary[String, Color] = {
	"cross": Color("8fb4ff"), "circle": Color("ff7d7d"), "square": Color("ff9fdc"), "triangle": Color("63e0b8"),
	"A": Color("7fd06a"), "B": Color("ff7d7d"), "X": Color("8fb4ff"), "Y": Color("ffd34d"),
}
const FACE := Color("2b2050")
const HEIGHT: float = 28.0
const FONT_SIZE: int = 17

var _name: String = ""


func _init(action: String) -> void:
	_name = (PS5 if Options.ps5_buttons else XBOX)[action]
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	var width: float = HEIGHT
	if _name.length() > 1 and not COLORS.has(_name):
		width = get_theme_default_font().get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 18.0
	custom_minimum_size = Vector2(width, HEIGHT)


func _draw() -> void:
	var middle: Vector2 = size / 2.0
	var ink: Color = COLORS.get(_name, Color.WHITE)
	if COLORS.has(_name):
		draw_circle(middle, HEIGHT / 2.0, FACE, true, -1.0, true)
	else:
		var pill := StyleBoxFlat.new()
		pill.bg_color = FACE
		pill.set_corner_radius_all(9)
		draw_style_box(pill, Rect2(Vector2.ZERO, size))
	var r: float = 7.0
	match _name:
		"cross":
			draw_line(middle + Vector2(-r, -r) * 0.85, middle + Vector2(r, r) * 0.85, ink, 2.8, true)
			draw_line(middle + Vector2(-r, r) * 0.85, middle + Vector2(r, -r) * 0.85, ink, 2.8, true)
		"circle":
			draw_arc(middle, r, 0.0, TAU, 32, ink, 2.6, true)
		"square":
			var q: float = r * 0.88
			draw_polyline([middle + Vector2(-q, -q), middle + Vector2(q, -q), middle + Vector2(q, q), middle + Vector2(-q, q), middle + Vector2(-q, -q - 1.3)], ink, 2.6, true)
		"triangle":
			var top: Vector2 = middle + Vector2(0.0, -r * 1.05)
			draw_polyline([top, middle + Vector2(r, r * 0.7), middle + Vector2(-r, r * 0.7), top, top.lerp(middle + Vector2(r, r * 0.7), 0.15)], ink, 2.6, true)
		_:
			var font: Font = get_theme_default_font()
			var wide: float = font.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			draw_string(font, Vector2(middle.x - wide / 2.0, middle.y + FONT_SIZE * 0.36), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, ink)
