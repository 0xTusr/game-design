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
	made.add_theme_stylebox_override("focus", ring(corner))
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		made.add_theme_color_override(state, Brand.on(color))


## Round whatever the controller or keyboard is on: a cream line, and an ink one outside it, so it shows on every colour.
static func ring(corner: int = 14) -> StyleBoxFlat:
	var focus: StyleBoxFlat = _face(Color.TRANSPARENT)
	focus.draw_center = false
	focus.set_corner_radius_all(corner + 3)
	focus.set_expand_margin_all(3.0)
	focus.set_border_width_all(4)
	focus.border_color = Brand.CREAM
	focus.shadow_color = Brand.INK
	focus.shadow_size = 3
	return focus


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


static func panel() -> PanelContainer:
	var made := PanelContainer.new()
	var face: StyleBoxFlat = _face(Brand.PANEL)
	face.set_corner_radius_all(26)
	face.set_content_margin_all(24.0)
	made.add_theme_stylebox_override("panel", face)
	return made


## Small buttons: sound, screen shake, rumble, controller symbols, fullscreen, CPU level. Each press steps to the next choice.
static func settings_row(on_change: Callable = Callable()) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	var choices: Array = [
		[func() -> String: return "Sound: " + Options.level_name(Options.volume),
			func() -> void: Options.volume = Options.next_level(Options.volume)],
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
	if OS.has_feature("web"):
		choices.append([func() -> String: return "Picture: " + Options.PICTURE_NAMES[Options.picture],
			func() -> void:
				Options.picture = ((Options.picture + 1) % 3) as Options.Picture
				WebPace.follow_setting()
				Look.apply_quality(grid.get_viewport())])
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
		var made: Button = button(name_of.call() as String, Callable(), Brand.CHOICE)
		for connection: Dictionary in made.pressed.get_connections():
			made.pressed.disconnect(connection["callable"] as Callable)
		made.pressed.connect(func() -> void:
			step.call()
			Options.save()
			made.text = name_of.call() as String
			Sfx.play("select", -6.0)
			if on_change.is_valid():
				on_change.call())
		made.add_theme_font_size_override("font_size", 17)
		made.custom_minimum_size = Vector2(0.0, 38.0)
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(made)
		if made.text.begins_with("Screen: "):  # F11 or the browser can switch it as well
			var look := Timer.new()
			look.wait_time = 0.2
			look.autostart = true
			look.timeout.connect(func() -> void: made.text = name_of.call() as String)
			made.add_child(look)
	return grid


## A box to type in that looks like it belongs to the buttons.
static func dress_field(field: LineEdit) -> void:
	var face: StyleBoxFlat = _face(Brand.WELL)
	face.content_margin_left = 10.0
	face.content_margin_right = 10.0
	field.add_theme_stylebox_override("normal", face)
	field.add_theme_stylebox_override("focus", ring())


static func _face(color: Color) -> StyleBoxFlat:
	var face := StyleBoxFlat.new()
	face.bg_color = color
	face.set_corner_radius_all(14)
	face.content_margin_left = 16.0
	face.content_margin_right = 16.0
	return face
