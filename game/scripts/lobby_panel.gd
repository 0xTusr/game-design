class_name LobbyPanel
extends CanvasLayer
## A panel with choices in one of the lobby's rooms: what you look like, or what the host can set. It stands at the
## side, so you see the room (and yourself) meanwhile. Your alien waits until you press Done.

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
	Phone.keep_clear(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 430.0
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
				ready_made.custom_minimum_size.x = 211.0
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
	PlayerInput.menu_opened(self)


func _exit_tree() -> void:
	PlayerInput.menu_closed(self)


func _input(event: InputEvent) -> void:
	var pad := event as InputEventJoypadButton
	if event.is_action_pressed("ui_cancel") or pad != null and pad.pressed and pad.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	if is_queued_for_deletion():
		return
	PlayerInput.menu_closed(self)
	closed.emit()
	queue_free()
