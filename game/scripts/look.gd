class_name Look
extends RefCounted
## The shared look of the game: soft toy materials, rounded edges, three warm-and-cool
## lights, a gentle bloom, and the fixed camera. No dark outlines (docs/design/07).
## Everything here is code so scenes stay small and the style lives in one place.

const FLOOR_SHADER: Shader = preload("res://shaders/play_floor.gdshader")
## The bedroom floor lies a little lower, so the play mat has a visible thick edge.
const BEDROOM_FLOOR: float = -0.4
const CAMERA_FOV: float = 36.0
const SIMPLE_WINDOW: float = 0.09
const SIMPLE_SUN: float = 0.8
## Without shade in the corners and haze everything comes out brighter, and pale floors turn plain white.
const SIMPLE_EXPOSURE: float = 0.88
const EXPOSURE: float = 1.13


static var _rounded_cache: Dictionary[String, ArrayMesh] = {}
static var _corners: Array[PackedVector3Array] = []
static var _corner_normals: PackedVector3Array = PackedVector3Array()
static var _corner_order: PackedInt32Array = PackedInt32Array()


static func toy_material(color: Color, roughness: float = 0.55) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic_specular = 0.25
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	material.rim_enabled = true
	material.rim = 0.25
	material.rim_tint = 0.6
	return material


static func glow_material(color: Color, energy: float = 1.6) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


## On big screens the 3D picture is drawn with at most this many lines and enlarged (text stays
## sharp). A 1440p or 4K fullscreen would otherwise make the graphics card work 2 to 4 times as hard.
const MOST_LINES: float = 1200.0
## The same for a Mac: its screens are very sharp and its fan small, or missing.
const MAC_LINES: float = 900.0
## Beams of light in the air. Not on a Mac: they need a graphics feature that some of them lack, and the game then
## crashes at its first picture (seen on GitHub's Mac, 2026-12-24).
static var beams: bool = not OS.has_feature("macos")
## 0 = low (weak PCs), 1 = high. Perf lowers it if a machine cannot hold 60 FPS.
static var quality: int = 1
## The browser has more steps, because nobody knows the PC behind it. WebPace goes down and up between them.
## Each: how much of the full number of lines, smooth edges, shade in the corners.
const WEB_LEVELS: Array[Array] = [
	[0.5, Viewport.MSAA_2X, false], [0.65, Viewport.MSAA_2X, false], [0.8, Viewport.MSAA_2X, false],
	[1.0, Viewport.MSAA_2X, false], [1.0, Viewport.MSAA_4X, true], [1.0, Viewport.MSAA_4X, true],
]
## No enlarging below this: a picture stretched by a crooked amount is what looks "low resolution".
const WEB_LINES: float = 1600.0
## Only the finest level, for strong graphics cards: every line of a 4K screen. Never more lines than the screen has: that took an
## RTX 4070 from 60 to 36 pictures a second at 1080p (measured 2026-12-25).
const WEB_LINES_FINEST: float = 2160.0
static var web_level: int = 4
## The colour far-away toys fade toward; set by the mood of the scene.
static var haze_color: Color = Color("9fb0d0")
static var _environment: Environment
static var _sun: DirectionalLight3D
static var _cookie: ImageTexture
## Browser only: the colour of the window and how strong its panes are painted on the floor (alpha).
static var _panes: Color = Color.TRANSPARENT
## In a browser: no fog, no soft corner shadows, no window pattern, and every lamp after the first with a
## shadow is added on top much too bright. So there the window light is a plain, weaker lamp.
static var simple: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
static var _camera_attributes: CameraAttributesPractical


## Light, sky colour, air and bloom for one scene.
## Moods: "wardrobe" (evening lamps, no window: every shadow belongs to something you can see), "ring", "lava", "shelf", "race" and "day" (bedroom), "bench" (warm lamp), "fort" (dark, glowing), "ice" (moonlight), "night" (dim blue).
static func add_lighting(parent: Node3D, mood: String = "day") -> void:
	# ambient colour, ambient energy, sun colour, sun energy, sun degrees, window colour, window energy, haze
	var recipe: Array = {
		"day": [Color("c9cdf0"), 0.50, Color("fff0dc"), 0.52, Vector3(-55.0, 34.0, 0.0), Color("ffe2b8"), 7.5, Color("9fb0d0")],
		"wardrobe": [Color("aab4ee"), 0.40, Color("ffe2bc"), 0.92, Vector3(-54.0, 32.0, 0.0), Color("ffe2b8"), 0.0, Color("86aaa6")],
		"bench": [Color("d8c8dc"), 0.50, Color("fff0e0"), 0.62, Vector3(-58.0, 28.0, 0.0), Color("ffdcb0"), 6.0, Color("b59f9a")],
		"fort": [Color("a9a6dc"), 0.50, Color("fff0e2"), 0.48, Vector3(-60.0, 30.0, 0.0), Color("d8d2ff"), 4.0, Color("4c4b8c")],
		"ice": [Color("a9b8f0"), 0.46, Color("e8eeff"), 0.55, Vector3(-56.0, 32.0, 0.0), Color("d8e6ff"), 4.0, Color("6a7cb8")],
		"ring": [Color("cdbfe6"), 0.50, Color("ffe9d0"), 0.55, Vector3(-58.0, 30.0, 0.0), Color("ffd9a0"), 7.0, Color("7f70a4")],
		"lava": [Color("eeb09c"), 0.50, Color("ffdcc0"), 0.55, Vector3(-60.0, 30.0, 0.0), Color("ffb47a"), 3.5, Color("7a4654")],
		"shelf": [Color("dccfd8"), 0.55, Color("fff0dc"), 0.75, Vector3(-40.0, 26.0, 0.0), Color("ffe0b0"), 2.5, Color("8c7f8e")],
		"night": [Color("8f94e0"), 0.46, Color("c4ccff"), 0.34, Vector3(-60.0, 30.0, 0.0), Color("b4c0ff"), 2.0, Color("34356a")],
		"race": [Color("cfd6f0"), 0.52, Color("fff2dc"), 0.60, Vector3(-58.0, 30.0, 0.0), Color("ffe6bc"), 6.0, Color("93aebf")],
	}[mood]
	haze_color = recipe[7] as Color
	_panes = Color(recipe[5] as Color, clampf((recipe[6] as float) / 7.5, 0.4, 1.0)) if simple and (recipe[6] as float) > 0.0 else Color.TRANSPARENT
	var env := Environment.new()
	_environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = haze_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = recipe[0] as Color
	env.ambient_light_energy = recipe[1] as float
	# A small painted sky, used only for reflections on shiny things.
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = (recipe[5] as Color).lerp(Color.WHITE, 0.2)
	sky_material.sky_horizon_color = haze_color.lightened(0.25)
	sky_material.ground_horizon_color = haze_color
	sky_material.ground_bottom_color = Color("8a5c48")
	env.sky = Sky.new()
	env.sky.sky_material = sky_material
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# The film curve most games use (ACES): bright spots roll off softly instead of going white at once. It eats a little colour,
	# which the saturation below gives back. Compared side by side in docs/knowledge/environment-art.md.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = EXPOSURE
	env.tonemap_white = 4.0
	if simple:
		env.tonemap_exposure = SIMPLE_EXPOSURE * (0.84 if mood == "wardrobe" else 1.0)  # so much white in there: rubber, cream wood, pale mat
		env.ambient_light_energy *= 1.35  # no light that bounces here: without this the film curve makes dark toys black
		env.fog_enabled = true  # plain haze instead of air that catches the light
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = haze_color.lightened(0.3)
		env.fog_light_energy = 0.8
		env.fog_density = 0.3
		env.fog_depth_begin = 16.0
		env.fog_depth_end = 60.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_hdr_threshold = 1.05
	env.glow_bloom = 0.0
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 1.8
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.07
	env.adjustment_contrast = 1.03
	env.volumetric_fog_enabled = beams
	env.volumetric_fog_density = 0.0  # only the box of air below catches the light
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_anisotropy = 0.4
	var world_environment := WorldEnvironment.new()
	world_environment.environment = env
	parent.add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = recipe[4] as Vector3
	sun.light_color = recipe[2] as Color
	sun.light_energy = (recipe[3] as float) * (SIMPLE_SUN if simple else 1.0)
	sun.shadow_opacity = 0.8
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	_sun = sun
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 44.0
	sun.shadow_normal_bias = 2.5
	sun.light_volumetric_fog_energy = 0.0
	parent.add_child(sun)
	_add_soft_light(parent, Vector3(-25.0, -50.0, 0.0), Color(0.72, 0.78, 1.0), 0.12)
	_add_soft_light(parent, Vector3(-30.0, 170.0, 0.0), Color(1.0, 0.95, 0.9), 0.24)
	_add_window(parent, recipe[5] as Color, recipe[6] as float)
	var dust: GPUParticles3D = motes(130, Vector3(11.0, 3.5, 7.0), 0.06, Color(1.0, 0.93, 0.78, 0.55))
	dust.position = Vector3(1.0, 4.0, 0.0)
	parent.add_child(dust)
	apply_quality(parent.get_viewport())


## A window we never see: its panes of light fall across the arena, with faint shafts in the air.
static func _add_window(parent: Node3D, color: Color, energy: float) -> void:
	if energy <= 0.0:
		return
	var window := SpotLight3D.new()
	window.light_color = color
	window.light_energy = energy
	window.spot_range = 40.0
	window.spot_angle = 27.0
	window.spot_attenuation = 0.4
	window.spot_angle_attenuation = 0.2
	window.shadow_enabled = not simple
	window.shadow_blur = 1.5
	window.shadow_normal_bias = 2.0
	window.light_specular = 0.3
	if not simple:
		window.light_projector = _window_cookie()
	window.light_volumetric_fog_energy = 2.0
	parent.add_child(window)
	window.look_at_from_position(Vector3(15.0, 15.0, -9.0), Vector3(-0.5, 0.0, 0.6))
	if simple:
		window.light_energy = energy * SIMPLE_WINDOW
		return
	if not beams:
		return
	var air := FogVolume.new()
	air.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	air.size = Vector3(24.0, 11.0, 18.0)
	air.position = Vector3(4.0, 5.0, -2.0)
	var fog := FogMaterial.new()
	fog.density = 0.012
	fog.albedo = color
	fog.edge_fade = 0.4
	air.material = fog
	parent.add_child(air)


static func _window_cookie() -> ImageTexture:
	if _cookie == null:
		_cookie = _draw_window_cookie()
	return _cookie


static func _draw_window_cookie() -> ImageTexture:
	var size: int = 256
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	for y: int in size:
		for x: int in size:
			var u: float = (float(x) + 0.5) / size * 2.0 - 1.0
			var v: float = (float(y) + 0.5) / size * 2.0 - 1.0
			var pane: float = smoothstep(0.66, 0.56, absf(u)) * smoothstep(0.76, 0.66, absf(v))
			var bars: float = smoothstep(0.02, 0.06, absf(u)) * smoothstep(0.02, 0.06, absf(v))
			image.set_pixel(x, y, Color.WHITE * (pane * bars))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Specks floating in a box of air: dust in the light, or snow.
static func motes(amount: int, extents: Vector3, size: float, color: Color) -> GPUParticles3D:
	var dot := GradientTexture2D.new()
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	dot.gradient = fade
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = extents
	process.gravity = Vector3.ZERO
	process.spread = 180.0
	process.initial_velocity_min = 0.03
	process.initial_velocity_max = 0.12
	process.scale_min = 0.5
	process.scale_max = 1.2
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.albedo_texture = dot
	paint.albedo_color = color
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	quad.material = paint
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 12.0
	particles.preprocess = 12.0
	particles.process_material = process
	particles.draw_pass_1 = quad
	particles.visibility_aabb = AABB(-extents * 1.5, extents * 3.0)
	return particles


## The lobby has a light and an air of its own in every room: this is the one on the screen now.
static func breathe(air: Environment, viewport: Viewport) -> void:
	_environment = air
	apply_quality(viewport)


## Switches the costly extras on or off, for the scene that is running and the next ones.
static func apply_quality(viewport: Viewport) -> void:
	if simple:
		var level: Array = WEB_LEVELS[web_level]
		if _environment != null:
			_environment.ssao_enabled = level[2] as bool
		if viewport != null:
			viewport.msaa_3d = level[1] as Viewport.MSAA
			viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			var lines: float = maxf(viewport.get_window().size.y, 1.0)
			var most: float = WEB_LINES_FINEST if web_level == WEB_LEVELS.size() - 1 else WEB_LINES
			viewport.scaling_3d_scale = (level[0] as float) * minf(1.0, most / lines)
		return
	var high: bool = quality > 0
	# With fewer samples a soft shadow is full of light dots.
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH if high else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	if is_instance_valid(_sun):
		_sun.light_angular_distance = 1.3 if high else 0.0  # sharp where a foot touches the floor, softer further away
	if _environment != null:
		_environment.ssao_enabled = high
		_environment.volumetric_fog_enabled = high and beams
	if _camera_attributes != null:
		_camera_attributes.dof_blur_far_enabled = high
		_camera_attributes.dof_blur_near_enabled = high
	if viewport != null:
		viewport.msaa_3d = Viewport.MSAA_4X if high else Viewport.MSAA_2X
		viewport.scaling_3d_scale = (1.0 if quality > 0 else 0.75) * minf(1.0, (MAC_LINES if OS.has_feature("macos") else MOST_LINES) / maxf(viewport.get_window().size.y, 1.0))
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR


static func _add_soft_light(parent: Node3D, degrees: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = degrees
	light.light_color = color
	light.light_energy = energy
	light.light_specular = 0.0  # or it glares off shiny floors
	light.light_volumetric_fog_energy = 0.0
	light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(light)


## The fixed 2.5D camera: high and back, looking at the middle of the arena.
static func add_camera(parent: Node3D, from: Vector3 = Vector3(0.0, 12.0, 18.4), target: Vector3 = Vector3(0.0, 0.2, -0.5)) -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = CAMERA_FOV
	parent.add_child(camera)
	camera.look_at_from_position(from, target)
	# A touch of blur in front of and behind the arena makes the room feel like a miniature.
	_camera_attributes = CameraAttributesPractical.new()
	focus_at(from.distance_to(target))
	_camera_attributes.dof_blur_far_transition = 8.0
	_camera_attributes.dof_blur_near_transition = 4.0
	_camera_attributes.dof_blur_amount = 0.085
	camera.attributes = _camera_attributes
	apply_quality(parent.get_viewport())
	return camera


## What is this far from the camera is sharp. For a camera that moves closer, or away.
static func focus_at(away: float, behind: float = 7.5) -> void:
	_camera_attributes.dof_blur_far_distance = away + behind
	_camera_attributes.dof_blur_near_distance = maxf(away - 9.5, 0.1)


static func add_box(parent: Node3D, size: Vector3, center: Vector3, color: Color, solid: bool = true) -> Node3D:
	var holder: Node3D = StaticBody3D.new() if solid else Node3D.new()
	holder.position = center
	if solid:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		holder.add_child(shape)
	var instance := MeshInstance3D.new()
	instance.mesh = rounded_box(size)
	instance.material_override = toy_material(color, 0.6)
	holder.add_child(instance)
	parent.add_child(holder)
	return holder


## A square foam play mat, `half` metres from middle to edge, with its top at height 0.
static func add_mat(parent: Node3D, half: float, light: Color, dark: Color, style: int = 0, line: Color = Color.TRANSPARENT, half_z: float = 0.0) -> void:
	var deep: float = half_z if half_z > 0.0 else half  # not every arena is square
	var mat: Node3D = add_box(parent, Vector3(half * 2.0, 1.0, deep * 2.0), Vector3(0.0, -0.5, 0.0), light)
	var material := floor_material(light, dark, half / 4.0, style)
	material.set_shader_parameter("arena", half)
	if line.a > 0.0:
		material.set_shader_parameter("groove_color", line)
	(mat.get_child(1) as MeshInstance3D).material_override = material


## The floors of a room that is not at the middle of the world count from the middle of that room.
static func set_home(room: Node3D, home: Vector3) -> void:
	for node: Node in room.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var paint: Material = mesh.material_override if mesh.material_override != null or mesh.mesh == null or mesh.mesh.get_surface_count() == 0 else mesh.mesh.surface_get_material(0)
		if paint is ShaderMaterial and (paint as ShaderMaterial).shader == FLOOR_SHADER:
			(paint as ShaderMaterial).set_shader_parameter("home", home)


static func add_wood_floor(parent: Node3D, height: float) -> void:
	var ground := PlaneMesh.new()
	ground.size = Vector2(120.0, 90.0)
	# Tinted by the mood, so the same boards look sunny, lamplit or moonlit.
	ground.material = floor_material(Color("9c6a4a").lerp(haze_color, 0.28), Color("88573c").lerp(haze_color, 0.24), 1.7, 1)
	var node := MeshInstance3D.new()
	node.mesh = ground
	node.position.y = height
	parent.add_child(node)


static func floor_material(light: Color, dark: Color, cell: float, style: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FLOOR_SHADER
	material.set_shader_parameter("color_a", light)
	material.set_shader_parameter("color_b", dark)
	material.set_shader_parameter("groove_color", dark.darkened(0.35))
	material.set_shader_parameter("cell", cell)
	material.set_shader_parameter("style", style)
	material.set_shader_parameter("window_light", _panes)
	return material


## A box with soft edges, so light catches its corners like a moulded toy.
## Each face is a small grid squeezed toward the edges; every point is then pushed out
## from an inner box by the edge radius, which rounds edges and corners alike.
## Seen from its own corner of the inner box a point is the same in every box, so that is worked out once (_draw_corners).
static func rounded_box(size: Vector3, radius: float = 0.12) -> ArrayMesh:
	var key: String = "%s/%s" % [size, radius]
	if _rounded_cache.has(key):
		return _rounded_cache[key]
	if _corners.is_empty():
		_draw_corners()
	var half: Vector3 = size / 2.0
	var edge: float = minf(radius, minf(half.x, minf(half.y, half.z)) * 0.9)
	var inner: Vector3 = half - Vector3.ONE * edge
	var points := PackedVector3Array()
	for corner: int in 8:
		points.append_array(Transform3D(Basis.from_scale(Vector3.ONE * edge), inner * _corner_side(corner)) * _corners[corner])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = _corner_normals
	arrays[Mesh.ARRAY_INDEX] = _corner_order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_rounded_cache[key] = mesh
	return mesh


static func _corner_side(corner: int) -> Vector3:
	return Vector3(1.0 if corner & 1 else -1.0, 1.0 if corner & 2 else -1.0, 1.0 if corner & 4 else -1.0)


## The points round each of the eight corners (which way they stick out), and the triangles between them.
static func _draw_corners() -> void:
	var steps := PackedFloat32Array()
	for index: int in range(5, -1, -1):
		steps.append(-tan(PI / 4.0 * float(index) / 5.0))
	for index: int in 6:
		steps.append(tan(PI / 4.0 * float(index) / 5.0))
	var sides: int = steps.size()
	var lists: Array[PackedVector3Array] = []
	for corner: int in 8:
		lists.append(PackedVector3Array())
	var places: Array[Vector2i] = []  # of every point in the order of the faces: its corner, and which one there
	var order := PackedInt32Array()
	for axis: int in 3:
		for side: float in [1.0, -1.0]:
			var u: int = (axis + 1) % 3
			var v: int = (axis + 2) % 3
			var start: int = places.size()
			for a: int in sides:
				for b: int in sides:
					var out := Vector3.ZERO
					out[axis] = side
					out[u] = steps[a]
					out[v] = steps[b]
					var corner: int = 0
					corner |= (1 << axis) if side > 0.0 else 0
					corner |= (1 << u) if a >= sides / 2 else 0
					corner |= (1 << v) if b >= sides / 2 else 0
					places.append(Vector2i(corner, lists[corner].size()))
					lists[corner].append(out.normalized())
			for i: int in sides - 1:
				for j: int in sides - 1:
					var p: int = start + i * sides + j
					var quad: PackedInt32Array = [p, p + sides, p + 1, p + 1, p + sides, p + sides + 1]
					if side > 0.0:
						quad.reverse()
					order.append_array(quad)
	var starts := PackedInt32Array()
	_corner_normals = PackedVector3Array()
	for corner: int in 8:
		starts.append(_corner_normals.size())
		_corner_normals.append_array(lists[corner])
	for index: int in order.size():
		var place: Vector2i = places[order[index]]
		order[index] = starts[place.x] + place.y
	_corner_order = order
	_corners = lists
