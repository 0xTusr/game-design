class_name MeshPen
extends RefCounted
## Draws crisp toy shapes into one mesh: boxes with cut edges, cans, tubes and hulls, each in its own colour. One mesh is one
## draw call, however many parts it has.

var _tool := SurfaceTool.new()
var _group: int = 0
## For shaders that take vertex colours as they are (tide_float).
var _linear: bool = false


func _init(linear: bool = false) -> void:
	_linear = linear
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _paint(color: Color, soft: bool) -> void:
	_tool.set_color(color.srgb_to_linear() if _linear else color)
	_tool.set_smooth_group(_group if soft else -1)


## Begins a new smooth skin: soft quads drawn from here on share their light.
func smooth() -> void:
	_group += 1


## A triangle that looks towards `out`, whichever way round its corners come.
func tri(a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var turned: bool = (c - a).cross(b - a).dot(out) < 0.0
	for corner: Vector3 in [a, c, b] if turned else [a, b, c]:
		_tool.add_vertex(corner)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, color: Color, soft: bool = false) -> void:
	_paint(color, soft)
	tri(a, b, c, out)
	tri(a, c, d, out)


## A box with its edges cut off: 44 triangles.
func box(place: Transform3D, size: Vector3, color: Color, cut: float = 0.06) -> void:
	var half: Vector3 = size / 2.0
	var edge: float = minf(cut, minf(half.x, minf(half.y, half.z)) * 0.8)
	_paint(color, false)
	var corner := func(way: Vector3, axis: int) -> Vector3:
		var spot: Vector3 = half - Vector3.ONE * edge
		spot[axis] = half[axis]
		return place * (spot * way)
	for axis: int in 3:
		var u: int = (axis + 1) % 3
		var v: int = (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var ways: Array[Vector3] = []
			for pair: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
				var way := Vector3.ZERO
				way[axis] = side
				way[u] = pair.x
				way[v] = pair.y
				ways.append(way)
			var out := Vector3.ZERO
			out[axis] = side
			var spots: Array = ways.map(func(way: Vector3) -> Vector3: return corner.call(way, axis))
			tri(spots[0], spots[1], spots[2], place.basis * out)
			tri(spots[0], spots[2], spots[3], place.basis * out)
			# The cut edge between this face and the next one round.
			for other: float in [-1.0, 1.0]:
				var a := Vector3.ZERO
				a[axis] = side
				a[u] = other
				a[v] = -1.0
				var b: Vector3 = a
				b[v] = 1.0
				var lean: Vector3 = place.basis * ((a + b) / 2.0)
				tri(corner.call(a, axis), corner.call(b, axis), corner.call(b, u), lean)
				tri(corner.call(a, axis), corner.call(b, u), corner.call(a, u), lean)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var way := Vector3(x, y, z)
				tri(corner.call(way, 0), corner.call(way, 1), corner.call(way, 2), place.basis * way)


## Rings of points joined to a skin. Every ring has as many points as the others. `middle` is inside; `colors`: one for each
## strip between two rings (or one for all). `soft`: round light over the whole skin.
func skin(rings: Array[PackedVector3Array], colors: Array[Color], soft: bool = true, closed: bool = true, inside_out: bool = false) -> void:
	_group += 1
	for index: int in rings.size() - 1:
		var from: PackedVector3Array = rings[index]
		var to: PackedVector3Array = rings[index + 1]
		var middle: Vector3 = (_middle_of(from) + _middle_of(to)) / 2.0
		var count: int = from.size()
		for step: int in count if closed else count - 1:
			var next: int = (step + 1) % count
			var out: Vector3 = (from[step] + from[next] + to[step] + to[next]) / 4.0 - middle
			quad(from[step], from[next], to[next], to[step], -out if inside_out else out, colors[index % colors.size()], soft)


## Closes a ring of points with a fan.
func lid(ring: PackedVector3Array, out: Vector3, color: Color) -> void:
	_paint(color, false)
	var middle: Vector3 = _middle_of(ring)
	for step: int in ring.size():
		tri(middle, ring[step], ring[(step + 1) % ring.size()], out)


static func _middle_of(ring: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for spot: Vector3 in ring:
		sum += spot
	return sum / float(ring.size())


static func circle(place: Transform3D, radius: float, y: float, sides: int, flat: float = 1.0) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for step: int in sides:
		var angle: float = TAU * float(step) / float(sides)
		ring.append(place * Vector3(cos(angle) * radius, y, sin(angle) * radius * flat))
	return ring


## A can, a cone or a pole along its own y, from y = 0.
func can(place: Transform3D, low: float, top: float, high: float, color: Color, sides: int = 12, soft: bool = true) -> void:
	var a: PackedVector3Array = circle(place, low, 0.0, sides)
	var b: PackedVector3Array = circle(place, top, high, sides)
	skin([a, b], [color], soft)
	if low > 0.001:
		lid(a, -place.basis.y, color)
	if top > 0.001:
		lid(b, place.basis.y, color)


## From one place to another.
func pole(from: Vector3, to: Vector3, thick: float, color: Color, sides: int = 8) -> void:
	var up: Vector3 = (to - from).normalized()
	var aside: Vector3 = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
	can(Transform3D(Basis(aside, up, aside.cross(up)), from), thick, thick, from.distance_to(to), color, sides)


## An egg: `size` is half of it in each direction.
func egg(place: Transform3D, size: Vector3, color: Color, sides: int = 12, rows: int = 7) -> void:
	var rings: Array[PackedVector3Array] = []
	for row: int in rows + 1:
		var angle: float = PI * float(row) / float(rows)
		var ring := PackedVector3Array()
		for step: int in sides:
			var turn: float = TAU * float(step) / float(sides)
			ring.append(place * (Vector3(sin(angle) * cos(turn), cos(angle), sin(angle) * sin(turn)) * size))
		rings.append(ring)
	skin(rings, [color])


## A fat ring standing up, its hole along z, with stripes.
func tyre(place: Transform3D, radius: float, thick: float, colors: Array[Color], sides: int = 32, round_it: int = 10) -> void:
	var rings: Array[PackedVector3Array] = []
	for step: int in sides + 1:
		var angle: float = TAU * float(step) / float(sides)
		var out := Vector3(cos(angle), sin(angle), 0.0)
		var ring := PackedVector3Array()
		for turn: int in round_it:
			var lean: float = TAU * float(turn) / float(round_it)
			ring.append(place * (out * (radius + thick * cos(lean)) + Vector3(0.0, 0.0, thick * sin(lean))))
		rings.append(ring)
	var paint: Array[Color] = []
	for step: int in sides:
		paint.append(colors[step * colors.size() * 4 / sides % colors.size()])
	skin(rings, paint)


func done() -> ArrayMesh:
	_tool.generate_normals()
	_tool.index()
	return _tool.commit()
