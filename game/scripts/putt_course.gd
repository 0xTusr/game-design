class_name PuttCourse
extends RefCounted
## The shape of one hole of One Putt: a lane with round edges and a floor that goes up and down.
##
## A hole is put together from `arms` (a line with a width, so its ends and bends are round) and `hills`. bake() turns
## that into a grid of numbers: how far the edge is, how high the floor is, and which way both of them go. The ball rolls
## on that grid, and the picture is made from it, so what you see is what the ball feels.

const CELL: float = 0.5
const MARGIN: float = 1.5
const RIM: float = 0.42  # height of the edge
const RIM_WIDE: float = 0.38
const SMOOTH: float = 1.1  # how round an inner corner is

enum Hill { MOUND, RIDGE, RAMP, BANK }

var arms: Array[Array] = []  # [from, to, half the width]
var hills: Array[Array] = []
## From the tee to the cup, for who is nearest: measured along the lane, not through the walls.
var route := PackedVector2Array()
var _low: Vector2 = Vector2.ZERO
var _wide: int = 0
var _deep: int = 0
var _edge := PackedFloat32Array()
var _height := PackedFloat32Array()
var _out := PackedVector2Array()
var _slope := PackedVector2Array()


func arm(from: Vector2, to: Vector2, half: float) -> PuttCourse:
	arms.append([from, to, half])
	return self


## A bend: a piece of a circle round `middle`, angles in degrees.
func bend(middle: Vector2, radius: float, from: float, to: float, half: float) -> PuttCourse:
	var steps: int = 8
	for step: int in steps:
		arms.append([middle + Vector2.from_angle(deg_to_rad(lerpf(from, to, float(step) / float(steps)))) * radius,
				middle + Vector2.from_angle(deg_to_rad(lerpf(from, to, float(step + 1) / float(steps)))) * radius, half])
	return self


## A round hill, or a bowl when `high` is below zero.
func mound(at: Vector2, radius: float, high: float) -> PuttCourse:
	hills.append([Hill.MOUND, at, radius, high])
	return self


## A bump right across the lane.
func ridge(at: Vector2, way: Vector2, half: float, high: float) -> PuttCourse:
	hills.append([Hill.RIDGE, at, way.normalized(), half, high])
	return self


## The floor climbs from height `low` at `from` to height `high` at `to`, and stays that high.
func ramp(from: Vector2, to: Vector2, low: float, high: float) -> PuttCourse:
	hills.append([Hill.RAMP, from, to, low, high])
	return self


## The outside of a bend stands up, so a fast ball comes round. `toward`: the middle of the bend, as seen from `middle`.
func bank(middle: Vector2, radius: float, half: float, toward: Vector2, high: float) -> PuttCourse:
	hills.append([Hill.BANK, middle, radius, half, toward.normalized(), high])
	return self


func _edge_of(at: Vector2) -> float:
	var best: float = INF
	for one: Array in arms:
		var from: Vector2 = one[0]
		var along: Vector2 = (one[1] as Vector2) - from
		var share: float = clampf((at - from).dot(along) / maxf(along.length_squared(), 0.0001), 0.0, 1.0)
		var gap: float = at.distance_to(from + along * share) - (one[2] as float)
		if best == INF:
			best = gap
			continue
		var mix: float = clampf(0.5 + 0.5 * (best - gap) / SMOOTH, 0.0, 1.0)
		best = lerpf(best, gap, mix) - SMOOTH * mix * (1.0 - mix) * 0.5
	return best


func _height_of(at: Vector2) -> float:
	var total: float = 0.0
	for one: Array in hills:
		match one[0] as Hill:
			Hill.MOUND:
				var away: float = at.distance_to(one[1] as Vector2) / (one[2] as float)
				if away < 1.0:
					total += (one[3] as float) * 0.5 * (1.0 + cos(away * PI))
			Hill.RIDGE:
				var across: float = absf((at - (one[1] as Vector2)).dot(one[2] as Vector2)) / (one[3] as float)
				if across < 1.0:
					total += (one[4] as float) * 0.5 * (1.0 + cos(across * PI))
			Hill.RAMP:
				var way: Vector2 = (one[2] as Vector2) - (one[1] as Vector2)
				total += lerpf(one[3] as float, one[4] as float, smoothstep(0.0, 1.0, (at - (one[1] as Vector2)).dot(way) / way.length_squared()))
			Hill.BANK:
				var arm_of: Vector2 = at - (one[1] as Vector2)
				var out: float = clampf((arm_of.length() - (one[2] as float)) / (one[3] as float), 0.0, 1.3)
				total += (one[5] as float) * out * out * smoothstep(0.0, 0.55, arm_of.normalized().dot(one[4] as Vector2))
	return total


func bake() -> PuttCourse:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for one: Array in arms:
		for point: Vector2 in [one[0], one[1]] as Array[Vector2]:
			low = low.min(point - Vector2.ONE * (one[2] as float))
			high = high.max(point + Vector2.ONE * (one[2] as float))
	_low = low - Vector2.ONE * MARGIN
	_wide = ceili((high.x - low.x + 2.0 * MARGIN) / CELL) + 1
	_deep = ceili((high.y - low.y + 2.0 * MARGIN) / CELL) + 1
	for row: int in _deep:
		for column: int in _wide:
			var at: Vector2 = _low + Vector2(column, row) * CELL
			_edge.append(_edge_of(at))
			_height.append(_height_of(at))
	for row: int in _deep:
		for column: int in _wide:
			_out.append(_lean(_edge, column, row).normalized())
			_slope.append(_lean(_height, column, row))
	return self


func _lean(of: PackedFloat32Array, column: int, row: int) -> Vector2:
	var left: int = maxi(column - 1, 0)
	var right: int = mini(column + 1, _wide - 1)
	var up: int = maxi(row - 1, 0)
	var down: int = mini(row + 1, _deep - 1)
	return Vector2((of[row * _wide + right] - of[row * _wide + left]) / (float(right - left) * CELL),
			(of[down * _wide + column] - of[up * _wide + column]) / (float(down - up) * CELL))


## The number of the cell somebody is in, and how far into it.
func _cell(at: Vector2) -> Vector3:
	var place: Vector2 = ((at - _low) / CELL).clamp(Vector2.ZERO, Vector2(_wide - 1.001, _deep - 1.001))
	var column: int = int(place.x)
	var row: int = int(place.y)
	return Vector3(float(row * _wide + column), place.x - float(column), place.y - float(row))


func edge(at: Vector2) -> float:
	var cell: Vector3 = _cell(at)
	var index: int = int(cell.x)
	return lerpf(lerpf(_edge[index], _edge[index + 1], cell.y), lerpf(_edge[index + _wide], _edge[index + _wide + 1], cell.y), cell.z)


func height(at: Vector2) -> float:
	var cell: Vector3 = _cell(at)
	var index: int = int(cell.x)
	return lerpf(lerpf(_height[index], _height[index + 1], cell.y), lerpf(_height[index + _wide], _height[index + _wide + 1], cell.y), cell.z)


func slope(at: Vector2) -> Vector2:
	var cell: Vector3 = _cell(at)
	var index: int = int(cell.x)
	return _slope[index].lerp(_slope[index + 1], cell.y).lerp(_slope[index + _wide].lerp(_slope[index + _wide + 1], cell.y), cell.z)


## Which way the nearest edge is.
func out(at: Vector2) -> Vector2:
	var cell: Vector3 = _cell(at)
	var index: int = int(cell.x)
	return _out[index].lerp(_out[index + 1], cell.y).lerp(_out[index + _wide].lerp(_out[index + _wide + 1], cell.y), cell.z).normalized()


## Metres left to the end of the route.
func way_left(at: Vector2) -> float:
	var best: float = INF
	var left: float = 0.0
	var answer: float = 0.0
	for index: int in range(route.size() - 2, -1, -1):
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(at, route[index], route[index + 1])
		var away: float = near.distance_to(at)
		if away < best:
			best = away
			answer = left + near.distance_to(route[index + 1]) + away
		left += route[index].distance_to(route[index + 1])
	return answer


# ---- The picture ---------------------------------------------------------------------------

func build(parent: Node3D, light: Color, dark: Color, rim: Color, floor_y: float) -> void:
	var ground := SurfaceTool.new()
	ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := SurfaceTool.new()
	side.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in _deep - 1:
		for column: int in _wide - 1:
			_build_cell(ground, side, column, row, light if ((column / 2) + (row / 2)) % 2 == 0 else dark, rim, floor_y)
	for part: Array in [[ground, 0.8], [side, 0.5]]:
		var paint: StandardMaterial3D = Look.toy_material(Color.WHITE, part[1] as float)
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		var node := MeshInstance3D.new()
		node.mesh = (part[0] as SurfaceTool).commit()
		node.material_override = paint
		parent.add_child(node)


func _build_cell(ground: SurfaceTool, side: SurfaceTool, column: int, row: int, color: Color, rim: Color, floor_y: float) -> void:
	var ring: Array[int] = [row * _wide + column, row * _wide + column + 1, (row + 1) * _wide + column + 1, (row + 1) * _wide + column]
	var points := PackedVector2Array()
	var cuts := PackedVector2Array()
	for index: int in 4:
		var here: int = ring[index]
		var next: int = ring[(index + 1) % 4]
		var at: Vector2 = _low + Vector2(here % _wide, here / _wide) * CELL
		if _edge[here] < 0.0:
			points.append(at)
		if (_edge[here] < 0.0) != (_edge[next] < 0.0):
			var to: Vector2 = _low + Vector2(next % _wide, next / _wide) * CELL
			var cut: Vector2 = at.lerp(to, _edge[here] / (_edge[here] - _edge[next]))
			points.append(cut)
			cuts.append(cut)
	if points.size() < 3:
		return
	for index: int in range(1, points.size() - 1):
		for corner: int in [0, index, index + 1] as Array[int]:
			var lean: Vector2 = slope(points[corner])
			var high: float = height(points[corner])
			ground.set_normal(Vector3(-lean.x, 1.0, -lean.y).normalized())
			ground.set_color(color.lightened(clampf(high * 0.22, 0.0, 0.3)).darkened(clampf(-high * 0.2, 0.0, 0.28)))
			ground.add_vertex(Vector3(points[corner].x, high, points[corner].y))
	if cuts.size() != 2:
		return
	var rows: Array[PackedVector3Array] = []
	var outs: Array[Vector3] = []
	for cut: Vector2 in cuts:
		var high: float = height(cut)
		var way: Vector2 = out(cut)
		var far: Vector2 = cut + way * RIM_WIDE
		rows.append(PackedVector3Array([Vector3(cut.x, high - 0.02, cut.y), Vector3(cut.x, high + RIM, cut.y),
				Vector3(far.x, high + RIM, far.y), Vector3(far.x, floor_y, far.y)]))
		outs.append(Vector3(way.x, 0.0, way.y))
	for step: int in 3:
		var normal: Array = [[-outs[0], -outs[1]], [Vector3.UP, Vector3.UP], outs][step]
		var paint: Color = [rim.darkened(0.08), rim.lightened(0.18), rim][step]
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)] as Array[Vector2i]:
			side.set_normal(normal[corner.x] as Vector3)
			side.set_color(paint if step != 2 or corner.y == 0 else paint.darkened(0.35))
			side.add_vertex(rows[corner.x][step + corner.y])
