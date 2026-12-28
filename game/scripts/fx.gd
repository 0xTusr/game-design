class_name Fx
extends RefCounted
## Short-lived effects: chunks flying off a hit, dust, rings, floating words.
## They only decorate; the rules never depend on them, so every machine makes its own.

static var _chunk: Mesh
static var _puff: Mesh
static var _torus: TorusMesh
static var _shrinking: CurveTexture
## The recipe of every spray made so far, by what it looks like; a new one costs a graphics card a moment, an old one nothing.
static var _recipes: Dictionary[String, ParticleProcessMaterial] = {}
const MOST_RECIPES: int = 160
## Sprays and rings that are done, waiting to be used again in the same scene.
static var _idle: Array[GPUParticles3D] = []
static var _idle_rings: Array[MeshInstance3D] = []
const MOST_IDLE: int = 28


## Little solid pieces thrown up and out. `toward` leans the spray (for example the way of a hit).
static func burst(parent: Node, at: Vector3, color: Color, amount: int = 12, speed: float = 5.0, toward: Vector3 = Vector3.ZERO) -> void:
	if _chunk == null:
		var ball := SphereMesh.new()
		ball.radius = 0.09
		ball.height = 0.18
		ball.radial_segments = 8
		ball.rings = 4
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.roughness = 0.5
		ball.material = paint
		_chunk = ball
	var lean: Vector3 = (Vector3.UP + toward).normalized().snapped(Vector3.ONE * 0.25)
	var key: String = "burst %s %.1f %s" % [color.to_html(), speed, lean]
	if not _recipes.has(key):
		var process: ParticleProcessMaterial = _recipe(key, color)
		process.direction = lean.normalized()
		process.spread = 70.0
		process.initial_velocity_min = speed * 0.4
		process.initial_velocity_max = speed
		process.gravity = Vector3(0.0, -16.0, 0.0)
		process.scale_min = 0.5
		process.scale_max = 1.3
	_emit(parent, at, _recipes[key], _chunk, amount, 0.55)


## A soft cloud close to the floor.
static func dust(parent: Node, at: Vector3, color: Color = Color(1.0, 0.96, 0.9, 0.5), amount: int = 8) -> void:
	var key: String = "dust %s" % color.to_html()
	if not _recipes.has(key):
		var process: ParticleProcessMaterial = _recipe(key, color)
		process.direction = Vector3.UP
		process.spread = 85.0
		process.initial_velocity_min = 0.8
		process.initial_velocity_max = 2.2
		process.gravity = Vector3(0.0, 0.6, 0.0)
		process.damping_min = 3.0
		process.damping_max = 5.0
		process.scale_min = 0.6
		process.scale_max = 1.3
	_emit(parent, at, _recipes[key], _soft_puff(), amount, 0.45)


## Dust or ice chips left behind while running; the owner switches `emitting`.
static func trail(color: Color) -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.2
	process.direction = Vector3.UP
	process.spread = 60.0
	process.initial_velocity_min = 0.3
	process.initial_velocity_max = 1.1
	process.gravity = Vector3(0.0, -1.0, 0.0)
	process.scale_min = 0.35
	process.scale_max = 0.8
	process.scale_curve = _shrink()
	process.color = color
	var particles := GPUParticles3D.new()
	particles.amount = 14
	particles.lifetime = 0.45
	particles.process_material = process
	particles.draw_pass_1 = _soft_puff()
	particles.local_coords = false
	particles.emitting = false
	particles.position.y = 0.12
	return particles


## A flat ring that grows and fades: "something happened here".
static func ring(parent: Node, at: Vector3, color: Color, size: float = 1.6, seconds: float = 0.4) -> void:
	if _torus == null:
		_torus = TorusMesh.new()
		_torus.inner_radius = 0.86
		_torus.outer_radius = 1.0
		_torus.rings = 40
		_torus.ring_segments = 6
	var node: MeshInstance3D = null
	for index: int in range(_idle_rings.size() - 1, -1, -1):
		if not is_instance_valid(_idle_rings[index]):  # it went with its scene
			_idle_rings.remove_at(index)
		elif node == null and _idle_rings[index].get_parent() == parent:
			node = _idle_rings[index]
			_idle_rings.remove_at(index)
	if node == null:
		var fresh := StandardMaterial3D.new()
		fresh.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fresh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		node = MeshInstance3D.new()
		node.mesh = _torus
		node.material_override = fresh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		parent.add_child(node)
	var paint := node.material_override as StandardMaterial3D
	paint.albedo_color = color
	node.position = at + Vector3(0.0, 0.08, 0.0)
	node.scale = Vector3(0.2, 0.3, 0.2)
	node.visible = true
	var tween: Tween = node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3(size, 0.3, size), seconds).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(paint, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(func() -> void:
		node.visible = false
		if _idle_rings.size() < MOST_IDLE:
			_idle_rings.append(node)
		else:
			node.queue_free())


## A word that pops up and floats away.
static func popup(parent: Node, at: Vector3, text: String, color: Color, size: int = 110) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = load("res://assets/fonts/fredoka_bold.tres")
	label.font_size = size
	label.outline_size = 28
	label.pixel_size = 0.007
	label.modulate = color
	label.outline_modulate = Brand.OUTLINE
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	label.position = at
	label.scale = Vector3.ONE * 0.3
	parent.add_child(label)
	var tween: Tween = label.create_tween().set_parallel()
	tween.tween_property(label, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", at.y + 1.1, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.25).set_delay(0.65)
	tween.tween_property(label, "outline_modulate:a", 0.0, 0.25).set_delay(0.65)
	tween.chain().tween_callback(label.queue_free)


static func _emit(parent: Node, at: Vector3, process: ParticleProcessMaterial, mesh: Mesh, amount: int, seconds: float) -> void:
	var particles: GPUParticles3D = null
	for index: int in range(_idle.size() - 1, -1, -1):
		if not is_instance_valid(_idle[index]):  # it went with its scene
			_idle.remove_at(index)
		elif particles == null and _idle[index].get_parent() == parent and _idle[index].amount == amount and _idle[index].draw_pass_1 == mesh:
			particles = _idle[index]
			_idle.remove_at(index)
	if particles == null:
		particles = GPUParticles3D.new()
		particles.amount = amount
		particles.one_shot = true
		particles.explosiveness = 1.0
		particles.draw_pass_1 = mesh
		particles.emitting = false
		particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(particles)
		particles.finished.connect(func() -> void:
			if _idle.size() < MOST_IDLE:
				_idle.append(particles)
			else:
				particles.queue_free())
	particles.lifetime = seconds
	particles.process_material = process
	particles.position = at
	particles.reset_physics_interpolation()
	particles.restart()


static func _recipe(key: String, color: Color) -> ParticleProcessMaterial:
	if _recipes.size() >= MOST_RECIPES:
		_recipes.clear()
	var process := ParticleProcessMaterial.new()
	process.scale_curve = _shrink()
	process.color = color
	_recipes[key] = process
	return process


static func _soft_puff() -> Mesh:
	if _puff == null:
		var dot := GradientTexture2D.new()
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		fade.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.7), Color(1.0, 1.0, 1.0, 0.0)])
		dot.gradient = fade
		dot.fill = GradientTexture2D.FILL_RADIAL
		dot.fill_from = Vector2(0.5, 0.5)
		dot.fill_to = Vector2(1.0, 0.5)
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		paint.billboard_keep_scale = true
		paint.vertex_color_use_as_albedo = true
		paint.albedo_texture = dot
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * 0.55
		quad.material = paint
		_puff = quad
	return _puff


static func _shrink() -> CurveTexture:
	if _shrinking != null:
		return _shrinking
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.5, 0.85))
	curve.add_point(Vector2(1.0, 0.0))
	var texture := CurveTexture.new()
	texture.curve = curve
	_shrinking = texture
	return texture
