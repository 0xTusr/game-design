class_name WardrobeRoom
extends RefCounted
## The room behind the door "WARDROBE", built from studio models (tools/studio, docs/knowledge/studio.md):
## a foam mat of real pieces, wooden blocks round it, boards, panelling and wallpaper, two wardrobes, racks for hats and glasses, a curtain.
## What you bump into and where hats and glasses stand is the same as before.

const HATS_AT: Array[float] = [1.41, 2.91]  # the top of the boards of the rack (tools/studio/rack.py)
const GLASSES_AT: float = 4.35
const RACK_X: float = 6.25
const RACK_Z: float = -6.45
const FLOOR_Y: float = RoomKit.FLOOR_Y
const WALL_Z: float = -14.0
const FLOOR: Shader = preload("res://shaders/studio_floor.gdshader")
const PAPER: Shader = preload("res://shaders/wallpaper.gdshader")
const HIDDEN: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func build(room: Node3D, half: float, deep: float, color: Color) -> void:
	_mat(room, half, deep)
	RoomKit.fence(room, half, "studio", [color, Brand.shade(color, 0.22), color.lightened(0.3)] as Array[Color], deep)
	_around(room, half, deep)
	_things(room)
	_racks(room)


## Foam pieces that hook into each other. The floor you stand on is one flat box, as everywhere.
static func _mat(room: Node3D, half: float, deep: float) -> void:
	var ground: Node3D = Look.add_box(room, Vector3(half * 2.0, 1.0, deep * 2.0), Vector3(0.0, -0.5, 0.0), Color.WHITE)
	ground.get_child(1).free()
	var paint := ShaderMaterial.new()
	paint.shader = FLOOR
	paint.set_shader_parameter("style", 0)
	paint.set_shader_parameter("color_a", Color("bfe2cd"))
	paint.set_shader_parameter("color_b", Color("8fc4a9"))
	paint.set_shader_parameter("foam_map", load(Studio.FOLDER + "foam.png"))
	var mat := MeshInstance3D.new()
	mat.mesh = Studio.mesh_of("mat")
	mat.material_override = paint
	mat.cast_shadow = HIDDEN
	mat.position.y = -0.002
	room.add_child(mat)


static func _around(room: Node3D, half: float, deep: float) -> void:
	var boards := PlaneMesh.new()
	boards.size = Vector2(64.0, 44.0)
	var wood := ShaderMaterial.new()
	wood.shader = FLOOR
	wood.set_shader_parameter("style", 1)
	wood.set_shader_parameter("color_a", Color(0.62, 0.60, 0.62))
	wood.set_shader_parameter("color_b", Color(0.50, 0.49, 0.53))
	wood.set_shader_parameter("across", 9.0)
	wood.set_shader_parameter("room", Vector2(half, deep))
	for which: String in ["color", "normal", "orm"]:
		wood.set_shader_parameter(which + "_map", load("%sboards_%s.png" % [Studio.FOLDER, which]))
	_plain(room, boards, wood, Vector3(0.0, FLOOR_Y, 0.0))
	# panelling below, wallpaper above
	const LONG: float = 3.0
	const COUNT: int = 17
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = Studio.mesh_of("panel")
	many.instance_count = COUNT
	for index: int in COUNT:
		many.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3((float(index) - float(COUNT - 1) / 2.0) * LONG, 0.0, 0.0)))
	var panels := MultiMeshInstance3D.new()
	panels.multimesh = many
	panels.material_override = Studio.paint_of("panel", {"tint": Color(0.93, 0.88, 0.80)})
	panels.position = Vector3(0.0, FLOOR_Y, WALL_Z + 0.06)
	panels.cast_shadow = HIDDEN
	room.add_child(panels)
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = Vector2(60.0, 20.0)
	var paper := ShaderMaterial.new()
	paper.shader = PAPER
	paper.set_shader_parameter("size", plane.size)
	paper.set_shader_parameter("rail", 4.1)
	paper.set_shader_parameter("foam_map", load(Studio.FOLDER + "foam.png"))
	_plain(room, plane, paper, Vector3(0.0, FLOOR_Y + 10.0, WALL_Z))


static func _things(room: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		_stand(room, "wardrobe", Vector3(12.7 * side, FLOOR_Y, -10.9), -16.0 * side, 0.98)
	_stand(room, "plant", Vector3(13.4, FLOOR_Y, -4.4), 30.0, 1.40, {"through": Color(0.62, 0.95, 0.30, 0.9)})
	_stand(room, "sneaker", Vector3(-11.5, FLOOR_Y, -2.7), 58.0, 0.95)
	_stand(room, "sneaker", Vector3(-11.9, FLOOR_Y, 0.2), 38.0, 0.95)
	_stand(room, "backpack", Vector3(12.3, FLOOR_Y, 0.6), -32.0, 0.95)
	Studio.prop(room, "curtain", Vector3(0.0, 0.0, LobbyRooms.CURTAIN_Z))


static func _racks(room: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		Studio.prop(room, "rack", Vector3(RACK_X * side, 0.0, RACK_Z))
	for index: int in AlienHat.FILES.size() - 1:
		var side: float = -1.0 if index < 6 else 1.0
		AlienHat.on_shelf(index + 1, room, Vector3(side * (RACK_X - 1.35 + 1.35 * float(index % 3)), HATS_AT[(index % 6) / 3], RACK_Z))
	var pairs: int = AlienGlasses.FILES.size() - 1
	for index: int in pairs:
		var left: int = pairs / 2
		var side: float = -1.0 if index < left else 1.0
		var row: int = left if index < left else pairs - left
		var step: float = float(index if index < left else index - left) - float(row - 1) * 0.5
		AlienGlasses.on_shelf(index + 1, room, Vector3(side * RACK_X + step * (4.2 / float(row)), GLASSES_AT + 0.25, RACK_Z + 0.02), 0.145)


## Something on the wooden floor, with the soft dark under it.
static func _stand(room: Node3D, toy: String, at: Vector3, yaw: float, size: float, change: Dictionary[String, Variant] = {}) -> void:
	RoomKit.contact(room, Studio.prop(room, toy, at, yaw, size, change))


static func _plain(room: Node3D, mesh: Mesh, paint: Material, at: Vector3) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position = at
	node.cast_shadow = HIDDEN
	room.add_child(node)
