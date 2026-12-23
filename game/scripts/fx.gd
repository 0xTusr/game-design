class_name Fx
extends RefCounted
## Short-lived effects: chunks flying off a hit, dust, rings, floating words.
## They only decorate; the rules never depend on them, so every machine makes its own.

static var _chunk: Mesh
static var _puff: Mesh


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
	var process := ParticleProcessMaterial.new()
	process.direction = (Vector3.UP + toward).normalized()
	process.spread = 70.0
	process.initial_velocity_min = speed * 0.4
	process.initial_velocity_max = speed
	process.gravity = Vector3(0.0, -16.0, 0.0)
	process.scale_min = 0.5
	process.scale_max = 1.3
	process.scale_curve = _shrink()
	process.color = color
	_emit(parent, at, process, _chunk, amount, 0.55)


## A soft cloud close to the floor.
static func dust(parent: Node, at: Vector3, color: Color = Color(1.0, 0.96, 0.9, 0.5), amount: int = 8) -> void:
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 85.0
	process.initial_velocity_min = 0.8
	process.initial_velocity_max = 2.2
	process.gravity = Vector3(0.0, 0.6, 0.0)
	process.damping_min = 3.0
	process.damping_max = 5.0
	process.scale_min = 0.6
	process.scale_max = 1.3
	process.scale_curve = _shrink()
	process.color = color
	_emit(parent, at, process, _soft_puff(), amount, 0.45)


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
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 6
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = color
	var node := MeshInstance3D.new()
	node.mesh = torus
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.position = at + Vector3(0.0, 0.08, 0.0)
	node.scale = Vector3(0.2, 0.3, 0.2)
	parent.add_child(node)
	var tween: Tween = node.create_tween().set_parallel()
	tween.tween_property(node, "scale", Vector3(size, 0.3, size), seconds).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(paint, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(node.queue_free)


## A word that pops up and floats away.
static func popup(parent: Node, at: Vector3, text: String, color: Color, size: int = 110) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = load("res://assets/fonts/fredoka_bold.tres")
	label.font_size = size
	label.outline_size = 28
	label.pixel_size = 0.007
	label.modulate = color
	label.outline_modulate = Color(0.12, 0.08, 0.22)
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
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = seconds
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.position = at
	parent.add_child(particles)
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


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
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.5, 0.85))
	curve.add_point(Vector2(1.0, 0.0))
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture
