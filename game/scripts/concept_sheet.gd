class_name ConceptSheet
extends Node3D
## Dev only: lines up the character concepts under studio lighting for pictures.
## Views (after `--`): --view=lineup | turn | small | silhouette, --only=NAME, --shot=FILE.png

const NAMES: PackedStringArray = ["gloop", "sprout", "chomp", "bubble"]
const DIR: String = "res://assets/characters/concepts/"

class Paint extends RefCounted:
	var main: Color
	var belly: Color
	var accent: Color
	var iris: Color

	func _init(a: Color, b: Color, c: Color, d: Color) -> void:
		main = a
		belly = b
		accent = c
		iris = d


var _paints: Array[Paint] = [
	Paint.new(Color("ff5a5f"), Color("ffd9b0"), Color("c81e5b"), Color("5b2a86")),
	Paint.new(Color("22b8f0"), Color("d8f6ff"), Color("ff7ac0"), Color("17407a")),
	Paint.new(Color("5fd068"), Color("fff0b8"), Color("ff9a2e"), Color("8a3d12")),
	Paint.new(Color("ffb627"), Color("fff6e6"), Color("a45cff"), Color("4a1d8c")),
]
var _options: Dictionary[String, String] = {"view": "lineup", "only": "", "shot": ""}


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var pair: PackedStringArray = arg.trim_prefix("--").split("=")
		if pair.size() == 2:
			_options[pair[0]] = pair[1]
	_build_stage()
	var picked: Array[int] = []
	for index: int in NAMES.size():
		if _options["only"].is_empty() or _options["only"] == NAMES[index]:
			picked.append(index)
	match _options["view"]:
		"turn":
			var yaws: Array[float] = [0.0, 40.0, 90.0, 180.0]
			for step: int in yaws.size():
				_place(picked[0], Vector3((float(step) - 1.5) * 1.75, 0.0, 0.0), yaws[step])
			_camera(Vector3(0.0, 1.5, 9.5), Vector3(0.0, 0.8, 0.0), 26.0)
		"colors":
			var team: Array[Paint] = [
				Paint.new(Color("f0483e"), Color("ffd9b0"), Color("b3184f"), Color("5b2a86")),
				Paint.new(Color("3fb4f2"), Color("dcf5ff"), Color("1d62c9"), Color("17407a")),
				Paint.new(Color("ffbe2e"), Color("fff3cf"), Color("ef7d1a"), Color("8a3d12")),
				Paint.new(Color("8a5be0"), Color("eadcff"), Color("4f2aa8"), Color("2c1466")),
			]
			for step: int in team.size():
				_place(picked[0], Vector3((float(step) - 1.5) * 2.0, 0.0, 0.0), float(step) * 30.0 - 45.0, team[step])
			_camera(Vector3(0.0, 10.5, 14.5), Vector3(0.0, 0.0, 0.5), 45.0)
		"small":
			for index: int in picked.size():
				_place(picked[index], Vector3((float(index) - 1.5) * 2.2, 0.0, 0.0), float(index) * 25.0 - 40.0)
			_camera(Vector3(0.0, 10.5, 14.5), Vector3(0.0, 0.0, 0.5), 45.0)
		_:
			for index: int in picked.size():
				_place(picked[index], Vector3((float(index) - float(picked.size() - 1) / 2.0) * 1.75, 0.0, 0.0), 0.0)
			var back: float = 9.5 if picked.size() > 1 else 5.0
			_camera(Vector3(0.0, 1.6, back), Vector3(0.0, 0.82, 0.0), 26.0)
	if not _options["shot"].is_empty():
		for frame: int in 12:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(_options["shot"])
		get_tree().quit()


func _camera(from: Vector3, target: Vector3, fov: float) -> void:
	var camera := Camera3D.new()
	camera.fov = fov
	add_child(camera)
	camera.look_at_from_position(from, target)


func _build_stage() -> void:
	var env: Environment = Look.make_environment()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("f2b27a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfc4ff")
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.1
	env.ambient_light_energy = 0.45
	env.ssil_enabled = false
	env.ssao_intensity = 1.2
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.02
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	_light(Vector3(-42.0, -32.0, 0.0), Color("fff1dc"), 0.95, true)
	_light(Vector3(-15.0, 60.0, 0.0), Color("b9c8ff"), 0.15, false)
	_light(Vector3(-28.0, 165.0, 0.0), Color("ffffff"), 0.35, false)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(80.0, 80.0)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("e89a5c")
	paint.roughness = 0.9
	floor_mesh.material = paint
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	add_child(ground)


func _light(degrees: Vector3, color: Color, energy: float, shadow: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = degrees
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = shadow
	light.light_angular_distance = 1.0
	light.shadow_normal_bias = 3.0
	light.shadow_bias = 0.08
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 30.0
	add_child(light)


func _place(index: int, at: Vector3, yaw: float, paint: Paint = _paints[index]) -> void:
	var scene: PackedScene = load(DIR + NAMES[index] + ".glb")
	var model := scene.instantiate() as Node3D
	model.position = at
	model.rotation_degrees.y = yaw
	add_child(model)
	var flat: bool = _options["view"] == "silhouette"
	var skin: Material = _skin(paint)
	if flat:
		skin = _flat()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = skin
	for eye_name: String in ["eye_L", "eye_R"]:
		var marker := model.find_child(eye_name, true, false) as Node3D
		if marker == null:
			continue
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 48
		ball.rings = 24
		var eye := MeshInstance3D.new()
		eye.mesh = ball
		eye.material_override = _flat() if flat else _eye(paint, paint.accent if NAMES[index] == "bubble" else paint.main, 1.0 if eye_name == "eye_L" else -1.0, 0.0 if NAMES[index] == "gloop" else -1.1)
		marker.add_child(eye)
	var dome := model.find_child("dome", true, false) as Node3D
	if dome != null:
		dome.add_child(_glass())


func _skin(paint: Paint) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/toy_skin.gdshader")
	material.set_shader_parameter("main_color", paint.main)
	material.set_shader_parameter("belly_color", paint.belly)
	material.set_shader_parameter("accent_color", paint.accent)
	return material


func _eye(paint: Paint, lid: Color, side: float, hood: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/cartoon_eye.gdshader")
	material.set_shader_parameter("iris_color", paint.iris)
	material.set_shader_parameter("lid_color", lid)
	material.set_shader_parameter("lid_top", 0.62)
	material.set_shader_parameter("hood", hood)
	material.set_shader_parameter("look", Vector2(-0.25 * side, 0.0))
	return material


func _flat() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color.BLACK
	return material


func _glass() -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.8, 0.95, 1.0, 0.10)
	glass.roughness = 0.03
	glass.metallic_specular = 0.9
	glass.rim_enabled = true
	glass.rim = 1.0
	glass.clearcoat_enabled = true
	ball.material = glass
	var node := MeshInstance3D.new()
	node.mesh = ball
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
