class_name TideKit
extends RefCounted
## What High Tide is made of: toy boats, buoys, ropes of floats, rings, ramps and the water itself, all built in code.
## Everything afloat has y = 0 where the water stands.

const WATER: Shader = preload("res://shaders/tide_water.gdshader")
const WAKE: Shader = preload("res://shaders/tide_wake.gdshader")
const FLOATS: Shader = preload("res://shaders/tide_float.gdshader")
const WAKE_ROWS: int = 22

const CREAM := Color("fff4df")
const RED := Color("ea4f45")
const GOLD := Color("ffc531")
const DARK := Color("3a3350")
const STEEL := Color("c3ccd8")
const GLASS := Color("9fe4f5")
const WOOD := Color("c98f5e")

## The four boats. All as fast as each other.
enum Craft { JET_SKI, TUB, PADDLE_DUCK, SPEED_BOAT }
## Where the alien sits in each: up, back.
const SEATS: Array[Vector2] = [Vector2(0.62, 0.30), Vector2(0.34, 0.12), Vector2(0.70, 0.42), Vector2(0.42, 0.30)]


static func paint(roughness: float = 0.35) -> StandardMaterial3D:
	var material: StandardMaterial3D = Look.toy_material(Color.WHITE, roughness)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	return material


static func show_mesh(parent: Node3D, mesh: Mesh, material: Material, shadow: bool = true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func at(x: float, y: float, z: float, turn: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(turn * (PI / 180.0)), Vector3(x, y, z))


# ---- Boats --------------------------------------------------------------------------------

## A hull from back to front. Every rib: z, keel height, half width at the chine, chine height, half width on top, height on top.
static func _hull(pen: MeshPen, ribs: Array[PackedFloat32Array], below: Color, side: Color, deck: Color) -> void:
	for index: int in ribs.size() - 1:
		var a: PackedFloat32Array = ribs[index]
		var b: PackedFloat32Array = ribs[index + 1]
		for way: float in [-1.0, 1.0]:
			var keel: Array[Vector3] = [Vector3(0.0, a[1], a[0]), Vector3(0.0, b[1], b[0])]
			var chine: Array[Vector3] = [Vector3(a[2] * way, a[3], a[0]), Vector3(b[2] * way, b[3], b[0])]
			var top: Array[Vector3] = [Vector3(a[4] * way, a[5], a[0]), Vector3(b[4] * way, b[5], b[0])]
			var inner: Array[Vector3] = [Vector3(maxf(a[4] - 0.10, 0.0) * way, a[5] + 0.05, a[0]), Vector3(maxf(b[4] - 0.10, 0.0) * way, b[5] + 0.05, b[0])]
			var middle: Array[Vector3] = [Vector3(0.0, a[5] + 0.07, a[0]), Vector3(0.0, b[5] + 0.07, b[0])]
			pen.quad(keel[0], keel[1], chine[1], chine[0], Vector3(way, -1.5, 0.0), below)
			pen.quad(chine[0], chine[1], top[1], top[0], Vector3(way, 0.2, 0.0), side)
			pen.quad(top[0], top[1], inner[1], inner[0], Vector3(way * 0.5, 1.0, 0.0), CREAM)
			pen.quad(inner[0], inner[1], middle[1], middle[0], Vector3.UP, deck)
	var back: PackedFloat32Array = ribs[0]
	var high: float = back[5]
	pen.quad(Vector3(-back[2], back[3], back[0]), Vector3(back[2], back[3], back[0]), Vector3(back[4], high, back[0]), Vector3(-back[4], high, back[0]), Vector3.BACK, side)
	pen._paint(below, false)
	pen.tri(Vector3(-back[2], back[3], back[0]), Vector3(back[2], back[3], back[0]), Vector3(0.0, back[1], back[0]), Vector3.BACK)


## One boat in the colour of its player, nose to -z. The paddle wheels are a node "Wheels" of their own.
static func boat(craft: Craft, color: Color) -> Node3D:
	var holder := Node3D.new()
	var pen := MeshPen.new()
	var deep: Color = Brand.shade(color, 0.28)
	var pale: Color = color.lightened(0.35)
	match craft:
		Craft.JET_SKI:
			_hull(pen, [PackedFloat32Array([1.35, -0.16, 0.52, -0.04, 0.60, 0.28]), PackedFloat32Array([0.55, -0.22, 0.62, -0.06, 0.72, 0.30]),
					PackedFloat32Array([-0.40, -0.22, 0.60, -0.02, 0.70, 0.36]), PackedFloat32Array([-1.15, -0.10, 0.40, 0.12, 0.48, 0.48]),
					PackedFloat32Array([-1.72, 0.26, 0.05, 0.36, 0.08, 0.56])], CREAM, color, deep)
			# The long seat, the nose that climbs up to the handlebar, a stripe over it.
			pen.box(at(0.0, 0.50, 0.55), Vector3(0.46, 0.34, 1.35), DARK, 0.12)
			pen.box(at(0.0, 0.62, 1.05, Vector3(-12.0, 0.0, 0.0)), Vector3(0.50, 0.18, 0.36), deep, 0.07)
			pen.box(at(0.0, 0.55, -0.62, Vector3(18.0, 0.0, 0.0)), Vector3(0.66, 0.40, 1.15), color, 0.14)
			pen.box(at(0.0, 0.73, -0.72, Vector3(18.0, 0.0, 0.0)), Vector3(0.20, 0.10, 1.0), CREAM, 0.03)
			pen.pole(Vector3(0.0, 0.66, -0.30), Vector3(0.0, 1.02, -0.10), 0.07, DARK)
			pen.pole(Vector3(-0.46, 1.04, -0.04), Vector3(0.46, 1.04, -0.04), 0.045, DARK)
			for side: float in [-1.0, 1.0]:
				pen.pole(Vector3(side * 0.30, 1.04, -0.04), Vector3(side * 0.50, 1.04, -0.04), 0.075, RED if color.h > 0.06 and color.h < 0.94 else GOLD)
				pen.box(at(side * 0.74, 0.16, 0.45), Vector3(0.12, 0.16, 1.3), pale, 0.05)
			pen.can(at(0.0, 0.02, 1.36, Vector3(90.0, 0.0, 0.0)), 0.17, 0.13, 0.16, DARK, 10)
		Craft.TUB:
			# A bath tub that went out to sea, with a motor.
			var rings: Array[PackedVector3Array] = []
			for row: Array in [[0.46, -0.20], [0.66, -0.12], [0.80, 0.30], [0.86, 0.62], [0.98, 0.66], [0.98, 0.76], [0.84, 0.78], [0.76, 0.66], [0.66, 0.20], [0.10, 0.16]]:
				rings.append(MeshPen.circle(Transform3D.IDENTITY, row[0] as float, row[1] as float, 20, 1.62))
			pen.skin(rings.slice(0, 4), [color, color, color], true)
			pen.skin(rings.slice(3, 7), [CREAM], true)
			pen.skin(rings.slice(6, 10), [CREAM, CREAM, Color("8fdcf0")], true, true, true)
			pen.lid(rings[9], Vector3.UP, Color("8fdcf0"))
			pen.lid(rings[0], Vector3.DOWN, deep)
			for side: float in [-1.0, 1.0]:
				pen.box(at(side * 0.84, 0.36, 0.0), Vector3(0.10, 0.16, 1.7), pale, 0.04)
			# The tap at the front, foam in the corners.
			pen.pole(Vector3(0.0, 0.72, -1.46), Vector3(0.0, 1.16, -1.46), 0.09, STEEL)
			pen.pole(Vector3(0.0, 1.12, -1.50), Vector3(0.0, 1.10, -1.08), 0.08, STEEL)
			pen.can(at(0.0, 0.94, -1.08), 0.09, 0.09, 0.16, STEEL, 8)
			for side: float in [-1.0, 1.0]:
				pen.pole(Vector3(side * 0.24, 0.80, -1.44), Vector3(side * 0.24, 0.98, -1.44), 0.06, STEEL)
				pen.box(at(side * 0.24, 1.02, -1.44), Vector3(0.24, 0.07, 0.09), RED if side > 0.0 else Color("4aa3e8"), 0.03)
			for ball: Vector4 in [Vector4(0.40, 0.52, -0.92, 0.26), Vector4(0.08, 0.50, -1.02, 0.20), Vector4(-0.38, 0.50, -0.88, 0.24), Vector4(0.52, 0.52, 0.72, 0.22), Vector4(-0.52, 0.50, 0.66, 0.24)]:
				pen.egg(at(ball.x, ball.y, ball.z), Vector3.ONE * ball.w, Color.WHITE, 8, 5)
			pen.box(at(0.0, 0.72, 1.66), Vector3(0.46, 0.54, 0.40), deep, 0.12)
			pen.box(at(0.0, 0.92, 1.66), Vector3(0.48, 0.12, 0.42), CREAM, 0.05)
			pen.box(at(0.0, 0.20, 1.72), Vector3(0.14, 0.62, 0.20), DARK, 0.04)
		Craft.PADDLE_DUCK:
			var body: Array[PackedVector3Array] = []
			# From the tail to the breast: z, half width, lowest, highest.
			for rib: Vector4 in [Vector4(1.62, 0.02, 0.84, 0.88), Vector4(1.38, 0.24, 0.40, 0.84), Vector4(0.95, 0.58, -0.04, 0.60), Vector4(0.35, 0.78, -0.20, 0.52), Vector4(-0.35, 0.80, -0.20, 0.56),
					Vector4(-0.95, 0.62, -0.10, 0.70), Vector4(-1.32, 0.32, 0.14, 0.66), Vector4(-1.46, 0.04, 0.36, 0.44)]:
				var ring := PackedVector3Array()
				for step: int in 14:
					var angle: float = TAU * float(step) / 14.0
					ring.append(Vector3(cos(angle) * rib.y, lerpf(rib.z, rib.w, 0.5 + 0.5 * sin(angle)), rib.x))
				body.append(ring)
			pen.skin(body, [color])
			pen.egg(at(0.0, 1.24, -1.02), Vector3(0.50, 0.50, 0.50), color, 14, 8)
			pen.can(at(0.0, 0.55, -0.98), 0.46, 0.36, 0.42, CREAM, 14)
			pen.egg(at(0.0, 1.14, -1.52), Vector3(0.26, 0.09, 0.28), Color("ff9736"), 10, 5)
			pen.egg(at(0.0, 1.64, -0.90, Vector3(-25.0, 0.0, 0.0)), Vector3(0.07, 0.20, 0.09), color, 8, 5)
			for side: float in [-1.0, 1.0]:
				pen.egg(at(side * 0.24, 1.36, -1.42), Vector3(0.09, 0.12, 0.06), DARK, 8, 5)
				pen.egg(at(side * 0.22, 1.41, -1.475), Vector3(0.03, 0.035, 0.02), Color.WHITE, 6, 4)
				pen.box(at(side * 0.92, 0.80, 0.15), Vector3(0.34, 0.07, 1.10), pale, 0.03)
			pen.box(at(0.0, 0.60, 0.82, Vector3(-14.0, 0.0, 0.0)), Vector3(0.80, 0.62, 0.14), CREAM, 0.05)
			var wheels := Node3D.new()
			wheels.name = "Wheels"
			wheels.position = Vector3(0.0, 0.26, 0.15)
			var paddles := MeshPen.new()
			for side: float in [-1.0, 1.0]:
				paddles.can(at(side * 0.92 - 0.13, 0.0, 0.0, Vector3(0.0, 0.0, -90.0)), 0.13, 0.13, 0.26, DARK, 8)
				for blade: int in 6:
					var turn := Transform3D(Basis(Vector3.RIGHT, TAU * float(blade) / 6.0), Vector3(side * 0.92, 0.0, 0.0))
					paddles.box(turn * at(0.0, 0.28, 0.0), Vector3(0.26, 0.34, 0.06), GOLD if blade % 2 == 0 else RED, 0.02)
			show_mesh(wheels, paddles.done(), paint())
			holder.add_child(wheels)
		Craft.SPEED_BOAT:
			_hull(pen, [PackedFloat32Array([1.50, -0.18, 0.62, -0.06, 0.74, 0.38]), PackedFloat32Array([0.60, -0.24, 0.68, -0.06, 0.82, 0.40]),
					PackedFloat32Array([-0.40, -0.22, 0.62, 0.0, 0.76, 0.46]), PackedFloat32Array([-1.20, -0.06, 0.38, 0.16, 0.50, 0.54]),
					PackedFloat32Array([-1.95, 0.34, 0.03, 0.46, 0.05, 0.62])], CREAM, color, Color("e9b877"))
			for side: float in [-1.0, 1.0]:
				pen.box(at(side * 0.80, 0.24, 0.40), Vector3(0.07, 0.11, 2.0), CREAM, 0.03)
				pen.box(at(side * 0.42, 0.53, -0.78, Vector3(0.0, side * 14.0, 0.0)), Vector3(0.10, 0.05, 1.3), color, 0.02)
				# The windscreen, in two halves.
				pen.box(at(side * 0.31, 0.74, -0.42, Vector3(-32.0, side * -20.0, 0.0)), Vector3(0.66, 0.44, 0.05), GLASS, 0.02)
			pen.box(at(0.0, 0.62, 0.86, Vector3(-10.0, 0.0, 0.0)), Vector3(1.0, 0.46, 0.18), DARK, 0.07)
			pen.box(at(0.0, 0.62, 1.42), Vector3(0.60, 0.52, 0.46), DARK, 0.12)
			pen.box(at(0.0, 0.84, 1.42), Vector3(0.62, 0.12, 0.48), color, 0.05)
			pen.box(at(0.0, 1.02, 1.60), Vector3(1.50, 0.07, 0.34), color, 0.03)
			for side: float in [-1.0, 1.0]:
				pen.box(at(side * 0.62, 0.72, 1.56), Vector3(0.07, 0.60, 0.26), CREAM, 0.03)
	var hull: MeshInstance3D = show_mesh(holder, pen.done(), paint())
	hull.name = "Hull"
	return holder


# ---- Things afloat ------------------------------------------------------------------------

static func afloat(calm: float = 1.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FLOATS
	material.set_shader_parameter("calm", calm)
	return material


## Copies of one floating thing, a stretch of the course at a time, so what is behind the camera costs nothing.
## Each of `places`: [where, colour].
static func crowd(parent: Node3D, mesh: Mesh, material: Material, places: Array[Array], shadow: bool = false) -> void:
	const TOGETHER: int = 90
	for from: int in range(0, places.size(), TOGETHER):
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = mesh
		many.instance_count = mini(TOGETHER, places.size() - from)
		for index: int in many.instance_count:
			many.set_instance_transform(index, places[from + index][0] as Transform3D)
			many.set_instance_color(index, (places[from + index][1] as Color).srgb_to_linear())
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = material
		node.extra_cull_margin = 1.5
		if not shadow:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)


## One bead of the ropes along the course; it lies along x.
static func bead() -> ArrayMesh:
	var pen := MeshPen.new(true)
	var rings: Array[PackedVector3Array] = []
	for rib: Vector2 in [Vector2(-0.36, 0.13), Vector2(-0.26, 0.25), Vector2(0.26, 0.25), Vector2(0.36, 0.13)]:
		var ring := PackedVector3Array()
		for step: int in 8:
			var angle: float = TAU * float(step) / 8.0
			ring.append(Vector3(rib.x, 0.09 + cos(angle) * rib.y, sin(angle) * rib.y))
		rings.append(ring)
	pen.skin(rings, [Color.WHITE])
	pen.lid(rings[0], Vector3.LEFT, Color.WHITE)
	pen.lid(rings[3], Vector3.RIGHT, Color.WHITE)
	return pen.done()


## A buoy as tall as an alien: a fat ring, a striped cone, a ball on top.
static func buoy() -> ArrayMesh:
	var pen := MeshPen.new(true)
	pen.tyre(at(0.0, 0.08, 0.0, Vector3(90.0, 0.0, 0.0)), 0.62, 0.24, [CREAM, RED], 16, 8)
	var high: float = 0.2
	var wide: float = 0.58
	for band: int in 4:
		pen.can(at(0.0, high, 0.0), wide, wide - 0.11, 0.42, RED if band % 2 == 0 else CREAM, 12)
		high += 0.42
		wide -= 0.11
	pen.egg(at(0.0, high + 0.16, 0.0), Vector3.ONE * 0.24, GOLD, 10, 6)
	return pen.done()


static func sponge() -> ArrayMesh:
	var pen := MeshPen.new(true)
	pen.box(at(0.0, 0.32, 0.0), Vector3(3.2, 0.80, 2.0), Color("ffd24d"), 0.16)
	pen.box(at(0.0, 0.84, 0.0), Vector3(3.2, 0.30, 2.0), Color("63c07c"), 0.10)
	for hole: Vector4 in [Vector4(-1.0, 0.45, 1.0, 0.16), Vector4(-0.3, 0.20, 1.0, 0.11), Vector4(0.5, 0.50, 1.0, 0.13), Vector4(1.1, 0.24, 1.0, 0.17),
			Vector4(-0.7, 0.24, -1.0, 0.15), Vector4(0.2, 0.46, -1.0, 0.13), Vector4(1.0, 0.40, -1.0, 0.16)]:
		pen.can(at(hole.x, hole.y, hole.z - 0.01, Vector3(90.0, 0.0, 0.0)), hole.w, hole.w, 0.03, Color("d99c1f"), 8, false)
	return pen.done()


static func soap() -> ArrayMesh:
	var pen := MeshPen.new(true)
	pen.box(at(0.0, 0.30, 0.0), Vector3(2.8, 0.86, 1.8), Color("ff9ec4"), 0.24)
	pen.box(at(0.0, 0.74, 0.0), Vector3(1.9, 0.06, 1.0), Color("ffc4db"), 0.02)
	for ball: Vector4 in [Vector4(1.2, 0.62, 0.6, 0.34), Vector4(0.9, 0.78, 0.3, 0.24), Vector4(-1.2, 0.5, -0.7, 0.36), Vector4(-1.5, 0.2, -0.2, 0.30), Vector4(1.4, 0.2, -0.3, 0.30)]:
		pen.egg(at(ball.x, ball.y, ball.z), Vector3.ONE * ball.w, Color.WHITE, 9, 5)
	return pen.done()


## A board with arrows for the outside of a bend, on two floats. The arrows are on the side of +z and point along x, `way` 1 or -1.
static func arrow_board(way: float) -> ArrayMesh:
	var pen := MeshPen.new(true)
	pen.box(at(0.0, 1.15, 0.0), Vector3(3.0, 1.15, 0.18), Color("ff8a3c"), 0.07)
	for arrow: float in [-0.85, 0.05, 0.95]:
		for half: float in [-1.0, 1.0]:
			pen.box(at(arrow * way, 1.15 + half * 0.19, 0.10, Vector3(0.0, 0.0, half * way * -45.0)), Vector3(0.58, 0.19, 0.06), CREAM, 0.02)
	for side: float in [-1.0, 1.0]:
		pen.can(at(side * 1.0, 0.0, 0.0), 0.10, 0.10, 0.7, STEEL, 8)
		pen.egg(at(side * 1.0, 0.05, 0.0), Vector3(0.42, 0.26, 0.42), CREAM, 10, 5)
	return pen.done()


## A blown-up swimming ring standing in the water: this is what you ride through.
static func ring(size: float, colors: Array[Color]) -> ArrayMesh:
	var pen := MeshPen.new()
	pen.tyre(Transform3D.IDENTITY, size + 0.16, 0.24, colors, 40, 10)
	return pen.done()


# ---- Water --------------------------------------------------------------------------------

static func water(calm: float, mapped: Texture2D = null, size: Vector2 = Vector2.ONE, flow: float = 0.0, fall: float = 0.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WATER
	material.set_shader_parameter("calm", calm)
	material.set_shader_parameter("flow", flow)
	material.set_shader_parameter("fall", fall)
	material.set_shader_parameter("detail", 1.0)
	if mapped != null:
		material.set_shader_parameter("mapped", true)
		material.set_shader_parameter("shore", mapped)
		material.set_shader_parameter("shore_size", size)
	return material


## A strip of water along a line. `rows`: [along, height, how wide to each side, metres of UV].
static func strip(line: TideCourse.Line, rows: Array[Vector4]) -> ArrayMesh:
	const ACROSS: Array[Vector2] = [Vector2(-1.0, 0.92), Vector2(-0.72, 0.35), Vector2(-0.35, 0.0), Vector2(0.0, 0.0), Vector2(0.35, 0.0), Vector2(0.72, 0.35), Vector2(1.0, 0.92)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: Vector4 in rows:
		for column: Vector2 in ACROSS:
			var flat: Vector2 = line.point_at(row.x, column.x * row.z)
			tool.set_color(Color(column.y, 0.75, line.calm_at(row.x)))
			tool.set_uv(Vector2(row.w, column.x * row.z))
			tool.add_vertex(Vector3(flat.x, row.y, flat.y))
	for index: int in rows.size() - 1:
		for column: int in ACROSS.size() - 1:
			var a: int = index * ACROSS.size() + column
			for corner: int in [a, a + ACROSS.size(), a + 1, a + 1, a + ACROSS.size(), a + ACROSS.size() + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()


## The strip behind a boat that the shader lays down where the boat was.
static func wake_mesh() -> ArrayMesh:
	const ACROSS: int = 6
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in WAKE_ROWS:
		for column: int in ACROSS + 1:
			tool.set_uv(Vector2(-1.0 + 2.0 * float(column) / float(ACROSS), float(row) / float(WAKE_ROWS - 1)))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(float(column), 0.0, float(row)))
	for row: int in WAKE_ROWS - 1:
		for column: int in ACROSS:
			var a: int = row * (ACROSS + 1) + column
			for corner: int in [a, a + 1, a + ACROSS + 1, a + 1, a + ACROSS + 2, a + ACROSS + 1]:
				tool.add_index(corner)
	return tool.commit()


## How near the next thing is (red), how shallow the water looks (green) and how much of the waves gets there (blue), painted once for a whole room: `size` metres, round the
## middle of the world. Each of `things`: x, z, how round it is, and how strong its foam is.
static func shore_map(course: TideCourse, size: Vector2, things: Array[Vector4], tub: Callable) -> ImageTexture:
	const CELL: float = 0.6
	const REACH: float = 2.8
	var wide: int = ceili(size.x / CELL)
	var deep: int = ceili(size.y / CELL)
	var step := Vector2(size.x / float(wide), size.y / float(deep))
	var off := PackedFloat32Array()  # metres outside of the course (below 0: on it)
	off.resize(wide * deep)
	off.fill(99.0)
	var still := PackedFloat32Array()
	still.resize(wide * deep)
	still.fill(1.0)
	var lines: Array[TideCourse.Line] = [course.main]
	for line: TideCourse.Line in lines:
		for along: int in range(0, int(line.length), 2):
			var spot: Vector2 = line.point_at(float(along)) + size / 2.0
			var half: float = line.half_at(float(along))
			var calm: float = line.calm_at(float(along))
			var far: float = half + REACH + 0.5
			for y: int in range(maxi(floori((spot.y - far) / step.y), 0), mini(ceili((spot.y + far) / step.y), deep)):
				for x: int in range(maxi(floori((spot.x - far) / step.x), 0), mini(ceili((spot.x + far) / step.x), wide)):
					var away: float = Vector2((float(x) + 0.5) * step.x, (float(y) + 0.5) * step.y).distance_to(spot) - half
					if away < off[y * wide + x]:
						off[y * wide + x] = away
						still[y * wide + x] = lerpf(calm, 1.0, clampf(away / REACH, 0.0, 1.0))
	var bytes := PackedByteArray()
	bytes.resize(wide * deep * 3)
	for y: int in deep:
		for x: int in wide:
			var here: float = off[y * wide + x]
			var wall: float = minf(minf(float(x), float(wide - 1 - x)) * step.x, minf(float(y), float(deep - 1 - y)) * step.y)
			var near: float = maxf(0.80 - absf(here - 0.35) / 2.2, 1.0 - wall / REACH)
			var tub_near: float = tub.call(Vector2((float(x) + 0.5) * step.x, (float(y) + 0.5) * step.y) - size / 2.0)
			bytes[(y * wide + x) * 3] = clampi(roundi(maxf(near, tub_near) * 255.0), 0, 255)
			bytes[(y * wide + x) * 3 + 1] = clampi(roundi(smoothstep(1.4, -3.2, here) * 255.0), 0, 255)
			bytes[(y * wide + x) * 3 + 2] = clampi(roundi(still[y * wide + x] * 255.0), 0, 255)
	for thing: Vector4 in things:
		var spot: Vector2 = Vector2(thing.x, thing.y) + size / 2.0
		var far: float = thing.z + REACH
		for y: int in range(maxi(floori((spot.y - far) / step.y), 0), mini(ceili((spot.y + far) / step.y), deep)):
			for x: int in range(maxi(floori((spot.x - far) / step.x), 0), mini(ceili((spot.x + far) / step.x), wide)):
				var away: float = Vector2((float(x) + 0.5) * step.x, (float(y) + 0.5) * step.y).distance_to(spot) - thing.z
				var cell: int = (y * wide + x) * 3
				bytes[cell] = maxi(bytes[cell], clampi(roundi((1.0 - away / REACH) * thing.w * 255.0), 0, 255))
	return ImageTexture.create_from_image(Image.create_from_data(wide, deep, false, Image.FORMAT_RGB8, bytes))
