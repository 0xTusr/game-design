class_name LevelBar
extends Control
## "LEVEL 4" in a round badge, the title, and a bar on the way to the next level. `run(from, to)` lets it fill up.

const HIGH: float = 62.0

var _shown: float = 0.0
var _goal: float = 0.0
var _speed: float = 1.0
var _pop: float = 0.0


static func make(wide: float) -> LevelBar:
	var made := LevelBar.new()
	made.custom_minimum_size = Vector2(wide, HIGH)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Progress.load_once()
	made._shown = float(Progress.points)
	made._goal = made._shown
	return made


func run(from: int, to: int, seconds: float = 1.4) -> void:
	_shown = float(from)
	_goal = float(to)
	_speed = float(to - from) / seconds


func _process(delta: float) -> void:
	_pop = move_toward(_pop, 0.0, delta * 2.5)
	if _shown < _goal:
		var before: int = Progress.level_at(int(_shown)).x
		_shown = move_toward(_shown, _goal, _speed * delta)
		if Progress.level_at(int(_shown)).x > before:
			_pop = 1.0
			Sfx.play("win", -8.0, 1.2)
	elif _pop <= 0.0:
		return
	queue_redraw()


func _draw() -> void:
	var bold: Font = preload("res://assets/fonts/fredoka_bold.tres")
	var now: Vector2i = Progress.level_at(int(_shown))
	var need: int = Progress.step_of(now.x)
	var half: float = HIGH * 0.5
	var bar := StyleBoxFlat.new()
	bar.set_corner_radius_all(11)
	bar.bg_color = Brand.WELL
	var where := Rect2(HIGH + 10.0, half + 4.0, size.x - HIGH - 10.0, 22.0)
	draw_style_box(bar, where)
	var part: float = clampf((_shown - floorf(_shown) + float(now.y)) / float(need), 0.0, 1.0)
	if part > 0.02:
		bar.bg_color = Brand.GOLD
		draw_style_box(bar, Rect2(where.position, Vector2(maxf(where.size.x * part, 22.0), where.size.y)))
	draw_string(bold, Vector2(HIGH + 12.0, half - 6.0), Progress.title_of(now.x), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, Color.WHITE)
	var count: String = "%d / %d" % [now.y, need]
	draw_string(bold, Vector2(size.x - bold.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17).x - 2.0, half - 6.0), count, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Brand.SOFT)
	var big: float = 1.0 + 0.25 * sin(PI * _pop)
	draw_set_transform(Vector2(half, half), 0.0, Vector2.ONE * big)
	draw_circle(Vector2.ZERO, half, Brand.INK, true, -1.0, true)
	draw_circle(Vector2.ZERO, half - 4.0, Brand.PICKED, true, -1.0, true)
	var word: String = str(now.x)
	draw_string(bold, Vector2(-bold.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30).x * 0.5, 14.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 30, Color.WHITE)
	draw_string(bold, Vector2(-bold.get_string_size("LEVEL", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9).x * 0.5, -13.0), "LEVEL", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9, Brand.TITLE)
	draw_set_transform(Vector2.ZERO)
