extends Node
## Pictures of the wardrobe room from close by, always from the same places, to compare an old look with a new one:
##   godot --path game res://tests/look_pictures.tscn -- --quiet --into=D:/ProjectParty/pictures/p9/before
## `--only=curtain,plant` takes only those. `--still=20` saves that many pictures in a row of the first one, to look for flicker.
## `--count` says how much the graphics card has to draw. One window at a time.

## name: camera, what it looks at, how wide (degrees). Counted from the middle of the room.
const SHOTS: Dictionary[String, Array] = {
	"overview": [Vector3.ZERO, Vector3.ZERO, 0.0],  # the camera of the game itself
	"curtain": [Vector3(0.0, 3.0, 3.2), Vector3(0.0, 2.5, -5.6), 34.0],
	"curtain_top": [Vector3(-1.6, 4.3, -1.9), Vector3(-2.5, 4.35, -5.6), 30.0],
	"curtain_hem": [Vector3(-0.9, 1.3, -2.0), Vector3(-1.4, 0.45, -5.6), 30.0],
	"shelves_left": [Vector3(-3.6, 3.6, 1.6), Vector3(-6.3, 3.0, -6.4), 32.0],
	"shelves_right": [Vector3(3.6, 3.6, 1.6), Vector3(6.3, 3.0, -6.4), 32.0],
	"bracket": [Vector3(-3.4, 2.4, -3.2), Vector3(-4.8, 2.6, -6.4), 30.0],
	"wardrobe_left": [Vector3(-7.0, 4.6, 2.0), Vector3(-9.6, 3.4, -11.0), 32.0],
	"wardrobe_right": [Vector3(7.0, 4.6, 2.0), Vector3(9.6, 3.4, -11.0), 32.0],
	"plant": [Vector3(9.6, 2.6, 0.2), Vector3(12.8, 1.5, -5.2), 34.0],
	"plant_leaf": [Vector3(11.4, 2.9, -2.4), Vector3(12.8, 2.3, -5.2), 26.0],
	"sneakers": [Vector3(-7.6, 1.9, 1.4), Vector3(-11.6, 0.4, -1.2), 30.0],
	"sneaker_close": [Vector3(-9.2, 1.3, 0.9), Vector3(-11.6, 0.45, -0.4), 26.0],
	"backpack": [Vector3(8.4, 1.9, 2.2), Vector3(12.0, 0.8, 0.4), 34.0],
	"mat": [Vector3(-3.2, 1.6, 4.6), Vector3(-4.6, 0.0, 1.4), 34.0],
	"blocks": [Vector3(-6.0, 1.9, -2.2), Vector3(-9.2, 0.4, -5.6), 32.0],
	"wood": [Vector3(-9.0, 1.6, 7.4), Vector3(-12.2, -0.4, 4.6), 34.0],
	"wall": [Vector3(3.0, 5.0, 0.0), Vector3(3.6, 5.0, -14.0), 40.0],
	"aliens_front": [Vector3(0.0, 1.5, 6.6), Vector3(0.0, 0.85, 1.6), 34.0],
	"aliens_low": [Vector3(-2.2, 0.8, 4.6), Vector3(-1.2, 0.75, 1.6), 30.0],
}

var _into: String = "user://"
var _only: PackedStringArray = []
var _still: int = 0


func _ready() -> void:
	Options.use_file = false
	Options.hat = 2
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--into="):
			_into = arg.substr(7)
		elif arg.begins_with("--only="):
			_only = arg.substr(7).split(",")
		elif arg.begins_with("--still="):
			_still = int(arg.substr(8))
	Options.nick = ""
	_run.call_deferred()


func _run() -> void:
	Net.port = 25191
	Net.password = "TEST1"
	Net.host_game()
	var lobby := (load("res://scenes/lobby/lobby.tscn") as PackedScene).instantiate() as Lobby
	lobby.auto_change_scene = false
	get_tree().root.add_child(lobby)
	for friend: int in 7:
		Net.players[100 + friend] = [friend + 1, friend + 1, 1 + friend, 0, "", [4, 1, 7, 3, 12, 9, 5][friend]]
	await get_tree().create_timer(0.8).timeout
	for card: Node in lobby.get_children().filter(func(child: Node) -> bool: return child is CanvasLayer and (child as CanvasLayer).layer == 40):
		card.queue_free()
	lobby.call_everybody(LobbyRooms.Room.LOOKS)
	await get_tree().create_timer(1.2).timeout
	for alien: Alien in lobby.get_aliens():
		alien.global_position = LobbyRooms.PLACES[LobbyRooms.Room.LOOKS] + Vector3(-3.15 + 0.9 * float(alien.player_index), 0.1, 1.6)
		alien.reset_physics_interpolation()
	for layer: Node in lobby.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	await get_tree().create_timer(0.8).timeout
	if OS.get_cmdline_user_args().has("--count"):
		await RenderingServer.frame_post_draw
		print("COUNT draws %d, triangles %d, textures %.1f MB" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
	var eye := Camera3D.new()
	eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(eye)
	var home: Vector3 = LobbyRooms.PLACES[LobbyRooms.Room.LOOKS]
	for shot: String in SHOTS:
		if not _only.is_empty() and not _only.has(shot):
			continue
		var how: Array = SHOTS[shot]
		if how[2] as float > 0.0:
			eye.fov = how[2] as float
			eye.look_at_from_position(home + (how[0] as Vector3), home + (how[1] as Vector3))
			eye.make_current()
		await get_tree().create_timer(0.25).timeout
		if _still > 0:
			for index: int in _still:
				await _shoot("%s_%02d" % [shot, index])
			break
		await _shoot(shot)
	lobby.queue_free()
	await get_tree().process_frame
	Net.leave()
	get_tree().quit()


func _shoot(called: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_into, called])
