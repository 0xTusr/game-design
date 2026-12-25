class_name TrekTrack
extends Node3D
## The floor of a big board: a toy track with raised edges, round tiles with a glossy middle, and the pictures lying on them.
## A tile that changes what it does turns over. All colours come from the theme. For show only.

const TILE: float = 0.84  # radius
const TOP: float = 0.07  # where feet and pictures are
## How long a tile takes to turn over, and how long the last one waits for the first.
const TURN: float = 0.7
const WAIT: float = 0.8
## Half a cut through the track, from the outside to the middle: how far out, how high, and whether it is the edge or the middle.
const CUT: Array[Array] = [[0.52, -0.065, true], [0.52, 0.005, true], [0.475, 0.04, true], [0.40, 0.04, true], [0.365, 0.012, false], [0.0, 0.012, false]]

var game: TrekBoard
var _rims: MultiMesh
var _tops: MultiMesh
var _signs: Array[MultiMeshInstance3D] = []
var _seen: PackedInt32Array = PackedInt32Array()  # what lies where on this screen
var _turning: Dictionary[int, float] = {}
var _before: Dictionary[int, int] = {}


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_track()
	_rims = _many(_lathe([Vector2(0.80, -0.065), Vector2(0.84, -0.045), Vector2(0.84, 0.03), Vector2(0.815, 0.07), Vector2(0.77, 0.088), Vector2(0.725, 0.082), Vector2(0.70, 0.055)]), _paint(0.42), true)
	_tops = _many(_lathe([Vector2(0.71, 0.045), Vector2(0.69, 0.062), Vector2(0.64, 0.068), Vector2(0.3, 0.072), Vector2(0.0, 0.073)]), _paint(0.22), true)
	for multi: MultiMesh in [_rims, _tops]:
		multi.instance_count = game.data.tiles.size()
	_seen = PackedInt32Array(range(game.data.tiles.size()))
	for tile: int in game.data.tiles.size():
		_put(tile, tile, 0.0)
	_lay_signs()


## Painted plastic whose colour comes with every corner or every copy.
func _paint(rough: float) -> StandardMaterial3D:
	var paint: StandardMaterial3D = Look.toy_material(Color.WHITE, rough)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.metallic_specular = 0.5
	return paint


func _many(mesh: Mesh, paint: Material, colors: bool) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = colors
	multi.mesh = mesh
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = paint
	add_child(node)
	return multi


## Turns a line of points (how far out, how high) into something round.
func _lathe(line: Array[Vector2]) -> ArrayMesh:
	const SIDES: int = 48
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in line.size():
		var along: Vector2 = line[mini(index + 1, line.size() - 1)] - line[maxi(index - 1, 0)]
		var out := Vector2(along.y, -along.x).normalized()
		for side: int in SIDES + 1:
			var turn: float = TAU * float(side) / float(SIDES)
			made.set_color(Color.WHITE)
			made.set_normal(Vector3(sin(turn) * out.x, out.y, cos(turn) * out.x))
			made.add_vertex(Vector3(sin(turn) * line[index].x, line[index].y, cos(turn) * line[index].x))
	for index: int in line.size() - 1:
		for side: int in SIDES:
			var a: int = index * (SIDES + 1) + side
			for corner: int in [a, a + SIDES + 1, a + 1, a + 1, a + SIDES + 1, a + SIDES + 2]:
				made.add_index(corner)
	return made.commit()


# ---- The track --------------------------------------------------------------------------------

func _build_track() -> void:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arrows: Array[Transform3D] = []
	for tile: TileNodeData in game.data.tiles:
		for next: int in tile.next:
			var to: Vector3 = game.data.tiles[next].at
			var steep: float = absf(to.y - tile.at.y)
			if steep < 0.05:
				_lay_strip(strip, tile.at, to)
			if steep < 0.2 or steep > 1.2:  # on the slide only arrows, on the stairs nothing
				_lay_arrows(arrows, tile.at, to)
	for shop: ShopDefinition in game.data.shops:  # a short path to the counter
		var at: Vector3 = game.data.tiles[shop.tile].at
		_lay_strip(strip, at, at + shop.offset)
	var node := MeshInstance3D.new()
	node.mesh = strip.commit()
	node.material_override = _paint(0.45)
	add_child(node)
	var arrow: MultiMesh = _many(_arrow(), Look.glow_material(game.data.theme.track_arrow, 0.25), false)
	arrow.instance_count = arrows.size()
	for index: int in arrows.size():
		arrow.set_instance_transform(index, arrows[index])


func _lay_strip(made: SurfaceTool, from: Vector3, to: Vector3) -> void:
	var ahead: Vector3 = (to - from).normalized()
	var side: Vector3 = ahead.cross(Vector3.UP).normalized()
	for hand: float in [1.0, -1.0]:
		for index: int in CUT.size() - 1:
			var a: Array = CUT[index]
			var b: Array = CUT[index + 1]
			var low: Vector3 = side * hand * (a[0] as float) + Vector3.UP * (a[1] as float)
			var high: Vector3 = side * hand * (b[0] as float) + Vector3.UP * (b[1] as float)
			var out: Vector3 = (high - low).cross(ahead).normalized() * hand
			if out.y < 0.0 or absf(out.y) < 0.01 and out.dot(side * hand) < 0.0:
				out = -out
			made.set_color(game.data.theme.track_edge if a[2] and (b[2] or index == 3) else game.data.theme.track)
			made.set_normal(out)
			var corners: Array[Vector3] = [from + low, to + low, to + high, from + low, to + high, from + high]
			if hand > 0.0:
				corners.reverse()
			for corner: Vector3 in corners:
				made.add_vertex(corner)


## Little arrows between two tiles, so everybody sees which way it goes.
func _lay_arrows(into: Array[Transform3D], from: Vector3, to: Vector3) -> void:
	var way: Vector3 = to - from
	var gap: float = way.length() - TILE * 2.0
	var many: int = maxi(roundi(gap / 0.55), 1)
	var facing := Basis.looking_at(way.normalized(), Vector3.UP)
	for index: int in many:
		into.append(Transform3D(facing, from + way.normalized() * (TILE + gap * (float(index) + 0.5) / float(many)) + facing.y * 0.022))


func _arrow() -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	made.set_normal(Vector3.UP)
	for hand: float in [1.0, -1.0]:
		var corners: Array[Vector3] = [Vector3(0.0, 0.0, -0.15), Vector3(0.23 * hand, 0.0, 0.07), Vector3(0.23 * hand, 0.0, 0.17), Vector3(0.0, 0.0, -0.15), Vector3(0.23 * hand, 0.0, 0.17), Vector3(0.0, 0.0, -0.04)]
		if hand < 0.0:
			corners.reverse()
		for corner: Vector3 in corners:
			made.add_vertex(corner)
	return made.commit()


# ---- Tiles ------------------------------------------------------------------------------------

## Tile `tile` shows what tile `like` of the file does, turned this far over (radians).
func _put(tile: int, like: int, turned: float) -> void:
	var it: TileNodeData = game.data.tiles[like]
	var up: float = absf(sin(turned)) * 0.9
	var where := Transform3D(Basis(Vector3.RIGHT, turned), game.data.tiles[tile].at + Vector3.UP * up)
	_rims.set_instance_transform(tile, where)
	_tops.set_instance_transform(tile, where)
	_rims.set_instance_color(tile, game.data.theme.tile_rim_double if it.times > 1 else game.data.theme.tile_rim)
	_tops.set_instance_color(tile, game.data.theme.tile_colors[it.kind])


## The pictures on the tiles, all of one kind in one go.
func _lay_signs() -> void:
	for old: MultiMeshInstance3D in _signs:
		old.queue_free()
	_signs.clear()
	for kind: int in game.data.theme.tile_signs.size():
		if game.data.theme.tile_signs[kind].is_empty():
			continue
		var spots: Array[Vector3] = []
		for tile: int in _seen.size():
			if game.data.tiles[_seen[tile]].kind == kind and not _turning.has(tile):
				spots.append(game.data.tiles[tile].at)
		if spots.is_empty():
			continue
		var toy: MeshInstance3D = RoomKit.prop(self, game.data.theme.tile_signs[kind], Vector3.ZERO)
		var multi: MultiMesh = _many(toy.mesh, toy.material_override, false)
		toy.queue_free()
		multi.instance_count = spots.size()
		for index: int in spots.size():
			multi.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.05), spots[index] + Vector3.UP * (TOP - 0.02)))
		_signs.append(get_child(-1) as MultiMeshInstance3D)


func _process(delta: float) -> void:
	if game.tile_is.size() == _seen.size() and game.tile_is != _seen:
		var place: int = 0
		var many: int = 0
		for tile: int in _seen.size():
			many += int(game.tile_is[tile] != _seen[tile])
		var at_once: bool = many > 12 or game.phase != Minigame.Phase.PLAYING  # back from a minigame, or somebody who came in later
		for tile: int in _seen.size():
			if game.tile_is[tile] == _seen[tile]:
				continue
			if at_once:
				_put(tile, game.tile_is[tile], 0.0)
			else:
				_before[tile] = _seen[tile]
				_turning[tile] = -WAIT * float(place) / float(many)
				place += 1
		_seen = game.tile_is.duplicate()
		_lay_signs()
	if _turning.is_empty():
		return
	for tile: int in _turning.keys():
		var was: float = _turning[tile]
		var now: float = was + delta / TURN
		_turning[tile] = now
		if now <= 0.0:
			continue
		if was <= 0.0:
			Sfx.play("whoosh", -12.0, randf_range(1.1, 1.4))
		if now >= 1.0:
			_turning.erase(tile)
			_put(tile, _seen[tile], 0.0)
			Fx.ring(self, game.data.tiles[tile].at + Vector3.UP * 0.1, game.data.theme.tile_colors[game.data.tiles[_seen[tile]].kind], 1.6, 0.4)
			Sfx.play("pop", -8.0, randf_range(0.9, 1.3))
			if _turning.is_empty():
				_lay_signs()
			continue
		# Half way round the other side comes up, already with its new colour.
		_put(tile, _before[tile] if now < 0.5 else _seen[tile], PI * now if now < 0.5 else PI * (now - 1.0))
