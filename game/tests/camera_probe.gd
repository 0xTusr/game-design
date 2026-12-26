extends Node
## Does the camera of every game move smoothly? CPUs play for a few seconds while the picture runs at 120 and the physics
## at 60; every frame we look how much the speed of the camera changed. A camera that trembles changes it all the time.
## godot --headless --path game --fixed-fps 120 res://tests/camera_probe.tscn    (one game: -- --game=one_putt)

const GAMES: PackedStringArray = ["slipper_derby", "paper_pilots", "one_putt", "rollaway", "high_tide", "shelf_scramble", "bedroom_dash", "lava_carpet", "lights_out", "biscuit_tower", "slick_rink", "tumble_room"]
const SECONDS: float = 7.0
## Metres a second, every second; a dash of the camera to somebody else is fine, trembling never stops.
const MOST: float = 45.0


func _ready() -> void:
	Options.use_file = false
	var names: PackedStringArray = GAMES
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--game="):
			names = PackedStringArray([arg.trim_prefix("--game=")])
	var bad: int = 0
	for file: String in names:
		bad += int(not await _watch(file))
	print("RESULT: ", "ALL PASSED" if bad == 0 else "%d FAILED" % bad)
	get_tree().quit(bad)


func _watch(file: String) -> bool:
	seed(7)
	Session.set_players(1, 3)
	Session.demo = true
	Minigame.star = 0
	var game := (load("res://scenes/minigames/%s.tscn" % file) as PackedScene).instantiate() as Minigame
	game.auto_leave = false
	get_tree().root.add_child.call_deferred(game)
	for wait: int in 60:
		await get_tree().process_frame
	game.skip_intro()
	for wait: int in 150:
		await get_tree().process_frame
	var camera: Camera3D = game._camera
	var last: Vector3 = camera.global_position
	var speed: Vector3 = Vector3.ZERO
	var changes: Array[float] = []
	var gone: float = 0.0
	for frame: int in int(SECONDS * 120.0):
		await get_tree().process_frame
		if game.phase != Minigame.Phase.PLAYING:
			break
		game._trauma = 0.0  # a shake is meant to shake
		var now: Vector3 = camera.global_position
		var fast: Vector3 = (now - last) * 120.0
		if frame > 1:
			changes.append((fast - speed).length() * 120.0)
		gone += (now - last).length()
		last = now
		speed = fast
	changes.sort()
	var usual: float = changes[changes.size() / 2]
	var high: float = changes[changes.size() * 9 / 10]
	var good: bool = high < (60.0 if file == "paper_pilots" else MOST)  # 20 m a second through tight bends
	print("%s  %-15s camera went %5.1f m, its speed changes by %5.2f m/s a second, now and then %6.2f" % ["PASS" if good else "FAIL", file, gone, usual, high])
	game.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return good
