class_name LobbyPanel
extends CanvasLayer
## A panel with choices in one of the lobby's rooms: what you look like, or what the host can set. It stands at the
## side, so you see the room (and yourself in the mirror) meanwhile. Your alien waits until you press Done.

signal closed

const ROWS_THAT_FIT: int = 9


## `rows`: finished buttons, or [text, what to do] for a button that also closes the panel.
static func open(title: String, line: String, rows: Array) -> LobbyPanel:
	var made := LobbyPanel.new()
	made.layer = 40
	made.process_mode = Node.PROCESS_MODE_ALWAYS
	var panel: PanelContainer = UiKit.panel()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 36)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	made.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 390.0
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	column.add_child(UiKit.label(title, 32, Brand.TITLE))
	if not line.is_empty():
		column.add_child(UiKit.label(line, 16, Brand.SOFT))
	var pair: HBoxContainer = null
	for row: Variant in rows:
		var ready_made := row as Control if row is Control else null
		if ready_made == null:
			var action: Callable = (row as Array)[1]
			ready_made = UiKit.button((row as Array)[0] as String, func() -> void:
				made.close()
				action.call(), Brand.CHOICE)
			if rows.size() > ROWS_THAT_FIT:  # a full lobby: two next to each other
				ready_made.custom_minimum_size.x = 191.0
				ready_made.add_theme_font_size_override("font_size", 16)
				(ready_made as Button).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				(ready_made as Button).clip_text = true
				if pair == null or pair.get_child_count() == 2:
					pair = HBoxContainer.new()
					pair.add_theme_constant_override("separation", 8)
					column.add_child(pair)
				pair.add_child(ready_made)
				continue
		column.add_child(ready_made)
	var done: Button = UiKit.button("Done", made.close, Brand.YES)
	column.add_child(done)
	for child: Node in column.get_children():
		var button := child as Button
		if button != null:
			button.grab_focus.call_deferred()
			break
	return made


func _enter_tree() -> void:
	PlayerInput.in_menu = true


func _exit_tree() -> void:
	PlayerInput.in_menu = false


func _input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if event.is_action_pressed("ui_cancel") or pad != null and pad.pressed and pad.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if is_queued_for_deletion():
		return
	PlayerInput.in_menu = false
	closed.emit()
	queue_free()


## All aliens as portraits. `now` gives the one you are.
static func faces(now: Callable, pick: Callable) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var group := ButtonGroup.new()
	var buttons: Array[Button] = []
	var refresh := func() -> void:
		for index: int in buttons.size():
			buttons[index].set_pressed_no_signal(now.call() == index)
	for kind: int in AlienRig.KINDS.size():
		var made: Button = UiKit.button("", Callable(), Brand.CHOICE)
		made.toggle_mode = true
		made.button_group = group
		made.custom_minimum_size = Vector2(91.0, 98.0)
		var on := made.get_theme_stylebox("pressed").duplicate() as StyleBoxFlat
		on.bg_color = Brand.PICKED
		made.add_theme_stylebox_override("pressed", on)
		var face := TextureRect.new()
		face.texture = load("res://assets/icons/face_%s.png" % AlienRig.KINDS[kind])
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.offset_top = 3.0
		face.offset_bottom = -24.0
		made.add_child(face)
		var title: Label = UiKit.label(AlienRig.TITLES[kind], 14, Color.WHITE)
		title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		title.offset_top = -28.0
		title.offset_bottom = -7.0
		made.add_child(title)
		made.pressed.connect(func() -> void:
			pick.call(kind)
			refresh.call())
		buttons.append(made)
		grid.add_child(made)
	refresh.call()
	return grid


## Ten colours to pick from. `now` gives the one you have, `taken` those of the others.
static func swatches(now: Callable, taken: Callable, pick: Callable) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var buttons: Array[Button] = []
	var refresh := func() -> void:
		var others: Array = taken.call()
		for index: int in buttons.size():
			var mine: bool = now.call() == index
			buttons[index].text = "ON" if mine else "taken" if others.has(index) else ""
			var gone: bool = others.has(index) and not mine
			buttons[index].modulate.a = 0.55 if gone else 1.0
			buttons[index].add_theme_color_override("font_color", Brand.TEXT if gone else Brand.on(Session.PALETTE[index]))
			buttons[index].add_theme_constant_override("outline_size", 6 if gone else 0)
			buttons[index].add_theme_color_override("font_outline_color", Brand.OUTLINE)
	for index: int in Session.PALETTE.size():
		var color: Color = Session.PALETTE[index]
		var made: Button = UiKit.button("", func() -> void:
			pick.call(index)
			refresh.call(), color)
		made.custom_minimum_size = Vector2(71.0, 46.0)
		made.add_theme_font_size_override("font_size", 14)
		buttons.append(made)
		grid.add_child(made)
	refresh.call()
	var again := Timer.new()  # the host's answer takes a moment, and friends change theirs too
	again.wait_time = 0.25
	again.autostart = true
	again.timeout.connect(refresh)
	grid.add_child(again)
	return grid
