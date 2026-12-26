class_name LobbyPad
extends Area3D
## A big round button on the floor of the lobby: a rim with a slope you walk up, and a cap that goes down when
## somebody stands on it. What happens then is up to the lobby.

## You stand STEP high on it; the cap sticks out by TRAVEL until somebody does.
const STEP: float = 0.14
const TRAVEL: float = 0.16

var radius: float = 2.0
var down: bool = false

var _cap: Node3D
var _label: Label3D
var _paint: StandardMaterial3D
var _rim: StandardMaterial3D


static func make(at: Vector3, wide: float, color: Color, picture: Texture2D = null) -> LobbyPad:
	var pad := LobbyPad.new()
	pad.position = at
	pad.radius = wide
	pad.collision_mask = 2  # the aliens' layer
	pad._build(color, picture)
	return pad


func say(text: String) -> void:
	if _label.text != text:
		_label.text = text


## Without its words, while something else stands on it.
func hush(on: bool) -> void:
	_label.visible = not on


func has_on_it(alien: Alien) -> bool:
	var off: Vector3 = alien.global_position - global_position
	return Vector2(off.x, off.z).length() < radius and off.y < 0.7


## Every screen for itself, from where the aliens stand. `full`: everybody who has to be on it is.
func press(count: int, full: bool, delta: float) -> void:
	if (count > 0) != down:
		down = count > 0
		Sfx.play("clack", -12.0 if down else -18.0, 1.0 if down else 1.35)
	var beat: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	_cap.position.y = lerpf(_cap.position.y, STEP + (0.004 if down else TRAVEL), 1.0 - exp((-30.0 if down else -9.0) * delta))
	var glow: float = (0.8 + 0.9 * beat if full else 0.7) if down else 0.12
	_rim.emission_energy_multiplier = lerpf(_rim.emission_energy_multiplier, glow, 1.0 - exp(-12.0 * delta))
	_paint.emission_energy_multiplier = lerpf(_paint.emission_energy_multiplier, 0.3 if down else 0.2, 1.0 - exp(-12.0 * delta))


func _build(color: Color, picture: Texture2D) -> void:
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = 1.2
	shape.shape = cylinder
	shape.position = Vector3(0.0, 0.6, 0.0)
	add_child(shape)
	var rim := MeshInstance3D.new()
	rim.mesh = _disc(radius + 0.12, radius + 0.42, STEP)
	rim.position.y = STEP / 2.0
	_rim = Look.glow_material(Color.WHITE, 0.0)
	_rim.albedo_color = Brand.shade(color, 0.45)
	_rim.emission = color.lightened(0.35)
	rim.material_override = _rim
	add_child(rim)
	var step := StaticBody3D.new()
	var step_shape := CollisionShape3D.new()
	step_shape.shape = rim.mesh.create_convex_shape()
	step_shape.position.y = STEP / 2.0
	step.add_child(step_shape)
	add_child(step)
	_cap = Node3D.new()
	_cap.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cap.position.y = STEP + TRAVEL
	add_child(_cap)
	_paint = Look.glow_material(Color.WHITE, 0.2)  # so gold stays gold in a dark room
	_paint.roughness = 0.35
	_paint.albedo_color = color
	_paint.emission = color
	for layer: Array in [[radius - 0.24, radius - 0.1, 0.1, -0.05], [radius - 0.1, radius - 0.1, 0.22, -0.21]]:  # a bevelled top on a straight side
		var visual := MeshInstance3D.new()
		visual.mesh = _disc(layer[0] as float, layer[1] as float, layer[2] as float)
		visual.material_override = _paint
		visual.position.y = layer[3] as float
		_cap.add_child(visual)
	if picture != null:
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.36, 0.765) * radius
		var frame := MeshInstance3D.new()
		frame.mesh = Look.rounded_box(Vector3(plane.size.x + 0.16, 0.04, plane.size.y + 0.16), 0.02)
		frame.material_override = Look.toy_material(Brand.CREAM, 0.7)
		frame.position = Vector3(0.0, 0.01, -0.17 * radius)
		_cap.add_child(frame)
		var image := MeshInstance3D.new()
		image.mesh = plane
		image.material_override = LobbyRooms.print_of(picture)
		image.position = frame.position + Vector3(0.0, 0.026, 0.0)
		_cap.add_child(image)
	_label = LobbyRooms.sign_text("", 0.0044 if radius > 2.0 else 0.0036)
	if Brand.on(color) == Brand.INK:  # lettered like the buttons in the menus
		_label.modulate = Brand.INK
		_label.outline_modulate = Brand.CREAM
	_label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_label.scale = Vector3(1.0, 1.35, 1.0)  # lies flat: seen from the camera the letters get their own shape back
	_label.position = Vector3(0.0, 0.03, (0.5 if radius > 2.5 else 0.58) * radius if picture != null else 0.0)
	_cap.add_child(_label)


static func _disc(top: float, bottom: float, height: float) -> CylinderMesh:
	var disc := CylinderMesh.new()
	disc.top_radius = top
	disc.bottom_radius = bottom
	disc.height = height
	disc.radial_segments = 56
	disc.rings = 1
	return disc
