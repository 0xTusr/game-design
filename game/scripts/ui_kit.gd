class_name UiKit
extends RefCounted
## The look of buttons and panels, and the settings rows shared by the menu and the pause screen.


static func button(text: String, handler: Callable, color: Color = Brand.CHOICE) -> Button:
	var made := Button.new()
	made.text = text
	made.custom_minimum_size = Vector2(0.0, 46.0)
	made.add_theme_font_size_override("font_size", 20)
	dress(made, color)
	made.pressed.connect(func() -> void:
		Sfx.play("select", -6.0)
		if handler.is_valid():
			handler.call())
	return made


static func dress(made: Button, color: Color, corner: int = 14) -> void:
	for face: Array in [["normal", color], ["hover", color.lightened(0.14)], ["pressed", Brand.shade(color, 0.14)], ["disabled", Brand.shade(color, 0.5)]]:
		var box: StyleBoxFlat = _face(face[1] as Color)
		box.set_corner_radius_all(corner)
		# A thick lower edge, like a key you can push: pressed, the edge is on top instead.
		var down: bool = face[0] == "pressed"
		box.border_color = Brand.shade(face[1] as Color)
		box.border_width_bottom = 0 if down else 5
		box.border_width_top = 4 if down else 0
		box.content_margin_top = 7.0 if down else 2.0
		box.content_margin_bottom = 2.0 if down else 7.0
		made.add_theme_stylebox_override(face[0] as String, box)
	made.add_theme_stylebox_override("focus", StyleBoxEmpty.new())  # the Highlight shows where you are
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		made.add_theme_color_override(state, Brand.on(color))


## A big choice: a name with a line under it that says what you get.
static func choice(text: String, line: String, handler: Callable, color: Color) -> Button:
	var made: Button = button("", handler, color)
	dress(made, color, 24)
	made.custom_minimum_size = Vector2(0.0, 88.0)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -4)
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(label(text, 34, Brand.on(color)))
	words.add_child(label(line, 17, Brand.on(color)))
	made.add_child(words)
	return made


## The same with a picture on top.
static func card(text: String, line: String, picture: Texture2D, handler: Callable, color: Color) -> Button:
	const WIDE: float = 296.0
	const HIGH: float = 166.0
	var made: Button = button("", handler, color)
	dress(made, color, 22)
	made.custom_minimum_size = Vector2(WIDE + 16.0, HIGH + 86.0)
	var frame := Panel.new()
	var round_box := StyleBoxFlat.new()
	round_box.set_corner_radius_all(16)
	frame.add_theme_stylebox_override("panel", round_box)
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	frame.position = Vector2(8.0, 8.0)
	frame.size = Vector2(WIDE, HIGH)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(frame)
	var image := TextureRect.new()
	image.texture = picture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_child(image)
	for row: Array in [[text, 26, HIGH + 10.0, Brand.on(color)], [line, 15, HIGH + 47.0, Brand.on(color)]]:
		var words: Label = label(row[0] as String, row[1] as int, row[3] as Color)
		words.position = Vector2(8.0, row[2] as float)
		words.size.x = WIDE
		made.add_child(words)
	return made


static func label(text: String, size: int, color: Color) -> Label:
	var made := Label.new()
	made.text = text
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", color)
	return made


## Rules, one below the other: the first line says what it is about, the others are points with a dot, their second line under the first.
static func write_points(into: VBoxContainer, text: String, wide: float) -> void:
	for old: Node in into.get_children():
		into.remove_child(old)
		old.queue_free()
	var said: PackedStringArray = text.split("\n", false)
	for index: int in said.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var line: Label = label(said[index], 19 if index == 0 else 16, Color.WHITE if index == 0 else Brand.SOFT)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = wide - (0.0 if index == 0 else 18.0)
		if index > 0:
			var dot: Label = label("●", 9, Brand.TITLE)
			dot.custom_minimum_size = Vector2(10.0, 22.0)
			dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			row.add_child(dot)
		row.add_child(line)
		into.add_child(row)


static func panel() -> PanelContainer:
	var made := PanelContainer.new()
	var face: StyleBoxFlat = _face(Brand.PANEL)
	face.set_corner_radius_all(26)
	face.set_content_margin_all(24.0)
	made.add_theme_stylebox_override("panel", face)
	return made


## The five volumes, as sliders. The first one is all of it together.
static func sound_rows(on_change: Callable = Callable()) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	rows.add_child(SliderRow.make("Sound", "Master", func() -> float: return Options.volume, func(value: float) -> void: Options.volume = value, on_change))
	rows.add_child(SliderRow.make("Music", "Music", func() -> float: return Options.music, func(value: float) -> void: Options.music = value, on_change))
	rows.add_child(SliderRow.make("Effects", "SFX", func() -> float: return Options.effects, func(value: float) -> void: Options.effects = value, on_change))
	rows.add_child(SliderRow.make("Menu clicks", "UI", func() -> float: return Options.ui_sounds, func(value: float) -> void: Options.ui_sounds = value, on_change))
	rows.add_child(SliderRow.make("Room sounds", "Ambience", func() -> float: return Options.ambience, func(value: float) -> void: Options.ambience = value, on_change))
	return rows


## Small buttons: screen shake, rumble, controller symbols, fullscreen, CPU level. Each press steps to the next choice.
static func settings_row(on_change: Callable = Callable()) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	var choices: Array = [
		[func() -> String: return "Shake: " + Options.level_name(Options.shake),
			func() -> void: Options.shake = Options.next_level(Options.shake)],
		[func() -> String: return "Rumble: " + Options.level_name(Options.rumble),
			func() -> void: Options.rumble = Options.next_level(Options.rumble)],
		[func() -> String: return "Buttons: " + ("PS5" if Options.ps5_buttons else "Xbox"),
			func() -> void: Options.ps5_buttons = not Options.ps5_buttons],
		[func() -> String: return "Screen: " + ("Full" if Options.fullscreen else "Window") + ("" if OS.has_feature("macos") else " (F11)"),  # on a Mac F11 shows the desktop
			func() -> void: Options.fullscreen = not Options.fullscreen],
		[func() -> String: return "CPUs: " + Options.CPU_NAMES[Options.cpu_level],
			func() -> void: Options.cpu_level = (Options.cpu_level + 1) % 3],
		[func() -> String: return "How to play: " + ("Show" if Options.guide else "Skip"),
			func() -> void: Options.guide = not Options.guide],
		[func() -> String: return "Show names: " + ("On" if Options.show_names else "Off"),
			func() -> void: Options.show_names = not Options.show_names],
		[func() -> String: return "Connection: " + NetStats.SHOW_NAMES[Options.connection],
			func() -> void: Options.connection = ((Options.connection + 1) % 3) as NetStats.Show],
		[func() -> String: return "Board game: %d rounds" % Options.rounds,
			func() -> void: Options.rounds = Options.ROUNDS[(Options.ROUNDS.find(Options.rounds) + 1) % Options.ROUNDS.size()]],
	]
	if Phone.app:  # an app always fills the screen
		choices = choices.filter(func(choice: Array) -> bool: return not str((choice[0] as Callable).call()).begins_with("Screen: "))
	if OS.has_feature("web") or Phone.app:
		choices.append([func() -> String: return "Picture: " + Options.PICTURE_NAMES[Options.picture],
			func() -> void:
				Options.picture = ((Options.picture + 1) % 3) as Options.Picture
				WebPace.follow_setting()
				Look.apply_quality(grid.get_viewport())])
	if OS.has_feature("web"):
		choices.append([func() -> String: return "Straight to friends: " + ("On" if Options.straight else "Off"),
			func() -> void: Options.straight = not Options.straight])
	if Net.stats.has_report():  # also in the main menu, after an evening that went wrong
		var copied: Array[bool] = [false]
		choices.append([func() -> String: return "Copied! Paste it in a chat" if copied[0] else "Copy connection report",
			func() -> void:
				DisplayServer.clipboard_set(Net.stats.report())
				copied[0] = true])
	for choice: Array in choices:
		var name_of: Callable = choice[0]
		var step: Callable = choice[1]
		var made := Button.new()
		dress(made, Brand.CHOICE)
		spread(made, name_of.call() as String, 17)
		made.pressed.connect(func() -> void:
			step.call()
			Options.save()
			spread(made, name_of.call() as String, 17)
			Sfx.play("select", -6.0)
			if on_change.is_valid():
				on_change.call())
		made.custom_minimum_size = Vector2(0.0, 40.0)
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(made)
		if str(name_of.call()).begins_with("Screen: "):  # F11 or the browser can switch it as well
			var look := Timer.new()
			look.wait_time = 0.2
			look.autostart = true
			look.timeout.connect(func() -> void: spread(made, name_of.call() as String, 17))
			made.add_child(look)
	return grid


## "Name: value" on a button, the name on the left, the value on the right. Anything without a colon stands in the middle.
static func spread(made: Button, text: String, points: int, edge: float = 14.0) -> void:
	var row := made.get_node_or_null("Row") as HBoxContainer
	if row == null:
		row = HBoxContainer.new()
		row.name = "Row"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = edge
		row.offset_right = -edge
		row.offset_bottom = -5.0
		for index: int in 2:
			var words: Label = label("", points, Brand.SOFT if index == 0 else Color.WHITE)
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL if index == 0 else Control.SIZE_SHRINK_END
			words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(words)
		made.add_child(row)
	var pieces: PackedStringArray = text.split(": ", true, 1)
	var first := row.get_child(0) as Label
	var last := row.get_child(1) as Label
	first.text = pieces[0]
	first.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if pieces.size() > 1 else HORIZONTAL_ALIGNMENT_CENTER
	last.text = pieces[1] if pieces.size() > 1 else ""
	made.custom_minimum_size.x = maxf(made.custom_minimum_size.x, row.get_combined_minimum_size().x + edge * 2.0)


## A box to type in that looks like it belongs to the buttons.
static func dress_field(field: LineEdit) -> void:
	var face: StyleBoxFlat = _face(Brand.WELL)
	face.content_margin_left = 10.0
	face.content_margin_right = 10.0
	field.add_theme_stylebox_override("normal", face)
	field.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func _face(color: Color) -> StyleBoxFlat:
	var face := StyleBoxFlat.new()
	face.bg_color = color
	face.set_corner_radius_all(14)
	face.content_margin_left = 16.0
	face.content_margin_right = 16.0
	return face
