class_name Tabs
extends TabContainer
## The tabs of a menu, in the look of our buttons. Click one, or L1 and R1 on a controller (Q and E on a keyboard).
## A new tab: add_page("Its name", what is on it).

const ON := Color("6d58c9")
const OFF := Color("33265f")


static func make() -> Tabs:
	var made := Tabs.new()
	made.tab_alignment = TabBar.ALIGNMENT_CENTER
	made.use_hidden_tabs_for_min_size = true  # the menu does not jump when you look at another one
	made.add_theme_font_size_override("font_size", 19)
	made.add_theme_constant_override("side_margin", 0)
	for face: Array in [["tab_selected", ON], ["tab_unselected", OFF], ["tab_hovered", OFF.lightened(0.12)]]:
		var box := StyleBoxFlat.new()
		box.bg_color = face[1] as Color
		box.set_corner_radius_all(12)
		box.content_margin_left = 20.0
		box.content_margin_right = 20.0
		box.content_margin_top = 6.0
		box.content_margin_bottom = 10.0
		box.border_width_bottom = 5
		box.border_color = (face[1] as Color).darkened(0.34)
		box.expand_margin_left = -3.0
		box.expand_margin_right = -3.0
		made.add_theme_stylebox_override(face[0] as String, box)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_corner_radius_all(12)
	focus.set_border_width_all(3)
	focus.border_color = Color("ffe08a")
	focus.expand_margin_left = -3.0
	focus.expand_margin_right = -3.0
	made.add_theme_stylebox_override("tab_focus", focus)
	made.add_theme_color_override("font_selected_color", Color.WHITE)
	made.add_theme_color_override("font_unselected_color", Color(1.0, 1.0, 1.0, 0.75))
	made.add_theme_color_override("font_hovered_color", Color.WHITE)
	var page := StyleBoxEmpty.new()
	page.content_margin_top = 14.0
	made.add_theme_stylebox_override("panel", page)
	made.add_theme_stylebox_override("tabbar_background", StyleBoxEmpty.new())
	return made


func add_page(title: String, what: Control) -> void:
	add_child(what)
	set_tab_title(get_tab_count() - 1, title)


func turn(way: int) -> void:
	if get_tab_count() < 2:
		return
	current_tab = posmod(current_tab + way, get_tab_count())
	Sfx.play("select", -8.0)
	focus_first()


## The first button of the page that shows, for whoever has no mouse.
func focus_first() -> void:
	var button: Control = _first_in(get_current_tab_control())
	if button != null:
		button.grab_focus()
	else:
		get_tab_bar().grab_focus()


func _first_in(what: Node) -> Control:
	for child: Node in what.get_children():
		var control := child as Control
		if control != null and control.focus_mode == Control.FOCUS_ALL and control.visible:
			return control
		var deeper: Control = _first_in(child)
		if deeper != null:
			return deeper
	return null


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var pad := event as InputEventJoypadButton
	var key := event as InputEventKey
	var way: int = 0
	if pad != null and pad.pressed:
		way = int(pad.button_index == JOY_BUTTON_RIGHT_SHOULDER) - int(pad.button_index == JOY_BUTTON_LEFT_SHOULDER)
	elif key != null and key.pressed and not key.echo and not get_viewport().gui_get_focus_owner() is LineEdit:
		way = int(key.physical_keycode == KEY_E) - int(key.physical_keycode == KEY_Q)
	if way != 0:
		get_viewport().set_input_as_handled()
		turn(way)
