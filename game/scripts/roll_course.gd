class_name RollCourse
extends RefCounted
## A course for rolling balls, made from a list of pieces: every piece says how long it is, how it turns, how steep and
## how wide, where a wall is missing and what colour it has. Another list is another course.
## It knows its own shape (Road.look says where on the road a ball is), builds its own picture (build), and has nothing
## to do with the rules: those are in Rollaway.
##
## A piece: name, long (m), turn (degrees, above 0 to the right), down (% it falls, below 0 it climbs), half (half its width),
##   color. If you like: bank (degrees it leans into the bend), open ("l", "r", "lr": no wall there), gap (nothing to roll on),
##   strip (orange arrows that bring you to this speed), kick (a gap throws you up at its start), flag (a checkpoint at its start).
## A cut is a second road straight across, from the start of one piece to the end of another: from, to, half, look ("ruler" or
##   "pencils"), side (where it leaves the main road), rise and gap (a jump in the middle: how high its lip is, and from where to where).

const STEP: float = 0.5  # metres between two samples
const THICK: float = 0.5
const EDGE: float = 0.3  # the middle of a ball may be this far over an open edge before it drops
const WALL: float = 0.55
const CREAM := Color("fff6e6")
const DARK := Color("3a3350")
const ARROW := Color("ff9d2e")
const HAZARD := Color("f2554a")
const PENCILS: Array[Color] = [Color("ffc93c"), Color("56b9f7"), Color("ff7f6b")]


## One line through space with a width. The main road is one, and every cut.
class Road extends RefCounted:
	var at := PackedVector3Array()
	var way := PackedVector3Array()
	var right := PackedVector3Array()
	var up := PackedVector3Array()
	var half := PackedFloat32Array()
	var bend := PackedFloat32Array()  # radians a metre, above 0 to the right
	var gap := PackedByteArray()
	var left_wall := PackedByteArray()
	var right_wall := PackedByteArray()
	var paint := PackedColorArray()
	var strip := PackedFloat32Array()
	var long: float = 0.0
	var from: float = 0.0  # which stretch of the main road it replaces
	var to: float = 0.0
	var look_of: String = ""
	# What the last look() found.
	var spot: Vector3
	var ahead: Vector3
	var aside: Vector3
	var above: Vector3
	var along: float = 0.0
	var side: float = 0.0
	var high: float = 0.0
	var past: float = 0.0  # so far beyond the end (below 0: before the start)
	var index: int = 0

	func aim(s: float) -> void:
		along = clampf(s, 0.0, long - 0.01)
		index = int(along / STEP)
		var part: float = along / STEP - float(index)
		spot = at[index].lerp(at[index + 1], part)
		if gap[index] != gap[index + 1]:  # a lip is a sharp edge
			part = 0.0
		ahead = way[index].lerp(way[index + 1], part)
		aside = right[index].lerp(right[index + 1], part)
		above = up[index].lerp(up[index + 1], part)

	## Where is this point, seen from the road? `s` is where it was a moment ago.
	func look(point: Vector3, s: float, turns: int = 2) -> void:
		aim(s)
		for turn: int in turns:
			var off: Vector3 = point - spot
			aim(along + clampf(off.dot(ahead) / maxf(1.0 - bend[index] * off.dot(aside), 0.35), -3.0, 3.0))
		var rest: Vector3 = point - spot
		side = rest.dot(aside)
		high = rest.dot(above)
		past = rest.dot(ahead)

	func wide() -> float:
		return half[index]

	func to_main(s: float) -> float:
		return from + (to - from) * s / long

	func from_main(s: float) -> float:
		return clampf((s - from) / (to - from), 0.0, 1.0) * long


var roads: Array[Road] = []
var main: Road
## Name of a piece -> where it starts.
var starts: Dictionary[String, float] = {}
## Checkpoints, in metres along the main road.
var flags: PackedFloat32Array = []
## Lips of ramps: [road, metres along it, how much it throws you up].
var lips: Array[Vector3] = []
## Where the posts that carry it stand: top, and how high.
var posts: PackedVector3Array = []


func _init(pieces: Array[Dictionary], cuts: Array[Dictionary], start: Vector3, heading: float) -> void:
	main = Road.new()
	roads.append(main)
	_lay_main(pieces, start, heading)
	for cut: Dictionary in cuts:
		_lay_cut(cut)
	_find_posts()


# ---- The shape ----------------------------------------------------------------------------

func _lay_main(pieces: Array[Dictionary], start: Vector3, heading: float) -> void:
	var slope := PackedFloat32Array()
	var bank := PackedFloat32Array()
	for piece: Dictionary in pieces:
		var steps: int = maxi(roundi((piece["long"] as float) / STEP), 1)
		var here: float = float(slope.size()) * STEP
		starts[piece["name"]] = here
		if piece.has("flag"):
			flags.append(here)
		if piece.has("kick"):
			lips.append(Vector3(0.0, here, piece["kick"] as float))
		var turn: float = deg_to_rad(piece["turn"] as float)
		var open: String = piece.get("open", "")
		for step: int in steps:
			main.bend.append(turn / (float(steps) * STEP))
			main.half.append(piece["half"] as float)
			main.gap.append(int(piece.has("gap")))
			main.left_wall.append(int(not open.contains("l") and not piece.has("gap")))
			main.right_wall.append(int(not open.contains("r") and not piece.has("gap")))
			main.paint.append(Color(piece["color"] as String))
			main.strip.append(piece.get("strip", 0.0) as float)
			slope.append((piece["down"] as float) / 100.0)
			bank.append(deg_to_rad(piece.get("bank", 0.0) as float) * signf(turn))
	main.bend = _smooth(main.bend, 24)
	main.half = _smooth(main.half, 12)
	slope = _smooth(slope, 24, main.gap)
	bank = _smooth(bank, 60)
	var at: Vector3 = start
	var yaw: float = deg_to_rad(heading)
	for index: int in slope.size() + 1:
		var last: int = mini(index, slope.size() - 1)
		var flat: float = sqrt(1.0 - slope[last] * slope[last])
		var way := Vector3(sin(yaw) * flat, -slope[last], -cos(yaw) * flat)
		var aside := Vector3(cos(yaw), 0.0, sin(yaw)).rotated(way, bank[last])
		main.at.append(at)
		main.way.append(way)
		main.right.append(aside)
		main.up.append(aside.cross(way).normalized())
		at += way * STEP
		yaw += main.bend[last] * STEP
	_finish_road(main)


## The last sample twice, so every place has a next one.
func _finish_road(road: Road) -> void:
	road.long = float(road.at.size() - 1) * STEP
	while road.half.size() < road.at.size():
		var last: int = road.half.size() - 1
		road.half.append(road.half[last])
		road.bend.append(road.bend[last])
		road.gap.append(road.gap[last])
		road.left_wall.append(road.left_wall[last])
		road.right_wall.append(road.right_wall[last])
		road.paint.append(road.paint[last])
		road.strip.append(road.strip[last])


## Nothing changes at once. `hard`: where this changes, the two sides keep their own values.
func _smooth(values: PackedFloat32Array, times: int, hard: PackedByteArray = []) -> PackedFloat32Array:
	var now: PackedFloat32Array = values.duplicate()
	var count: int = now.size()
	for turn: int in times:
		var before: PackedFloat32Array = now.duplicate()
		for index: int in count:
			var last: int = maxi(index - 1, 0)
			var next: int = mini(index + 1, count - 1)
			if not hard.is_empty():
				last = last if hard[last] == hard[index] else index
				next = next if hard[next] == hard[index] else index
			now[index] = before[index] * 0.5 + (before[last] + before[next]) * 0.25
	return now


func _lay_cut(cut: Dictionary) -> void:
	var road := Road.new()
	road.look_of = cut["look"]
	road.from = starts[cut["from"]]
	road.to = starts[cut["to"]]
	var out: float = cut.get("side", 0.0)
	main.aim(road.from)
	var a: Vector3 = main.spot + main.aside * out + main.above * 0.05
	var a_way: Vector3 = main.ahead
	main.aim(road.to)
	var b: Vector3 = main.spot + main.aside * out + main.above * 0.05
	var b_way: Vector3 = main.ahead
	var far: float = a.distance_to(b)
	var gap: Vector2 = cut.get("gap", Vector2(-1.0, -1.0))
	var rise: float = cut.get("rise", 0.0)
	var steps: int = roundi(far * 1.01 / STEP)
	for index: int in steps + 1:
		var part: float = float(index) / float(steps)
		var s: float = part * far
		var spot: Vector3 = a.bezier_interpolate(a + a_way * far / 3.0, b - b_way * far / 3.0, b, part)
		if s <= gap.x:
			spot.y += rise * pow(clampf(1.0 - (gap.x - s) / 7.0, 0.0, 1.0), 1.6)
		elif s < gap.y:
			spot.y += rise * (1.0 - (s - gap.x) / (gap.y - gap.x))
		road.at.append(spot)
		if index == steps:
			break
		road.half.append(cut["half"] as float)
		road.bend.append(0.0)
		road.gap.append(int(s >= gap.x and s < gap.y))
		road.left_wall.append(0)
		road.right_wall.append(0)
		road.paint.append(Color.WHITE)
		road.strip.append((cut.get("strip", 0.0) as float) if gap.x - s < 6.0 and gap.x > s else 0.0)
	_finish_road(road)
	# Where it lies on the main road it lies on top of it.
	for index: int in road.at.size():
		var s: float = float(index) * STEP
		if s < 14.0 or s > road.long - 14.0:
			main.look(road.at[index], road.from + s if s < 14.0 else road.to + s - road.long, 5)
			if absf(main.side) < main.wide() + 0.6 and main.high < 0.06 and main.high > -1.5:
				road.at[index] += main.above * (0.06 - main.high)
	for index: int in road.at.size():
		var first: int = mini(index, road.at.size() - 2)
		var way: Vector3 = (road.at[first + 1] - road.at[first]).normalized()
		var aside: Vector3 = way.cross(Vector3.UP).normalized()
		road.way.append(way)
		road.right.append(aside)
		road.up.append(aside.cross(way).normalized())
	if cut.has("kick"):
		lips.append(Vector3(float(roads.size()), float(road.gap.find(1)) * STEP, cut["kick"] as float))
	roads.append(road)
	# The main road has no wall where the cut leaves it and comes back.
	for index: int in range(int(road.from / STEP) - 3, int(road.to / STEP) + 4):
		for side: float in [-1.0, 1.0]:
			var wall: Vector3 = main.at[index] + main.right[index] * side * main.half[index]
			road.look(wall, road.from_main(float(index) * STEP), 6)
			if absf(road.side) < road.half[0] + 1.0 and absf(road.high) < 1.6 and absf(road.past) < 1.5:
				if side < 0.0:
					main.left_wall[index] = 0
				else:
					main.right_wall[index] = 0


## A place on a road. In front of a cut and behind it the main road goes on.
func spot_at(road_index: int, s: float, side: float = 0.0, above: float = 0.0) -> Vector3:
	var road: Road = roads[road_index]
	if road_index > 0 and s < 0.0:
		return spot_at(0, road.from + s, side, above)
	if road_index > 0 and s > road.long:
		return spot_at(0, road.to + s - road.long, side, above)
	road.aim(s)
	return road.spot + road.aside * side + road.above * above


func way_at(road_index: int, s: float) -> Vector3:
	spot_at(road_index, s)
	var road: Road = roads[road_index]
	return main.ahead if road_index > 0 and (s < 0.0 or s > road.long) else road.ahead


## The nearest gap ahead on this road, in metres. Far away when there is none.
func to_gap(road: Road, s: float) -> float:
	for index: int in range(int(s / STEP), mini(int(s / STEP) + 40, road.gap.size())):
		if road.gap[index] == 1:
			return maxf(float(index) * STEP - s, 0.0)
	return 100.0


## Posts from the floor (height 0) to the road, wherever they do not stand in the way of a lower stretch.
func _find_posts() -> void:
	for road: Road in roads:
		var s: float = 4.0
		while s < road.long - 1.0:
			var found: bool = false
			for shift: float in [0.0, 1.5, -1.5, 3.0, -3.0]:
				road.aim(s + shift)
				var wide: float = road.wide()
				if road.gap[road.index] == 1 or found:
					continue
				for side: float in ([0.0] if road != main else [0.0, -wide - 0.25, wide + 0.25]) as Array[float]:
					var top: Vector3 = road.spot + road.aside * side - road.above * (THICK if side == 0.0 else 0.25)
					if top.y > 0.8 and _is_clear(top):
						posts.append(top)
						found = true
						break
			s += 9.0


func _is_clear(top: Vector3) -> bool:
	for road: Road in roads:
		for index: int in range(0, road.at.size(), 2):
			var at: Vector3 = road.at[index]
			if at.y < top.y - 1.4 and Vector2(at.x - top.x, at.z - top.z).length() < road.half[index] + 1.3:
				return false
	return true


# ---- The picture --------------------------------------------------------------------------

## Collects coloured squares for one mesh.
class Weld extends RefCounted:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	func triangle(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, color: Color) -> void:
		if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:  # seen from outside the corners go round with the clock
			points.append_array([a, c, b])
			normals.append_array([na, nc, nb])
		else:
			points.append_array([a, b, c])
			normals.append_array([na, nb, nc])
		colors.append_array([color, color, color])

	## a and b on one side, c and d opposite: a-c, b-d.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, from: Vector3, to: Vector3, color: Color) -> void:
		triangle(a, b, c, from, to, from, color)
		triangle(c, b, d, from, to, to, color)

	func node() -> MeshInstance3D:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var found := MeshInstance3D.new()
		found.mesh = mesh
		return found


static func paint_for_all() -> StandardMaterial3D:
	var paint: StandardMaterial3D = Look.toy_material(Color.WHITE, 0.6)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return paint


func build(parent: Node3D) -> void:
	var paint: StandardMaterial3D = paint_for_all()
	for road: Road in roads:
		var rows := PackedInt32Array()
		for index: int in road.at.size() - 1:
			if index % 2 == 0 or index > 0 and road.gap[index] != road.gap[index - 1] or index == road.at.size() - 2:
				rows.append(index)
		rows[rows.size() - 1] = road.at.size() - 1
		# In lengths of about 60 m, so what is behind the camera is not drawn.
		for first: int in range(0, rows.size() - 1, 60):
			var weld := Weld.new()
			for row: int in range(first, mini(first + 60, rows.size() - 1)):
				if road == main:
					_draw_main(weld, rows[row], rows[row + 1], row)
				else:
					_draw_cut(weld, road, rows[row], rows[row + 1], row)
			if weld.points.is_empty():
				continue
			var node: MeshInstance3D = weld.node()
			node.material_override = paint
			parent.add_child(node)
	_draw_posts(parent, paint)


## One stretch of a shape that is the same all along: [side, height] of its corners, and a colour for each of its faces.
## The corners go round with the clock, seen the way you roll. `mirror` -1: the other way round.
func _extrude(weld: Weld, road: Road, from: int, to: int, shape: PackedVector2Array, colors: Array[Color], mirror: float = 1.0) -> void:
	var end: int = to - 1 if road.gap[from] != road.gap[to] else to  # the way it leans before a lip, not behind it
	for face: int in shape.size() - 1:
		var a: Vector2 = shape[face]
		var b: Vector2 = shape[face + 1]
		var out: Vector2 = Vector2(a.y - b.y, b.x - a.x).normalized() * mirror
		var na: Vector3 = road.right[from] * out.x + road.up[from] * out.y
		var nb: Vector3 = road.right[end] * out.x + road.up[end] * out.y
		weld.quad(road.at[from] + road.right[from] * a.x + road.up[from] * a.y, road.at[to] + road.right[end] * a.x + road.up[end] * a.y,
				road.at[from] + road.right[from] * b.x + road.up[from] * b.y, road.at[to] + road.right[end] * b.x + road.up[end] * b.y, na, nb, colors[face])
	if shape[0] != shape[shape.size() - 1]:  # a curb: see _cap_curb
		return
	# The ends of a road that stops in the air.
	for cap: Array in [[from, from, from > 0 and road.gap[from - 1] == 1 or from == 0], [to, end, road.gap[to] == 1 or to == road.at.size() - 1]]:
		if not cap[2] as bool:
			continue
		var spot: Vector3 = road.at[cap[0] as int]
		var way: Vector3 = road.way[cap[1] as int] * (-1.0 if (cap[0] as int) == from else 1.0)
		var corners := PackedVector3Array()
		for corner: Vector2 in shape:
			corners.append(spot + road.right[cap[1] as int] * corner.x + road.up[cap[1] as int] * corner.y)
		for corner: int in range(1, corners.size() - 1):
			weld.triangle(corners[0], corners[corner], corners[corner + 1], way, way, way, colors[0])


func _draw_main(weld: Weld, from: int, to: int, row: int) -> void:
	if main.gap[from] == 1:
		return
	var wide: float = main.half[from]
	var base: Color = main.paint[from]
	var strip: bool = main.strip[from] > 0.0
	var top: Color = base if row / 2 % 2 == 0 else base.lightened(0.13)
	if strip:
		top = Color("fbe3b4") if row % 2 == 0 else Color("f7d596")
	var under: Color = base.darkened(0.28)
	var left: bool = main.left_wall[from] == 1
	var right: bool = main.right_wall[from] == 1
	var line: Color = HAZARD if row % 2 == 0 else CREAM
	_extrude(weld, main, from, to, [Vector2(-wide, -THICK), Vector2(-wide, 0.0), Vector2(-wide + 0.4, 0.0), Vector2(wide - 0.4, 0.0),
			Vector2(wide, 0.0), Vector2(wide, -THICK), Vector2(-wide, -THICK)],
			[under, CREAM if left else line, top, CREAM if right else line, under, under.darkened(0.15)])
	var curb: Color = Brand.shade(base, 0.18) if row / 2 % 2 == 0 else CREAM
	for side: float in [-1.0, 1.0]:
		if (left if side < 0.0 else right):
			_extrude(weld, main, from, to, [Vector2(side * (wide - 0.06), 0.0), Vector2(side * (wide - 0.06), WALL - 0.14), Vector2(side * (wide + 0.08), WALL),
					Vector2(side * (wide + 0.28), WALL), Vector2(side * (wide + 0.42), WALL - 0.14), Vector2(side * (wide + 0.42), -THICK)],
					[curb, curb.lightened(0.12), curb.lightened(0.2), curb.lightened(0.12), curb], side)
			_cap_curb(weld, from, to, side, wide, curb)
	if strip and row % 2 == 0:
		for side: float in [-1.0, 1.0]:
			_chevron(weld, main, float(from) * STEP + 0.75, side, wide * 0.42, ARROW)


## A wall that begins or ends has a flat front.
func _cap_curb(weld: Weld, from: int, to: int, side: float, wide: float, color: Color) -> void:
	var walls: PackedByteArray = main.left_wall if side < 0.0 else main.right_wall
	for end: Array in [[from, from == 0 or walls[from - 1] == 0, -1.0], [to, walls[to] == 0 or to == main.at.size() - 1, 1.0]]:
		if not end[1] as bool:
			continue
		var index: int = maxi((end[0] as int) - (1 if (end[2] as float) > 0.0 else 0), 0)
		var spot: Vector3 = main.at[end[0] as int]
		var out: Vector3 = main.right[index] * side
		var way: Vector3 = main.way[index] * (end[2] as float)
		var rise: Vector3 = main.up[index]
		weld.quad(spot + out * (wide - 0.06) - rise * THICK, spot + out * (wide + 0.42) - rise * THICK,
				spot + out * (wide - 0.06) + rise * WALL, spot + out * (wide + 0.42) + rise * WALL, way, way, color)


## Half of a big arrow that lies on the road and points along it.
func _chevron(weld: Weld, road: Road, s: float, side: float, wide: float, color: Color) -> void:
	road.aim(s)
	var up: Vector3 = road.above
	var tip: Vector3 = road.spot + road.ahead * 0.7 + up * 0.025
	var out: Vector3 = road.spot + road.aside * side * wide - road.ahead * 0.45 + up * 0.025
	weld.quad(tip, tip - road.ahead * 0.62, out, out - road.ahead * 0.62, up, up, color)


func _draw_cut(weld: Weld, road: Road, from: int, to: int, row: int) -> void:
	if road.gap[from] == 1:
		return
	var wide: float = road.half[from]
	if road.look_of == "ruler":
		var wood := Color("f6cf7a")
		_extrude(weld, road, from, to, [Vector2(-wide, -0.22), Vector2(-wide, 0.0), Vector2(wide, 0.0), Vector2(wide, -0.22), Vector2(-wide, -0.22)],
				[wood.darkened(0.2), wood, wood.darkened(0.2), wood.darkened(0.3)])
		for half: int in 2:  # a line every half metre, every fourth one longer
			road.aim(float(from + half) * STEP)
			var much: float = 0.75 if (from + half) % 4 == 0 else 0.4
			for side: float in [-1.0, 1.0]:
				var a: Vector3 = road.spot + road.aside * side * wide + road.above * 0.012
				var b: Vector3 = a - road.aside * side * much
				weld.quad(a, a + road.ahead * 0.07, b, b + road.ahead * 0.07, road.above, road.above, DARK)
		return
	# Pencils side by side, six-sided, laid end to end.
	var each: float = wide * 2.0 / float(PENCILS.size())
	for index: int in PENCILS.size():
		var middle: float = -wide + each * (float(index) + 0.5)
		var color: Color = PENCILS[index]
		var tail: bool = road.gap[to] == 1 or road.gap[maxi(from - 1, 0)] == 1
		if tail:
			color = Color("ffb0b8")
		elif road.strip[from] > 0.0:
			color = color.lightened(0.25) if row % 2 == 0 else color
		_extrude(weld, road, from, to, [Vector2(middle - each * 0.5, -0.2), Vector2(middle - each * 0.25, 0.0), Vector2(middle + each * 0.25, 0.0),
				Vector2(middle + each * 0.5, -0.2), Vector2(middle + each * 0.25, -0.42), Vector2(middle - each * 0.25, -0.42), Vector2(middle - each * 0.5, -0.2)],
				[color.darkened(0.12), color, color.darkened(0.12), color.darkened(0.25), color.darkened(0.3), color.darkened(0.25)])
	if road.strip[from] > 0.0:
		for side: float in [-1.0, 1.0]:
			_chevron(weld, road, float(from) * STEP + 0.6, side, wide * 0.7, ARROW)


func _draw_posts(parent: Node3D, paint: Material) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.3
	tube.bottom_radius = 0.3
	tube.height = 1.0
	tube.radial_segments = 12
	tube.rings = 1
	var foot := CylinderMesh.new()
	foot.top_radius = 0.5
	foot.bottom_radius = 0.95
	foot.height = 0.6
	foot.radial_segments = 12
	foot.rings = 1
	var collar := CylinderMesh.new()
	collar.top_radius = 0.62
	collar.bottom_radius = 0.36
	collar.height = 0.7
	collar.radial_segments = 12
	collar.rings = 1
	var colors: Array[Color] = [Color("ffe08a"), Color("bfe3ff"), Color("ffc4b0"), Color("c9f0cf")]
	for kind: int in 3:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = [tube, foot, collar][kind] as Mesh
		many.instance_count = posts.size()
		for index: int in posts.size():
			var top: Vector3 = posts[index]
			var place := Transform3D(Basis.from_scale(Vector3(1.0, top.y, 1.0)), Vector3(top.x, top.y / 2.0, top.z))
			if kind > 0:
				place = Transform3D(Basis.IDENTITY, Vector3(top.x, 0.3 if kind == 1 else top.y - 0.3, top.z))
			many.set_instance_transform(index, place)
			many.set_instance_color(index, colors[index % 4] if kind == 0 else colors[index % 4].darkened(0.2))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = paint
		parent.add_child(node)
