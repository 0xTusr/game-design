class_name Studio
extends RefCounted
## Puts models from the studio (tools/studio) into a scene: a mesh with three baked pictures, and one material for each.
## How they are made: docs/knowledge/studio.md.

const SHADER: Shader = preload("res://shaders/studio.gdshader")
const FOLDER: String = "res://assets/studio/"
const LIGHT: String = "res://assets/light/"

static var _paints: Dictionary[String, ShaderMaterial] = {}
## Kept once they are read. Otherwise they go with the last alien of a scene, and every lobby and every game reads them from
## disk again: eight aliens took 120 to 260 ms instead of 20.
static var _pictures: Dictionary[String, Texture2D] = {}
static var _meshes: Dictionary[String, Mesh] = {}


## A picture as this device takes it: browser and phones have a set of half the size (tools/studio/imports.py makes it), and only that one in their download.
static func picture(path: String) -> Texture2D:
	if not _pictures.has(path):
		var light: String = path.replace("res://assets/", LIGHT)
		_pictures[path] = load(light if Look.simple and ResourceLoader.exists(light) or not ResourceLoader.exists(path) else path) as Texture2D
	return _pictures[path]


static func mesh_of(toy: String, folder: String = FOLDER) -> Mesh:
	var path: String = "%s%s.glb" % [folder, toy]
	if not _meshes.has(path):
		var scene := (load(path) as PackedScene).instantiate()
		var found: MeshInstance3D = scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		_meshes[path] = found.mesh
		scene.free()
	return _meshes[path]


## `change`: numbers of the shader that are different for this one. The same words give the same material, so it costs one only.
static func paint_of(pictures: String, change: Dictionary[String, Variant] = {}, folder: String = FOLDER) -> ShaderMaterial:
	var key: String = folder + pictures + str(change)
	if not _paints.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = SHADER
		for which: String in ["color", "normal", "orm"]:
			paint.set_shader_parameter(which + "_map", picture("%s%s_%s.png" % [folder, pictures, which]))
		paint.set_shader_parameter("grain_map", picture(FOLDER + "weave.png"))
		paint.set_shader_parameter("haze", Look.haze_color)
		for what: String in change:
			paint.set_shader_parameter(what, change[what])
		_paints[key] = paint
	return _paints[key]


static func prop(parent: Node3D, toy: String, at: Vector3, yaw: float = 0.0, size: float = 1.0, change: Dictionary[String, Variant] = {}) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh_of(toy)
	node.material_override = paint_of(toy, change)
	node.position = at
	node.rotation_degrees.y = yaw
	node.scale = Vector3.ONE * size
	parent.add_child(node)
	return node
