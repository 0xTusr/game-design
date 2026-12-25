class_name TrekHud
extends CanvasLayer
## What you read on a big board: everybody's numbers, whose turn it is, the small map, and the menu of whoever chooses.

const WIDEST_NAME: float = 118.0

var game: TrekBoard
var _root: Control
var _rows: Dictionary[int, Array] = {}
var _turn: Label
var _turn_box: PanelContainer
var _line: Label
var _big: Label
var _small: Label
var _cards: HBoxContainer
var _built: Array = []
var _made: Array[PanelContainer] = []
var _guess: HBoxContainer
var _low: PanelContainer
var _high: PanelContainer
var _map: TrekMap
var _was_cursor: int = -1


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_list()
	_map = TrekMap.new()
	_map.game = game
	_map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_root.add_child(_map)
	_big = game._make_label(_root, 66, Control.PRESET_CENTER_TOP, Vector2(0.0, 122.0))
	_big.add_theme_color_override("font_color", Color("ffe08a"))
	_small = game._make_label(_root, 27, Control.PRESET_CENTER_TOP, Vector2(0.0, 204.0))
	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 0)
	bottom.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bottom.offset_bottom = -64.0
	bottom.offset_top = -64.0
	bottom.add_theme_constant_override("separation", 10)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bottom)
	_line = _text(bottom, "", 23, Color.WHITE)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 10)
	bottom.add_child(_cards)
	_guess = HBoxContainer.new()
	_guess.alignment = BoxContainer.ALIGNMENT_CENTER
	_guess.add_theme_constant_override("separation", 12)
	bottom.add_child(_guess)
	_low = _chip("◄  LOW")
	_high = _chip("HIGH  ►")
	_turn_box = PanelContainer.new()
	_turn_box.add_theme_stylebox_override("panel", _skin(Color("6a55b8"), 16, 8.0))
	_turn_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 0)
	_turn_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_turn_box.offset_top = 66.0
	_turn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_turn_box)
	_turn = _text(_turn_box, "", 26, Color.WHITE)


func _skin(color: Color, corner: int, margin: float) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = color
	skin.set_corner_radius_all(corner)
	skin.set_content_margin_all(margin)
	skin.content_margin_left = margin * 1.6
	skin.content_margin_right = margin * 1.6
	return skin


func _text(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", BoardShow.INK)
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _chip(text: String) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _skin(Color(0.16, 0.11, 0.30, 0.85), 14, 7.0))
	_text(chip, text, 22, Color.WHITE)
	_guess.add_child(chip)
	return chip


# ---- The list ---------------------------------------------------------------------------------

func _build_list() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _skin(Color(0.16, 0.11, 0.30, 0.82), 18, 10.0))
	panel.position = Vector2(14.0, 14.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(panel)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3 if game.crowd <= 4 else -3)
	panel.add_child(grid)
	for head: String in ["", "Parts", "Marbles", "Items"]:
		_text(grid, head, 15, Color(1.0, 1.0, 1.0, 0.7))
	var size: int = 21 if game.crowd <= 4 else 18
	for seat: int in game.here():
		var who: Label = _text(grid, "", size, BoardShow._readable(game.seat_color(seat)))
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var parts: Label = _text(grid, "", size, Color.WHITE)
		var coins: Label = _text(grid, "", size, Color.WHITE)
		var pockets := HBoxContainer.new()
		pockets.add_theme_constant_override("separation", 4)
		grid.add_child(pockets)
		for slot: int in game.data.pockets:
			var dot := Panel.new()
			dot.custom_minimum_size = Vector2(16.0, 16.0)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot.add_theme_stylebox_override("panel", _skin(Color.WHITE, 5, 0.0))
			pockets.add_child(dot)
		_rows[seat] = [who, parts, coins, pockets]


func _update_list() -> void:
	var most: int = 1
	for seat: int in game.here():
		most = maxi(most, game.parts[seat])
	for seat: int in _rows:
		var row: Array = _rows[seat]
		var there: bool = game.alien_of(seat) != null and game.coins.has(seat)
		for cell: Control in row:
			cell.visible = there
		if not there:
			continue
		var who := row[0] as Label
		who.text = ("▸ " if seat == game.turns.whose() else "") + Session.seat_name(seat, true)
		var wide: float = who.get_theme_font("font").get_string_size(who.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, who.get_theme_font_size("font_size")).x
		who.custom_minimum_size.x = minf(wide + 6.0, WIDEST_NAME)
		(row[1] as Label).text = str(game.parts[seat])
		(row[1] as Label).add_theme_color_override("font_color", BoardShow.GOLD if game.parts[seat] == most else Color.WHITE)
		(row[2] as Label).text = str(game.coins[seat])
		(row[2] as Label).add_theme_color_override("font_color", Color("9ff0a8") if game.coins[seat] >= game.price_for(seat) else Color.WHITE)
		var mine: PackedInt32Array = game.items[seat]
		for slot: int in game.data.pockets:
			var dot := (row[3] as HBoxContainer).get_child(slot) as Panel
			(dot.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = game.data.items[mine[slot]].color if slot < mine.size() else Color(1.0, 1.0, 1.0, 0.13)


# ---- Every frame ------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	visible = game.phase != Minigame.Phase.GUIDE
	if not visible:
		return
	_update_list()
	var playing: bool = game.phase == Minigame.Phase.PLAYING
	_map.visible = not game.dark and game.phase != Minigame.Phase.FINISHED
	if playing:
		game._title_label.text = "%s   round %d of %d" % [game.title(), mini(game.round_number, game.rounds), game.rounds]
	_big.text = game.banner[0] if playing else ""
	_small.text = game.banner[1] if playing else ""
	var seat: int = game.turns.whose()
	var state: TurnManager.State = game.turns.state
	var in_turn: bool = playing and seat >= 0 and state > TurnManager.State.ROUND and state < TurnManager.State.NEXT
	_turn_box.visible = in_turn and game.banner[0].is_empty()
	var mine: bool = _is_mine(seat)
	if in_turn:
		_turn.text = "YOUR TURN" if mine else "%s's turn" % Session.seat_name(seat, true)
		(_turn_box.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = game.seat_color(seat).darkened(0.25)
	_line.text = _advice(seat, mine) if playing else ""
	_show_cards(mine)
	var call: bool = in_turn and game.can_guess() and _waits()
	_guess.visible = call
	if call:
		var said: int = game.guesses.get(Net.local_seat(), 0) as int
		(_low.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color("3fae6a") if said < 0 else Color(0.16, 0.11, 0.30, 0.85)
		(_high.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color("3fae6a") if said > 0 else Color(0.16, 0.11, 0.30, 0.85)


func _is_mine(seat: int) -> bool:
	var alien: Alien = game.alien_of(seat)
	return alien != null and alien.is_mine() and not Session.is_bot(seat)


func _waits() -> bool:
	return not Session.demo and _is_mine(Net.local_seat()) and game.turns.whose() != Net.local_seat()


func _advice(seat: int, mine: bool) -> String:
	var who: String = Session.seat_name(seat, true) if seat >= 0 else ""
	match game.turns.state:
		TurnManager.State.ROUND:
			return "%d %ss buy a %s. They are in the light" % [game.price(), game.data.theme.coin, game.data.theme.goal_long] if game.banner[0].is_empty() else ""
		TurnManager.State.READY, TurnManager.State.SPIN:
			if not mine and _waits() and game.can_guess():
				return "Will it be high or low? Right = +%d" % game.data.good_guess
			return "Roll, or use an item first" if mine and game.choices.size() > 1 else ""
		TurnManager.State.CHOOSE:
			if game.menu == TurnManager.Menu.NUMBER:
				return "Which number?" if mine else ""
			return "Who gets it?" if mine else "%s is up to something..." % who
		TurnManager.State.FORK:
			return "Which way? %s left" % BoardGame.many(game.steps, "step")
		TurnManager.State.SHOP:
			return "Something from the shop?" if mine else "%s is shopping" % who
		TurnManager.State.NEXT:
			return "%sMinigame: %s" % ["Double marbles!  " if game.is_hot() else "", game.next_game]
	return ""


# ---- The menu ---------------------------------------------------------------------------------

## The cards of whoever chooses; everybody sees them. Numbers of a loaded die are small ones.
func _show_cards(mine: bool) -> void:
	var on: bool = game.phase == Minigame.Phase.PLAYING and game.turns.is_menu() and not game.choices.is_empty()
	_cards.visible = on and (mine or game.menu != TurnManager.Menu.READY)
	if not on:
		_built = []
		return
	if _built != game.choices:
		_built = game.choices.duplicate(true)
		_was_cursor = -1
		for old: PanelContainer in _made:
			old.queue_free()
		_made.clear()
		for choice: Array in game.choices:
			_made.append(_card(choice))
	if _was_cursor != game.cursor:
		if _was_cursor >= 0 and mine:
			Sfx.play("tick", -8.0)
		_was_cursor = game.cursor
		for index: int in _made.size():
			var skin := _made[index].get_theme_stylebox("panel") as StyleBoxFlat
			var chosen: bool = index == game.cursor
			skin.bg_color = Color("6a55b8") if chosen else Color(0.16, 0.11, 0.30, 0.88)
			skin.border_color = Color("ffe08a") if chosen else Color.TRANSPARENT


func _card(choice: Array) -> PanelContainer:
	var card := PanelContainer.new()
	var skin: StyleBoxFlat = _skin(Color(0.16, 0.11, 0.30, 0.88), 16, 9.0)
	skin.set_border_width_all(3)
	card.add_theme_stylebox_override("panel", skin)
	card.modulate.a = 1.0 if choice[3] else 0.45
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(head)
	_text(head, choice[0] as String, 23, Color.WHITE)
	if (choice[2] as int) > 0:
		_text(head, str(choice[2]), 23, Color("ffe08a"))
	if not (choice[1] as String).is_empty():
		var help: Label = _text(column, choice[1] as String, 15, Color(1.0, 1.0, 1.0, 0.85))
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		help.custom_minimum_size.x = minf(190.0, 1140.0 / float(game.choices.size()) - 42.0)  # seven rivals fit too
	_cards.add_child(card)
	return card
