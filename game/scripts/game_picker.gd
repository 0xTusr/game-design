class_name GamePicker
extends CanvasLayer
## The screen where you choose games. Left a card with a picture of every minigame, right the one you are on: its film, what it is
## about, and two switches (in the shuffle, in teams). Pressing a card switches it on or off for the shuffle.
## Cross / Enter: on or off. Square / P: play only this one. Triangle / T: in teams. The choice is remembered on this PC.

## Play these one after another, in a new order every time. One path = just that game.
signal play_asked(paths: PackedStringArray)
signal closed

const PICTURES: String = "res://assets/game_pics/%s.jpg"
const CARD := Vector2(176.0, 130.0)
const GAP: int = 12
const SIDE: float = 372.0

## Seconds on one card before its words and its film come.
@export var settle_seconds: float = 0.18
@export var film_after: float = 0.45

var _tiles: Array[ToyCard] = []
var _list: ScrollContainer
var _play: Button
var _now: int = -1
var _still: float = 0.0
var _title: Label
var _film: GameFilm
var _words: VBoxContainer
var _mix: Button
var _team: Button
var _rules: Dictionary[int, String] = {}


func _enter_tree() -> void:
	PlayerInput.menu_opened(self)


func _exit_tree() -> void:
	PlayerInput.menu_closed(self)


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Brand.SHADE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel: PanelContainer = UiKit.panel()
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(18.0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 14)
	column.add_child(middle)
	# As many cards next to each other as this screen is wide.
	var space: Vector2 = get_viewport().get_visible_rect().size
	var columns: int = clampi(floori((space.x - 48.0 - 36.0 - 14.0 - SIDE - 40.0 + float(GAP)) / (CARD.x + float(GAP))), 3, 6)
	for index: int in Lobby.GAME_PATHS.size():
		_tiles.append(_tile(index))
	_list = ToyCard.scroller(ToyCard.grid(_tiles, columns, GAP), Vector2(float(columns) * (CARD.x + float(GAP)) - float(GAP) + 42.0, space.y - 48.0 - 36.0 - 66.0))
	middle.add_child(_list)
	middle.add_child(_side())
	column.add_child(_bottom())
	_refresh()
	_look_at(0)
	_tiles[0].grab_focus.call_deferred()


func _tile(index: int) -> ToyCard:
	var path: String = Lobby.GAME_PATHS[index]
	var tile: ToyCard = ToyCard.make(Lobby.GAME_NAMES[index].capitalize(), picture_of(path), CARD,
			func() -> ToyCard.State: return ToyCard.State.PICKED if Options.is_chosen(path) else ToyCard.State.OFF, _toggle_mix.bind(index), true)
	tile.focus_entered.connect(func() -> void:
		_look_at(index)
		ToyCard.show_in(_list, tile))
	tile.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
			_play_only(index))
	return tile


## Everything about the game you are on.
func _side() -> Control:
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = SIDE
	side.add_theme_constant_override("separation", 9)
	_title = UiKit.label("", 28, Brand.TITLE)
	side.add_child(_title)
	_film = GameFilm.make(Vector2(SIDE, SIDE * 9.0 / 16.0))
	side.add_child(_film)
	_words = VBoxContainer.new()
	_words.add_theme_constant_override("separation", 4)
	_words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_words.clip_contents = true
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(_words)
	_mix = _switch(func() -> void: _toggle_mix(_now))
	_team = _switch(func() -> void: _toggle_team(_now))
	side.add_child(_mix)
	side.add_child(_team)
	side.add_child(UiKit.button("Play only this one", func() -> void: _play_only(_now), Brand.CHOICE))
	return side


func _switch(press: Callable) -> Button:
	var made: Button = UiKit.button("", press, Brand.CHOICE)
	made.custom_minimum_size.y = 42.0
	return made


func _bottom() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var hint: Label = UiKit.label(_hint(), 15, Brand.SOFT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint.clip_text = true
	_play = UiKit.button("", _on_play, Brand.GO)
	for made: Button in [UiKit.button("Back", close, Brand.CHOICE), UiKit.button("All on", _set_all.bind(true), Brand.CHOICE), UiKit.button("All off", _set_all.bind(false), Brand.CHOICE)] as Array[Button]:
		made.custom_minimum_size = Vector2(112.0, 52.0)
		row.add_child(made)
	row.add_child(hint)
	_play.custom_minimum_size = Vector2(SIDE, 52.0)
	_play.add_theme_font_size_override("font_size", 24)
	row.add_child(_play)
	return row


## What the buttons do on whatever the player is holding. A thumb sees buttons enough.
func _hint() -> String:
	if Touch.on:
		return ""
	if Input.get_connected_joypads().is_empty():
		return "P: play only this one    T: teams"
	return "%s: play only this one    %s: teams" % (["Square", "Triangle"] if Options.ps5_buttons else ["X", "Y"])


## The picture of a minigame, or nothing if there is none yet.
static func picture_of(path: String) -> Texture2D:
	var file: String = PICTURES % path.get_file().get_basename()
	return load(file) as Texture2D if ResourceLoader.exists(file) else null


## What the how-to-play screen says about it, without opening the game.
static func rules_of(path: String) -> String:
	var script := load("res://scripts/minigames/%s.gd" % path.get_file().get_basename()) as GDScript
	if script == null:
		return ""
	var game := script.new() as Minigame
	var said: PackedStringArray = Minigame.sentences(game.rules())
	game.free()
	return "\n".join(said)


func _look_at(index: int) -> void:
	if index == _now:
		return
	_now = index
	_still = 0.0
	_title.text = Lobby.GAME_NAMES[index].capitalize()
	_film.show_game(Lobby.GAME_PATHS[index], film_after)
	UiKit.write_points(_words, _rules.get(index, "") as String, SIDE)
	_refresh_side()


func _process(delta: float) -> void:
	_still += delta
	if _still >= settle_seconds and _now >= 0 and not _rules.has(_now):
		_rules[_now] = rules_of(Lobby.GAME_PATHS[_now])
		UiKit.write_points(_words, _rules[_now], SIDE)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var leave: bool = event.is_action_pressed("ui_cancel") or pad != null and pad.pressed and pad.button_index == JOY_BUTTON_START
	if leave:
		get_viewport().set_input_as_handled()
		close()
		return
	var typed: Key = key.keycode if key != null and key.pressed and not key.echo else KEY_NONE
	var pushed: JoyButton = pad.button_index if pad != null and pad.pressed else JOY_BUTTON_INVALID
	if typed == KEY_P or pushed == JOY_BUTTON_X:
		get_viewport().set_input_as_handled()
		_play_only(_now)
	elif typed == KEY_T or pushed == JOY_BUTTON_Y:
		get_viewport().set_input_as_handled()
		_toggle_team(_now)
		Sfx.play("select", -6.0)


func _toggle_mix(index: int) -> void:
	var path: String = Lobby.GAME_PATHS[index]
	Options.set_chosen(path, not Options.is_chosen(path))
	Options.save()
	_refresh()


func _toggle_team(index: int) -> void:
	var path: String = Lobby.GAME_PATHS[index]
	if not Teams.suits(path):
		return
	var word: String = path.get_file().get_basename()
	if Options.team_games.has(word):
		Options.team_games.remove_at(Options.team_games.find(word))
	else:
		Options.team_games.append(word)
	Options.save()
	_refresh()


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


func _refresh_side() -> void:
	var path: String = Lobby.GAME_PATHS[_now]
	var suits: bool = Teams.suits(path)
	UiKit.spread(_mix, "In the shuffle: %s" % ("On" if Options.is_chosen(path) else "Off"), 18)
	UiKit.spread(_team, "Teams, 2 or 3 (from %d players): %s" % [Teams.FEWEST, "Never" if not suits else "On" if Options.team_games.has(path.get_file().get_basename()) else "Off"], 18)
	_team.disabled = not suits


func _refresh() -> void:
	var count: int = 0
	for index: int in _tiles.size():
		var path: String = Lobby.GAME_PATHS[index]
		count += int(Options.is_chosen(path))
		_tiles[index].tag = "TEAMS" if Teams.suits(path) and Options.team_games.has(path.get_file().get_basename()) else ""
		_tiles[index].refresh()
	if _now >= 0:
		_refresh_side()
	_play.text = "Pick at least one" if count == 0 else ("Play this game" if count == 1 else "Shuffle %d games" % count)
	_play.disabled = count == 0


func close() -> void:
	PlayerInput.menu_closed(self)
	closed.emit()
	queue_free()
