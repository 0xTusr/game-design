class_name TrekHud
extends CanvasLayer
## What you read on a big board: everybody's numbers, whose turn it is, the small map, and the menu of whoever chooses.

const WIDEST_NAME: float = 118.0
const DARK := Brand.CHOICE
const LIT := Brand.PICKED
const YES := Brand.YES
const NO_ITEM := Color(1.0, 1.0, 1.0, 0.10)
const DIE_ICON: Texture2D = preload("res://assets/icons/die.png")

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
var _reel: PanelContainer  # the turning cards of a "?" tile
var _reel_icon: TextureRect
var _reel_title: Label
var _reel_seen: int = -1
var _reel_pop: float = 0.0
var _clock: float = 0.0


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
	_big.add_theme_color_override("font_color", Brand.TITLE)
	_small = game._make_label(_root, 27, Control.PRESET_CENTER_TOP, Vector2(0.0, 204.0))
	_small.add_theme_stylebox_override("normal", ControlsBar.chip(5.0))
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
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _skin(Brand.PLATE, 17, 4.0))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(pill)
	_line = _text(pill, "", 21, Color.WHITE)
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
	var plate: StyleBoxFlat = _skin(Color(Brand.PLATE, 0.92), 20, 7.0)  # says something, so it must not look like a button
	plate.set_border_width_all(4)
	_turn_box.add_theme_stylebox_override("panel", plate)
	_turn_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 0)
	_turn_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_turn_box.offset_top = 66.0
	_turn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_turn_box)
	_turn = _text(_turn_box, "", 26, Color.WHITE)
	_build_reel()


func _skin(color: Color, corner: int, margin: float) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = color
	skin.set_corner_radius_all(corner)
	skin.set_content_margin_all(margin)
	skin.content_margin_left = margin * 1.6
	skin.content_margin_right = margin * 1.6
	return skin


## Like a key of a toy piano: a lighter top edge, a thick dark lower edge.
func _key(color: Color, corner: int, margin: float) -> StyleBoxFlat:
	var skin: StyleBoxFlat = _skin(color, corner, margin)
	skin.border_width_bottom = 6
	skin.content_margin_bottom = margin + 6.0
	skin.shadow_color = Color(0.05, 0.02, 0.14, 0.32)
	skin.shadow_size = 5
	skin.shadow_offset = Vector2(0.0, 3.0)
	skin.anti_aliasing_size = 0.8
	_tint(skin, color)
	return skin


func _tint(skin: StyleBoxFlat, color: Color, gold: bool = false) -> void:
	skin.bg_color = color
	skin.border_color = Brand.CREAM if gold else Brand.shade(color)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT] as Array[Side]:
		skin.set_border_width(side, 3 if gold else 0)


func _text(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", BoardShow.INK)
	label.add_theme_constant_override("outline_size", 6 if size >= 18 else 0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _picture(parent: Control, what: Texture2D, size: float) -> TextureRect:
	var made := TextureRect.new()
	made.texture = what
	made.custom_minimum_size = Vector2(size, size)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(made)
	return made


func _chip(text: String) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", _key(DARK, 16, 6.0))
	_text(chip, text, 22, Color.WHITE)
	_guess.add_child(chip)
	return chip


## The cards of a "?" tile: a big one in the middle that keeps changing until somebody stops it.
func _build_reel() -> void:
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.offset_top = -190.0
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(middle)
	_reel = PanelContainer.new()
	_reel.add_theme_stylebox_override("panel", _key(LIT, 28, 16.0))
	_reel.custom_minimum_size = Vector2(300.0, 0.0)
	_reel.visible = false
	middle.add_child(_reel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_reel.add_child(column)
	_reel_icon = _picture(column, null, 132.0)
	_reel_title = _text(column, "", 24, Color.WHITE)
	_reel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _update_reel(delta: float) -> void:
	_reel.visible = game.phase == Minigame.Phase.PLAYING and game.turns.state == TurnManager.State.DRAW and not game.data.events.is_empty()
	if not _reel.visible:
		_reel_seen = -1
		return
	var shown: int = game.drawn if game.drawn >= 0 else int(_clock * game.data.draw_speed) * 5 % game.data.events.size()
	if shown != _reel_seen:
		if _reel_seen >= 0:
			Sfx.play("tick" if game.drawn < 0 else "score", -12.0 if game.drawn < 0 else -4.0)
		_reel_pop = 0.06 if game.drawn < 0 else 0.3
		_reel_seen = shown
	_reel_pop = move_toward(_reel_pop, 0.0, delta * 0.9)
	var event: EventDefinition = game.data.events[shown]
	_reel_icon.texture = event.icon
	_reel_title.text = game.words_of(event)[0]
	_tint(_reel.get_theme_stylebox("panel") as StyleBoxFlat, event.color.darkened(0.25), game.drawn >= 0)
	_reel.pivot_offset = _reel.size / 2.0
	_reel.scale = Vector2.ONE * (1.0 + _reel_pop)


# ---- The list ---------------------------------------------------------------------------------

func _build_list() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _skin(Brand.PANEL, 20, 10.0))
	panel.position = Vector2(14.0, 14.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(panel)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3 if game.crowd <= 4 else -3)
	panel.add_child(grid)
	_text(grid, "", 15, Color.WHITE)
	_picture(grid, game.data.theme.goal_icon, 28.0)
	_picture(grid, game.data.theme.coin_icon, 26.0)
	_text(grid, "Items", 15, Brand.SOFT)
	var size: int = 21 if game.crowd <= 4 else 18
	for seat: int in game.here():
		var who: Label = _text(grid, "", size, BoardShow._readable(game.seat_color(seat)))
		who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var parts: Label = _text(grid, "", size, Color.WHITE)
		var coins: Label = _text(grid, "", size, Color.WHITE)
		for number: Label in [parts, coins] as Array[Label]:
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var pockets := HBoxContainer.new()
		pockets.add_theme_constant_override("separation", 4)
		grid.add_child(pockets)
		for slot: int in game.data.pockets:
			var pocket := PanelContainer.new()  # a hole in the list; what is in it shows as a small picture
			var wide: float = 28.0 if game.crowd <= 4 else 24.0
			pocket.custom_minimum_size = Vector2(wide, wide)
			pocket.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var hole: StyleBoxFlat = _skin(NO_ITEM, 7, 0.0)
			pocket.add_theme_stylebox_override("panel", hole)
			pockets.add_child(pocket)
			_picture(pocket, null, wide)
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
		(row[2] as Label).add_theme_color_override("font_color", Brand.GOOD if game.coins[seat] >= game.price_for(seat) else Color.WHITE)
		var mine: PackedInt32Array = game.items[seat]
		for slot: int in game.data.pockets:
			var pocket := (row[3] as HBoxContainer).get_child(slot) as PanelContainer
			var it: ItemDefinition = game.data.items[mine[slot]] if slot < mine.size() else null
			(pocket.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(it.color, 0.30) if it != null else NO_ITEM
			(pocket.get_child(0) as TextureRect).texture = it.icon if it != null else null


# ---- Every frame ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	visible = game.phase != Minigame.Phase.GUIDE
	if not visible:
		return
	_update_list()
	_update_reel(delta)
	var playing: bool = game.phase == Minigame.Phase.PLAYING
	_map.visible = not game.dark and game.phase != Minigame.Phase.FINISHED
	if playing:
		game._title_label.text = "%s   round %d of %d" % [game.title(), mini(game.round_number, game.rounds), game.rounds]
	_big.text = game.banner[0] if playing else ""
	_small.text = game.banner[1] if playing else ""
	_small.visible = not _small.text.is_empty()
	var seat: int = game.turns.whose()
	var state: TurnManager.State = game.turns.state
	var in_turn: bool = playing and seat >= 0 and state > TurnManager.State.ROUND and state < TurnManager.State.NEXT
	_turn_box.visible = in_turn and game.banner[0].is_empty() and state != TurnManager.State.SHOP or state == TurnManager.State.BATTLE
	var mine: bool = _is_mine(seat)
	if in_turn:
		_turn.text = "YOUR TURN" if mine else "%s's turn" % Session.seat_name(seat, true)
		if state == TurnManager.State.BATTLE and game.battle.size() == 4:
			_turn.text = "%s against %s" % [Session.seat_name(game.battle[0], true), Session.seat_name(game.battle[1], true)]
		(_turn_box.get_theme_stylebox("panel") as StyleBoxFlat).border_color = game.seat_color(seat)
	if state == TurnManager.State.BATTLE:  # room for the two of them
		_big.text = ""
		_small.text = ""
	_line.text = _advice(seat, mine) if playing else ""
	(_line.get_parent() as Control).visible = not _line.text.is_empty()
	_show_cards(mine)
	var call: bool = in_turn and game.can_guess() and _waits()
	_guess.visible = call
	if call:
		var said: int = game.guesses.get(Net.local_seat(), 0) as int
		_tint(_low.get_theme_stylebox("panel") as StyleBoxFlat, YES if said < 0 else DARK)
		_tint(_high.get_theme_stylebox("panel") as StyleBoxFlat, YES if said > 0 else DARK)


func _is_mine(seat: int) -> bool:
	var alien: Alien = game.alien_of(seat)
	return alien != null and alien.is_mine() and not Session.is_bot(seat)


func _waits() -> bool:
	return not Session.demo and _is_mine(Net.local_seat()) and game.turns.whose() != Net.local_seat()


func _advice(seat: int, mine: bool) -> String:
	var who: String = Session.seat_name(seat, true) if seat >= 0 else ""
	match game.turns.state:
		TurnManager.State.ROUND:
			return "%s buy a %s. They are in the light" % [game.data.theme.money(game.price()), game.data.theme.goal_long] if game.banner[0].is_empty() else ""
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
			var shop: ShopDefinition = game.data.shop_on(game.tile_of[seat])
			return (shop.line if shop != null else "Something from the shop?") if mine else "%s is shopping" % who
		TurnManager.State.DRAW:
			if game.drawn >= 0:
				return ""
			return "What will it be? Press to stop" if mine else "%s draws a card" % who
		TurnManager.State.BATTLE:
			if game.battle.size() != 4 or game.battle[2] > 0 and game.battle[3] > 0:
				return ""
			var place: int = game.battle.slice(0, 2).find(Net.local_seat())
			var stop_it: bool = place >= 0 and game.battle[place + 2] == 0 and _is_mine(Net.local_seat())
			return "Stop your die! The higher number wins" if stop_it else "The higher number wins"
		TurnManager.State.NEXT:
			return "%sMinigame: %s" % [game.data.theme.fill("Double {coins}!  ") if game.is_hot() else "", game.next_game]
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
			_tint(_made[index].get_theme_stylebox("panel") as StyleBoxFlat, LIT if index == game.cursor else DARK, index == game.cursor)
	for index: int in _made.size():  # the chosen one stands out, softly
		var goal: float = 1.07 if index == game.cursor else 1.0
		_made[index].pivot_offset = _made[index].size * Vector2(0.5, 0.9)
		_made[index].scale = _made[index].scale.lerp(Vector2.ONE * goal, 1.0 - exp(-16.0 * get_process_delta_time()))
		_made[index].z_index = int(index == game.cursor)


## A card: its picture, its name, what it does, and what it costs on a pill with the money of this board.
func _card(choice: Array) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _key(DARK, 18, 9.0))
	card.modulate = Color.WHITE if choice[3] else Color(0.62, 0.6, 0.7, 0.8)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	card.add_child(column)
	var wide: float = minf(168.0, 1140.0 / float(game.choices.size()) - 42.0)  # seven rivals fit too
	var item: int = choice[4] if choice.size() > 4 else -1
	var icon: Texture2D = game.data.items[item].icon if item >= 0 and item < game.data.items.size() else null
	if game.menu == TurnManager.Menu.READY and item < 0:
		icon = DIE_ICON
	elif game.menu == TurnManager.Menu.SHOP and item < 0:
		icon = game.data.theme.coin_icon
	if icon != null:
		_picture(column, icon, 62.0)
	var head: Label = _text(column, choice[0] as String, 21, Color.WHITE)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not (choice[1] as String).is_empty():
		var help: Label = _text(column, choice[1] as String, 15, Brand.TEXT)
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		help.custom_minimum_size.x = wide
	if (choice[2] as int) > 0:
		var space := Control.new()
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
		space.custom_minimum_size.y = 3.0
		column.add_child(space)
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", _skin(Brand.WELL, 13, 2.0))
		pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(pill)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		pill.add_child(row)
		_picture(row, game.data.theme.coin_icon, 22.0)
		_text(row, str(choice[2]), 20, Brand.TITLE if choice[3] else Brand.BAD)
	_cards.add_child(card)
	return card
