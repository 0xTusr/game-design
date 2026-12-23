extends Node
## Opens a real window, presses F11, plays a minigame in fullscreen for a while and measures it,
## then goes back to a window. Run it alone (it fills the screen for about 15 seconds):
##   godot --path game res://tests/fullscreen_check.tscn -- --local --bots=3 --demo

const SECONDS: float = 11.0

var _failures: int = 0
var _times: PackedFloat32Array = PackedFloat32Array()
var _measuring: bool = false


func _ready() -> void:
	_run.call_deferred()


func _process(delta: float) -> void:
	if _measuring:
		_times.append(delta * 1000.0)


func _check(condition: bool, label: String) -> void:
	print("%s  %s" % ["PASS" if condition else "FAIL", label])
	_failures += int(not condition)


func _press_f11() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_F11
	event.physical_keycode = KEY_F11
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().create_timer(1.0).timeout


func _run() -> void:
	var was_full: bool = Options.fullscreen
	await get_tree().create_timer(0.5).timeout
	if was_full:
		await _press_f11()
	var small: Vector2i = get_window().size
	await _press_f11()
	var screen: Vector2i = DisplayServer.screen_get_size(get_window().current_screen)
	_check(get_window().size == screen, "F11 fills the screen (%s of %s)" % [get_window().size, screen])
	var game := (load("res://scenes/minigames/slipper_derby.tscn") as PackedScene).instantiate() as Minigame
	game.auto_leave = false
	get_tree().root.add_child(game)
	await get_tree().create_timer(2.0).timeout
	game.skip_intro()
	var lines: float = float(get_window().size.y) * get_tree().root.scaling_3d_scale
	_check(lines <= Look.MOST_LINES + 1.0, "the 3D picture is held at %d lines or fewer (%d)" % [Look.MOST_LINES, lines])
	_check(get_tree().root.get_visible_rect().size.y == 720.0, "text and buttons grow with the screen")
	_measuring = true
	await get_tree().create_timer(SECONDS).timeout
	_measuring = false
	_times.sort()
	var total: float = 0.0
	for ms: float in _times:
		total += ms
	var average: float = total / float(_times.size())
	print("fullscreen: %.0f FPS on average (cap %d), slowest 1%%: %.1f ms, graphics card %d degrees" % [
			1000.0 / average, Engine.max_fps, _times[int(_times.size() * 0.99)], Guard.temperature])
	_check(_times[int(_times.size() * 0.95)] < 1000.0 / float(mini(Engine.max_fps, Perf.SAFE_FPS)) * 1.25, "it holds the frame rate")
	get_viewport().get_texture().get_image().save_png("user://fullscreen_check.png")
	game.queue_free()
	await _press_f11()
	_check(get_window().size == small, "F11 again: back to the window (%s)" % get_window().size)
	if was_full:
		await _press_f11()
	print("RESULT: %s" % ("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures))
	get_tree().quit(_failures)
