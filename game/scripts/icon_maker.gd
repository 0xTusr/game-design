class_name IconMaker
extends Node
## Dev only: takes a picture of toys and characters on nothing, for the icons on the screen.
## `sh tools/icons/make.sh` runs it and turns the pictures into stickers (tools/icons/stick.py).

const SIDE: int = 512
## Toy -> how it is turned (degrees: up and down, round) for its picture. Everything else is seen from the front, a little from above.
const TURNS: Dictionary[String, Vector2] = {"pillow": Vector2(48.0, 24.0), "banana": Vector2(12.0, 28.0), "rocket": Vector2(8.0, 24.0), "skateboard": Vector2(30.0, 40.0),
		"cat_awake": Vector2(8.0, 0.0), "sneaker": Vector2(14.0, 58.0), "die": Vector2(24.0, 30.0), "vacuum": Vector2(34.0, 36.0), "item_umbrella": Vector2(2.0, 14.0), "item_plane": Vector2(24.0, 0.0), "marble": Vector2(14.0, 0.0),
		"flashlight": Vector2(26.0, 40.0), "item_dice2": Vector2(24.0, 0.0), "item_dice3": Vector2(18.0, 0.0), "item_loaded": Vector2(18.0, 0.0), "backpack": Vector2(12.0, 18.0)}


func _ready() -> void:
	var into: String = "user://"
	var toys := PackedStringArray()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--into="):
			into = arg.substr(7)
		elif arg.begins_with("--toys="):
			toys = arg.substr(7).split(",", false)
	var view := SubViewport.new()
	view.size = Vector2i(SIDE, SIDE)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_8X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color.TRANSPARENT
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color("d8d4ff")
	air.environment.ambient_light_energy = 0.75
	view.add_child(air)
	for lamp: Array in [[Vector3(-42.0, -32.0, 0.0), Color("fff4e0"), 1.45], [Vector3(-12.0, 130.0, 0.0), Color("a9c4ff"), 0.6]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = lamp[0]
		sun.light_color = lamp[1]
		sun.light_energy = lamp[2]
		view.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 20.0
	view.add_child(camera)
	for toy: String in toys:
		var turn: Vector2 = TURNS.get(toy, Vector2(12.0, 0.0))
		var stand := Node3D.new()
		stand.rotation_degrees = Vector3(turn.x, turn.y, 0.0)
		view.add_child(stand)
		var node: MeshInstance3D = RoomKit.prop(stand, toy, Vector3.ZERO)
		await _shoot(view, camera, node, "%s/%s.png" % [into, toy])
		stand.free()
	for index: int in range(1, AlienHat.FILES.size()):
		var stand := Node3D.new()
		stand.rotation_degrees = Vector3(14.0, 24.0, 0.0)
		view.add_child(stand)
		AlienHat.on_shelf(index, stand, Vector3.ZERO)
		(stand.get_child(0) as Node3D).rotation = Vector3.ZERO
		await _shoot(view, camera, stand, "%s/hat_%s.png" % [into, AlienHat.FILES[index]])
		stand.free()
	for index: int in range(1, AlienGlasses.FILES.size()):
		var stand := Node3D.new()
		stand.rotation_degrees = Vector3(8.0, 18.0, 0.0)
		view.add_child(stand)
		AlienGlasses.on_shelf(index, stand, Vector3.ZERO)
		(stand.get_child(0) as Node3D).rotation = Vector3.ZERO
		await _shoot(view, camera, stand, "%s/glasses_%s.png" % [into, AlienGlasses.FILES[index]])
		stand.free()
	for kind: int in AlienRig.KINDS.size():
		var stand := Node3D.new()
		stand.rotation_degrees = Vector3(6.0, 0.0, 0.0)
		view.add_child(stand)
		var rig := AlienRig.new()
		stand.add_child(rig)
		rig.set_kind(kind)
		rig.set_color(Color("f2a23a") if kind % 2 == 0 else Color("4fb0ee"))
		for step: int in 40:
			rig.tick(1.0 / 60.0, Vector3.ZERO, PI, Alien.State.NORMAL, true, false)
		rig.rotation.y = 0.35
		camera.size = 1.42
		camera.position.y = 0.95
		for frame: int in 3:
			await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png("%s/face_%s.png" % [into, AlienRig.KINDS[kind]])
		stand.free()
	get_tree().quit()


func _shoot(view: SubViewport, camera: Camera3D, what: Node3D, file: String) -> void:
	var low := Vector3.INF
	var high := -Vector3.INF
	var pieces: Array[Node] = what.find_children("*", "MeshInstance3D", true, false)
	if what is MeshInstance3D:
		pieces.append(what)
	for piece: Node in pieces:
		var node := piece as MeshInstance3D
		for point: Vector3 in node.mesh.get_faces():
			var at: Vector3 = node.global_transform * point
			low = low.min(at)
			high = high.max(at)
	camera.position = Vector3((low.x + high.x) / 2.0, (low.y + high.y) / 2.0, 20.0)
	camera.size = maxf(high.x - low.x, high.y - low.y) * 1.14
	for frame: int in 3:
		await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(file)
