extends Node
## Plays with pretend thumbs: the stick moves the alien, the button makes it jump, every game gets the buttons it needs, on a wide
## phone and on a tablet. Run: godot --headless --path game --fixed-fps 60 res://tests/touch_test.tscn -- --local --bots=3

const SCREENS: Array[Vector2i] = [Vector2i(1560, 720), Vector2i(1280, 960)]  # what a phone and a tablet make of 1280 x 720

var _failures: int = 0


func _ready() -> void:
	Options.use_file = false
	_run.call_deferred()


func _run() -> void:
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_tree().root.size = SCREENS[0]
	_check(not Touch.on, "nothing to see before the first touch")
	await _play()
	for path: String in Lobby.GAME_PATHS:
		await _look_at(path)
	print("RESULT: %s" % ("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures))
	get_tree().quit(_failures)


func _play() -> void:
	var game: Minigame = await _open("res://scenes/minigames/slick_rink.tscn")
	_touch(3, Vector2(300.0, 500.0), true)
	_check(Touch.on, "a touch brings the buttons")
	_touch(3, Vector2(300.0, 500.0), false)
	await _wait(3)
	var alien: Alien = game.alien_of(0)
	var from: Vector3 = alien.global_position
	_touch(0, Vector2(300.0, 500.0), true)
	_drag(0, Vector2(300.0, 400.0))
	await _wait(24)
	_check(alien.global_position.z < from.z - 0.3, "thumb up: the alien walks away from us (%.2f)" % (alien.global_position.z - from.z))
	var spot: Vector3 = Touch._spots["jump"]
	var highest: float = alien.global_position.y
	_touch(1, Vector2(spot.x, spot.y), true)
	for tick: int in 14:
		await _wait(1)
		highest = maxf(highest, alien.global_position.y)
	_check(highest > from.y + 0.4, "the second thumb jumps meanwhile (%.2f)" % (highest - from.y))
	_touch(1, Vector2(spot.x, spot.y), false)
	_touch(0, Vector2(300.0, 400.0), false)
	await _wait(2)
	_check(Input.get_vector("p0_left", "p0_right", "p0_up", "p0_down").is_zero_approx(), "let go: the stick is in the middle")
	var pause: Vector3 = Touch._spots[Touch.PAUSE]
	_touch(0, Vector2(pause.x, pause.y), true)
	_touch(0, Vector2(pause.x, pause.y), false)
	await _wait(3)
	_check(PlayerInput.in_menu() and not Touch.visible, "the pause button opens the menu, the buttons make way")
	get_tree().paused = false
	Touch.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(3)
	_check(not PlayerInput.in_menu() and Touch.on, "Android's way back closes the menu, the thumbs stay")
	Touch.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(3)
	_check(PlayerInput.in_menu() and Touch.on, "and opens it")
	get_tree().paused = false
	for key_of_phone: Key in [KEY_VOLUMEUP, KEY_BACK]:  # Android sends its way back as a key as well
		var pressed := InputEventKey.new()
		pressed.keycode = key_of_phone
		pressed.pressed = true
		Input.parse_input_event(pressed)
	await _wait(3)
	_check(Touch.on, "volume and back of a phone are no keyboard")
	_check(is_equal_approx(Phone.lift(600.0, 350.0, 720.0), 244.0) and Phone.lift(300.0, 350.0, 720.0) == 0.0 and Phone.lift(700.0, 0.0, 720.0) == 0.0,
			"a box under the letters goes up, others stay")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	Input.parse_input_event(key)
	await _wait(3)
	key = key.duplicate()
	key.physical_keycode = KEY_W
	Input.parse_input_event(key)
	await _wait(3)
	_check(not Touch.on, "a key: the buttons are gone")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	game.queue_free()
	await _wait(2)


func _look_at(path: String) -> void:
	var name_of: String = path.get_file().get_basename()
	var game: Minigame = await _open(path)
	Touch.switch(true)
	for screen: Vector2i in SCREENS:
		get_tree().root.size = screen
		await _wait(3)
		var needed: PackedStringArray = []
		for move: Array in game.controls():
			if move[0] != ControlsBar.MOVE:
				needed.append(move[0] as String)
		var missing: Array = Array(needed).filter(func(action: String) -> bool: return not Touch._spots.has(action))
		_check(missing.is_empty(), "%s: a button for every move %s" % [name_of, missing])
		var names: Array = Touch._spots.keys()
		var size: Vector2 = Touch._pad.size
		for one: String in names:
			var spot: Vector3 = Touch._spots[one]
			if spot.x - spot.z < size.x * Touch.stick_zone.x or spot.x + spot.z > size.x or spot.y - spot.z < 0.0 or spot.y + spot.z > size.y:
				_check(false, "%s: %s is off the screen or in the way of the stick %s of %s" % [name_of, one, spot, size])
			for other: String in names:
				var next: Vector3 = Touch._spots[other]
				if one < other and Vector2(spot.x, spot.y).distance_to(Vector2(next.x, next.y)) < spot.z + next.z + 4.0:
					_check(false, "%s: %s and %s overlap" % [name_of, one, other])
	Touch.switch(false)
	game.queue_free()
	await _wait(2)


func _open(path: String) -> Minigame:
	var game := (load(path) as PackedScene).instantiate() as Minigame
	add_child(game)
	await _wait(3)
	game.skip_intro()
	await _wait(3)
	return game


func _touch(finger: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = down
	get_tree().root.push_input(event)


func _drag(finger: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = at
	get_tree().root.push_input(event)


func _wait(ticks: int) -> void:
	for tick: int in ticks:
		await get_tree().physics_frame


func _check(good: bool, label: String) -> void:
	print("%s  %s" % ["PASS" if good else "FAIL", label])
	if not good:
		_failures += 1
