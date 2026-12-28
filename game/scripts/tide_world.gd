class_name TideWorld
extends Node3D
## The flooded bedroom of High Tide: the water, the bath tub with its waterfall, the canal, the desk, ramps, ropes of floats and
## everything that swims about. It is built from the course (TideCourse), so nothing stands where the boats go.

const WALL: float = 36.0
const TUB_LEVEL: float = 4.2
const TUB_RIM: float = 5.5
const CURRENT_LOOK: float = 5.5  # how fast the picture of the canal runs
const GOLDEN := Color("ffd23f")
const BLOCKS: Array[Color] = [Color("f2685c"), Color("5aa7ee"), Color("ffc447"), Color("63c884"), Color("a57be8"), Color("ff9a4d")]

var course: TideCourse
var half: Vector2
var tub_at: Vector2
var tub_half: Vector2
var perfect: float = 4.0
## Every material that follows the clock of the waves.
var waters: Array[ShaderMaterial] = []
var hoops: Array[Node3D] = []
var cut_hoops: Array[Node3D] = []
var things: Array[Dictionary] = []
var _drifting: Array[Node3D] = []
var _bobbing: PackedInt32Array = PackedInt32Array()  # which of them move; in the browser not every ornament does
var _half: int = 0  # browser: half of them each frame
var _homes: Array[Vector3] = []
var _tub_gaps: Array[Vector3] = []  # x, z, half as wide as the gap


func _init(on: TideCourse, room: Vector2, tub: Vector2, tub_size: Vector2, perfect_metres: float) -> void:
	course = on
	half = room
	tub_at = tub
	tub_half = tub_size
	perfect = perfect_metres
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for thing: Array in course.plan["things"] as Array:
		var along: float = thing[1]
		things.append({"toy": thing[0], "along": along, "side": thing[2], "at": course.main.point_at(along, thing[2] as float), "size": thing[3], "round": thing[4],
				"yaw": thing[5], "top": {"buoy": 2.3, "duck": 3.4}.get(thing[0], 1.3) as float})


func build() -> void:
	_room()
	_tub()
	_canal()
	_desk()
	_shelf()
	_ramps()
	_ropes()
	_toys_in_the_way()
	_rings()
	_start()
	_furniture()
	_sea()


func _place(at: Vector2, high: float, way: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3(way.x, 0.0, way.y), Vector3.UP, Vector3(-way.y, 0.0, way.x)), Vector3(at.x, high, at.y))


## On the course: x of the result points along it, z to its right.
func _on_line(line: TideCourse.Line, along: float, side: float, high: float) -> Transform3D:
	return _place(line.point_at(along, side), high, line.way_at(along))


# ---- Water ------------------------------------------------------------------------------------

func _sea() -> void:
	var stands: Array[Vector4] = []
	for thing: Dictionary in things:
		if course.main.level_at(thing["along"] as float) < 0.5:
			var at: Vector2 = thing["at"]
			stands.append(Vector4(at.x, at.y, (thing["round"] as float) * 0.7, 0.95))
	for leg: Vector2 in _legs():
		stands.append(Vector4(leg.x, leg.y, 1.4, 1.0))
	for index: int in _drifting.size():
		stands.append(Vector4(_homes[index].x, _homes[index].z, _drifting[index].get_meta("wide", 1.0) as float, 0.9))
	for along: int in range(154, 200, 2):
		for side: float in [-1.0, 1.0]:
			var out: Vector2 = course.main.point_at(float(along), side * (course.main.half_at(float(along)) + 1.6))
			stands.append(Vector4(out.x, out.y, 1.6, 1.0))
	var cut: TideCourse.Line = course.cuts[0]
	for along: int in range(int(cut.shelf.x), int(cut.shelf.y), 2):
		for side: float in [-1.0, 1.0]:
			var out: Vector2 = cut.point_at(float(along), side * (cut.shelf.w - 0.6))
			stands.append(Vector4(out.x, out.y, 1.2, 1.0))
	var map: ImageTexture = TideKit.shore_map(course, half * 2.0, stands, func(at: Vector2) -> float: return 1.0 - (_to_tub(at) - 0.7) / 2.8)
	var sheet := PlaneMesh.new()
	sheet.size = half * 2.0
	var cell: float = 1.7 if Look.simple else 1.15
	sheet.subdivide_width = int(half.x * 2.0 / cell)
	sheet.subdivide_depth = int(half.y * 2.0 / cell)
	var paint: ShaderMaterial = TideKit.water(1.0, map, half * 2.0)
	_wet(sheet, paint)


## A piece of water, driven by the clock of the waves.
func _wet(mesh: Mesh, paint: ShaderMaterial) -> MeshInstance3D:
	if Look.simple:
		paint.set_shader_parameter("detail", 0.6)
	waters.append(paint)
	var node: MeshInstance3D = TideKit.show_mesh(self, mesh, paint, false)
	node.extra_cull_margin = 2.0
	return node


## Metres outside the wall of the tub; below 0 inside.
func _to_tub(at: Vector2) -> float:
	var off: Vector2 = (at - tub_at).abs() - tub_half + Vector2.ONE * 5.0
	return Vector2(maxf(off.x, 0.0), maxf(off.y, 0.0)).length() + minf(maxf(off.x, off.y), 0.0) - 5.0


# ---- The bath tub --------------------------------------------------------------------------------

## The wall of the tub, seen from above: where it is and which way is out.
func _tub_line() -> Array[Vector4]:
	var line: Array[Vector4] = []
	# Front right, front left, back left, back right: how round each corner is.
	var corners: Array[Array] = [[Vector2(1.0, 1.0), 8.0, 0.0], [Vector2(-1.0, 1.0), 3.6, 90.0], [Vector2(-1.0, -1.0), 9.0, 180.0], [Vector2(1.0, -1.0), 5.0, 270.0]]
	for index: int in 4:
		var corner: Array = corners[index]
		var round_it: float = corner[1]
		var middle: Vector2 = tub_at + (tub_half - Vector2.ONE * round_it) * (corner[0] as Vector2)
		var steps: int = ceili(round_it * 1.1)
		for step: int in steps + 1:
			var out := Vector2.from_angle(deg_to_rad((corner[2] as float) + 90.0 * float(step) / float(steps)))
			var spot: Vector2 = middle + out * round_it
			line.append(Vector4(spot.x, spot.y, out.x, out.y))
		var next: Array = corners[(index + 1) % 4]
		var from := Vector2(line[-1].x, line[-1].y)
		var to: Vector2 = tub_at + (tub_half - Vector2.ONE * (next[1] as float)) * (next[0] as Vector2) + Vector2(line[-1].z, line[-1].w) * (next[1] as float)
		var many: int = ceili(from.distance_to(to) / 0.8)
		for step: int in range(1, many):
			var spot: Vector2 = from.lerp(to, float(step) / float(many))
			line.append(Vector4(spot.x, spot.y, line[-1].z, line[-1].w))
	return line


## The rim, lower where the canal comes in and where the waterfall goes out.
func _rim_at(spot: Vector2) -> float:
	var high: float = TUB_RIM
	for gap: Vector3 in _tub_gaps:
		high = minf(high, lerpf(TUB_LEVEL - 0.55, TUB_RIM, smoothstep(gap.z - 0.1, gap.z + 1.3, spot.distance_to(Vector2(gap.x, gap.y)))))
	return high


func _tub() -> void:
	var canal: Vector2 = course.main.point_at(196.0)
	var fall: Vector2 = course.main.point_at(238.3)
	_tub_gaps = [Vector3(tub_at.x + tub_half.x, canal.y, 5.0), Vector3(fall.x, tub_at.y + tub_half.y, 5.3)]
	var line: Array[Vector4] = _tub_line()
	var pen := MeshPen.new()
	# From inside, over the rim, down the outside: metres out, metres from the rim (or from the floor: below -5), which way it looks.
	var shape: Array[Array] = [[0.0, -2.6], [0.12, -0.35], [0.42, 0.0], [1.25, 0.06], [1.72, -0.22], [1.66, -0.62], [1.1, -0.86], [0.95, -1.35], [0.5, -99.0]]
	var looks: Array[Vector2] = [Vector2(-1.0, 0.1), Vector2(-0.7, 0.7), Vector2(0.0, 1.0), Vector2(0.6, 0.8), Vector2(1.0, -0.2), Vector2(0.4, -1.0), Vector2(1.0, 0.0), Vector2(1.0, 0.0)]
	var white := Color("fffaf0")
	for strip: int in shape.size() - 1:
		pen.smooth()
		var color: Color = white if strip < 6 else Color("ffd8c9") if strip == 6 else Color("ff8a78")
		for index: int in line.size():
			var here: Vector4 = line[index]
			var next: Vector4 = line[(index + 1) % line.size()]
			var spots: Array[Vector3] = []
			for corner: Array in [[here, strip], [next, strip], [next, strip + 1], [here, strip + 1]]:
				var wall: Vector4 = corner[0]
				var out: float = shape[corner[1] as int][0]
				var down: float = shape[corner[1] as int][1]
				var spot := Vector2(wall.x, wall.y)
				spots.append(Vector3(wall.x + wall.z * out, -1.2 if down < -50.0 else _rim_at(spot) + down, wall.y + wall.w * out))
			var look: Vector2 = looks[strip]
			pen.quad(spots[0], spots[1], spots[2], spots[3], Vector3(here.z * look.x, look.y, here.w * look.x), color, true)
	TideKit.show_mesh(self, pen.done(), TideKit.paint(0.18))
	_tub_water()
	_tap()
	# Over the canal's end and the edge of the tub the water runs on.
	var rows: Array[Vector4] = []
	for step: int in 25:
		var along: float = 154.0 + float(step) * 2.0
		if along <= 199.0:
			rows.append(Vector4(along, course.main.level_at(along) + (-0.25 if step == 0 else 0.03), course.main.half_at(along) + 0.5, along - 154.0))
	_wet(TideKit.strip(course.main, rows), TideKit.water(1.0, null, Vector2.ONE, CURRENT_LOOK))
	var lip: float = 238.0
	var drop: Array[Vector4] = [Vector4(lip - 0.3, TUB_LEVEL + 0.02, 5.4, 0.0), Vector4(lip + 0.5, TUB_LEVEL + 0.0, 5.4, 0.8), Vector4(lip + 1.0, TUB_LEVEL - 0.08, 5.4, 1.3)]
	for step: int in 8:
		var part: float = float(step + 1) / 8.0
		drop.append(Vector4(lip + 1.0 + 1.5 * sqrt(part), TUB_LEVEL - 0.08 - 4.7 * part, 5.4 + 0.3 * part, 4.2 + 5.0 * part))
	var falling: ArrayMesh = TideKit.strip(course.main, drop)
	_wet(falling, TideKit.water(1.0, null, Vector2.ONE, 7.0, 0.65))
	_foam_at(course.main.point_at(lip + 3.2), 5.4, course.main.way_at(lip + 3.0), 0.0)


## White clouds where water falls into water.
func _foam_at(at: Vector2, wide: float, way: Vector2, high: float) -> void:
	var places: Array[Array] = []
	var roll := RandomNumberGenerator.new()
	roll.seed = 7
	var aside := Vector2(-way.y, way.x)
	for index: int in int(wide * 7.0):
		var spot: Vector2 = at + aside * roll.randf_range(-wide, wide) + way * roll.randf_range(-0.7, 0.9)
		var big: float = roll.randf_range(0.35, 0.85)
		places.append([Transform3D(Basis.from_scale(Vector3(big, big * 0.6, big)), Vector3(spot.x, high, spot.y)), Color.WHITE.lerp(Color("c9f1f6"), roll.randf() * 0.7)])
	var pen := MeshPen.new(true)
	pen.egg(Transform3D.IDENTITY, Vector3.ONE, Color.WHITE, 9, 5)
	_floating(pen.done(), places, 1.0)


func _tub_water() -> void:
	const CELL: float = 1.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide: int = int(tub_half.x * 2.0 / CELL)
	var deep: int = int(tub_half.y * 2.0 / CELL)
	for z: int in deep + 1:
		for x: int in wide + 1:
			var at: Vector2 = tub_at - tub_half + Vector2(float(x) * tub_half.x * 2.0 / float(wide), float(z) * tub_half.y * 2.0 / float(deep))
			var along: float = course.along_of(at)
			var off: float = at.distance_to(course.main.point_at(along)) - course.main.half_at(along)
			var near: float = 1.0 + _to_tub(at) / 2.6
			for toy: Dictionary in things:
				near = maxf(near, 1.0 - (at.distance_to(toy["at"] as Vector2) - (toy["round"] as float)) / 2.2)
			near = maxf(near, 1.0 - (at.distance_to(_tap_end()) - 1.6) / 2.5)
			tool.set_color(Color(clampf(near, 0.0, 1.0), smoothstep(1.4, -3.2, off) * 0.9, 0.4))
			tool.set_uv(at)
			tool.add_vertex(Vector3(at.x, TUB_LEVEL, at.y))
	for z: int in deep:
		for x: int in wide:
			var a: int = z * (wide + 1) + x
			if _to_tub(tub_at - tub_half + Vector2((float(x) + 0.5) * CELL, (float(z) + 0.5) * CELL)) > 0.9:
				continue
			for corner: int in [a, a + 1, a + wide + 1, a + 1, a + wide + 2, a + wide + 1]:
				tool.add_index(corner)
	tool.generate_normals()
	_wet(tool.commit(), TideKit.water(1.0))


func _tap_end() -> Vector2:
	return tub_at + Vector2(-tub_half.x + 6.4, -4.5)


## Somebody forgot to turn it off.
func _tap() -> void:
	var pen := MeshPen.new()
	var end: Vector2 = _tap_end()
	var back: float = tub_at.x - tub_half.x - 0.9
	var steel := Color("d5dde6")
	var bend: Array[Vector2] = [Vector2(back, 5.0), Vector2(back, 8.2), Vector2(back + 0.5, 9.8), Vector2(back + 1.8, 10.9), Vector2(back + 3.6, 11.1), Vector2(end.x - 1.2, 10.7), Vector2(end.x - 0.2, 9.9), Vector2(end.x, 8.7)]
	var rings: Array[PackedVector3Array] = []
	for index: int in bend.size():
		var way: Vector2 = (bend[mini(index + 1, bend.size() - 1)] - bend[maxi(index - 1, 0)]).normalized()
		var ring := PackedVector3Array()
		for step: int in 14:
			var angle: float = TAU * float(step) / 14.0
			var out: float = cos(angle) * 0.95
			ring.append(Vector3(bend[index].x - way.y * out, bend[index].y + way.x * out, end.y + sin(angle) * 0.95))
		rings.append(ring)
	pen.skin(rings, [steel])
	pen.can(Transform3D(Basis.IDENTITY, Vector3(end.x, 8.1, end.y)), 1.15, 1.15, 0.8, steel, 14)
	pen.can(Transform3D(Basis.IDENTITY, Vector3(back, TUB_RIM - 0.2, end.y)), 1.7, 1.3, 0.8, steel, 16)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(back, TUB_RIM - 0.2, end.y + side * 4.2)
		pen.can(Transform3D(Basis.IDENTITY, at), 1.1, 0.8, 1.7, steel, 14)
		var color: Color = Color("ef5148") if side > 0.0 else Color("4a9ff0")
		for turn: float in [25.0, 115.0]:
			pen.box(Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at + Vector3(0.0, 2.1, 0.0)), Vector3(3.2, 0.7, 0.8), color, 0.2)
		pen.can(Transform3D(Basis.IDENTITY, at + Vector3(0.0, 2.3, 0.0)), 0.6, 0.5, 0.5, Color("fff6e6"), 12)
	TideKit.show_mesh(self, pen.done(), TideKit.paint(0.12))
	# The water out of it.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in 7:
		var part: float = float(row) / 6.0
		for step: int in 13:
			var angle: float = TAU * float(step) / 12.0
			var out := Vector3(cos(angle), 0.0, sin(angle)) * lerpf(0.85, 1.15, part)
			tool.set_color(Color(0.3, 0.9, 0.0))
			tool.set_normal(out.normalized())
			tool.set_uv(Vector2(part * 4.4, float(step) * 0.55))
			tool.add_vertex(Vector3(end.x, lerpf(8.3, TUB_LEVEL - 0.2, part), end.y) + out)
	for row: int in 6:
		for step: int in 12:
			var a: int = row * 13 + step
			for corner: int in [a, a + 1, a + 13, a + 1, a + 14, a + 13]:
				tool.add_index(corner)
	_wet(tool.commit(), TideKit.water(1.0, null, Vector2.ONE, 9.0, 0.45))
	_foam_at(end, 1.7, Vector2(1.0, 0.0), TUB_LEVEL)
	_foam_at(end, 1.7, Vector2(0.0, 1.0), TUB_LEVEL)


# ---- Canal, desk, short cut ---------------------------------------------------------------------------

func _canal() -> void:
	var pen := MeshPen.new()
	var number: int = 0
	var along: float = 155.6
	while along < 196.0:
		for side: float in [-1.0, 1.0]:
			number += 1
			var level: float = course.main.level_at(along)
			var color: Color = BLOCKS[(number * 5 + number / 3) % BLOCKS.size()]
			var top: float = level + 1.15 + 0.55 * float((number * 7) % 4) / 3.0
			var away: float = course.main.half_at(along) + 1.75
			var block: Transform3D = _on_line(course.main, along, side * away, (top - 1.2) / 2.0)
			pen.box(block, Vector3(3.16, top + 1.2, 3.0), color, 0.14)
			# A lighter panel on the side of the boats, and one on top.
			pen.box(block * Transform3D(Basis.IDENTITY, Vector3(0.0, (top + 1.2) / 2.0 - 0.02, 0.0)), Vector3(2.2, 0.12, 2.1), color.lightened(0.38), 0.03)
			if number % 5 == 0:  # some have another one on top
				var second: Color = BLOCKS[(number + 2) % BLOCKS.size()]
				pen.box(block * Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.1, (top + 1.2) / 2.0 + 1.15, side * 0.35)), Vector3(2.3, 2.3, 2.3), second, 0.14)
				pen.box(block * Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.1, (top + 1.2) / 2.0 + 2.3, side * 0.35)), Vector3(1.6, 0.12, 1.6), second.lightened(0.38), 0.03)
		along += 3.2
	TideKit.show_mesh(self, pen.done(), TideKit.paint(0.4))


func _legs() -> Array[Vector2]:
	return [Vector2(7.5, -34.2), Vector2(49.0, -29.5), Vector2(49.0, -53.5), Vector2(7.5, -53.5)]


## The desk everybody passes under.
func _desk() -> void:
	var pen := MeshPen.new()
	var wood := Color("d9a06a")
	pen.box(TideKit.at(28.2, 10.4, -41.6), Vector3(46.0, 1.5, 27.5), wood, 0.3)
	pen.box(TideKit.at(28.2, 9.3, -28.9), Vector3(43.0, 0.9, 0.8), Color("b97f4e"), 0.12)
	for leg: Vector2 in _legs():
		pen.box(TideKit.at(leg.x, 4.3, leg.y), Vector3(2.1, 11.0, 2.1), Color("c48a57"), 0.25)
	# Three drawers under it at the far right, over the water.
	pen.box(TideKit.at(43.5, 7.6, -50.0), Vector3(10.5, 4.2, 9.0), Color("e8b581"), 0.2)
	TideKit.show_mesh(self, pen.done(), TideKit.paint(0.5))
	for toy: Array in [["monitor", 27.0, -47.0, 0.0, 3.4], ["mug", 43.0, -36.0, 40.0, 3.0], ["books", 11.5, -37.0, 25.0, 2.3], ["plant", 44.0, -49.0, 0.0, 2.9], ["headphones", 34.0, -34.5, -20.0, 2.2]]:
		RoomKit.prop(self, toy[0] as String, Vector3(toy[1] as float, 11.1, toy[2] as float), toy[3] as float, toy[4] as float, 0.05)


## The short cut runs through a drawer somebody pulled out: full of water, and higher than the rest.
func _shelf() -> void:
	var cut: TideCourse.Line = course.cuts[0]
	var shelf: Vector4 = cut.shelf
	var pen := MeshPen.new()
	var wood := Color("e0a96f")
	var dark := Color("b97f4e")
	var top: float = shelf.z + 0.95
	var along: float = shelf.x
	while along < shelf.y - 0.01:
		var next: float = minf(along + 1.0, shelf.y)
		for side: float in [-1.0, 1.0]:
			var a: Transform3D = _on_line(cut, along, side * shelf.w, 0.0)
			var b: Transform3D = _on_line(cut, next, side * shelf.w, 0.0)
			var in_out: Vector3 = a.basis.z * side
			var wide: Vector3 = Vector3(0.0, 0.0, side * 0.55)
			pen.quad(a * Vector3(0.0, -1.0, 0.0), b * Vector3(0.0, -1.0, 0.0), b * Vector3(0.0, top, 0.0), a * Vector3(0.0, top, 0.0), -in_out, dark)
			pen.quad(a * Vector3(0.0, top, 0.0), b * Vector3(0.0, top, 0.0), b * (wide + Vector3(0.0, top, 0.0)), a * (wide + Vector3(0.0, top, 0.0)), Vector3.UP, Color("f3cf9f"))
			pen.quad(a * (wide + Vector3(0.0, -1.0, 0.0)), b * (wide + Vector3(0.0, -1.0, 0.0)), b * (wide + Vector3(0.0, top, 0.0)), a * (wide + Vector3(0.0, top, 0.0)), in_out, wood)
		along = next
	# Its front, with a knob, looks at whoever comes flying.
	pen.box(_on_line(cut, shelf.x, 0.0, (shelf.z - 1.3) / 2.0) * TideKit.at(-0.1, 0.0, 0.0), Vector3(0.7, shelf.z + 1.1, shelf.w * 2.0 + 1.3), Color("f0bd84"), 0.12)
	pen.box(_on_line(cut, shelf.x, 0.0, 0.7) * TideKit.at(-0.5, 0.0, 0.0), Vector3(0.2, 1.2, shelf.w * 1.5), wood, 0.06)
	pen.egg(_on_line(cut, shelf.x, 0.0, 0.75) * TideKit.at(-0.95, 0.0, 0.0), Vector3(0.42, 0.42, 0.42), GOLDEN, 12, 7)
	pen.box(_on_line(cut, shelf.y, 0.0, (shelf.z - 1.4) / 2.0), Vector3(0.5, shelf.z + 1.0, shelf.w * 2.0 + 0.9), Color("f0bd84"), 0.1)
	for side: float in [-1.0, 1.0]:
		pen.box(_on_line(cut, shelf.x, side * (shelf.w + 0.3), (top - 0.8) / 2.0), Vector3(0.9, top + 1.4, 1.0), Color("f0bd84"), 0.12)
	TideKit.show_mesh(self, pen.done(), TideKit.paint(0.5))
	var rows: Array[Vector4] = []
	var metres: float = shelf.x - 0.2
	while metres < shelf.y + 0.4:
		rows.append(Vector4(metres, shelf.z, shelf.w, metres))
		metres += 1.6
	for step: int in 5:
		rows.append(Vector4(shelf.y + 0.4 + 0.8 * sqrt(float(step + 1) / 5.0), shelf.z - 2.3 * float(step + 1) / 5.0, shelf.w, metres + float(step) * 0.6))
	_wet(TideKit.strip(cut, rows), TideKit.water(1.0, null, Vector2.ONE, 3.0))
	_foam_at(cut.point_at(shelf.y + 1.5), shelf.w, cut.way_at(shelf.y), 0.0)


# ---- On the course ---------------------------------------------------------------------------------------

## A board of the last metres in gold: there the dash is perfect.
func _ramps() -> void:
	var pen := MeshPen.new()
	for ramp: Dictionary in course.ramps:
		var lip: float = ramp["lip"]
		var side: float = ramp["side"]
		var wide: float = ramp["half"]
		var level: float = course.main.level_at(lip)
		if (ramp["high"] as float) > 0.0:
			var steps: int = roundi((ramp["long"] as float) / 0.5)
			for step: int in steps:
				var backs: Array[float] = [(ramp["long"] as float) - 0.5 * float(step), (ramp["long"] as float) - 0.5 * float(step + 1)]
				var golden: bool = backs[1] < perfect - 0.01
				var color: Color = GOLDEN if golden else Color("ff8742")
				var spots: Array[Vector3] = []
				for corner: Vector2 in [Vector2(0.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]:
					var back: float = backs[int(corner.x)]
					var flat: Vector2 = course.main.point_at(lip - back, side + corner.y * wide)
					spots.append(Vector3(flat.x, level + TideCourse.ramp_high(ramp, back), flat.y))
				pen.quad(spots[0], spots[1], spots[2], spots[3], Vector3.UP, color)
				# Striped sides down into the water.
				var way: Transform3D = _on_line(course.main, lip - backs[0], side, 0.0)
				for edge: int in 2:
					var a: Vector3 = spots[0] if edge == 0 else spots[3]
					var b: Vector3 = spots[1] if edge == 0 else spots[2]
					var out: Vector3 = way.basis.z * (-1.0 if edge == 0 else 1.0)
					pen.quad(a, b, Vector3(b.x, level - 0.9, b.z), Vector3(a.x, level - 0.9, a.z), out, Color("fff4df") if step % 4 < 2 else Color("ef5148"))
			# Arrows on it.
			var back_at: float = (ramp["long"] as float) - 1.2
			while back_at > 0.9:
				for way: float in [-1.0, 1.0]:
					var spots: Array[Vector3] = []
					for corner: Vector2 in [Vector2(0.0, 0.0), Vector2(-0.75, 1.0), Vector2(-1.45, 1.0), Vector2(-0.7, 0.0)]:
						var back: float = clampf(back_at - corner.x - 0.6, 0.02, (ramp["long"] as float) - 0.02)
						var flat: Vector2 = course.main.point_at(lip - back, side + way * corner.y * wide * 0.72)
						spots.append(Vector3(flat.x, level + TideCourse.ramp_high(ramp, back) + 0.05, flat.y))
					pen.quad(spots[0], spots[1], spots[2], spots[3], Vector3.UP, Color("fffaf0"))
				back_at -= 1.75
			var end: Transform3D = _on_line(course.main, lip, side, level + (ramp["high"] as float) / 2.0 - 0.5)
			pen.box(end * TideKit.at(-0.12, 0.0, 0.0), Vector3(0.2, (ramp["high"] as float) + 0.9, wide * 2.0 - 0.1), Color("d96a2c"), 0.04)
		# Two golden posts where the perfect part begins, at every jump.
		for edge: float in [-1.0, 1.0]:
			var post: Transform3D = _on_line(course.main, lip - perfect, side + edge * (wide + 0.35), level - 0.8)
			var tall: float = 3.6 if (ramp["high"] as float) > 0.0 else 4.2
			pen.can(post, 0.16, 0.13, tall, Color("fff4df"), 8)
			pen.egg(post * TideKit.at(0.0, tall, 0.0), Vector3.ONE * 0.36, GOLDEN, 10, 6)
			pen.box(post * TideKit.at(0.55, tall - 0.75, 0.0), Vector3(1.05, 0.62, 0.08), GOLDEN, 0.03)
	TideKit.show_mesh(self, pen.done(), TideKit.paint(0.35))


func _floating(mesh: Mesh, places: Array[Array], calm: float, shadow: bool = false) -> void:
	if places.is_empty():
		return
	var paint: ShaderMaterial = TideKit.afloat(calm)
	waters.append(paint)
	TideKit.crowd(self, mesh, paint, places, shadow)


## Is this place on the water of another part of the course? Then no rope goes through it.
func _in_the_way(at: Vector2, line: TideCourse.Line, along: float) -> bool:
	for other: TideCourse.Line in [course.main, course.cuts[0]] as Array[TideCourse.Line]:
		for index: int in range(0, other.spots.size(), 3):
			var there: float = float(index) * TideCourse.SPACING
			if other == line and (absf(there - along) < 14.0 or absf(there - along) > course.length - 14.0):
				continue
			if other != course.main and there > other.shelf.x - 4.0 and there < other.shelf.y + 1.0:
				continue
			if at.distance_squared_to(other.spots[index]) < pow(other.half[index] - 0.3, 2.0):
				return true
	return false


## Ropes of floats along both sides.
func _ropes() -> void:
	const STEP: float = 1.3
	var sea: Array[Array] = []
	var tub: Array[Array] = []
	for line: TideCourse.Line in [course.main, course.cuts[0]] as Array[TideCourse.Line]:
		var number: int = 0
		for side: float in [-1.0, 1.0]:
			var last := Vector2(INF, INF)
			for step: int in line.spots.size():
				var along: float = float(step) * TideCourse.SPACING
				if line == course.main and (along > 153.0 and along < 199.5 or along > 235.5 and along < 242.0):
					continue
				if line != course.main and along > line.shelf.x - 1.5 and along < line.shelf.y + 1.5:
					continue
				var at: Vector2 = line.point_at(along, side * line.half_at(along))
				if at.distance_to(last) < STEP:
					continue
				var way: Vector2 = line.way_at(along)
				last = at
				number += 1
				if _in_the_way(at, line, along):
					continue
				var place: Array = [_place(at, line.level_at(along), way), TideKit.CREAM if number % 6 < 3 else TideKit.RED]
				(tub if line.level_at(along) > 1.0 else sea).append(place)
	_floating(TideKit.bead(), sea, 1.0)
	_floating(TideKit.bead(), tub, 0.4)
	# Boards on the outside of the sharpest bends.
	var boards: Array[Array] = []
	var left_boards: Array[Array] = []
	var again: float = 0.0
	for step: int in range(0, course.main.spots.size(), 2):
		var along: float = float(step) * TideCourse.SPACING
		var bend: float = course.main.bend_at(along)
		if absf(bend) < 0.066 or along < again or along > 140.0 and along < 245.0:
			continue
		var out: float = -signf(bend)
		var at: Vector2 = course.main.point_at(along, out * (course.main.half_at(along) + 1.5))
		if _in_the_way(at, course.main, along):
			continue
		again = along + 5.0
		# It looks back at whoever comes, its arrows into the bend.
		var way: Vector2 = course.main.way_at(along)
		var arrows: Vector2 = Vector2(-way.y, way.x) * signf(bend)
		arrows = (arrows + way * 0.8).normalized()
		var face := Vector2(-arrows.y, arrows.x)
		var turned: float = -1.0 if face.dot(way) > 0.0 else 1.0  # the painted side has to be the near one
		var basis := Basis(Vector3(arrows.x, 0.0, arrows.y) * turned, Vector3.UP, Vector3(face.x, 0.0, face.y) * turned)
		(boards if turned > 0.0 else left_boards).append([Transform3D(basis, Vector3(at.x, 0.0, at.y)), Color.WHITE])
	_floating(TideKit.arrow_board(1.0), boards, 1.0, true)
	_floating(TideKit.arrow_board(-1.0), left_boards, 1.0, true)


func _toys_in_the_way() -> void:
	var by_toy: Dictionary[String, Array] = {}
	for thing: Dictionary in things:
		var at: Vector2 = thing["at"]
		var toy: String = thing["toy"]
		var level: float = course.main.level_at(thing["along"] as float)
		if toy == "duck":
			_drift(toy, Vector3(at.x, level - 0.45, at.y), thing["yaw"] as float, thing["size"] as float)
			continue
		if not by_toy.has(toy):
			by_toy[toy] = []
		by_toy[toy].append([Transform3D(Basis(Vector3.UP, deg_to_rad(thing["yaw"] as float)).scaled(Vector3.ONE * (thing["size"] as float)), Vector3(at.x, level, at.y)), Color.WHITE])
	for toy: String in by_toy:
		var places: Array[Array] = []
		places.assign(by_toy[toy])
		_floating({"buoy": TideKit.buoy, "sponge": TideKit.sponge, "soap": TideKit.soap}[toy].call() as Mesh, places, 1.0, true)


func _rings() -> void:
	var stripes: Array[Color] = [Color("ff5f8f"), Color("fff4df")]
	for ring: Vector4 in course.plan["rings"] as Array:
		var way: Vector2 = course.main.way_at(ring.x)
		var high: bool = ring.z > 2.0
		hoops.append(_hoop(course.main.point_at(ring.x, ring.y), course.main.level_at(ring.x) + ring.z, way, ring.w, [GOLDEN, Color("fff4df")] as Array[Color] if high else stripes))
	for ring: Vector4 in course.plan["cut_rings"] as Array:
		var cut: TideCourse.Line = course.cuts[int(ring.x)]
		cut_hoops.append(_hoop(cut.point_at(ring.y, ring.z), ring.w, cut.way_at(ring.y), 1.9, [GOLDEN, Color("fff4df")] as Array[Color]))


func _hoop(at: Vector2, high: float, way: Vector2, size: float, colors: Array[Color]) -> Node3D:
	var node: MeshInstance3D = TideKit.show_mesh(self, TideKit.ring(size, colors), TideKit.paint(0.25))
	node.position = Vector3(at.x, high, at.y)
	node.rotation.y = atan2(way.x, way.y)
	node.set_meta("high", high)
	return node


## The start line: a gate, and a chequered band of floats.
func _start() -> void:
	var pen := MeshPen.new()
	var wide: float = course.main.half_at(0.0)
	var gate: Transform3D = _on_line(course.main, 0.0, 0.0, 0.0)
	var dark := Color("3a3458")
	for side: float in [-1.0, 1.0]:
		pen.box(gate * TideKit.at(0.0, 2.6, side * (wide + 0.7)), Vector3(0.9, 7.2, 0.9), Color("ef5148"), 0.16)
		pen.can(gate * TideKit.at(0.0, -0.3, side * (wide + 0.7)), 1.5, 1.3, 0.8, Color("fff4df"), 14)
		pen.egg(gate * TideKit.at(0.0, 6.6, side * (wide + 0.7)), Vector3.ONE * 0.75, GOLDEN, 12, 7)
	var many: int = 14
	for index: int in many:
		for row: int in 2:
			var z: float = (float(index) + 0.5) / float(many) * 2.0 - 1.0
			pen.box(gate * TideKit.at(0.0, 5.0 + 0.95 * float(row), z * (wide + 0.3)), Vector3(0.35, 0.93, (wide + 0.3) * 2.0 / float(many) - 0.02), Color("fff6e6") if (index + row) % 2 == 0 else dark, 0.03)
	TideKit.show_mesh(self, pen.done(), TideKit.paint(0.4))


# ---- The room ---------------------------------------------------------------------------------------------

func _room() -> void:
	var walls: Node3D = RoomKit.four_walls(self, half, WALL + 3.0, 5.4, 17.0, Color("ffc3b8"), Color("ffd2c8"), Color("fff6e6"))
	walls.position.y = -3.0
	var pane: StandardMaterial3D = Look.glow_material(Color("fff3cf"), 0.75)
	RoomKit.window_box(walls, Vector3(-8.0, 26.0, -half.y + 0.1), Vector3(24.0, 14.0, 0.2), pane)
	RoomKit.window_box(walls, Vector3(-42.0, 27.0, -half.y + 0.1), Vector3(14.0, 12.0, 0.2), pane)
	for poster: Array in [["paper_pilots", Vector3(28.0, 26.0, -half.y + 0.3), 0.0, 1.7], ["slick_rink", Vector3(half.x - 0.3, 24.0, -22.0), -90.0, 1.7], ["bath_crossing", Vector3(half.x - 0.3, 24.0, 6.0), -90.0, 1.9],
			["toy_traffic", Vector3(half.x - 0.3, 24.0, 34.0), -90.0, 1.7], ["big_catch", Vector3(-half.x + 0.3, 24.0, 20.0), 90.0, 1.9], ["sock_bop", Vector3(-half.x + 0.3, 24.0, -10.0), 90.0, 1.7],
			["slipper_derby", Vector3(26.0, 24.0, half.y - 0.3), 180.0, 1.7], ["shelf_scramble", Vector3(-8.0, 24.0, half.y - 0.3), 180.0, 1.7], ["tumble_room", Vector3(-40.0, 24.0, half.y - 0.3), 180.0, 1.7]]:
		RoomKit.game_poster(walls, poster[0] as String, poster[1] as Vector3, poster[2] as float, poster[3] as float)


## Something that swims about beside the course.
func _drift(toy: String, at: Vector3, yaw: float, size: float, lean: Vector3 = Vector3.ZERO, ornament: bool = false) -> void:
	var node: MeshInstance3D = RoomKit.prop(self, toy, at, yaw, size, 0.0, lean)
	var box: AABB = node.mesh.get_aabb()
	node.set_meta("wide", minf(box.size.x, box.size.z) / 2.0 * size)
	if not (Look.simple and ornament and _drifting.size() % 2 == 1):
		_bobbing.append(_drifting.size())
	_drifting.append(node)
	_homes.append(at)


func _furniture() -> void:
	RoomKit.prop(self, "bed", Vector3(23.8, -1.5, -21.0), 0.0, 2.1, 0.04)
	# What is too heavy to swim stands on the floor, far below.
	for toy: Array in [["robot", -33.0, -1.5, -8.0, 30.0, 2.7], ["speaker", -22.0, -1.0, -13.5, 15.0, 3.6], ["lava_lamp", -8.0, -1.0, -27.5, 0.0, 3.6], ["books", 2.0, -1.0, -26.5, 20.0, 3.1],
			["chair", 38.0, -2.0, 11.0, -70.0, 3.0], ["plant", 61.0, -1.0, 50.0, 0.0, 5.0], ["guitar", 61.5, -1.0, -47.0, -40.0, 4.6], ["trophy", 0.5, -0.6, -1.0, 0.0, 2.6],
			["speaker", 37.0, -1.0, 27.0, 40.0, 3.0], ["soda", -39.5, -0.8, -13.0, 0.0, 2.4]]:
		RoomKit.prop(self, toy[0] as String, Vector3(toy[1] as float, toy[2] as float, toy[3] as float), toy[4] as float, toy[5] as float, 0.04)
	for toy: Array in [["pillow", -27.0, 33.7, 12.0, 2.1], ["basketball", -7.0, 34.3, 0.0, 1.9], ["backpack", 12.0, 34.6, 160.0, 1.3], ["skateboard", -40.0, 34.0, 100.0, 1.7],
			["sneaker", 34.0, 0.0, 60.0, 2.0], ["pillow", 36.0, -7.0, -30.0, 2.0], ["ball", 40.0, 19.0, 0.0, 1.7], ["duck", 62.0, 6.0, 250.0, 1.9], ["pillow", 61.5, 27.0, 80.0, 2.0],
			["books", 60.0, -14.0, 60.0, 1.9], ["gamepad", -43.5, -7.0, 40.0, 2.2], ["train", -26.0, -3.0, 70.0, 1.8], ["basketball", 58.0, -31.0, 0.0, 2.0], ["die", 5.0, 0.5, 20.0, 2.2],
			["pillow", 26.0, 54.4, 5.0, 1.7], ["duck", -2.0, 54.4, 170.0, 1.3], ["ball", -32.0, 54.6, 0.0, 1.5], ["backpack", -61.5, 52.0, 130.0, 1.6], ["slipper", -63.0, 12.0, 0.0, 1.9],
			["pencil", 3.0, 18.4, 4.0, 1.6], ["cap", -28.0, 15.9, 0.0, 1.2], ["headphones", -63.0, 46.0, 90.0, 1.4], ["duck", 24.0, 32.8, 100.0, 1.2]]:
		var size: float = toy[4]
		_drift(toy[0] as String, Vector3(toy[1] as float, -0.28 * size, toy[2] as float), toy[3] as float, size, Vector3.ZERO, true)


# ---- Every frame -----------------------------------------------------------------------------------------------

func move(clock: float, swell: float) -> void:
	for paint: ShaderMaterial in waters:
		paint.set_shader_parameter("clock", clock)
		paint.set_shader_parameter("swell", swell)
	var step: int = 2 if Look.simple else 1
	_half = (_half + 1) % step
	for at: int in range(_half, _bobbing.size(), step):
		var index: int = _bobbing[at]
		var home: Vector3 = _homes[index]
		var strong: float = swell * (0.4 if home.y > 2.0 else 1.0)
		var flat := Vector2(home.x, home.z)
		_drifting[index].position.y = home.y + strong * TideCourse.wave(flat, clock)
		var slope: Vector2 = TideCourse.wave_slope(flat, clock) * strong * 1.4
		var turn: float = _drifting[index].rotation.y
		_drifting[index].rotation = Vector3(slope.y * cos(turn) - slope.x * -sin(turn), turn, 0.0)


## A ring you went through is gone for you until the next lap.
func draw_hoops(clock: float, swell: float, boat_line: int, boat_along: float, delta: float) -> void:
	for index: int in hoops.size():
		var ring: Vector4 = (course.plan["rings"] as Array)[index]
		var ahead: float = fposmod(ring.x - boat_along, course.length) if boat_line == 0 else course.length / 2.0
		_draw_hoop(hoops[index], ahead < course.length * 0.8, ring.z < 2.0, clock, swell, delta)
	for index: int in cut_hoops.size():
		var ring: Vector4 = (course.plan["cut_rings"] as Array)[index]
		_draw_hoop(cut_hoops[index], boat_line != int(ring.x) + 1 or boat_along < ring.y, false, clock, 0.0, delta)


func _draw_hoop(hoop: Node3D, there: bool, afloat: bool, clock: float, swell: float, delta: float) -> void:
	var big: float = move_toward(hoop.scale.x, 1.0 if there else 0.02, (2.0 if there else 7.0) * delta)
	hoop.scale = Vector3.ONE * big
	hoop.visible = big > 0.05
	var high: float = hoop.get_meta("high")
	hoop.position.y = high + (swell * TideCourse.wave(Vector2(hoop.position.x, hoop.position.z), clock) * (0.4 if high > 4.0 else 1.0) if afloat else 0.12 * sin(clock * 2.0 + hoop.position.x))
