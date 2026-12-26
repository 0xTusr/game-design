class_name ToyCard
extends Button
## A big card with a picture and a name: a game, a hat, an alien, a badge. The one way we show things to choose from.
## `say_state` gives what it looks like now (State); a purple card with a tick is the one that counts.

enum State { PLAIN, PICKED, OFF, GONE }

const TICK_SIZE: float = 30.0

static var _small: ShaderMaterial

var picture: Texture2D
## A colour instead of a picture.
var paint: Color = Color.TRANSPARENT
var state: State = State.PLAIN
## A small word on the picture, top left.
var tag: String = ""

var _say_state: Callable
var _cover: bool = false
var _title: Label
var _frame: Panel
var _image: TextureRect


## `cover`: the picture fills the card up to its edge (a view of a game), otherwise the thing stands on it.
static func make(title: String, what: Texture2D, big: Vector2, say_state: Callable, press: Callable, cover: bool = false) -> ToyCard:
	var made := ToyCard.new()
	made.custom_minimum_size = big
	made.picture = what
	made._cover = cover
	made._say_state = say_state
	made._build(title)
	made.pressed.connect(func() -> void:
		Sfx.play("select", -6.0)
		if press.is_valid():
			press.call())
	made.refresh()
	return made


func _build(title: String) -> void:
	var high: float = 30.0
	var margin: float = 6.0 if _cover else 8.0
	_frame = Panel.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW if _cover else CanvasItem.CLIP_CHILDREN_DISABLED
	var well := StyleBoxFlat.new()
	well.bg_color = Brand.WELL if _cover else Color(1.0, 1.0, 1.0, 0.09)
	well.set_corner_radius_all(12)
	_frame.add_theme_stylebox_override("panel", well)
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.offset_left = margin
	_frame.offset_top = margin
	_frame.offset_right = -margin
	_frame.offset_bottom = -high - 5.0
	add_child(_frame)
	_image = TextureRect.new()
	_image.texture = picture
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if _cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 0 if _cover else 4)
	if _cover:  # a big picture made small without shimmering
		if _small == null:
			_small = ShaderMaterial.new()
			_small.shader = preload("res://shaders/small_picture.gdshader")
		_image.material = _small
	_frame.add_child(_image)
	_title = UiKit.label(title, 17, Color.WHITE)
	_title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_title.offset_top = -high - 6.0
	_title.offset_bottom = -7.0
	_title.offset_left = 4.0
	_title.offset_right = -4.0
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.clip_text = true
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_title)
	var over := Control.new()  # tick and tag lie on the picture
	over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(_draw_over.bind(over))
	over.name = "Over"
	add_child(over)


func rename(title: String) -> void:
	_title.text = title


func refresh() -> void:
	state = _say_state.call() if _say_state.is_valid() else State.PLAIN
	UiKit.dress(self, Brand.PICKED if state == State.PICKED else Brand.CHOICE if state != State.OFF else Brand.shade(Brand.CHOICE, 0.42), 16)
	var quiet: Color = Color(0.45, 0.43, 0.58) if state == State.OFF else Color(1.0, 1.0, 1.0, 0.35) if state == State.GONE else Color.WHITE
	_image.modulate = quiet
	_title.modulate = Color.WHITE if state in [State.PLAIN, State.PICKED] else Color(1.0, 1.0, 1.0, 0.62)
	var over := get_node_or_null("Over") as Control
	if over != null:
		over.queue_redraw()


func _draw_over(over: Control) -> void:
	if paint.a > 0.0:
		var middle: Vector2 = Vector2(size.x, size.y - 27.0) * 0.5
		var wide: float = minf(size.x, size.y - 35.0) * 0.36
		over.draw_circle(middle + Vector2(0.0, 4.0), wide, Color(Brand.OUTLINE, 0.55), true, -1.0, true)
		over.draw_circle(middle, wide, Color(paint, 0.4 if state == State.GONE else 1.0), true, -1.0, true)
		over.draw_circle(middle + Vector2(-wide * 0.34, -wide * 0.36), wide * 0.17, Color(1.0, 1.0, 1.0, 0.5), true, -1.0, true)
	elif picture == null and not _cover:  # nothing on: a crossed ring
		var middle: Vector2 = Vector2(size.x, size.y - 27.0) * 0.5
		var wide: float = minf(size.x, size.y - 35.0) * 0.27
		over.draw_arc(middle, wide, 0.0, TAU, 48, Brand.SOFT, 6.0, true)
		over.draw_line(middle + Vector2(-0.7, -0.7) * wide, middle + Vector2(0.7, 0.7) * wide, Brand.SOFT, 6.0, true)
	if state == State.PICKED:
		var at := Vector2(size.x - 20.0, 20.0)
		over.draw_circle(at, TICK_SIZE * 0.5 + 2.5, Brand.INK, true, -1.0, true)
		over.draw_circle(at, TICK_SIZE * 0.5, Brand.GREEN, true, -1.0, true)
		over.draw_polyline(PackedVector2Array([at + Vector2(-7.0, 0.0), at + Vector2(-2.0, 5.5), at + Vector2(7.5, -5.5)]), Brand.INK, 4.5, true)
	if not tag.is_empty():
		var font: Font = get_theme_default_font()
		var long: float = font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14).x
		var chip := StyleBoxFlat.new()
		chip.bg_color = Brand.INK
		chip.set_corner_radius_all(9)
		over.draw_style_box(chip, Rect2(10.0, 10.0, long + 16.0, 22.0))
		over.draw_string(font, Vector2(18.0, 26.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Brand.TITLE)


## Cards in rows, as many next to each other as `columns`.
static func grid(cards: Array, columns: int, gap: int = 12) -> GridContainer:
	var made := GridContainer.new()
	made.columns = columns
	made.add_theme_constant_override("h_separation", gap)
	made.add_theme_constant_override("v_separation", gap)
	for card: Control in cards:
		made.add_child(card)
	return made


## A list that is longer than the screen: it follows whoever has no mouse, and a thumb or a wheel moves it.
static func scroller(what: Control, big: Vector2) -> ScrollContainer:
	var list := ScrollContainer.new()
	list.custom_minimum_size = big
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var room := MarginContainer.new()  # so the frame has a place round the first and the last
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		room.add_theme_constant_override(side, 14)
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_child(what)
	list.add_child(room)
	var bar: VScrollBar = list.get_v_scroll_bar()
	for face: Array in [["scroll", Brand.WELL], ["grabber", Brand.PICKED], ["grabber_highlight", Brand.PICKED.lightened(0.15)], ["grabber_pressed", Brand.PICKED.lightened(0.25)]]:
		var box := StyleBoxFlat.new()
		box.bg_color = face[1] as Color
		box.set_corner_radius_all(6)
		box.content_margin_left = 6.0
		box.content_margin_right = 6.0
		bar.add_theme_stylebox_override(face[0] as String, box)
	return list


## Bring this one into view, gently.
static func show_in(list: ScrollContainer, card: Control) -> void:
	if Highlight.by_mouse:
		return
	var top: float = card.get_global_rect().position.y - list.get_global_rect().position.y - 14.0
	var low: float = top + card.size.y + 28.0 - list.size.y
	var way: float = top if top < 0.0 else maxf(low, 0.0)
	if absf(way) < 1.0:
		return
	var tween: Tween = list.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(list, "scroll_vertical", list.scroll_vertical + roundi(way), 0.16)
