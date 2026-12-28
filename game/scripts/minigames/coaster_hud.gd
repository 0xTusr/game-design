class_name CoasterHud
extends Control
## Everything Blaster Coaster writes on the screen: the crosshair with its darts, the chain, everybody's points, the duck sign and
## the sock monster's wool. The small pictures are drawn here, in the colours of our brand.

var layer := CanvasLayer.new()
var game: BlasterCoaster
var _font: Font
var _labels: Dictionary[int, Label] = {}
var _grid: GridContainer
var _joy: float = 0.0
var _filmed: bool = false  # the film of the how-to-play screen: only what you aim with, and the duck sign
var _seen_step: int = 1


func setup(of: BlasterCoaster) -> void:
	game = of
	_font = load(BlasterCoaster.FONT)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(self)
	draw.connect(_draw_all)
	_grid = GridContainer.new()
	_grid.position = Vector2(24.0, 16.0)
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 8)
	add_child(_grid)
	Phone.keep_clear(_grid)


func _process(delta: float) -> void:
	_joy = maxf(_joy - 2.2 * delta, 0.0)
	if not layer.visible:  # tests/film.gd puts all text away
		_filmed = true
		layer.visible = true
		_grid.visible = false
	var many: bool = game.riders.size() > 4
	_grid.columns = 4
	for seat: int in game.riders:
		if not _labels.has(seat):
			_labels[seat] = _chip(seat, many)
		var text: String = str(game.riders[seat].points)
		if _labels[seat].text != text:
			_labels[seat].text = text
	for seat: int in _labels.keys():
		if not game.riders.has(seat):
			_labels[seat].queue_free()
			_labels.erase(seat)


## One player's points, on a plate in their colour. Ours has a light edge.
func _chip(seat: int, many: bool) -> Label:
	var label := Label.new()
	var plate := StyleBoxFlat.new()
	var color: Color = game.seat_color(seat)
	plate.bg_color = Color(color.darkened(0.45), 0.92)
	plate.set_corner_radius_all(14)
	plate.set_border_width_all(4)
	var alien: Alien = game.watched()
	plate.border_color = Color.WHITE if alien != null and alien.player_index == seat else color
	plate.content_margin_left = 14.0
	plate.content_margin_right = 14.0
	plate.content_margin_top = 2.0
	plate.content_margin_bottom = 2.0
	label.add_theme_stylebox_override("normal", plate)
	label.add_theme_font_size_override("font_size", 27 if many else 34)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_color_override("font_outline_color", Brand.OUTLINE)
	label.custom_minimum_size.x = 84.0 if many else 98.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grid.add_child(label)
	return label


func _draw_all() -> void:
	var rider: BlasterCoaster.Rider = game.watched_rider()
	if rider == null or game.phase != Minigame.Phase.PLAYING:
		return
	var time: float = game.now()
	_draw_eyelids(game.drowsy(time))
	_draw_gold(time)
	_draw_crosshair(rider, time)
	if not _filmed:
		_draw_meter(rider)
		_draw_boss(time)
	_draw_duck_sign(rider, time)


## Sleepy: two soft lids from above and below.
func _draw_eyelids(much: float) -> void:
	if much <= 0.01:
		return
	var high: float = size.y * 0.30 * much
	var dark := Color(0.13, 0.12, 0.33, 0.86)
	for top: bool in [true, false]:
		var lid := PackedVector2Array()
		for step: int in 25:
			var part: float = float(step) / 24.0
			var edge: float = high * (0.55 + 0.45 * absf(part * 2.0 - 1.0) ** 2.0)
			lid.append(Vector2(size.x * part, edge if top else size.y - edge))
		lid.append(Vector2(size.x, 0.0 if top else size.y))
		lid.append(Vector2(0.0, 0.0 if top else size.y))
		draw_colored_polygon(lid, dark)
	_word("Z z z", Vector2(size.x * 0.5, size.y * 0.32), 54, Color(0.75, 0.83, 1.0, much))


## An arrow (or a frame) for the golden star: it is there for three seconds.
func _draw_gold(time: float) -> void:
	for index: int in game._open:
		if game.ride.targets[index].kind != CoasterRide.Kind.GOLD:
			continue
		var at: Vector2 = game.on_screen(game.ride.place_of(index, time))
		if at.x > -500.0:
			var wide: float = 58.0 + 6.0 * sin(time * 10.0)
			for corner: int in 4:
				var way := Vector2(1.0 if corner % 2 == 0 else -1.0, 1.0 if corner < 2 else -1.0)
				var tip: Vector2 = at + way * wide
				draw_polyline(PackedVector2Array([tip - Vector2(way.x * 20.0, 0.0), tip, tip - Vector2(0.0, way.y * 20.0)]), Brand.OUTLINE, 9.0)
				draw_polyline(PackedVector2Array([tip - Vector2(way.x * 20.0, 0.0), tip, tip - Vector2(0.0, way.y * 20.0)]), Brand.GOLD, 5.0)


## A ring with a dot. Round it as many ticks as there are darts; empty, they come back one after the other.
func _draw_crosshair(rider: BlasterCoaster.Rider, time: float) -> void:
	var at: Vector2 = game.crosshair(rider)
	var on: bool = game.aimed_at(rider) >= 0
	var ducked: bool = game.is_ducking(rider, time)
	var color: Color = Brand.GOLD if on else Color.WHITE
	var warned: bool = game.duck_warning(time) >= 0.0
	if ducked or warned:
		color = Color(1.0, 1.0, 1.0, 0.3)
	var radius: float = (20.0 if on else 24.0) + 7.0 * rider.kick
	draw_arc(at, radius, 0.0, TAU, 40, Color(Brand.OUTLINE, 0.35 if warned else 1.0), 9.0, true)
	draw_arc(at, radius, 0.0, TAU, 40, color, 4.5, true)
	draw_circle(at, 5.5, Brand.OUTLINE)
	draw_circle(at, 3.2, color)
	var full: int = game.magazine
	var loaded: float = rider.darts if rider.reload <= 0.0 else float(full) * (1.0 - rider.reload / game.reload_seconds)
	var step: float = TAU / float(full)
	for index: int in full:
		var angle: float = -PI / 2.0 + step * (float(index) + 0.5)
		var have: bool = float(index) < loaded - 0.01
		var tick: Color = Color(1.0, 1.0, 1.0, 0.25)
		if have:
			tick = Brand.ORANGE if rider.reload <= 0.0 else Color(Brand.BAD, 0.8)
		var way := Vector2.from_angle(angle)
		draw_line(at + way * 34.0, at + way * 44.0, Brand.OUTLINE, 9.0, true)
		draw_line(at + way * 35.0, at + way * 43.0, tick, 5.0, true)
	if rider.reload > 0.0:
		_word("reload", at + Vector2(0.0, 72.0), 22, Brand.BAD)


## Chain and darts, each with its picture. Bottom right, or on a phone (where the buttons are) under the points.
func _draw_meter(rider: BlasterCoaster.Rider) -> void:
	var step: int = game.multiplier(rider)
	if step > _seen_step:
		_joy = 1.0
		Sfx.play("score", -6.0, 0.9 + 0.15 * float(step))
	_seen_step = step
	var box := Rect2(size.x - 262.0, size.y - 112.0, 240.0, 92.0)
	if Touch.on:
		box.position = Vector2(_grid.position.x, 82.0 if game.riders.size() <= 4 else 124.0)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Brand.PLATE.lerp(Color(Brand.GOLD, 0.9), 0.5 * _joy)
	plate.set_corner_radius_all(18)
	draw_style_box(plate, box)
	_draw_links(box.position + Vector2(34.0, 30.0), [Brand.SOFT, Brand.BLUE, Brand.GOLD][step - 1] as Color)
	var big: String = "x%d" % (step * (2 if game.is_double(game.now()) else 1))
	draw_string(_font, box.position + Vector2(64.0, 43.0), big, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 36 + int(8.0 * _joy), [Color.WHITE, Brand.BLUE, Brand.GOLD][step - 1] as Color)
	var from: int = [0, game.chain_double, game.chain_triple][step - 1]
	var to: int = [game.chain_double, game.chain_triple, game.chain_triple][step - 1]
	var note: String = "%d in a row" % rider.chain
	draw_string(_font, box.position + Vector2(120.0, 28.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Brand.SOFT)
	var part: float = 1.0 if to <= from else clampf(float(rider.chain - from) / float(to - from), 0.0, 1.0)
	var bar := Rect2(box.position + Vector2(120.0, 36.0), Vector2(104.0, 9.0))
	draw_rect(bar, Color(1.0, 1.0, 1.0, 0.18))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * part, bar.size.y)), Brand.GOLD if step > 1 else Brand.BLUE)
	# The darts themselves.
	var loaded: float = rider.darts if rider.reload <= 0.0 else 0.0
	for index: int in game.magazine:
		var at: Vector2 = box.position + Vector2(18.0 + 212.0 * float(index) / float(game.magazine), 76.0)
		_draw_dart(at, float(index) < loaded - 0.01)


## Foam with a round nose, pointing up.
func _draw_dart(at: Vector2, there: bool) -> void:
	var foam: Color = Brand.ORANGE if there else Color(1.0, 1.0, 1.0, 0.16)
	draw_rect(Rect2(at + Vector2(-4.0, -9.0), Vector2(8.0, 16.0)), foam)
	draw_circle(at + Vector2(0.0, -10.0), 5.2, Brand.BLUE if there else Color(1.0, 1.0, 1.0, 0.16))


## Two links of a chain.
func _draw_links(at: Vector2, color: Color) -> void:
	for side: float in [-1.0, 1.0]:
		draw_set_transform(at + Vector2(side * 8.0, -side * 4.0), -0.45, Vector2(1.35, 0.85))
		draw_arc(Vector2.ZERO, 9.5, 0.0, TAU, 24, Brand.OUTLINE, 9.0, true)
		draw_arc(Vector2.ZERO, 9.5, 0.0, TAU, 24, color, 5.0, true)
	draw_set_transform(Vector2.ZERO)


func _draw_boss(time: float) -> void:
	if time < game.ride.boss_from or time > game.ride.boss_till + 0.5 or game.boss_left <= 0:
		return
	var wide: float = 380.0
	var box := Rect2((size.x - wide) / 2.0, 122.0, wide, 20.0)
	var back := StyleBoxFlat.new()
	back.bg_color = Brand.WELL
	back.set_corner_radius_all(12)
	draw_style_box(back, box.grow(5.0))
	var part: float = float(game.boss_left) / float(game.boss_all)
	var wool := StyleBoxFlat.new()
	wool.bg_color = Brand.PURPLE.lightened(0.15)
	wool.set_corner_radius_all(9)
	if part > 0.03:
		draw_style_box(wool, Rect2(box.position, Vector2(wide * part, box.size.y)))
	_word("SOCK MONSTER", Vector2(size.x / 2.0, 172.0), 24, Brand.TITLE)


## A yellow diamond with somebody ducking under a bar, and a ring that runs out. Red = now.
func _draw_duck_sign(rider: BlasterCoaster.Rider, time: float) -> void:
	var left: float = game.duck_warning(time)
	if left < 0.0:
		return
	var at := Vector2(size.x / 2.0, 196.0)
	var ready: bool = game.is_ducking(rider, time) and left < game.duck_seconds
	var now: bool = left < game.duck_seconds * 0.8
	var color: Color = Brand.GREEN if ready else (Brand.ORANGE if now else Brand.GOLD)
	var wide: float = 62.0 * (1.0 + 0.07 * sin(time * 16.0))
	for grow: Array in [[wide + 9.0, Brand.OUTLINE], [wide, color]]:
		var half: float = grow[0]
		draw_colored_polygon(PackedVector2Array([at + Vector2(0.0, -half), at + Vector2(half, 0.0), at + Vector2(0.0, half), at + Vector2(-half, 0.0)]), grow[1] as Color)
	# The bar, an arrow down, and a round head in its car.
	draw_line(at + Vector2(-34.0, -14.0), at + Vector2(34.0, -14.0), Brand.INK, 8.0)
	draw_circle(at + Vector2(0.0, 12.0), 10.0, Brand.INK)
	draw_rect(Rect2(at + Vector2(-17.0, 20.0), Vector2(34.0, 9.0)), Brand.INK)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-9.0, -36.0), at + Vector2(9.0, -36.0), at + Vector2(0.0, -22.0)]), Brand.INK)
	_word("DUCK!", at + Vector2(0.0, 98.0), 44, color.lightened(0.2))
	var bar := Rect2(at + Vector2(-70.0, 112.0), Vector2(140.0, 10.0))
	draw_rect(bar.grow(3.0), Brand.OUTLINE)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(left / game.warn_seconds, 0.0, 1.0), bar.size.y)), color)


## A word round a point, readable on anything.
func _word(text: String, at: Vector2, high: int, color: Color) -> void:
	var wide: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, high).x
	var from: Vector2 = at - Vector2(wide / 2.0, 0.0)
	draw_string_outline(_font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, high, maxi(high / 4, 6), Color(Brand.OUTLINE, color.a))
	draw_string(_font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, high, color)
