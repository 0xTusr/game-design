class_name PlayerInput
extends RefCounted
## Registers one set of input actions per local player ("p0_left", "p1_shove", ...).
## Player 0: WASD plus controller 0. Player 1: arrow keys plus controller 1.
## Players 2 to 7: controllers 2 to 7. Online, every machine only uses player 0.

const MAX_PLAYERS: int = 8
const ACTIONS: Array[String] = ["left", "right", "up", "down", "jump", "grab", "shove", "lunge", "throw", "block"]
const DEADZONE: float = 0.25

const KEYS_P0: Dictionary[String, Key] = {
	"left": KEY_A, "right": KEY_D, "up": KEY_W, "down": KEY_S,
	"jump": KEY_SPACE, "grab": KEY_E, "shove": KEY_F, "lunge": KEY_SHIFT, "throw": KEY_Q, "block": KEY_R,
}
const KEYS_P1: Dictionary[String, Key] = {
	"left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN,
	"jump": KEY_ENTER, "grab": KEY_COMMA, "shove": KEY_SLASH, "lunge": KEY_PERIOD, "throw": KEY_M, "block": KEY_N,
}
const PAD_BUTTONS: Dictionary[String, JoyButton] = {
	"jump": JOY_BUTTON_A, "lunge": JOY_BUTTON_B, "shove": JOY_BUTTON_X,
	"grab": JOY_BUTTON_Y, "throw": JOY_BUTTON_RIGHT_SHOULDER,
	"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
}


## The press that closes a menu must not make the alien jump or hit: this long after it, buttons still do nothing.
const AFTER_MENU_MS: int = 130

## Every menu, list or panel that is open right now, by instance id. One of them open: the alien stands still.
static var _open_menus: Dictionary[int, bool] = {}
static var _menu_closed_at: int = -AFTER_MENU_MS


static func menu_opened(menu: Object) -> void:
	_open_menus[menu.get_instance_id()] = true


static func menu_closed(menu: Object) -> void:
	if _open_menus.erase(menu.get_instance_id()):
		_menu_closed_at = Time.get_ticks_msec()


static func in_menu() -> bool:
	for id: int in _open_menus.keys():
		if not is_instance_id_valid(id):  # its scene is gone
			_open_menus.erase(id)
	return not _open_menus.is_empty()


## May a button that goes down now be meant for the alien?
static func can_press() -> bool:
	return not is_typing() and Time.get_ticks_msec() - _menu_closed_at >= AFTER_MENU_MS


## Somebody types in a box, or a menu is open, while the game goes on: the buttons are not for the alien.
static func is_typing() -> bool:
	if in_menu():
		return true
	var field := (Engine.get_main_loop() as SceneTree).root.gui_get_focus_owner() as LineEdit
	return field != null and field.is_editing()


## Alone at this machine (against CPUs or online): any controller works, whatever its number.
## Several people here: controller 1 is player 1, controller 2 is player 2, and so on.
static func _device_of(player: int) -> int:
	return -1 if player == 0 and (Net.mode != Net.Mode.LOCAL or Session.human_count() == 1) else player


static func devices_of(player: int) -> Array[int]:
	return Input.get_connected_joypads() if _device_of(player) < 0 else ([player] as Array[int])


static func action_name(player: int, action: String) -> StringName:
	return StringName("p%d_%s" % [player, action])


static func register_all() -> void:
	_open_menus_to_pads()
	for player: int in MAX_PLAYERS:
		for action: String in ACTIONS:
			var name: StringName = action_name(player, action)
			if InputMap.has_action(name):
				InputMap.erase_action(name)
			InputMap.add_action(name, DEADZONE)
		if player == 0:
			_add_keys(player, KEYS_P0)
			if Session.bot_count > 0:
				# Playing alone against the computer: arrow keys work too.
				_add_keys(player, KEYS_P1)
		elif player == 1:
			_add_keys(player, KEYS_P1)
		_add_pad(player)


## Godot's menus have no controller button for "select" or "back" by themselves. X (PS5) or A (Xbox)
## selects, Circle or B goes back, and every connected controller can do it.
static func _open_menus_to_pads() -> void:
	var pairs: Dictionary[StringName, JoyButton] = {&"ui_accept": JOY_BUTTON_A, &"ui_cancel": JOY_BUTTON_B}
	for action: StringName in pairs:
		var button := InputEventJoypadButton.new()
		button.device = -1
		button.button_index = pairs[action]
		if not InputMap.action_has_event(action, button):
			InputMap.action_add_event(action, button)
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right"] as Array[StringName]:
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				event.device = -1


static func _add_keys(player: int, keys: Dictionary[String, Key]) -> void:
	for action: String in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keys[action]
		InputMap.action_add_event(action_name(player, action), event)


static func _add_pad(player: int) -> void:
	var sticks: Dictionary[String, Array] = {
		"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
		"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0],
		"block": [JOY_AXIS_TRIGGER_LEFT, 1.0], "grab": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
	}
	for action: String in sticks:
		var motion := InputEventJoypadMotion.new()
		motion.device = _device_of(player)
		motion.axis = sticks[action][0] as JoyAxis
		motion.axis_value = sticks[action][1] as float
		InputMap.action_add_event(action_name(player, action), motion)
	for action: String in PAD_BUTTONS:
		var button := InputEventJoypadButton.new()
		button.device = _device_of(player)
		button.button_index = PAD_BUTTONS[action]
		InputMap.action_add_event(action_name(player, action), button)
