@tool
extends EditorExportPlugin
## The browser build and the app for phones get each model at one of the coarser levels Godot already made when importing it.
## The Windows build and the files in the project stay as they are.

const MOST_TRIANGLES: int = 9000
const VERSION: int = 1


func _get_name() -> String:
	return "WebDiet"


func _begin_customize_scenes(_platform: EditorExportPlatform, features: PackedStringArray) -> bool:
	return features.has("web") or features.has("mobile")


func _get_customization_configuration_hash() -> int:
	return hash([VERSION, MOST_TRIANGLES])


func _customize_scene(scene: Node, path: String) -> Node:
	if path.get_extension() != "glb":
		return null
	var changed: bool = false
	for node: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var shape := node as MeshInstance3D
		var mesh := shape.mesh as ArrayMesh
		if mesh != null and mesh.get_blend_shape_count() == 0:
			shape.mesh = _slim(mesh)
			changed = true
	return scene if changed else null


func _slim(mesh: ArrayMesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	result.resource_name = mesh.resource_name
	var before: int = 0
	var after: int = 0
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		before += indices.size() / 3
		var levels: Array = RenderingServer.mesh_get_surface(mesh.get_rid(), surface).get("lods", [])
		var wide: bool = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 65535
		for level: Dictionary in levels:  # from fine to coarse
			if indices.size() / 3 <= MOST_TRIANGLES:
				break
			var coarser: PackedInt32Array = _read(level["index_data"] as PackedByteArray, wide)
			if coarser.size() < 3 * 1200:
				break  # too rough to look at
			indices = coarser
		after += indices.size() / 3
		var type: int = mesh.surface_get_primitive_type(surface)
		result.add_surface_from_arrays(type, _only_used(arrays, indices), [], {}, mesh.surface_get_format(surface) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		result.surface_set_material(surface, mesh.surface_get_material(surface))
		result.surface_set_name(surface, mesh.surface_get_name(surface))
	print("web diet: %d triangles, was %d" % [after, before])
	return result


func _read(data: PackedByteArray, wide: bool) -> PackedInt32Array:
	if wide:
		return data.to_int32_array()
	var result := PackedInt32Array()
	result.resize(data.size() / 2)
	for index: int in result.size():
		result[index] = data.decode_u16(index * 2)
	return result


## Leaves out the points that no triangle uses any more.
func _only_used(arrays: Array, indices: PackedInt32Array) -> Array:
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var place := PackedInt32Array()
	place.resize(count)
	place.fill(-1)
	var kept := PackedInt32Array()
	var renumbered := PackedInt32Array()
	renumbered.resize(indices.size())
	for at: int in indices.size():
		var old: int = indices[at]
		if place[old] < 0:
			place[old] = kept.size()
			kept.append(old)
		renumbered[at] = place[old]
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	for kind: int in Mesh.ARRAY_MAX:
		if kind == Mesh.ARRAY_INDEX or arrays[kind] == null:
			continue
		var from: Variant = arrays[kind]
		var stride: int = len(from) / count
		var to: Variant = from.duplicate()
		to.resize(kept.size() * stride)
		for at: int in kept.size():
			for part: int in stride:
				to[at * stride + part] = from[kept[at] * stride + part]
		result[kind] = to
	result[Mesh.ARRAY_INDEX] = renumbered
	return result
