class_name ProgressPanel
extends LobbyPanel
## In the trophy room: your level, your badges, your numbers and how often you won each game.

const WIDE: float = 884.0
const CARD := Vector2(134.0, 134.0)

var _line: Label


static func show_me() -> ProgressPanel:
	Progress.load_once()
	var made := ProgressPanel.new()
	made.layer = 40
	made.process_mode = Node.PROCESS_MODE_ALWAYS
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_child(center)
	var panel: PanelContainer = UiKit.panel()
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(18.0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDE
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	column.add_child(LevelBar.make(WIDE))
	var tabs: Tabs = Tabs.make()
	column.add_child(tabs)
	tabs.add_page("Badges  %d / %d" % [Progress.badges.size(), Progress.BADGES.size()], made._badges())
	tabs.add_page("Numbers", made._numbers())
	tabs.add_page("Games", made._games())
	var done: Button = UiKit.button("Done", made.close, Brand.YES)
	column.add_child(done)
	tabs.focus_first.call_deferred()
	return made


func _badges() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	var cards: Array[ToyCard] = []
	var list: ScrollContainer
	for badge: String in Progress.BADGES:
		var has: bool = Progress.badges.has(badge)
		var card: ToyCard = ToyCard.make(Progress.BADGES[badge][0] as String, Progress.picture_of(badge), CARD,
				func() -> ToyCard.State: return ToyCard.State.PICKED if has else ToyCard.State.OFF, Callable())
		card.focus_entered.connect(func() -> void:
			var far: Vector2i = Progress.how_far(badge)
			_line.text = str(Progress.BADGES[badge][1]) + ("" if has or far.y < 2 else "  (%d of %d)" % [far.x, far.y])
			ToyCard.show_in(card.get_parent().get_parent().get_parent() as ScrollContainer, card))
		cards.append(card)
	list = ToyCard.scroller(ToyCard.grid(cards, 6, 10), Vector2(WIDE, 330.0))
	page.add_child(list)
	_line = UiKit.label("", 20, Brand.TITLE)
	page.add_child(_line)
	return page


func _numbers() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 7)
	var rows: Array = Progress.NUMBERS.map(func(row: Array) -> Array: return [row[0], str(Progress.much(row[1] as String))])
	var best: String = Progress.favourite()
	rows.append(["Played most", "nothing yet" if best.is_empty() else best.capitalize()])
	for row: Array in rows:
		var line := HBoxContainer.new()
		var words: Label = UiKit.label(row[0] as String, 21, Brand.SOFT)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.add_child(words)
		line.add_child(UiKit.label(row[1] as String, 23, Color.WHITE))
		page.add_child(line)
	return page


func _games() -> Control:
	var cards: Array[ToyCard] = []
	for index: int in Lobby.GAME_PATHS.size():
		var path: String = Lobby.GAME_PATHS[index]
		var tally: Array = Progress.games.get(path.get_file().get_basename(), [0, 0])
		var card: ToyCard = ToyCard.make(Lobby.GAME_NAMES[index].capitalize(), GamePicker.picture_of(path), Vector2(202.0, 146.0),
				func() -> ToyCard.State: return ToyCard.State.PLAIN if (tally[0] as int) > 0 else ToyCard.State.OFF, Callable(), true)
		card.tag = "won %d of %d" % [tally[1], tally[0]] if (tally[0] as int) > 0 else "new"
		card.focus_entered.connect(func() -> void:
			ToyCard.show_in(card.get_parent().get_parent().get_parent() as ScrollContainer, card))
		cards.append(card)
	return ToyCard.scroller(ToyCard.grid(cards, 4, 10), Vector2(WIDE, 364.0))
