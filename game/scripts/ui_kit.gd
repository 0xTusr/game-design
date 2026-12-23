class_name UiKit
extends RefCounted
## The look of buttons and panels, and the settings rows shared by the menu and the pause screen.


static func button(text: String, handler: Callable, color: Color = Color("6a55b8")) -> Button:
	var made := Button.new()
	made.text = text
	made.custom_minimum_size = Vector2(0.0, 46.0)
	made.add_theme_font_size_override("font_size", 20)
	made.add_theme_stylebox_override("normal", _face(color))
	made.add_theme_stylebox_override("hover", _face(color.lightened(0.14)))
	made.add_theme_stylebox_override("pressed", _face(color.darkened(0.2)))
	made.add_theme_stylebox_override("disabled", _face(color.darkened(0.5)))
	var focus: StyleBoxFlat = _face(Color.TRANSPARENT)
	focus.draw_center = false
	focus.set_border_width_all(3)
	focus.border_color = Color("ffe08a")
	made.add_theme_stylebox_override("focus", focus)
	made.pressed.connect(func() -> void:
		Sfx.play("select", -6.0)
		if handler.is_valid():
			handler.call())
	return made


static func panel() -> PanelContainer:
	var made := PanelContainer.new()
	var face: StyleBoxFlat = _face(Color(0.16, 0.11, 0.30, 0.86))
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
		[func() -> String: return "Screen: " + ("Full (F11)" if Options.fullscreen else "Window (F11)"),
			func() -> void: Options.fullscreen = not Options.fullscreen],
		[func() -> String: return "CPUs: " + Options.CPU_NAMES[Options.cpu_level],
			func() -> void: Options.cpu_level = (Options.cpu_level + 1) % 3],
		[func() -> String: return "How to play: " + ("Show" if Options.guide else "Skip"),
			func() -> void: Options.guide = not Options.guide],
	]
	if OS.has_feature("web"):
		choices.append([func() -> String: return "Picture: " + Options.PICTURE_NAMES[Options.picture],
			func() -> void:
				Options.picture = ((Options.picture + 1) % 3) as Options.Picture
				WebPace.follow_setting()
				Look.apply_quality(grid.get_viewport())])
	for choice: Array in choices:
		var name_of: Callable = choice[0]
		var step: Callable = choice[1]
		var made: Button = button(name_of.call() as String, Callable(), Color("4a3d86"))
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


static func _face(color: Color) -> StyleBoxFlat:
	var face := StyleBoxFlat.new()
	face.bg_color = color
	face.set_corner_radius_all(14)
	face.content_margin_left = 16.0
	face.content_margin_right = 16.0
	return face
