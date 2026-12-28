extends Node3D
## The photo table: models from the studio, each from the front, from the side and from close by, in the light of the wardrobe.
##   godot --path game res://tests/studio_pictures.tscn -- --quiet --names=plant,sneaker --into=D:/ProjectParty/pictures/p9/table
## `--near=0.35` how close the close-ups are, `--at=0.2,0.8,0.1` where they look (parts of the box round the model).

func _ready() -> void:
	Options.use_file = false
	var given: Dictionary[String, String] = {"names": "curtain", "into": "user://", "near": "0.36", "at": "0.5,0.6,1.0", "folder": Studio.FOLDER, "yaw": "0"}
	for arg: String in OS.get_cmdline_user_args():
		for key: String in given:
			if arg.begins_with("--%s=" % key):
				given[key] = arg.get_slice("=", 1)
	Look.add_lighting(self, "wardrobe")
	Look.add_box(self, Vector3(60.0, 1.0, 60.0), Vector3(0.0, -0.5, 0.0), Color("cfe0d4"), false)
	Look.add_box(self, Vector3(60.0, 30.0, 1.0), Vector3(0.0, 10.0, -8.0), Color("4f8a78"), false)
	var eye := Camera3D.new()
	eye.fov = 30.0
	add_child(eye)
	eye.make_current()
	var where: PackedFloat64Array = given["at"].split_floats(",")
	for toy: String in given["names"].split(","):
		var node: MeshInstance3D = Studio.prop(self, toy, Vector3.ZERO, float(given["yaw"]))
		var box: AABB = node.transform * node.mesh.get_aabb()
		var middle: Vector3 = box.get_center()
		var far: float = maxf(box.size.y, maxf(box.size.x, box.size.z) * 0.62) / (2.0 * tan(deg_to_rad(15.0))) * 1.12 + box.size.z * 0.5
		var spot: Vector3 = box.position + box.size * Vector3(where[0], where[1], where[2])
		var shots: Array = [["front", middle + Vector3(0.0, 0.22, 1.0).normalized() * far, middle], ["side", middle + Vector3(0.85, 0.38, 0.75).normalized() * far, middle],
			["near", spot + Vector3(0.25, 0.25, 1.0).normalized() * far * float(given["near"]), spot], ["near2", spot + Vector3(-0.8, 0.30, 0.7).normalized() * far * float(given["near"]), spot]]
		for shot: Array in shots:
			eye.look_at_from_position(shot[1] as Vector3, shot[2] as Vector3)
			for frame: int in 6:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [given["into"], toy, shot[0]])
		node.queue_free()
		await get_tree().process_frame
	get_tree().quit()
