class_name ProgressToast
extends CanvasLayer
## After a game, only on your own screen: the points it brought, the bar that fills up, and a new badge if there is one.

const WIDE: float = 440.0

@export var badge_seconds: float = 2.6


static func say(news: Progress.News, parent: Node) -> ProgressToast:
	var made := ProgressToast.new()
	made.layer = 6
	parent.add_child(made)
	made._run(news)
	return made


func _run(news: Progress.News) -> void:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", ControlsBar.chip(12.0))
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 58)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var bar: LevelBar = LevelBar.make(WIDE)
	column.add_child(bar)
	bar.run(news.before, news.before)
	card.modulate.a = 0.0
	var tween: Tween = create_tween()
	tween.tween_interval(0.8)  # first who won
	tween.tween_property(card, "modulate:a", 1.0, 0.25)
	tween.tween_callback(bar.run.bind(news.before, news.before + news.points))
	for badge: String in news.badges:
		tween.tween_callback(_badge.bind(column, badge)).set_delay(0.35)


func _badge(column: VBoxContainer, badge: String) -> void:
	if column.get_child_count() > 2:  # two at once are enough to read
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var face := TextureRect.new()
	face.texture = Progress.picture_of(badge)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.custom_minimum_size = Vector2(58.0, 58.0)
	row.add_child(face)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -4)
	for line: Array in [["New badge: %s" % Progress.BADGES[badge][0], 21, Brand.TITLE], [Progress.BADGES[badge][1], 16, Brand.SOFT]]:
		var label: Label = UiKit.label(line[0] as String, line[1] as int, line[2] as Color)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		words.add_child(label)
	row.add_child(words)
	column.add_child(row)
	column.move_child(row, 0)
	Sfx.play("score", -2.0, 1.15)
