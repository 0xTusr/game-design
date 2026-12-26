extends CanvasLayer
## Autoload "Touch": plays the game with two thumbs. Left half: a stick that starts wherever the thumb lands. Right: a button for
## every move that counts right now, taken from the ControlsBar, so no minigame has to know about phones.
## Nothing of this shows until somebody touches the screen; a key, a controller or a real mouse makes it go away again.

signal changed

## Everything is in units of the 1280 x 720 the game is drawn in.
@export var stick_radius: float = 92.0  ## so far the thumb moves for full speed
@export var stick_dead: float = 0.16  ## this part of it does nothing
@export var stick_zone := Vector2(0.46, 0.22)  ## left of this part of the width, and below this part of the height
@export var main_radius: float = 74.0
@export var side_radius: float = 56.0
@export var reach: float = 1.25  ## a button also takes thumbs that land just beside it
@export var edge := Vector2(34.0, 30.0)  ## from the corner of the screen
@export_range(0.2, 1.0, 0.05) var glass: float = 0.72

const SIDE_KEYS: Array[Key] = [KEY_VOLUMEUP, KEY_VOLUMEDOWN, KEY_VOLUMEMUTE, KEY_BACK, KEY_MENU]  # the phone itself, not a keyboard
const PAUSE: String = "pause"
const COLORS: Dictionary[String, Color] = {
	"jump": Brand.GREEN, "shove": Brand.ORANGE, "lunge": Brand.BLUE, "grab": Brand.GOLD, "block": Brand.PINK, "throw": Brand.GOLD,
}
## Where the small buttons sit round the big one: degrees (0 = left of it, 90 = above it).
const PLACES: Array[float] = [0.0, 46.0, 92.0]
const FAR_PLACES: Array[float] = [92.0, 70.0]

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


func _ready() -> void:
	layer = 40  # over the game, under the pause menu
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pad = Control.new()
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad.draw.connect(_draw_pad)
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
	if actions.has("jump"):
		actions.erase("jump")
		actions.push_front("jump")
	var screen: Vector2 = _pad.size
	var middle := Vector2(screen.x - edge.x - _gaps.y - main_radius, screen.y - edge.y - main_radius)
	for index: int in actions.size():
		if index == 0:
			_spots[actions[0]] = Vector3(middle.x, middle.y, main_radius)
			continue
		var near: bool = index <= PLACES.size()
		var angle: float = deg_to_rad(PLACES[index - 1] if near else FAR_PLACES[mini(index - 1 - PLACES.size(), FAR_PLACES.size() - 1)])
		var far: float = main_radius + side_radius + 28.0 + (0.0 if near else side_radius * 2.0 + 10.0)
		var at: Vector2 = middle + Vector2(-cos(angle), -sin(angle)) * far
		_spots[actions[index]] = Vector3(at.x, at.y, side_radius)
	_spots[PAUSE] = Vector3(minf(screen.x * 0.5 + 345.0, screen.x - 290.0), 40.0, 28.0)


## A button has room for a word or two: "Shove them into the light" becomes "Shove".
static func _short(text: String) -> String:
	var first: String = text.get_slice(":", 0).get_slice("(", 0).strip_edges()
	return first if first.length() <= 11 else first.get_slice(" ", 0).trim_suffix(",").trim_suffix("!")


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
			_steer(_stick_from)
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
	if at.x < _pad.size.x * stick_zone.x and at.y > _pad.size.y * stick_zone.y and not _fingers.values().has(ControlsBar.MOVE):
		_fingers[index] = ControlsBar.MOVE
		_stick_from = at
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

func _draw_pad() -> void:
	var steering: bool = _fingers.values().has(ControlsBar.MOVE)
	var home := Vector2(edge.x + _gaps.x + stick_radius + 30.0, _pad.size.y - edge.y - stick_radius - 14.0)
	var base: Vector2 = _stick_from if steering else home
	_disc(base, stick_radius, Brand.PLATE, 0.55 * glass)
	_pad.draw_arc(base, stick_radius, 0.0, TAU, 64, Color(Brand.CREAM, 0.5 * glass), 3.0, true)
	_disc(base + _stick * stick_radius * 0.72, stick_radius * 0.44, Brand.CREAM, glass if steering else glass * 0.7)
	for action: String in _spots:
		var spot: Vector3 = _spots[action]
		var at := Vector2(spot.x, spot.y)
		if action == PAUSE:
			_disc(at, spot.z, Brand.PLATE, 0.8)
			for side: float in [-6.0, 6.0]:
				_pad.draw_line(at + Vector2(side, -9.0), at + Vector2(side, 9.0), Brand.CREAM, 5.0)
			continue
		var held: bool = _fingers.values().has(action)
		var color: Color = COLORS.get(action, Brand.GOLD)
		_disc(at + Vector2(0.0, 5.0), spot.z, Brand.shade(color), glass)  # the darker edge underneath, like our toys
		var top: Vector2 = at + Vector2(0.0, 4.0 if held else 0.0)
		_disc(top, spot.z, color.lightened(0.25) if held else color, 1.0 if held else glass)
		_word(top, _words.get(action, "") as String, spot.z)


func _disc(at: Vector2, radius: float, color: Color, alpha: float) -> void:
	_pad.draw_circle(at, radius, Color(color, color.a * alpha), true, -1.0, true)


func _word(at: Vector2, text: String, radius: float) -> void:
	var font: Font = _pad.get_theme_default_font()
	var lines: PackedStringArray = text.split(" ", false, 1)
	var size: int = 27
	for line: String in lines:
		while size > 15 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > radius * 1.72:
			size -= 1
	var high: float = float(size) * 1.0
	for index: int in lines.size():
		var wide: float = font.get_string_size(lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_pad.draw_string(font, at + Vector2(-wide / 2.0, high * (float(index) - float(lines.size() - 1) / 2.0) + float(size) * 0.34), lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Brand.INK)
