extends CanvasLayer
## Autoload "Touch": plays the game with two thumbs. Left half: a stick that starts wherever the thumb lands. Right: a button for
## every move that counts right now, taken from the ControlsBar, so no minigame has to know about phones.
## Nothing of this shows until somebody touches the screen; a key, a controller or a real mouse makes it go away again.

signal changed
## The camera hole moved to the other side, or the window has another shape (Phone.keep_clear).
signal edges_changed
## A short tap on the picture itself, beside the buttons, in the half of the stick.
signal tapped(at: Vector2)

## Everything is in units of the 1280 x 720 the game is drawn in.
@export var stick_radius: float = 80.0  ## so far the thumb moves for full speed
@export var stick_dead: float = 0.16  ## this part of it does nothing
@export var stick_zone := Vector2(0.46, 0.22)  ## left of this part of the width, and below this part of the height
@export var main_radius: float = 54.0
@export var side_radius: float = 43.0
@export var reach: float = 1.4  ## a button also takes thumbs that land just beside it
@export var edge := Vector2(30.0, 26.0)  ## from the corner of the screen
@export_range(0.1, 1.0, 0.05) var glass: float = 0.42  ## how much a button hides of the game while no thumb is on it
@export var tap_seconds: float = 0.25  ## shorter than this and without moving: a tap, not the stick

const SIDE_KEYS: Array[Key] = [KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE, KEY_BACK, KEY_MENU]  # the phone itself, not a keyboard
const PAUSE: String = "pause"
const COLORS: Dictionary[String, Color] = {
	"jump": Brand.GREEN, "shove": Brand.ORANGE, "lunge": Brand.BLUE, "grab": Brand.GOLD, "block": Brand.PINK, "throw": Brand.GOLD,
}
## Where the small buttons sit round the big one, on the bow a thumb makes by itself: degrees (0 = left of it, 90 = above it).
## Up to three sit close; with four the bow is wider, so they never touch.
const PLACES: Array[float] = [0.0, 47.0, 94.0]
const PLACES_OF_FOUR: Array[float] = [-11.0, 26.0, 63.0, 100.0]
const FAR_PLACES: Array[float] = [45.0, 10.0, 80.0]
## The sign on a button follows what it does right now: the first word that fits, else the sign of the move itself.
const SIGN_WORDS: Dictionary[String, String] = {
	"throw": "throw", "pass": "throw", "cast": "throw", "shoot": "shoot", "hit": "shoot", "map": "board", "back": "back", "duck": "down",
	"faster": "lunge", "turbo": "lunge", "dash": "lunge", "dodge": "lunge", "dive": "lunge", "send": "lunge", "hop": "jump", "jump": "jump", "shove": "shove",
	"yes": "use", "stop": "use", "now": "use", "flip": "use", "use": "use", "press": "use", "let go": "use", "roll the": "use", "choose": "use", "open": "use",
	"come": "call", "one more": "plus", "one less": "minus", "next": "level",
}

## Somebody plays by touch at this moment.
var on: bool = false

var _bars: Array[ControlsBar] = []
var _pad: Control
var _spots: Dictionary[String, Vector3] = {}  # action -> x, y, radius
var _words: Dictionary[String, String] = {}
var _fingers: Dictionary[int, String] = {}  # finger -> the action it holds, "move" for the stick
var _stick_from: Vector2 = Vector2.ZERO
var _stick: Vector2 = Vector2.ZERO
var _gaps: Vector2 = Vector2.ZERO  # what the camera hole takes on the left and on the right
var _gaps_age: float = 1.0
var _signs: Dictionary[String, String] = {}  # action -> file of its sign
var _landed: Dictionary[int, Array] = {}  # finger of the stick -> where and when it came down
var _pictures: Dictionary[String, Texture2D] = {}


func _ready() -> void:
	layer = 40  # over the game, under the pause menu
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pad = Control.new()
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_draw_pad)
	_pad.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_pad)
	visible = false
	# A phone shows them from the start, before the first touch in a game: people look for them.
	if Phone.here:
		switch(true)
	if Phone.app:
		add_child(LetterRoom.new())
		get_tree().quit_on_go_back = false


func switch(value: bool) -> void:
	if value == on:
		return
	on = value
	if not on:
		_let_go()
	changed.emit()


## The bars at the bottom of the screen tell what the buttons do.
func listen_to(bar: ControlsBar) -> void:
	_bars.append(bar)


func forget(bar: ControlsBar) -> void:
	_bars.erase(bar)


## Android's own way back (a swipe from the edge) does what Esc does on a PC.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	for down: bool in [true, false]:
		var key := InputEventKey.new()
		key.device = InputEvent.DEVICE_ID_EMULATION  # not somebody who plugged in a keyboard
		key.keycode = KEY_ESCAPE
		key.physical_keycode = KEY_ESCAPE
		key.pressed = down
		Input.parse_input_event(key)


func _process(delta: float) -> void:
	_gaps_age += delta
	if _gaps_age >= 1.0:  # turning the phone round moves the hole to the other side
		_gaps_age = 0.0
		if Phone.look_at_edges(get_viewport()):
			edges_changed.emit()
		_gaps = Phone.gaps(get_viewport())
	var moves: Array = _moves() if on and not PlayerInput.is_typing() else []
	visible = not moves.is_empty()
	if not visible:
		if not _fingers.is_empty():
			_let_go()
		return
	_lay_out(moves)
	for finger: int in _fingers.keys():
		var held: String = _fingers[finger]
		if held != ControlsBar.MOVE and not _spots.has(held):  # that button is gone
			_press(held, false)
			_fingers.erase(finger)
	_pad.queue_redraw()


func _moves() -> Array:
	for bar: ControlsBar in _bars:
		if bar.is_visible_in_tree() and not bar.moves().is_empty():
			return bar.moves()
	return []


## The first move that is no stick gets the big button; jump whenever there is one.
func _lay_out(moves: Array) -> void:
	_spots.clear()
	_words.clear()
	var actions: Array[String] = []
	for move: Array in moves:
		var action: String = move[0]
		if action != ControlsBar.MOVE and action != PAUSE:
			actions.append(action)
			_words[action] = _short(move[1] as String)
			_signs[action] = sign_name(action, move[1] as String)
	if actions.has("jump"):
		actions.erase("jump")
		actions.push_front("jump")
	var screen: Vector2 = _pad.size
	var middle := Vector2(screen.x - edge.x - _gaps.y - main_radius, screen.y - edge.y - main_radius)
	for index: int in actions.size():
		if index == 0:
			_spots[actions[0]] = Vector3(middle.x, middle.y, main_radius)
			continue
		var places: Array[float] = PLACES_OF_FOUR if actions.size() > PLACES.size() + 1 else PLACES
		var near: bool = index <= places.size()
		var angle: float = deg_to_rad(places[index - 1] if near else FAR_PLACES[mini(index - 1 - places.size(), FAR_PLACES.size() - 1)])
		var far: float = main_radius + side_radius + (49.0 if places == PLACES_OF_FOUR else 22.0) + (0.0 if near else side_radius * 2.0 + 10.0)
		var at: Vector2 = middle + Vector2(-cos(angle), -sin(angle)) * far
		_spots[actions[index]] = Vector3(at.x, at.y, side_radius)
	_spots[PAUSE] = Vector3(screen.x - _gaps.y - 40.0, 40.0, 25.0)  # the corner: nothing else is allowed there (Phone.keep_clear)


static func sign_name(action: String, what: String) -> String:
	var said: String = what.to_lower()
	for word: String in SIGN_WORDS:
		if said.begins_with(word) or word == "map" and said.contains(word):
			return SIGN_WORDS[word]
	return action if ResourceLoader.exists(Marks.SIGNS % action) else "use"


## The sign of a button, small, for a text that tells which one to press.
func sign_of(action: String, what: String) -> Control:
	var made := TextureRect.new()
	made.texture = _picture(sign_name(action, what))
	made.custom_minimum_size = Vector2(26.0, 26.0)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	made.modulate = (COLORS.get(action, Brand.GOLD) as Color).lightened(0.3)
	return made


func _picture(file: String) -> Texture2D:
	if not _pictures.has(file):
		_pictures[file] = load(Marks.SIGNS % file)
	return _pictures[file]


## Is this place the stick's or a button's? Then a click that came from this finger is not meant for the picture.
func takes(at: Vector2) -> bool:
	return visible and on and (not _button_at(at).is_empty() or _is_stick(at))


func is_steering() -> bool:
	return _stick.length() >= stick_dead and _fingers.values().has(ControlsBar.MOVE)


func _is_stick(at: Vector2) -> bool:
	return at.x < _pad.size.x * stick_zone.x and at.y > _pad.size.y * stick_zone.y


## A button has room for a word or two: "Shove them into the light" becomes "Shove".
static func _short(text: String) -> String:
	var first: String = text.get_slice(":", 0).get_slice("(", 0).strip_edges()
	first = first.trim_suffix("!")
	return first if first.length() <= 9 else first.get_slice(" ", 0).trim_suffix(",").trim_suffix("!")


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	var click := event as InputEventMouseButton
	if touch != null:
		if touch.pressed:
			switch(true)
		if _finger(touch.index, touch.position, touch.pressed):
			get_viewport().set_input_as_handled()
	elif drag != null:
		if _fingers.get(drag.index, "") == ControlsBar.MOVE:
			_steer(drag.position)
			get_viewport().set_input_as_handled()
	elif on and event.is_pressed() and (event is InputEventKey and event.device != InputEvent.DEVICE_ID_EMULATION and not SIDE_KEYS.has((event as InputEventKey).keycode) and not PlayerInput.is_typing() or event is InputEventJoypadButton
			or click != null and click.device != InputEvent.DEVICE_ID_EMULATION):
		switch(false)


## True when the finger was meant for the game, not for a menu.
func _finger(index: int, at: Vector2, down: bool) -> bool:
	if not down:
		if not _fingers.has(index):
			return false
		var held: String = _fingers[index]
		_fingers.erase(index)
		if held == ControlsBar.MOVE:
			var landed: Array = _landed.get(index, [at, 0])
			_steer(_stick_from)
			if at.distance_to(landed[0] as Vector2) < 16.0 and Time.get_ticks_msec() - (landed[1] as int) < tap_seconds * 1000.0:
				tapped.emit(at)
		else:
			_press(held, false)
		return true
	if not visible:
		return false
	var action: String = _button_at(at)
	if action == PAUSE:
		_ask_pause()
		return true
	if not action.is_empty():
		_fingers[index] = action
		_press(action, true)
		return true
	if _is_stick(at) and not _fingers.values().has(ControlsBar.MOVE):
		_fingers[index] = ControlsBar.MOVE
		_stick_from = at
		_landed[index] = [at, Time.get_ticks_msec()]
		_steer(at)
		return true
	return false


## Where the buttons are now: action -> [x, y]. Empty while nobody plays with thumbs. For the browser test.
func spots() -> Dictionary:
	var where: Dictionary = {}
	if visible and on:
		for action: String in _spots:
			where[action] = [roundi(_spots[action].x), roundi(_spots[action].y)]
	return where


func _button_at(at: Vector2) -> String:
	var best: String = ""
	var nearest: float = 1.0
	for action: String in _spots:
		var spot: Vector3 = _spots[action]
		var gap: float = at.distance_to(Vector2(spot.x, spot.y)) / (spot.z * reach)
		if gap < nearest:
			nearest = gap
			best = action
	return best


## The stick: feeds the same four directions as a controller.
func _steer(at: Vector2) -> void:
	_stick = ((at - _stick_from) / stick_radius).limit_length(1.0)
	var move: Vector2 = Vector2.ZERO if _stick.length() < stick_dead else _stick
	var ways: Dictionary[String, float] = {"left": -move.x, "right": move.x, "up": -move.y, "down": move.y}
	for way: String in ways:
		if ways[way] > 0.0:
			Input.action_press(PlayerInput.action_name(0, way), ways[way])
		else:
			Input.action_release(PlayerInput.action_name(0, way))


## As an event, because some games listen for the press itself.
func _press(action: String, down: bool) -> void:
	var event := InputEventAction.new()
	event.action = PlayerInput.action_name(0, action)
	event.pressed = down
	event.strength = 1.0 if down else 0.0
	Input.parse_input_event(event)


## One short press, for a button in a menu that stands for a key.
func tap(action: String) -> void:
	_press(action, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_press(action, false)


func _ask_pause() -> void:
	for menu: Node in get_tree().get_nodes_in_group(PauseMenu.GROUP):
		(menu as PauseMenu).open()
		return


func _let_go() -> void:
	for finger: int in _fingers:
		if _fingers[finger] != ControlsBar.MOVE:
			_press(_fingers[finger], false)
	_fingers.clear()
	_steer(_stick_from)


# ---- The picture -----------------------------------------------------------------------------

## Quiet glass with a coloured edge, a white sign and a word under it: you see the game through it until a thumb is there.
func _draw_pad() -> void:
	var steering: bool = _fingers.values().has(ControlsBar.MOVE)
	var home := Vector2(edge.x + _gaps.x + stick_radius + 22.0, _pad.size.y - edge.y - stick_radius - 14.0)
	var base: Vector2 = _stick_from if steering else home
	_disc(base, stick_radius, Brand.INK, 0.45 * glass if not steering else glass)
	_pad.draw_arc(base, stick_radius, 0.0, TAU, 64, Color(Brand.CREAM, 0.75 if steering else 0.4), 2.5, true)
	_disc(base + _stick * stick_radius * 0.72, stick_radius * 0.42, Brand.CREAM, 0.95 if steering else 0.5)
	for action: String in _spots:
		var spot: Vector3 = _spots[action]
		var at := Vector2(spot.x, spot.y)
		if action == PAUSE:
			_disc(at, spot.z, Brand.INK, 0.6)
			_pad.draw_arc(at, spot.z, 0.0, TAU, 48, Color(Brand.CREAM, 0.6), 2.0, true)
			_stamp("pause", at, spot.z * 1.1, Brand.CREAM)
			continue
		var held: bool = _fingers.values().has(action)
		var color: Color = COLORS.get(action, Brand.GOLD)
		_disc(at, spot.z, color if held else Brand.INK, 0.95 if held else glass)
		_pad.draw_arc(at, spot.z - 1.5, 0.0, TAU, 56, Color(color.lightened(0.15), 1.0 if held else 0.85), 4.0, true)
		var white: Color = Brand.INK if held else Color.WHITE
		_stamp(_signs.get(action, "use") as String, at + Vector2(0.0, -spot.z * 0.2), spot.z * 0.86, white)
		_word(at + Vector2(0.0, spot.z * 0.52), _words.get(action, "") as String, spot.z, white, not held)


func _stamp(file: String, at: Vector2, size: float, color: Color) -> void:
	_pad.draw_texture_rect(_picture(file), Rect2(at - Vector2.ONE * size / 2.0, Vector2.ONE * size), false, color)


func _disc(at: Vector2, radius: float, color: Color, alpha: float) -> void:
	_pad.draw_circle(at, radius, Color(color, color.a * alpha), true, -1.0, true)


## One small word, with a dark edge so that it can be read over any floor.
func _word(at: Vector2, text: String, radius: float, color: Color, edged: bool) -> void:
	var font: Font = _pad.get_theme_default_font()
	var size: int = 19 if radius > 50.0 else 16
	while size > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > radius * 1.6:
		size -= 1
	var place: Vector2 = at + Vector2(-font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0, float(size) * 0.34)
	if edged:
		_pad.draw_string_outline(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(Brand.INK, 0.8))
	_pad.draw_string(font, place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
