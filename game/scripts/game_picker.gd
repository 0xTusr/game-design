class_name GamePicker
extends CanvasLayer
## The screen where you choose games: a picture of every minigame. Pressing one switches it on or off
## for the party mix; a second button plays only that one, right now. The choice is remembered on this PC.
## The solo page of the menu and the online lobby both open it.

## Play these one after another, in a new order every time. One path = just that game.
signal play_asked(paths: PackedStringArray)
signal closed

const COLUMNS: int = 8
const TILE := Vector2(143.0, 106.0)
const GOLD := Brand.TITLE
const PICTURES: String = "res://assets/game_pics/%s.jpg"

var _tiles: Array[Button] = []
var _play: Button
var _small := ShaderMaterial.new()


func _enter_tree() -> void:
	PlayerInput.menu_opened(self)


func _exit_tree() -> void:
	PlayerInput.menu_closed(self)


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_small.shader = preload("res://shaders/small_picture.gdshader")
	var shade := ColorRect.new()
	shade.color = Brand.SHADE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel: PanelContainer = UiKit.panel()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Label.new()
	title.text = "Minigames"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for index: int in Lobby.GAME_PATHS.size():
		grid.add_child(_tile(index))
	column.add_child(_hint())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_play = UiKit.button("", _on_play, Brand.GO)
	_play.size_flags_stretch_ratio = 2.4
	for made: Button in [UiKit.button("Back", close, Brand.CHOICE), UiKit.button("All on", _set_all.bind(true), Brand.CHOICE),
			UiKit.button("All off", _set_all.bind(false), Brand.CHOICE), _play] as Array[Button]:
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(made)
	column.add_child(row)
	_refresh()
	_tiles[0].grab_focus.call_deferred()


## Two buttons that say what they do on whatever the player is holding.
func _hint() -> Label:
	var label := Label.new()
	var pad: bool = not Input.get_connected_joypads().is_empty()
	var square: String = "Square" if Options.ps5_buttons else "X"
	label.text = "Press a picture to switch it on or off.   Only that one, right now: %s" % ("%s button, P or right click" % square if pad else "P or right click")
	label.add_theme_font_size_override("font_size", 16)
	label.modulate = Brand.SOFT
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _tile(index: int) -> Button:
	var path: String = Lobby.GAME_PATHS[index]
	var tile: Button = UiKit.button("", func() -> void:
		Options.set_chosen(path, not Options.is_chosen(path))
		Options.save()
		_refresh(), Brand.INK)
	tile.custom_minimum_size = TILE
	tile.clip_contents = true
	var picture := TextureRect.new()
	picture.name = "Picture"
	picture.texture = picture_of(path)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.position = Vector2(6.0, 6.0)
	picture.size = Vector2(TILE.x - 12.0, TILE.y - 34.0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.material = _small
	tile.add_child(picture)
	var label := Label.new()
	label.name = "Name"
	label.text = Lobby.GAME_NAMES[index].capitalize()
	label.add_theme_font_size_override("font_size", 15)
	label.position = Vector2(0.0, TILE.y - 27.0)
	label.size = Vector2(TILE.x, 24.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(label)
	var badge := Label.new()
	badge.name = "Badge"
	badge.text = "ON"
	badge.add_theme_font_size_override("font_size", 13)
	badge.add_theme_color_override("font_color", Brand.INK)
	var face: StyleBoxFlat = UiKit._face(GOLD)
	face.set_corner_radius_all(8)
	face.content_margin_left = 7.0
	face.content_margin_right = 7.0
	badge.add_theme_stylebox_override("normal", face)
	badge.position = Vector2(TILE.x - 40.0, 9.0)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(badge)
	tile.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
			_play_only(index))
	_tiles.append(tile)
	return tile


## The picture of a minigame, or nothing if there is none yet.
static func picture_of(path: String) -> Texture2D:
	var file: String = PICTURES % path.get_file().get_basename()
	return load(file) as Texture2D if ResourceLoader.exists(file) else null


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var leave: bool = event.is_action_pressed("ui_cancel") or pad != null and pad.pressed and pad.button_index == JOY_BUTTON_START
	if leave:
		get_viewport().set_input_as_handled()
		close()
		return
	var only: bool = key != null and key.pressed and not key.echo and key.keycode == KEY_P
	only = only or pad != null and pad.pressed and pad.button_index == JOY_BUTTON_X
	if only:
		var index: int = _tiles.find(get_viewport().gui_get_focus_owner() as Button)
		if index >= 0:
			get_viewport().set_input_as_handled()
			_play_only(index)


func _play_only(index: int) -> void:
	Sfx.play("select", -6.0)
	play_asked.emit(PackedStringArray([Lobby.GAME_PATHS[index]]))


func _on_play() -> void:
	play_asked.emit(Options.chosen_games())


func _set_all(on: bool) -> void:
	for path: String in Lobby.GAME_PATHS:
		Options.set_chosen(path, on)
	Options.save()
	_refresh()


func _refresh() -> void:
	var count: int = 0
	for index: int in _tiles.size():
		var on: bool = Options.is_chosen(Lobby.GAME_PATHS[index])
		count += int(on)
		(_tiles[index].get_node("Picture") as Control).modulate = Color.WHITE if on else Color(0.42, 0.4, 0.55)
		(_tiles[index].get_node("Name") as Control).modulate = Color.WHITE if on else Color(1.0, 1.0, 1.0, 0.55)
		(_tiles[index].get_node("Badge") as Control).visible = on
	_play.text = "Pick at least one" if count == 0 else ("Play this game" if count == 1 else "Shuffle these %d games" % count)
	_play.disabled = count == 0


func close() -> void:
	PlayerInput.menu_closed(self)
	closed.emit()
	queue_free()

