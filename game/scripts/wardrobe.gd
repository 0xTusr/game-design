class_name Wardrobe
extends LobbyPanel
## What you look like: your alien stands on a turning plate, and beside it are tabs with cards for the alien, its colour, hats and
## glasses. Press a card to wear it. Right stick, or dragging beside the panel, turns you round.

## How far the plate swings by itself (degrees), and how long one way there and back takes.
@export var swing: float = 28.0
@export var swing_seconds: float = 6.0
## How fast the right stick turns, and how far a drag does (turns per second, turns per screen width).
@export var stick_speed: float = 0.6
@export var drag_turns: float = 1.1

const WIDE: float = 560.0

## Radians from facing the camera.
var turn: float = 0.0

var _own: float = 0.0  # what the player turned
var _spin: float = 0.0  # a whole turn after something new was put on
var _age: float = 0.0
var _dragging: bool = false
var _cards: Array[ToyCard] = []


## `now(what)` gives what is worn, `pick(what, value)` puts it on; what: 0 colour, 1 alien, 2 hat, 3 glasses. `taken()`: colours of others.
static func dress_up(now: Callable, pick: Callable, taken: Callable) -> Wardrobe:
	var made := Wardrobe.new()
	made.layer = 40
	made.process_mode = Node.PROCESS_MODE_ALWAYS
	var panel: PanelContainer = UiKit.panel()
	(panel.get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(18.0)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	made.add_child(panel)
	Phone.keep_clear(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDE
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var tabs: Tabs = Tabs.make()
	var put_on: Callable = func(what: int, value: int) -> void:
		if now.call(what) == value or what == 0 and (taken.call() as Array).has(value):
			return
		pick.call(what, value)
		made._spin = 1.0
		made.refresh()
	var aliens: Array[ToyCard] = []
	for kind: int in AlienRig.KINDS.size():
		aliens.append(made._card(AlienRig.TITLES[kind], load("res://assets/icons/face_%s.png" % AlienRig.KINDS[kind]) as Texture2D, 1, kind, now, put_on))
	tabs.add_page("Alien", ToyCard.scroller(ToyCard.grid(aliens, 4), Vector2(WIDE, 372.0)))
	var colors: Array[ToyCard] = []
	for index: int in Session.PALETTE.size():
		var card: ToyCard = made._card("", null, 0, index, now, put_on, taken)
		card.paint = Session.PALETTE[index]
		colors.append(card)
	tabs.add_page("Colour", ToyCard.scroller(ToyCard.grid(colors, 4), Vector2(WIDE, 372.0)))
	var hats: Array[ToyCard] = []
	for index: int in AlienHat.FILES.size():
		hats.append(made._card(AlienHat.TITLES[index], picture("hat", AlienHat.FILES[index]), 2, index, now, put_on))
	tabs.add_page("Hat", ToyCard.scroller(ToyCard.grid(hats, 4), Vector2(WIDE, 372.0)))
	var pairs: Array[ToyCard] = []
	for index: int in AlienGlasses.FILES.size():
		pairs.append(made._card(AlienGlasses.TITLES[index], picture("glasses", AlienGlasses.FILES[index]), 3, index, now, put_on))
	tabs.add_page("Glasses", ToyCard.scroller(ToyCard.grid(pairs, 4), Vector2(WIDE, 372.0)))
	tabs.tab_changed.connect(func(_tab: int) -> void: made.refresh())
	column.add_child(NameBox.make())
	column.add_child(tabs)
	column.add_child(UiKit.button("Done", made.close, Brand.YES))
	for card: ToyCard in made._cards:
		card.focus_entered.connect(func() -> void:
			ToyCard.show_in(card.get_parent().get_parent().get_parent() as ScrollContainer, card))
	made.refresh()
	(aliens[now.call(1) as int] as Control).grab_focus.call_deferred()
	var again := Timer.new()  # the host's answer takes a moment, and friends change theirs too
	again.wait_time = 0.25
	again.autostart = true
	again.timeout.connect(made.refresh)
	made.add_child(again)
	return made


## Made by tools/icons/make.sh. Nothing on = no picture.
static func picture(kind: String, file: String) -> Texture2D:
	var path: String = "res://assets/icons/%s_%s.png" % [kind, file]
	return load(path) as Texture2D if not file.is_empty() and ResourceLoader.exists(path) else null


func _card(title: String, what: Texture2D, which: int, value: int, now: Callable, put_on: Callable, taken: Callable = Callable()) -> ToyCard:
	var say: Callable = func() -> ToyCard.State:
		if now.call(which) == value:
			return ToyCard.State.PICKED
		return ToyCard.State.GONE if taken.is_valid() and (taken.call() as Array).has(value) else ToyCard.State.PLAIN
	var made: ToyCard = ToyCard.make(title, what, Vector2(124.0, 128.0), say, put_on.bind(which, value))
	_cards.append(made)
	return made


func refresh() -> void:
	for card: ToyCard in _cards:
		var was: ToyCard.State = card.state
		var now: ToyCard.State = card._say_state.call()
		if card.paint.a > 0.0:
			card.rename("Yours" if now == ToyCard.State.PICKED else "Taken" if now == ToyCard.State.GONE else "")
		if was != now:
			card.refresh()


func _process(delta: float) -> void:
	_age += delta
	_spin = move_toward(_spin, 0.0, delta / 0.7)
	var stick: float = 0.0
	for pad: int in Input.get_connected_joypads():
		var push: float = Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X)
		stick = push if absf(push) > absf(stick) else stick
	if absf(stick) > 0.25:
		_own += stick * stick_speed * TAU * delta
	var ease_out: float = 1.0 - pow(1.0 - _spin, 3.0)
	turn = _own + deg_to_rad(swing) * sin(_age * TAU / swing_seconds) + ease_out * TAU


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	var move := event as InputEventMouseMotion
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_dragging = click.pressed
	elif move != null and _dragging:
		_own += move.relative.x / get_viewport().get_visible_rect().size.x * TAU * drag_turns
