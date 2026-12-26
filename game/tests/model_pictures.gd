extends Node3D
## Photo stand for models: puts them next to each other in our own light, also old ones next to new ones.
##   godot --path game res://tests/model_pictures.tscn -- --quiet --from=C:/old,C:/new --names=crate,mug --into=D:/pictures
## Every folder in --from is a row of .glb files (read as they are, no import needed).

const APART: float = 2.6


func _ready() -> void:
	Options.use_file = false
	var given: Dictionary[String, String] = {"from": ProjectSettings.globalize_path("res://assets/props"), "names": "crate,mug,trophy,robot", "into": "D:/ProjectParty/pictures", "close": "1"}
	for arg: String in OS.get_cmdline_user_args():
		for key: String in given:
			if arg.begins_with("--%s=" % key):
				given[key] = arg.get_slice("=", 1)
	Look.add_lighting(self, "day")
	Look.add_wood_floor(self, Look.BEDROOM_FLOOR)
	Look.add_mat(self, 9.0, Color("f0d9b0"), Color("e6c795"))
	var folders: PackedStringArray = given["from"].split(",")
	var names: PackedStringArray = given["names"].split(",")
	for row: int in folders.size():
		for index: int in names.size():
			var model: Node3D = _load(folders[row].path_join(names[index] + ".glb"))
			if model == null:
				continue
			model.position = Vector3((float(index) - float(names.size() - 1) / 2.0) * APART, 0.0, (float(row) - float(folders.size() - 1) / 2.0) * APART * 1.15)
			model.rotation.y = 0.45
			add_child(model)
	var away: float = float(maxi(names.size(), folders.size() * 2)) * 1.05 / (given["close"] as String).to_float()
	Look.add_camera(self, Vector3(0.0, 0.62, 1.0).normalized() * (away * 1.6 + 2.0) + Vector3(0.0, 0.5, 0.0), Vector3(0.0, 0.5, 0.0))
	for _wait: int in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg((given["into"] as String).path_join("models.jpg"), 0.94)
	get_tree().quit()


func _load(path: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		push_error("no model at " + path)
		return null
	var model := document.generate_scene(state) as Node3D
	var high: float = 0.0
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = RoomKit._toy_paint(0.0, 0.0)
		high = maxf(high, maxf(mesh.get_aabb().end.y, mesh.get_aabb().size.x))
	model.scale = Vector3.ONE * (1.7 / maxf(high, 0.01))
	return model
