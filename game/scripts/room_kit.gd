class_name RoomKit
extends RefCounted
## Dresses each map as a different corner of a giant child's room.
##
## Every set follows docs/knowledge/environment-art.md: one big hero object, a few big shapes,
## small clusters, dark simple shapes in the front corners, quiet colours behind the action,
## and nothing tall in the way of the camera. Toys are sculpted by tools/props/toybox.py.

const PROP_SHADER: Shader = preload("res://shaders/toy_prop.gdshader")
const WALL_SHADER: Shader = preload("res://shaders/wall.gdshader")
const RUG_SHADER: Shader = preload("res://shaders/rug.gdshader")
const FABRIC_SHADER: Shader = preload("res://shaders/fabric.gdshader")
const FLOOR_Y: float = Look.BEDROOM_FLOOR
const WALL_Z: float = -17.0

## Set by the map before it builds: an arena for eight gets a larger room.
static var room_size: float = 1.0


## Saturday morning in the bedroom.
static func lobby(parent: Node3D, half: float) -> void:
	var wide: float = half - 7.0  # the toys stand clear of the fence, however big the room is
	var room: Node3D = _shell(parent, FLOOR_Y, WALL_Z, 0, Color("6f8fbd"), Color("7b9bc8"), Color("e9d6a4"))
	prop(room, "bed", Vector3(-1.0, 0.0, -12.6), 0.0, 1.05, 0.25)
	prop(room, "bunny", Vector3(8.6, 0.0, -11.0), -22.0, 1.15, 0.1)
	lamp(room, "mushroom_lamp", Vector3(-9.6 - wide, 0.0, -10.6), 0.0, 1.35, Color("ffb27a"), 3.0, 9.0)
	prop(room, "toy_box", Vector3(-13.4 - wide, 0.0, -7.0), 38.0, 1.2, 0.25)
	prop(room, "books", Vector3(13.4 + wide, 0.0, -6.6), -30.0, 1.2, 0.25)
	rug(room, Vector3(-13.5 - wide, 0.0, 0.6), 4.6, Color("d98f86"), Color("f3dfc6"))
	prop(room, "train", Vector3(-11.6 - wide, 0.2, 0.4), -28.0, 1.0, 0.12)
	stack(room, Vector3(-11.4 - wide, 0.0, -4.0), 15.0, ["block_star", "block_dot"], 0.95, 0.15)
	prop(room, "block_moon", Vector3(-9.6 - wide, 0.0, -4.9), -20.0, 0.95, 0.15)
	prop(room, "rings", Vector3(11.4 + wide, 0.0, -2.4), 0.0, 1.0, 0.15)
	prop(room, "ball", Vector3(13.6 + wide, 0.0, 1.0), 20.0, 1.15, 0.15)
	prop(room, "slipper", Vector3(10.9 + wide, 0.0, 3.2), 200.0, 0.95, 0.15)
	prop(room, "slipper", Vector3(13.0 + wide, 0.0, 4.0), 172.0, 0.95, 0.15)
	scatter(room, Vector3(-9.3 - wide, 0.0, 3.6), ["die", "button", "die"], 0.8)
	scatter(room, Vector3(9.4 + wide, 0.0, 0.4), ["button", "die"], 0.8)
	prop(room, "crayon", Vector3(-9.6 - wide, 0.0, 7.6), 62.0, 1.1, 0.3)
	prop(room, "block_plus", Vector3(9.9 + wide, 0.0, 7.4), 24.0, 0.8, 0.3)


## Battery Thieves: the messy workbench where a toy robot is being built.
static func workbench(parent: Node3D, half: float) -> void:
	var room: Node3D = _shell(parent, FLOOR_Y, WALL_Z, 1, Color("8d93a8"), Color("828aa0"), Color("4e5468"))
	prop(room, "robot", Vector3(4.6, 0.0, -10.8), -14.0, 1.35, 0.0)
	prop(room, "gear", Vector3(-4.6, 0.0, -10.4), 0.0, 1.2, 0.1)
	prop(room, "gear", Vector3(-6.4, 0.42, -11.0), 20.0, 0.9, 0.1)
	prop(room, "screwdriver", Vector3(0.2, 0.0, -9.6), 14.0, 1.2, 0.1)
	lamp(room, "mushroom_lamp", Vector3(9.4, 0.0, -11.6), 40.0, 1.25, Color("ffc58a"), 3.0, 10.0)
	prop(room, "books", Vector3(-10.8, 0.0, -10.6), 24.0, 1.25, 0.25)
	prop(room, "toy_box", Vector3(-14.0, 0.0, -4.6), 58.0, 1.2, 0.25)
	prop(room, "tape", Vector3(-11.0, 0.0, 0.2), 0.0, 1.35, 0.1)
	prop(room, "tape", Vector3(-11.4, 0.93, -0.2), 40.0, 0.95, 0.1)
	prop(room, "rocket", Vector3(13.2, 0.0, -5.6), 30.0, 1.05, 0.2)
	prop(room, "gear", Vector3(10.8, 0.0, 0.6), 0.0, 1.4, 0.1)
	prop(room, "pencil", Vector3(11.6, 0.0, 3.6), 74.0, 1.0, 0.15)
	scatter(room, Vector3(-9.6, 0.0, 3.8), ["button", "gear", "die"], 0.55)
	scatter(room, Vector3(9.5, 0.0, -3.0), ["gear", "button", "gear"], 0.4)
	prop(room, "screwdriver", Vector3(-9.8, 0.0, 7.4), 66.0, 1.0, 0.35)
	prop(room, "crayon", Vector3(9.8, 0.0, 7.6), 118.0, 1.0, 0.35)


## Trace Race: stargazing in a blanket fort at night.
static func blanket_fort(parent: Node3D, half: float) -> void:
	var room: Node3D = _shell(parent, FLOOR_Y, WALL_Z + 2.5, 2, Color("3b3a78"), Color("444388"), Color("ffe49a"), 0.9)
	prop(room, "pillow", Vector3(-4.6, 0.0, -10.8), 8.0, 1.5, 0.35)
	prop(room, "pillow", Vector3(-1.4, 0.9, -11.6), -14.0, 1.4, 0.35, Vector3(-24.0, 0.0, 0.0))
	prop(room, "pillow", Vector3(4.6, 0.0, -10.9), -10.0, 1.5, 0.35)
	prop(room, "bunny", Vector3(9.2, 0.0, -10.4), -24.0, 1.1, 0.3)
	lamp(room, "star_light", Vector3(1.4, 0.2, -10.2), 0.0, 1.35, Color("ffd98a"), 3.2, 9.0, 0.9)
	lamp(room, "mushroom_lamp", Vector3(-10.4, 0.0, -8.6), 0.0, 1.2, Color("ff9f8a"), 3.6, 10.0, 0.55)
	rug(room, Vector3(-13.4, 0.0, 0.8), 4.4, Color("5a4a9c"), Color("8d7cc9"))
	prop(room, "books", Vector3(-12.4, 0.2, -1.4), 30.0, 1.1, 0.3)
	prop(room, "duck", Vector3(-11.4, 0.2, 2.2), 60.0, 0.85, 0.3)
	prop(room, "flashlight", Vector3(12.2, 0.0, -2.6), 168.0, 1.15, 0.1)
	_torch(room, Vector3(10.6, 0.7, -2.3), Vector3(5.5, 0.4, -1.4))
	prop(room, "rocket", Vector3(13.8, 0.0, 1.6), -10.0, 0.95, 0.35)
	scatter(room, Vector3(10.0, 0.0, 3.0), ["die", "button"], 0.8)
	prop(room, "slipper", Vector3(-9.9, 0.0, 7.2), 30.0, 0.9, 0.5)
	prop(room, "block_moon", Vector3(10.0, 0.0, 7.4), -20.0, 0.8, 0.5)
	fairy_lights(room, WALL_Z + 3.6)


## Slick Rink: a frozen pond far above a moonlit rug.
static func ice_night(parent: Node3D, floor_y: float) -> void:
	var room: Node3D = _shell(parent, floor_y, -26.0, 0, Color("4a5f98"), Color("5268a3"), Color("c9d8f5"))
	rug(room, Vector3(0.0, 0.0, 0.0), 14.5, Color("6b5aa8"), Color("a79bdc"))
	prop(room, "snow_globe", Vector3(-13.5, 0.0, -11.0), 0.0, 2.6, 0.15)
	_glass(room, Vector3(-13.5, 4.5, -11.0), 2.75)
	lamp(room, "mushroom_lamp", Vector3(14.5, 0.0, -11.0), 0.0, 2.4, Color("ffac7a"), 6.0, 18.0, 0.55)
	prop(room, "bunny", Vector3(5.6, 0.0, -18.0), -14.0, 2.1, 0.35)
	stack(room, Vector3(-14.5, 0.0, 0.5), 20.0, ["block_star", "block_dot", "block_moon"], 1.5, 0.2)
	stack(room, Vector3(14.4, 0.0, 0.0), -14.0, ["block_plus", "block_star"], 1.5, 0.2)
	prop(room, "duck", Vector3(17.6, 0.0, 3.6), -50.0, 1.7, 0.2)
	prop(room, "ball", Vector3(-18.8, 0.0, -3.4), 0.0, 1.8, 0.25)
	prop(room, "slipper", Vector3(-9.6, 0.2, 9.2), 150.0, 1.5, 0.3)
	prop(room, "train", Vector3(10.4, 0.2, 8.6), 150.0, 1.4, 0.3)
	_snowfall(parent)


## Sock Bop: a boxing ring on laundry day, with every toy in the room watching.
static func sock_ring(parent: Node3D) -> void:
	var room: Node3D = _shell(parent, FLOOR_Y, WALL_Z, 0, Color("6d5a94"), Color("7763a0"), Color("ffd98a"))
	prop(room, "robot", Vector3(-6.6, 0.0, -9.4), 16.0, 1.15, 0.1)
	prop(room, "bunny", Vector3(-1.8, 0.0, -10.2), 4.0, 1.15, 0.1)
	prop(room, "duck", Vector3(2.4, 0.0, -9.4), -8.0, 1.05, 0.1)
	prop(room, "rocket", Vector3(6.2, 0.0, -9.8), 0.0, 0.95, 0.15)
	lamp(room, "mushroom_lamp", Vector3(9.8, 0.0, -8.6), 0.0, 1.3, Color("ffb27a"), 3.0, 9.0)
	prop(room, "pillow", Vector3(-10.8, 0.0, -6.8), 34.0, 1.5, 0.25)
	prop(room, "pillow", Vector3(-10.4, 0.95, -7.2), 10.0, 1.3, 0.25)
	prop(room, "slipper", Vector3(-9.4, 0.0, -1.0), 64.0, 1.0, 0.1)
	prop(room, "ball", Vector3(-10.4, 0.0, 2.8), 0.0, 0.95, 0.1)
	stack(room, Vector3(9.6, 0.0, -2.6), -18.0, ["block_plus", "block_moon"], 0.95, 0.15)
	prop(room, "train", Vector3(10.4, 0.0, 1.6), -70.0, 0.9, 0.12)
	prop(room, "crayon", Vector3(-8.6, 0.0, 6.4), 62.0, 1.0, 0.3)
	scatter(room, Vector3(8.6, 0.0, 5.4), ["die", "button"], 0.8)
	fairy_lights(room, -11.4)


## Lava Carpet: the living-room carpet has turned to lava, and the furniture is going under.
static func lava_room(parent: Node3D) -> void:
	var room: Node3D = _shell(parent, -0.6, WALL_Z, 0, Color("8c5a5e"), Color("96636a"), Color("ffcf9a"))
	prop(room, "bed", Vector3(-3.0, -0.2, -12.8), 4.0, 1.05, 0.2, Vector3(5.0, 0.0, -3.0))
	prop(room, "toy_box", Vector3(-12.2, -0.4, -7.4), 34.0, 1.2, 0.15, Vector3(-6.0, 0.0, 5.0))
	prop(room, "books", Vector3(11.8, -0.3, -7.0), -30.0, 1.25, 0.15, Vector3(4.0, 0.0, 6.0))
	prop(room, "duck", Vector3(6.4, -0.3, -10.4), -20.0, 1.2, 0.1, Vector3(-8.0, 0.0, 6.0))
	lamp(room, "mushroom_lamp", Vector3(9.8, -0.2, -11.4), 0.0, 1.35, Color("ffb27a"), 2.6, 9.0)
	stack(room, Vector3(-11.8, -0.3, 0.2), 15.0, ["block_star", "block_dot"], 0.95, 0.15)
	prop(room, "rocket", Vector3(12.0, -0.6, 0.6), 0.0, 0.9, 0.15, Vector3(10.0, 0.0, -14.0))
	prop(room, "slipper", Vector3(-10.6, 0.1, 5.4), 140.0, 0.9, 0.2, Vector3(-8.0, 0.0, 6.0))
	var plane := PlaneMesh.new()
	plane.size = Vector2(90.0, 50.0)
	plane.subdivide_width = 179
	plane.subdivide_depth = 99
	var hot := ShaderMaterial.new()
	hot.shader = preload("res://shaders/lava.gdshader")
	var lava := MeshInstance3D.new()
	lava.mesh = plane
	lava.material_override = hot
	lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lava.position = Vector3(0.0, 0.0, 6.0)
	parent.add_child(lava)
	var sparks: GPUParticles3D = Look.motes(90, Vector3(11.0, 1.5, 7.0), 0.10, Color(1.6, 0.75, 0.25, 0.9))
	var process := sparks.process_material as ParticleProcessMaterial
	process.gravity = Vector3(0.0, 0.12, 0.0)
	sparks.lifetime = 6.0
	sparks.position.y = 1.0
	parent.add_child(sparks)


## Slipper Derby: a paper track on the bedroom floor. The game puts the toys on the infield.
static func race_floor(parent: Node3D) -> void:
	var room: Node3D = _shell(parent, 0.0, -19.0, 0, Color("5f93a6"), Color("6a9fb1"), Color("f6e3a8"))
	prop(room, "bed", Vector3(-9.0, 0.0, -15.2), 0.0, 1.2, 0.2)
	prop(room, "bunny", Vector3(2.6, 0.0, -13.4), 0.0, 1.35, 0.1)
	prop(room, "toy_box", Vector3(11.6, 0.0, -13.4), -14.0, 1.4, 0.2)
	lamp(room, "mushroom_lamp", Vector3(17.4, 0.0, -11.6), 0.0, 1.8, Color("ffb27a"), 4.0, 12.0)
	stack(room, Vector3(-19.4, 0.0, -6.4), 18.0, ["block_star", "block_moon"], 1.3, 0.15)
	prop(room, "robot", Vector3(-19.6, 0.0, 1.6), 60.0, 1.3, 0.15)
	prop(room, "rings", Vector3(19.4, 0.0, -2.4), 0.0, 1.4, 0.15)
	prop(room, "books", Vector3(19.6, 0.0, 4.4), -60.0, 1.4, 0.2)
	prop(room, "pillow", Vector3(-18.6, 0.0, 8.6), 80.0, 1.4, 0.25)


## Shelf Scramble: a bookcase as tall as a tower, with toys on every shelf.
static func bookcase(parent: Node3D, height: float) -> void:
	var wood := Color("7d5a45")
	var deep: float = -4.2
	Look.add_wood_floor(parent, -0.9)
	if Look.simple:  # the plain background behind everything comes out white there
		var dusk := StandardMaterial3D.new()
		dusk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dusk.albedo_color = Color("4c3a55")
		var far := QuadMesh.new()
		far.size = Vector2(160.0, 160.0)
		far.material = dusk
		var wall := MeshInstance3D.new()
		wall.mesh = far
		wall.position = Vector3(0.0, 40.0, deep - 14.0)
		parent.add_child(wall)
	Look.add_box(parent, Vector3(24.0, height, 0.4), Vector3(0.0, height / 2.0 - 1.0, deep), wood.darkened(0.28), false)
	for side: float in [-1.0, 1.0]:
		Look.add_box(parent, Vector3(0.9, height, 4.6), Vector3(side * 9.6, height / 2.0 - 1.0, deep + 2.1), wood.lightened(0.08), false)
	var toys: Array[String] = ["books", "bunny", "duck", "robot", "block_star", "rocket", "books", "rings", "ball", "toy_box", "block_moon", "train", "books", "star_light", "gear", "snow_globe"]
	var bay: float = 6.4
	for level: int in ceili(height / bay):
		var floor_y: float = float(level) * bay - 0.4
		Look.add_box(parent, Vector3(18.6, 0.36, 2.6), Vector3(0.0, floor_y - 0.18, deep + 1.4), wood, false)
		for slot: int in 3:
			var toy: String = toys[(level * 3 + slot * 5) % toys.size()]
			prop(parent, toy, Vector3((float(slot) - 1.0) * 5.8 + sin(float(level * 3 + slot)) * 0.8, floor_y, deep + 1.3), sin(float(level + slot * 2)) * 24.0, 1.15, 0.82)


## Any other corner of the room: two wall colours, the colour of its pattern, and a list of toys,
## each [name, place, turn, size, quiet] (quiet 0 to 1 fades it into the background).
static func corner(parent: Node3D, floor_y: float, wall_z: float, colors: Array[Color], toys: Array) -> Node3D:
	var room: Node3D = _shell(parent, floor_y, wall_z, 0, colors[0], colors[1], colors[2])
	for toy: Array in toys:
		if toy[0] == "mushroom_lamp":
			lamp(room, "mushroom_lamp", toy[1] as Vector3, toy[2] as float, toy[3] as float, Color("ffb27a"), 3.0, 10.0)
		else:
			prop(room, toy[0] as String, toy[1] as Vector3, toy[2] as float, toy[3] as float, toy[4] as float)
	return room


# ---- pieces ---------------------------------------------------------------------------

static func prop(parent: Node3D, toy: String, at: Vector3, yaw: float = 0.0, size: float = 1.0, quiet: float = 0.0, lean: Vector3 = Vector3.ZERO, glow: float = 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _mesh_of(toy)
	node.material_override = _toy_paint(quiet, glow)
	node.position = at
	node.rotation_degrees = Vector3(lean.x, yaw, lean.z)
	node.scale = Vector3.ONE * size
	parent.add_child(node)
	return node


## A big toy you have to walk round, made to fit a round pillar of this size.
static func solid_prop(parent: Node3D, toy: String, at: Vector3, radius: float, height: float) -> void:
	var node: MeshInstance3D = prop(parent, toy, at, at.x * 13.0, 1.0)
	var box: AABB = node.mesh.get_aabb()
	node.scale = Vector3.ONE * minf(radius * 2.0 / maxf(box.size.x, box.size.z), height / box.size.y) * 1.08
	var body := StaticBody3D.new()
	body.position = at + Vector3(0.0, height / 2.0, 0.0)
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = radius * 0.92
	tube.height = height
	shape.shape = tube
	body.add_child(shape)
	parent.add_child(body)


## The gate at the end of a race: two posts, a chequered beam and a chequered line. `top` = height of the floor.
static func finish_arch(parent: Node3D, x: float, top: float, half_z: float) -> void:
	var part := func(size: Vector3, at: Vector3, color: Color, corner: float) -> void:
		var node := MeshInstance3D.new()
		node.mesh = Look.rounded_box(size, corner)
		node.material_override = Look.toy_material(color, 0.5)
		node.position = at + Vector3(x, top, 0.0)
		parent.add_child(node)
	for z: float in [0.2 - half_z, half_z - 0.2]:
		part.call(Vector3(0.5, 3.6, 0.5), Vector3(0.3, 1.8, z), Color("e4574f"), 0.14)
	var many: int = roundi(half_z * 2.0 / 0.64)
	var wide: float = half_z * 2.0 / float(many)
	for index: int in many:
		var z: float = -half_z + wide * (float(index) + 0.5)
		part.call(Vector3(0.4, 0.62, wide - 0.02), Vector3(0.3, 3.7, z), Color("fff6e6") if index % 2 == 0 else Color("3a3458"), 0.05)
		for row: int in 2:
			part.call(Vector3(0.5, 0.03, wide - 0.02), Vector3(0.1 + 0.5 * float(row), 0.01, z), Color("fff6e6") if (index + row) % 2 == 0 else Color("3a3458"), 0.01)


## A toy that is also a light. `glow` makes the toy itself shine.
static func lamp(parent: Node3D, toy: String, at: Vector3, yaw: float, size: float, color: Color, energy: float, reach: float, glow: float = 0.35) -> void:
	var node: MeshInstance3D = prop(parent, toy, at, yaw, size, 0.0, Vector3.ZERO, glow)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.light_specular = 0.2
	light.light_volumetric_fog_energy = 0.4
	light.position = at + Vector3(0.0, 1.5 * size, 1.6 * size)
	parent.add_child(light)


static func stack(parent: Node3D, at: Vector3, yaw: float, toys: Array[String], size: float, quiet: float) -> void:
	for index: int in toys.size():
		var wonky: float = yaw + (float(index % 2) * 2.0 - 1.0) * 11.0 * float(index)
		prop(parent, toys[index], at + Vector3(0.08 * index, 1.6 * size * index, 0.0), wonky, size, quiet)


## A loose little cluster of small things, for scale.
static func scatter(parent: Node3D, at: Vector3, toys: Array[String], size: float) -> void:
	for index: int in toys.size():
		var angle: float = 2.4 * float(index) + at.x
		prop(parent, toys[index], at + Vector3(cos(angle), 0.0, sin(angle)) * 0.75, rad_to_deg(angle) * 1.7, size, 0.05)


static func rug(parent: Node3D, at: Vector3, radius: float, outer: Color, inner: Color) -> void:
	var layers: int = 20 if Look.quality > 0 else 8
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (radius * 2.0 + 0.4)
	plane.subdivide_width = 24
	plane.subdivide_depth = 24
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = plane
	many.instance_count = layers
	for index: int in layers:
		many.set_instance_transform(index, Transform3D.IDENTITY)
	var material := ShaderMaterial.new()
	material.shader = RUG_SHADER
	material.set_shader_parameter("color_a", outer)
	material.set_shader_parameter("color_b", inner)
	material.set_shader_parameter("radius", radius)
	material.set_shader_parameter("layers", float(layers))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at + Vector3(0.0, 0.02, 0.0)
	parent.add_child(node)


## The low wall round an arena, made of toys. Solid walls are invisible boxes, so every style plays the same.
static func fence(parent: Node3D, half: float, style: String, colors: Array[Color], half_z: float = 0.0) -> void:
	var height: float = 1.2
	var thick: float = 0.5
	var deep: float = half_z if half_z > 0.0 else half
	for side: int in 4:
		var turn: float = PI / 2.0 * float(side)
		var along: float = half if side % 2 == 0 else deep  # half the length of this side
		var away: float = (deep if side % 2 == 0 else half) + thick / 2.0
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(along * 2.0 + thick * 2.0, height, thick)
		shape.shape = box
		body.add_child(shape)
		body.rotation.y = turn
		body.position = Vector3(0.0, height / 2.0, -away).rotated(Vector3.UP, turn)
		parent.add_child(body)
		if side == 2:
			continue  # nearest the camera: solid, but never drawn
		_fence_side(body, along, height, thick, style, colors)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_post(parent, Vector3(x * (half + thick / 2.0), 0.0, z * (deep + thick / 2.0)), height, style, colors)


## A room with as many sides as you like (eight: nearly round): the floor and a wall nobody can jump over.
## `middle` = from the middle of the floor to a wall. The sides near the camera are drawn low, but are just as solid.
static func many_sided(parent: Node3D, sides: int, middle: float, floor_colors: Array[Color], colors: Array[Color]) -> void:
	Look.add_box(parent, Vector3(middle * 2.0 + 4.0, 1.0, middle * 2.0 + 4.0), Vector3(0.0, -0.5, 0.0), Color.WHITE).get_child(1).free()
	var turn: float = TAU / float(sides)
	var mesh := CylinderMesh.new()
	mesh.radial_segments = sides
	mesh.rings = 1
	mesh.top_radius = (middle + 0.5) / cos(turn / 2.0)
	mesh.bottom_radius = mesh.top_radius
	mesh.height = 1.0
	var paint: ShaderMaterial = Look.floor_material(floor_colors[0], floor_colors[1], middle / 4.0, 0)
	paint.set_shader_parameter("arena", middle)
	paint.set_shader_parameter("groove_color", floor_colors[2])
	var ground := MeshInstance3D.new()
	ground.mesh = mesh
	ground.material_override = paint
	ground.position.y = -0.5
	ground.rotation.y = turn / 2.0  # a flat side toward the camera
	parent.add_child(ground)
	var long: float = 2.0 * middle * tan(turn / 2.0)
	for side: int in sides:
		var out: Vector3 = Vector3.BACK.rotated(Vector3.UP, turn * float(side))
		var height: float = 0.4 if out.z > 0.5 else 1.3
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(long + 1.0, 9.0, 0.6)
		shape.shape = box
		body.add_child(shape)
		body.position = out * (middle + 0.3) + Vector3(0.0, 4.5, 0.0)
		body.rotation.y = turn * float(side)
		parent.add_child(body)
		var count: int = maxi(roundi(long / 1.2), 2)
		for index: int in count:
			var block := MeshInstance3D.new()
			block.mesh = Look.rounded_box(Vector3(long / float(count) - 0.05, height, 0.55), 0.12)
			block.material_override = Look.toy_material(colors[(index + side) % colors.size()], 0.45)
			block.position = Vector3((float(index) + 0.5) * long / float(count) - long / 2.0, height / 2.0 - 4.5, 0.0)
			body.add_child(block)
		var corner: Vector3 = out.rotated(Vector3.UP, turn / 2.0) * (middle + 0.3) / cos(turn / 2.0)
		var post := MeshInstance3D.new()
		post.mesh = Look.rounded_box(Vector3(0.72, height * 1.25, 0.72), 0.2)
		post.material_override = Look.toy_material(colors[0], 0.4)
		post.position = corner + Vector3(0.0, height * 0.6, 0.0)
		post.rotation.y = turn * (float(side) + 0.5)
		parent.add_child(post)


static func _fence_side(body: Node3D, half: float, height: float, thick: float, style: String, colors: Array[Color]) -> void:
	var count: int = maxi(roundi(half * (1.15 if style != "cushions" else 0.57)), 2)  # same size of block on every map
	var length: float = (half * 2.0 - 0.3) / float(count)
	for index: int in count:
		var at := Vector3(-half + 0.15 + length * (float(index) + 0.5), 0.0, 0.0)
		var color: Color = colors[index % colors.size()]
		var node := MeshInstance3D.new()
		if style == "ropes":
			_ropes(body, half, colors)
			node.free()
			return
		if style == "cushions":
			node.mesh = Look.rounded_box(Vector3(length - 0.06, height * 0.92, thick * 1.5), 0.36)
			node.material_override = cloth(color)
		else:
			# Slightly uneven heights, like real blocks lined up by a child.
			var tall: float = height * (1.0 + 0.10 * sin(float(index) * 2.3))
			node.mesh = Look.rounded_box(Vector3(length - 0.05, tall, thick), 0.12)
			node.material_override = Look.toy_material(color, 0.45)
			at.y = (tall - height) / 2.0
		node.position = at
		body.add_child(node)


## Three shoelaces from post to post.
static func _ropes(body: Node3D, half: float, colors: Array[Color]) -> void:
	for index: int in 3:
		var lace := CylinderMesh.new()
		lace.top_radius = 0.075
		lace.bottom_radius = 0.075
		lace.height = half * 2.0 + 0.5
		var node := MeshInstance3D.new()
		node.mesh = lace
		node.material_override = Look.toy_material(colors[(index + 1) % colors.size()], 0.6)
		node.rotation.z = PI / 2.0
		node.position.y = -0.22 + 0.38 * float(index)
		body.add_child(node)


static func _post(parent: Node3D, at: Vector3, height: float, style: String, colors: Array[Color]) -> void:
	var color: Color = colors[0]
	var node := MeshInstance3D.new()
	node.mesh = Look.rounded_box(Vector3(0.78, height * 1.2, 0.78), 0.2)
	node.material_override = cloth(color) if style == "cushions" else Look.toy_material(color, 0.4)
	node.position = at + Vector3(0.0, height * 0.55, 0.0)
	parent.add_child(node)
	var ball := SphereMesh.new()
	ball.radius = 0.34
	ball.height = 0.68
	var knob := MeshInstance3D.new()
	knob.mesh = ball
	knob.material_override = Look.toy_material(colors[1 % colors.size()], 0.35)
	knob.position = at + Vector3(0.0, height * 1.15 + 0.22, 0.0)
	parent.add_child(knob)


## Floor, back wall and skirting board.
static func _shell(parent: Node3D, floor_y: float, wall_z: float, wall_style: int, wall_a: Color, wall_b: Color, mark: Color, wall_glow: float = 0.0) -> Node3D:
	var room := Node3D.new()
	room.position.y = floor_y
	room.scale = Vector3.ONE * room_size
	parent.add_child(room)
	Look.add_wood_floor(room, 0.0)
	var plane := PlaneMesh.new()
	plane.orientation = PlaneMesh.FACE_Z
	plane.size = Vector2(90.0, 26.0)
	plane.subdivide_width = 360 if wall_style == 2 else 0
	var paper := ShaderMaterial.new()
	paper.shader = WALL_SHADER
	paper.set_shader_parameter("style", wall_style)
	paper.set_shader_parameter("color_a", wall_a)
	paper.set_shader_parameter("color_b", wall_b)
	paper.set_shader_parameter("mark_color", mark)
	paper.set_shader_parameter("glow", wall_glow)
	var wall := MeshInstance3D.new()
	wall.mesh = plane
	wall.material_override = paper
	wall.position = Vector3(0.0, 13.0, wall_z)
	room.add_child(wall)
	if wall_style != 2:
		Look.add_box(room, Vector3(90.0, 1.2, 0.5), Vector3(0.0, 0.6, wall_z + 0.3), Color("ece2d4"), false)
	return room


## Little bulbs on a sagging string that pulse slowly.
static func fairy_lights(parent: Node3D, z: float) -> void:
	var colors: Array[Color] = [Color("ffd27a"), Color("ff9aa8"), Color("8fd8ff"), Color("b9a2ff")]
	var ball := SphereMesh.new()
	ball.radius = 0.17
	ball.height = 0.34
	for index: int in 34:
		var x: float = lerpf(-17.0, 17.0, float(index) / 33.0)
		var sag: float = absf(sin(x * 0.42)) * -0.9
		var bulb := MeshInstance3D.new()
		bulb.mesh = ball
		var material: StandardMaterial3D = Look.glow_material(colors[index % 4], 1.6)
		bulb.material_override = material
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.position = Vector3(x, 4.2 + sag, z)
		parent.add_child(bulb)
		var pulse: Tween = bulb.create_tween().set_loops()
		pulse.tween_property(material, "emission_energy_multiplier", 0.7, 1.4 + 0.3 * float(index % 3)).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(material, "emission_energy_multiplier", 1.9, 1.4).set_trans(Tween.TRANS_SINE)


static func _torch(parent: Node3D, from: Vector3, to: Vector3) -> void:
	var light := SpotLight3D.new()
	light.light_color = Color("fff0c4")
	light.light_energy = 5.0
	light.spot_range = 11.0
	light.spot_angle = 24.0
	light.light_volumetric_fog_energy = 3.0
	light.position = from
	parent.add_child(light)
	light.look_at_from_position(from, to)


static func _glass(parent: Node3D, at: Vector3, radius: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.85, 0.95, 1.0, 0.12)
	glass.roughness = 0.04
	glass.rim_enabled = true
	var node := MeshInstance3D.new()
	node.mesh = ball
	node.material_override = glass
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	parent.add_child(node)


static func _snowfall(parent: Node3D) -> void:
	var flakes: GPUParticles3D = Look.motes(260, Vector3(17.0, 7.0, 11.0), 0.13, Color(0.92, 0.96, 1.0, 0.85))
	var process := flakes.process_material as ParticleProcessMaterial
	process.gravity = Vector3(0.0, -0.05, 0.0)
	process.direction = Vector3.DOWN
	process.spread = 25.0
	process.initial_velocity_min = 0.5
	process.initial_velocity_max = 0.9
	flakes.position = Vector3(0.0, 1.0, -3.0)
	parent.add_child(flakes)


static func _toy_paint(quiet: float, glow: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PROP_SHADER
	material.set_shader_parameter("quiet", quiet)
	material.set_shader_parameter("glow", glow)
	material.set_shader_parameter("haze", Look.haze_color)
	return material


static func cloth(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FABRIC_SHADER
	material.set_shader_parameter("color", color)
	return material


static func _mesh_of(toy: String) -> Mesh:
	var scene: PackedScene = load("res://assets/props/%s.glb" % toy)
	var root: Node = scene.instantiate()
	var found: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = ((found[0] if not found.is_empty() else root) as MeshInstance3D).mesh
	root.free()
	return mesh
