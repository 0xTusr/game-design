class_name CoasterRoom
extends RefCounted
## What a ride of Blaster Coaster looks like: rails, pillars, the station, what you duck under, and the giant bedroom round it.
## Only a picture. Where the rails go and what stands along them is in CoasterRide.

const HALF := Vector2(58.0, 40.0)
const CEILING: float = 40.0
const GROWN: float = 2.0  # walls and floor are drawn this much larger, so their pattern fits the size of the room
const GAUGE: float = 1.25
const PIECES: int = 10  # the rails are cut up, so what is out of sight costs nothing
const RAIL := Color("ff9238")
const SPINE := Color("3b86e0")
const TIE := Color("fff0d2")
const WOOD := Color("c98f5e")


static func build(parent: Node3D, ride: CoasterRide) -> void:
	_rails(parent, ride)
	_pillars(parent, ride)
	_shell(parent)
	_furniture(parent)
	_bunting(parent)
	_station(parent, ride)


# ---- The track ------------------------------------------------------------------------------------------

static func _rails(parent: Node3D, ride: CoasterRide) -> void:
	var paint: StandardMaterial3D = Look.toy_material(Color.WHITE, 0.42)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	var steps: int = ride.line.size()
	for piece: int in PIECES:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var from: int = steps * piece / PIECES
		var to: int = steps * (piece + 1) / PIECES
		for index: int in range(from, to):
			var a: Transform3D = ride.seat(float(index) * CoasterRide.STEP, 0.0)
			var b: Transform3D = ride.seat(float(index + 1) * CoasterRide.STEP, 0.0)
			for side: float in [-1.0, 1.0]:
				_beam(tool, a, b, Vector2(side * GAUGE, 0.0), Vector2(0.13, 0.12), RAIL)
			_beam(tool, a, b, Vector2(0.0, -0.62), Vector2(0.2, 0.2), SPINE)
			if index % 3 == 0:  # a sleeper, and two struts down to the spine
				var c := a.translated_local(Vector3(0.0, 0.0, -0.22))
				_beam(tool, a, c, Vector2(0.0, -0.16), Vector2(GAUGE + 0.22, 0.07), TIE)
				for side: float in [-1.0, 1.0]:
					_strut(tool, a * Vector3(side * GAUGE, -0.12, -0.11), a * Vector3(0.0, -0.6, -0.11), a.basis.z, 0.07, SPINE)
		var node := MeshInstance3D.new()
		node.mesh = tool.commit()
		node.material_override = paint
		parent.add_child(node)


## A square bar from one place of the line to the next, `at` right of and above it.
static func _beam(tool: SurfaceTool, a: Transform3D, b: Transform3D, at: Vector2, half: Vector2, color: Color) -> void:
	var corners: Array[Vector2] = [Vector2(-half.x, half.y), Vector2(half.x, half.y), Vector2(half.x, -half.y), Vector2(-half.x, -half.y)]
	tool.set_color(color)
	for face: int in 4:
		var one: Vector2 = at + corners[face]
		var two: Vector2 = at + corners[(face + 1) % 4]
		var out: Vector2 = [Vector2.UP * -1.0, Vector2.RIGHT, Vector2.UP, Vector2.LEFT][face]
		tool.set_normal(a.basis * Vector3(out.x, out.y, 0.0))
		var near_one: Vector3 = a * Vector3(one.x, one.y, 0.0)
		var near_two: Vector3 = a * Vector3(two.x, two.y, 0.0)
		var far_one: Vector3 = b * Vector3(one.x, one.y, 0.0)
		var far_two: Vector3 = b * Vector3(two.x, two.y, 0.0)
		for corner: Vector3 in [near_one, far_one, near_two, near_two, far_one, far_two]:
			tool.add_vertex(corner)


static func _strut(tool: SurfaceTool, from: Vector3, to: Vector3, along: Vector3, half: float, color: Color) -> void:
	var way: Vector3 = (to - from).normalized()
	var basis := Basis(way.cross(along).normalized(), along.normalized(), way)
	_beam(tool, Transform3D(basis, from), Transform3D(basis, to), Vector2.ZERO, Vector2(half, half), color)


## Striped poles from the floor (or the desk) up to the spine, where there is room for one.
static func _pillars(parent: Node3D, ride: CoasterRide) -> void:
	var spots: Array[Transform3D] = []
	var collars: Array[Transform3D] = []
	var along: float = 4.0
	while along < ride.length:
		var top: Vector3 = ride.spot(along) + Vector3(0.0, -0.75, 0.0)
		var foot: float = _foot_under(ride, along, top)
		if foot >= 0.0:
			var high: float = top.y - foot
			spots.append(Transform3D(Basis.from_scale(Vector3(1.0, high, 1.0)), Vector3(top.x, foot + high / 2.0, top.z)))
			collars.append(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.0)), Vector3(top.x, foot + 0.15, top.z)))
			for level: int in int(high / 5.0):
				collars.append(Transform3D(Basis.from_scale(Vector3(0.62, 1.0, 0.62)), Vector3(top.x, foot + 5.0 * float(level + 1), top.z)))
		along += 9.0 if foot >= 0.0 else 2.0
	var pole := CylinderMesh.new()
	pole.top_radius = 0.30
	pole.bottom_radius = 0.30
	pole.height = 1.0
	pole.radial_segments = 14
	pole.rings = 0
	_many(parent, pole, spots, Look.toy_material(SPINE, 0.5))
	var collar := CylinderMesh.new()
	collar.top_radius = 0.72
	collar.bottom_radius = 0.80
	collar.height = 0.34
	collar.radial_segments = 18
	collar.rings = 0
	_many(parent, collar, collars, Look.toy_material(TIE, 0.6))


## How high the foot of a pillar here would stand. Below zero: it would go through another piece of track, or something else.
static func _foot_under(ride: CoasterRide, along: float, top: Vector3) -> float:
	var foot: float = 0.0
	for solid: AABB in ride.solids:
		if Rect2(solid.position.x, solid.position.z, solid.size.x, solid.size.z).grow(0.6).has_point(Vector2(top.x, top.z)) and solid.position.y < top.y:
			if solid.end.y > top.y - 0.4:
				return -1.0
			foot = maxf(foot, solid.end.y)
	for index: int in ride.line.size():
		var other: Vector3 = ride.line[index]
		if other.y < top.y - 1.0 and other.y > foot - 4.5 and Vector2(other.x - top.x, other.z - top.z).length() < 2.9 and absf(float(index) * CoasterRide.STEP - along) > 6.0:
			return -1.0
	return foot if top.y - foot > 0.8 else -1.0


static func _many(parent: Node3D, mesh: Mesh, places: Array[Transform3D], paint: Material) -> void:
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = mesh
	crowd.instance_count = places.size()
	for index: int in places.size():
		crowd.set_instance_transform(index, places[index])
	var node := MultiMeshInstance3D.new()
	node.multimesh = crowd
	node.material_override = paint
	parent.add_child(node)


# ---- The room ---------------------------------------------------------------------------------------------

static func _shell(parent: Node3D) -> void:
	var hall := Node3D.new()
	hall.scale = Vector3.ONE * GROWN
	parent.add_child(hall)
	var half: Vector2 = HALF / GROWN
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = half * 2.0
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	ground.material_override = Look.floor_material(Color("c08a62"), Color("b07b55"), 3.0, 1)
	hall.add_child(ground)
	var walls: Node3D = RoomKit.four_walls(hall, half, CEILING / GROWN, 1.6, 9.0, Color("7fa6dc"), Color("8bb2e6"), Color("ffe6a8"))
	var pane: StandardMaterial3D = Look.glow_material(Color("fff3cf"), 0.75)
	RoomKit.window_box(walls, Vector3(2.0, 13.4, -half.y + 0.1), Vector3(9.0, 7.0, 0.2), pane)
	RoomKit.window_box(walls, Vector3(-9.0, 12.6, half.y - 0.1), Vector3(8.0, 6.4, 0.2), pane)
	for poster: Array in [["paper_pilots", Vector3(-15.0, 13.4, -half.y + 0.25), 0.0], ["toy_traffic", Vector3(17.0, 14.0, -half.y + 0.25), 0.0],
			["sock_bop", Vector3(half.x - 0.25, 13.0, -9.0), -90.0], ["slick_rink", Vector3(half.x - 0.25, 13.0, 6.0), -90.0],
			["lava_carpet", Vector3(-half.x + 0.25, 13.0, 13.0), 90.0], ["bedroom_dash", Vector3(8.0, 13.0, half.y - 0.25), 180.0], ["big_catch", Vector3(20.0, 13.0, half.y - 0.25), 180.0]]:
		RoomKit.game_poster(walls, poster[0] as String, poster[1] as Vector3, poster[2] as float, 0.92)
	for node: Node in hall.find_children("*", "MeshInstance3D", true, false):
		var paint := (node as MeshInstance3D).material_override as ShaderMaterial
		if paint != null and paint.shader in [Look.FLOOR_SHADER, RoomKit.WALL_SHADER]:
			paint.set_shader_parameter("grown", GROWN)
			paint.set_shader_parameter("grown_at", Vector3.ZERO)


static func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var node: MeshInstance3D = RoomKit.flat_box(parent, size, at, color)
	node.mesh = Look.rounded_box(size, 0.28)
	return node


static func _furniture(parent: Node3D) -> void:
	_bed(parent)
	_desk(parent)
	_bookcase(parent)
	RoomKit.rug(parent, Vector3(-10.0, 0.05, 2.0), 11.0, Color("e8705e"), Color("ffe3b8"))
	# The lava lamp the train winds round, on a little table.
	var table := CylinderMesh.new()
	table.top_radius = 5.4
	table.bottom_radius = 5.4
	table.height = 0.8
	var top := MeshInstance3D.new()
	top.mesh = table
	top.material_override = Look.toy_material(Color("fff4e2"), 0.5)
	top.position = Vector3(37.0, 3.4, -1.0)
	parent.add_child(top)
	for leg: int in 3:
		var angle: float = TAU * float(leg) / 3.0
		_box(parent, Vector3(0.9, 3.2, 0.9), Vector3(37.0 + 4.0 * cos(angle), 1.6, -1.0 + 4.0 * sin(angle)), WOOD)
	var lamp: MeshInstance3D = RoomKit.prop(parent, "lava_lamp", Vector3(37.0, 3.8, -1.0), 0.0, 4.6, 0.0, Vector3.ZERO, 0.55)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light(parent, Vector3(37.0, 12.0, -1.0), Color("ff9a6a"), 9.0, 22.0)
	# Big things in the middle of the floor, far enough from the rails.
	for toy: Array in [["chair", Vector3(-26.0, 0.0, 2.0), 120.0, 4.6], ["guitar", Vector3(-1.0, 0.0, 3.0), 30.0, 3.6], ["basketball", Vector3(10.0, 0.0, 0.0), 0.0, 3.4], ["skateboard_", Vector3(-10.0, 0.0, 6.0), 20.0, 3.0],
			["backpack", Vector3(-14.0, 0.0, -4.5), -30.0, 3.2], ["speaker", Vector3(53.0, 0.0, 10.0), -110.0, 5.0], ["plant", Vector3(53.0, 0.0, 34.0), 0.0, 4.6], ["robot", Vector3(3.0, 0.0, -5.0), 10.0, 3.2],
			["crate", Vector3(-50.0, 0.0, 35.0), 15.0, 3.2], ["pillow", Vector3(17.0, 0.0, 8.0), 40.0, 2.6], ["die", Vector3(0.0, 0.0, 9.6), 25.0, 2.4], ["plant", Vector3(-53.0, 0.0, -35.0), 0.0, 5.0],
			["sneaker", Vector3(22.0, 0.0, 26.0), 60.0, 2.6], ["sneaker", Vector3(-24.0, 0.0, 26.0), 200.0, 2.6]]:
		if not (toy[0] as String).ends_with("_"):
			RoomKit.prop(parent, toy[0] as String, toy[1] as Vector3, toy[2] as float, (toy[3] as float) * 0.8, 0.10)


static func _bed(parent: Node3D) -> void:
	var frame := Color("f3dcb6")
	for x: float in [-41.0, -9.0]:
		for z: float in [-38.8, -18.2]:
			_box(parent, Vector3(1.7, 9.6, 1.7), Vector3(x, 4.8, z), frame)
	_box(parent, Vector3(34.0, 1.6, 23.0), Vector3(-25.0, 10.2, -28.5), frame)
	_box(parent, Vector3(33.0, 3.2, 22.4), Vector3(-25.0, 12.4, -28.5), Color("fbf6ec"))  # mattress
	_box(parent, Vector3(23.0, 3.7, 23.6), Vector3(-19.6, 12.45, -28.5), Color("5a7fe0"))  # blanket
	_box(parent, Vector3(3.2, 3.85, 23.8), Vector3(-30.0, 12.5, -28.5), Color("ffd35a"))
	for x: float in [-24.5, -19.5, -14.5]:
		_box(parent, Vector3(1.1, 3.76, 23.7), Vector3(x, 12.47, -28.5), Color("7d9df0"))
	_box(parent, Vector3(1.4, 13.0, 23.4), Vector3(-42.2, 15.6, -28.5), frame)
	_box(parent, Vector3(1.4, 5.0, 23.4), Vector3(-7.6, 12.6, -28.5), frame)
	for z: float in [-33.5, -23.5]:
		RoomKit.prop(parent, "pillow", Vector3(-37.0, 14.0, z), 90.0, 3.4)
	RoomKit.prop(parent, "cat_sleep", Vector3(-15.0, 14.3, -33.0), 200.0, 3.4)
	# It is dark under there, but somebody left a torch on.
	_light(parent, Vector3(-33.0, 3.2, -31.5), Color("ffcf8a"), 5.0, 17.0)
	_light(parent, Vector3(-15.0, 3.2, -26.0), Color("9db0ff"), 4.0, 16.0)
	for slat: int in 9:
		_box(parent, Vector3(2.0, 0.5, 21.0), Vector3(-39.0 + 3.6 * float(slat), 9.2, -28.5), WOOD.darkened(0.12 * float(slat % 2)))
	RoomKit.prop(parent, "flashlight", Vector3(-38.0, 0.0, -34.0), 130.0, 2.4, 0.0, Vector3.ZERO, 0.2)
	RoomKit.prop(parent, "sneaker", Vector3(-13.0, 0.0, -22.5), 70.0, 2.4)
	RoomKit.prop(parent, "basketball", Vector3(-35.0, 0.0, -36.5), 0.0, 2.2)


static func _desk(parent: Node3D) -> void:
	_box(parent, Vector3(36.0, 1.3, 16.0), Vector3(32.5, 15.55, -32.0), WOOD.lightened(0.12))
	_box(parent, Vector3(10.0, 14.9, 14.5), Vector3(44.5, 7.45, -32.2), Color("f4ead8"))
	for level: int in 3:
		_box(parent, Vector3(8.8, 4.2, 0.5), Vector3(44.5, 2.7 + 4.8 * float(level), -24.8), [Color("ff8f6b"), Color("ffd35a"), Color("6fc7b0")][level] as Color)
		_box(parent, Vector3(2.4, 0.6, 0.6), Vector3(44.5, 3.2 + 4.8 * float(level), -24.4), Color("fbf5ea"))
	for z: float in [-38.8, -25.2]:
		_box(parent, Vector3(1.5, 15.0, 1.5), Vector3(16.0, 7.5, z), WOOD)
	RoomKit.prop(parent, "monitor", Vector3(28.0, 16.2, -37.0), 0.0, 3.4)
	RoomKit.prop(parent, "mug", Vector3(18.0, 16.2, -27.0), 40.0, 2.0)
	RoomKit.prop(parent, "books", Vector3(47.0, 16.2, -37.0), 80.0, 2.0)
	RoomKit.prop(parent, "headphones", Vector3(24.0, 16.2, -26.8), 20.0, 2.0)
	RoomKit.prop(parent, "gamepad", Vector3(35.0, 16.2, -26.6), 170.0, 1.9)
	RoomKit.prop(parent, "soda", Vector3(19.0, 16.2, -37.0), 0.0, 2.2)


static func _bookcase(parent: Node3D) -> void:
	var wood := Color("a9714a")
	_box(parent, Vector3(0.6, 30.0, 28.0), Vector3(-57.6, 15.0, -1.0), wood.darkened(0.25))
	for z: float in [-15.0, 13.0]:
		_box(parent, Vector3(4.4, 30.0, 1.0), Vector3(-55.8, 15.0, z), wood.lightened(0.1))
	for level: int in 6:
		_box(parent, Vector3(4.4, 0.7, 28.0), Vector3(-55.8, 0.35 + 5.93 * float(level), -1.0), wood)
	var toys: PackedStringArray = ["books", "trophy", "books", "rocket", "speaker", "books", "duck", "books", "backpack", "books", "gear", "books", "cap", "books", "die"]
	for level: int in 5:
		if level == 1 or level == 3:
			continue  # the mice run here
		for slot: int in 3:
			RoomKit.prop(parent, toys[(level * 3 + slot) % toys.size()], Vector3(-56.0, 0.7 + 5.93 * float(level), -9.6 + 8.4 * float(slot)), 90.0, 1.9, 0.1)


static func _light(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.light_specular = 0.2
	light.light_volumetric_fog_energy = 0.0
	light.position = at
	parent.add_child(light)


## Planks on two strings from the ceiling, for the targets to stand on. The game lets them down and pulls them up.
static func shelves(parent: Node3D, ride: CoasterRide) -> Array[Node3D]:
	var made: Array[Node3D] = []
	var colors: Array[Color] = [Color("ffd35a"), Color("7fd0b0"), Color("ff9fb8"), Color("9db8ff")]
	var thread: StandardMaterial3D = Look.toy_material(Color("fdf6e6"), 0.9)
	var string_mesh: CylinderMesh = _string_mesh()
	for index: int in ride.shelves.size():
		var shelf: CoasterRide.Shelf = ride.shelves[index]
		var holder := Node3D.new()
		holder.position = shelf.at
		holder.rotation.y = shelf.yaw
		parent.add_child(holder)
		for deck: int in shelf.decks:
			_box(holder, Vector3(shelf.wide, 0.42, 2.0), Vector3(0.0, CoasterRide.DECK * float(deck) - 0.21, 0.0), colors[index % colors.size()])
		for side: float in [-1.0, 1.0]:
			var node := MeshInstance3D.new()
			node.mesh = string_mesh
			node.material_override = thread
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.transform = _string_up(Vector3(side * (shelf.wide / 2.0 - 0.35), 0.0, 0.0), CEILING - shelf.at.y)
			holder.add_child(node)
		made.append(holder)
	return made


## Little flags on a line along the two walls the train passes closest.
static func _bunting(parent: Node3D) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var colors: Array[Color] = [Brand.PINK, Brand.GOLD, Brand.GREEN, Brand.CREAM, Brand.ORANGE]
	var count: int = 0
	for wall: Array in [[Vector3(50.0, 13.0, 39.2), Vector3(-1.0, 0.0, 0.0), 8, Vector3(0.0, 0.0, -1.0)], [Vector3(57.2, 27.0, -32.0), Vector3(0.0, 0.0, 1.0), 5, Vector3(-1.0, 0.0, 0.0)]]:
		var way: Vector3 = wall[1]
		tool.set_normal(wall[3] as Vector3)
		for bow: int in wall[2] as int:
			for flag: int in 6:
				var ends: Array[Vector3] = []
				for edge: int in 2:
					var part: float = (float(flag) + 0.08 + 0.84 * float(edge)) / 6.0
					ends.append((wall[0] as Vector3) + way * (float(bow) + part) * 12.0 + Vector3(0.0, -7.0 * part * (1.0 - part), 0.0))
				tool.set_color(colors[count % colors.size()])
				count += 1
				for corner: Vector3 in [ends[0], ends[1], (ends[0] + ends[1]) / 2.0 + Vector3(0.0, -2.1, 0.0)]:
					tool.add_vertex(corner)
	var paint: StandardMaterial3D = Look.toy_material(Color.WHITE, 0.9)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _string_up(foot: Vector3, high: float) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(1.0, high, 1.0)), foot + Vector3(0.0, high / 2.0, 0.0))


static func _string_mesh() -> CylinderMesh:
	var thread := CylinderMesh.new()
	thread.top_radius = 0.07
	thread.bottom_radius = 0.07
	thread.height = 1.0
	thread.radial_segments = 6
	thread.rings = 0
	return thread


## A platform on both sides and an arch with the name on it.
static func _station(parent: Node3D, ride: CoasterRide) -> void:
	var at: Transform3D = ride.seat(ride.start_along, 0.0)
	var station := Node3D.new()
	station.position = Vector3(at.origin.x, 0.0, at.origin.z)
	station.rotation.y = ride.yaw(ride.start_along)
	parent.add_child(station)
	var high: float = at.origin.y
	for side: float in [-1.0, 1.0]:
		_box(station, Vector3(4.4, high + 0.35, 17.0), Vector3(side * 4.3, (high + 0.35) / 2.0, 3.0), Color("ffe3b8"))
		_box(station, Vector3(4.5, 0.3, 17.1), Vector3(side * 4.3, high + 0.25, 3.0), Color("ff8f6b"))
		_box(station, Vector3(0.8, 9.0, 0.8), Vector3(side * 5.4, high + 4.0, 9.5), Color("3b86e0"))
	_box(station, Vector3(12.4, 2.6, 0.9), Vector3(0.0, high + 9.2, 9.5), Color("3b86e0"))
	var name := Label3D.new()
	name.text = "BLASTER COASTER"
	name.font = load("res://assets/fonts/fredoka_bold.tres")
	name.font_size = 128
	name.pixel_size = 0.0108
	name.outline_size = 30
	name.modulate = Brand.TITLE
	name.outline_modulate = Brand.OUTLINE
	name.position = Vector3(0.0, high + 9.2, 9.0)
	name.rotation.y = PI
	station.add_child(name)
	var bulb := SphereMesh.new()
	bulb.radius = 0.24
	bulb.height = 0.48
	bulb.radial_segments = 10
	bulb.rings = 5
	var bulbs: Array[Transform3D] = []
	for index: int in 11:
		for up: float in [-1.45, 1.45]:
			bulbs.append(Transform3D(Basis.IDENTITY, Vector3(-6.0 + 1.2 * float(index), high + 9.2 + up, 9.1)))
	_many(station, bulb, bulbs, Look.glow_material(Color("ffd98a"), 1.4))


## What you duck under: across the track, on two strings, with a sign over it that everybody can read in time.
static func bar(parent: Node3D, ride: CoasterRide, bridge: CoasterRide.Bridge) -> Node3D:
	var at: Transform3D = ride.seat(bridge.along, 0.0)
	var holder := Node3D.new()
	holder.position = at.origin
	holder.rotation.y = ride.yaw(bridge.along)
	parent.add_child(holder)
	var swing := Node3D.new()
	holder.add_child(swing)
	const HIGH: float = 2.25
	match bridge.kind:
		CoasterRide.Bar.RULER:
			_box(swing, Vector3(7.0, 0.9, 0.3), Vector3(0.0, HIGH, 0.0), Color("ffd35a"))
			for mark: int in 13:
				RoomKit.flat_box(swing, Vector3(0.09, 0.5 if mark % 3 == 0 else 0.28, 0.34), Vector3(-3.0 + 0.5 * float(mark), HIGH + (0.17 if mark % 3 == 0 else 0.28), 0.0), Brand.INK)
		CoasterRide.Bar.PENCIL:
			var pencil: MeshInstance3D = RoomKit.prop(swing, "pencil", Vector3.ZERO, 0.0, 1.0)
			_lay_across(pencil, 7.4, HIGH)
		CoasterRide.Bar.WASHING:
			_box(swing, Vector3(7.0, 0.22, 0.22), Vector3(0.0, HIGH + 0.45, 0.0), Color("fdf6e6"))
			for sock: int in 5:
				var color: Color = [Color("ff8fb0"), Color("62cf7b"), Color("7fa6ff"), Color("ffc93c"), Color("c08cff")][sock]
				var x: float = -2.6 + 1.3 * float(sock)
				_box(swing, Vector3(0.62, 1.05, 0.34), Vector3(x, HIGH - 0.1, 0.0), color)
				_box(swing, Vector3(0.62, 0.42, 0.95), Vector3(x, HIGH - 0.5, 0.3), color)
				_box(swing, Vector3(0.68, 0.24, 0.42), Vector3(x, HIGH + 0.34, 0.0), Color("fff6e6"))
	var strings: Array[Transform3D] = []
	var high: float = minf(bridge.string_length, CEILING - at.origin.y - HIGH)
	for side: float in [-1.0, 1.0]:
		strings.append(_string_up(Vector3(side * 3.2, HIGH + 0.3, 0.0), high))
	_many(swing, _string_mesh(), strings, Look.toy_material(Color("fdf6e6"), 0.9))
	# The sign: a yellow diamond with an arrow that says down.
	var plate := Node3D.new()
	plate.position.y = HIGH + 2.05
	holder.add_child(plate)
	_box(plate, Vector3(1.5, 1.5, 0.2), Vector3.ZERO, Color("ffc531")).rotation.z = PI / 4.0
	var word := Label3D.new()
	word.text = "▼"
	word.font = load("res://assets/fonts/fredoka_bold.tres")
	word.font_size = 160
	word.pixel_size = 0.0085
	word.modulate = Brand.INK
	word.outline_size = 0
	word.position = Vector3(0.0, 0.0, 0.14)
	plate.add_child(word)
	holder.set_meta("plate", plate)
	holder.set_meta("swing", swing)
	return holder


## A model lies across the track, as long as we want it.
static func _lay_across(node: MeshInstance3D, long: float, high: float) -> void:
	var box: AABB = node.mesh.get_aabb()
	var axis: int = box.size.max_axis_index()
	var size: float = long / box.size[axis]
	var turn := Basis.IDENTITY
	if axis == Vector3.AXIS_Y:
		turn = Basis(Vector3.BACK, PI / 2.0)
	elif axis == Vector3.AXIS_Z:
		turn = Basis(Vector3.UP, PI / 2.0)
	node.basis = turn.scaled(Vector3.ONE * size)
	node.position = Vector3(0.0, high, 0.0) - node.basis * box.get_center()
