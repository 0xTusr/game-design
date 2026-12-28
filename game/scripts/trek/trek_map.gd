class_name TrekMap
extends Control
## The small map in the corner: all tiles, the light, and a dot for everybody.

const WIDE := Vector2(268.0, 158.0)
const EDGE: float = 16.0

var game: TrekBoard
var _low: Vector2
var _scale: float = 1.0
var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = WIDE
	position = Vector2(-WIDE.x - 14.0, 14.0)
	offset_left = -WIDE.x - 14.0
	offset_right = -14.0
	offset_top = 14.0
	offset_bottom = 14.0 + WIDE.y
	Phone.keep_clear(self)
	var box := Rect2(_flat(game.data.tiles[0].at), Vector2.ZERO)
	for tile: TileNodeData in game.data.tiles:
		box = box.expand(_flat(tile.at))
	_scale = minf((WIDE.x - EDGE * 2.0) / box.size.x, (WIDE.y - EDGE * 2.0) / box.size.y)
	_low = box.get_center() - WIDE / 2.0 / _scale


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _spot(at: Vector3) -> Vector2:
	return (_flat(at) - _low) * _scale


func _process(delta: float) -> void:
	_clock += delta
	if visible:
		queue_redraw()


func _draw() -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = Brand.PANEL
	back.set_corner_radius_all(18)
	draw_style_box(back, Rect2(Vector2.ZERO, WIDE))
	for tile: TileNodeData in game.data.tiles:
		for next: int in tile.next:
			draw_line(_spot(tile.at), _spot(game.data.tiles[next].at), Color(1.0, 1.0, 1.0, 0.35), 2.0)
	for tile: int in game.data.tiles.size():
		var kind: TileNodeData.Kind = game.kind_of(tile)
		var spot: Vector2 = _spot(game.data.tiles[tile].at)
		if kind == TileNodeData.Kind.SHOP:  # shops are square, so you find them
			draw_rect(Rect2(spot - Vector2.ONE * 6.5, Vector2.ONE * 13.0), Color("2b1d4f"))
			draw_rect(Rect2(spot - Vector2.ONE * 5.0, Vector2.ONE * 10.0), game.data.theme.tile_colors[kind])
		else:
			draw_circle(spot, 3.8, game.data.theme.tile_colors[kind])
	for goal: int in game.goals:
		if goal >= 0:
			var at: Vector2 = _spot(game.data.tiles[goal].at)
			draw_circle(at, 9.0 + 2.0 * sin(_clock * 5.0), Color(game.data.theme.light, 0.45))
			draw_circle(at, 5.5, game.data.theme.light)
	for seat: int in game.here():
		var alien: Alien = game.alien_of(seat)
		var at: Vector2 = _spot(alien.picture_position())
		draw_circle(at, 6.5 if seat == game.turns.whose() else 5.0, Color.WHITE)
		draw_circle(at, 5.0 if seat == game.turns.whose() else 3.6, game.seat_color(seat))
