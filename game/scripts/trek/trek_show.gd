class_name TrekShow
extends Node3D
## Draws a big board on every machine from what TrekBoard says: tiles, ways, the light with the rocket parts, shops, dice, traps
## and what flies through the air. It never changes a rule or a number.

const CREAM := Color("fff3d6")
const GOLD := Color("ffe08a")
const SIGNS: PackedStringArray = ["", "+", "-", "?", "VS", "", "SHOP"]
const TILE: float = 0.98  # radius
const DIE_AT: float = 2.7

var game: TrekBoard
var hud: TrekHud
var _clock: float = 0.0
var _goals: Array[Node3D] = []
var _traps: Dictionary[int, Node3D] = {}
var _dice: Array[Node3D] = []
var _number: Label3D
var _arrows: Array[Node3D] = []
var _seen_event: int = 0
var _popups: Dictionary[int, int] = {}
var _rockets: Dictionary[int, Node3D] = {}
var _smoke_clock: float = 0.0
var _sun: Array[Light3D] = []
var _energy: Array[float] = []
var _dim: float = 1.0
var _said: String = ""
var _last_tile: int = -1


func _ready() -> void:
	_build_ways()
	_build_tiles()
	for index: int in 3:
		var die: Node3D = RoomKit.prop(self, "die", Vector3.ZERO, 0.0, 0.5)
		die.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		die.visible = false
		_dice.append(die)
	_number = words("", 190, CREAM, self)
	for index: int in 2:
		_arrows.append(_build_arrow())


func setup() -> void:
	hud = TrekHud.new()
	hud.game = game
	add_child(hud)
	for node: Node in game.find_children("*", "Light3D", true, false):
		_sun.append(node as Light3D)
		_energy.append((node as Light3D).light_energy)


# ---- The board --------------------------------------------------------------------------------

## A dotted line from every tile to the next.
func _build_ways() -> void:
	var dots: Array[Transform3D] = []
	for tile: TileNodeData in game.data.tiles:
		for next: int in tile.next:
			var way: Vector3 = game.data.tiles[next].at - tile.at
			var pieces: int = maxi(int((way.length() - TILE * 2.0) / 0.42), 1)
			for piece: int in pieces:
				var share: float = (TILE + (way.length() - TILE * 2.0) * (float(piece) + 0.5) / float(pieces)) / way.length()
				dots.append(Transform3D(Basis.IDENTITY, tile.at + way * share + Vector3(0.0, 0.02, 0.0)))
	var dot := CylinderMesh.new()
	dot.top_radius = 0.11
	dot.bottom_radius = 0.13
	dot.height = 0.05
	dot.radial_segments = 14
	_many(dot, dots, Look.toy_material(CREAM, 0.6))


## Round tiles: a cream rim and a coloured top, all of one colour in one go.
func _build_tiles() -> void:
	var rims: Array[Transform3D] = []
	var tops: Array[Array] = []
	for kind: int in TileNodeData.Kind.size():
		tops.append([] as Array[Transform3D])
	for index: int in game.data.tiles.size():
		var tile: TileNodeData = game.data.tiles[index]
		rims.append(Transform3D(Basis.IDENTITY, tile.at + Vector3(0.0, -0.02, 0.0)))
		(tops[tile.kind] as Array[Transform3D]).append(Transform3D(Basis.IDENTITY, tile.at + Vector3(0.0, 0.0, 0.0)))
		var text: String = SIGNS[tile.kind]
		if tile.kind == TileNodeData.Kind.GAIN or tile.kind == TileNodeData.Kind.LOSS:
			text += str((game.data.gain if tile.kind == TileNodeData.Kind.GAIN else game.data.loss) * tile.times)
		if not text.is_empty():
			var label := Label3D.new()
			label.text = text
			label.font = load(BoardShow.FONT)
			label.font_size = 96 if text.length() < 3 else 52
			label.outline_size = 0
			label.pixel_size = 0.0076
			label.modulate = Color(1.0, 1.0, 1.0, 0.95) if tile.kind != TileNodeData.Kind.EVENT else Color(0.45, 0.25, 0.05, 0.9)
			label.rotation_degrees.x = -90.0
			label.position = tile.at + Vector3(0.0, 0.066, 0.0)
			add_child(label)
		if tile.kind == TileNodeData.Kind.ITEM:
			_build_star(tile.at + Vector3(0.0, 0.066, 0.0))
		if tile.kind == TileNodeData.Kind.SHOP:
			_build_shop(index)
		if tile.toll > 0:
			_build_gate(index)
	_many(_disc(TILE, 0.12), rims, Look.toy_material(CREAM, 0.6))
	for kind: int in tops.size():
		if not (tops[kind] as Array).is_empty():
			_many(_disc(TILE - 0.17, 0.12), tops[kind] as Array[Transform3D], Look.toy_material(game.data.theme.tile_colors[kind], 0.5))


func _disc(radius: float, height: float) -> CylinderMesh:
	var disc := CylinderMesh.new()
	disc.top_radius = radius - 0.03
	disc.bottom_radius = radius
	disc.height = height
	disc.radial_segments = 36
	disc.rings = 1
	return disc


func _many(mesh: Mesh, spots: Array[Transform3D], paint: Material) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = spots.size()
	for index: int in spots.size():
		many.set_instance_transform(index, spots[index])
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = paint
	add_child(node)


func _build_star(at: Vector3) -> void:
	var star := SurfaceTool.new()
	star.begin(Mesh.PRIMITIVE_TRIANGLES)
	star.set_normal(Vector3.UP)
	for corner: int in 10:
		for step: int in [0, 1, 2] as Array[int]:
			if step == 0:
				star.add_vertex(Vector3.ZERO)
				continue
			var spoke: int = (corner + step - 1) % 10
			var reach: float = 0.46 if spoke % 2 == 0 else 0.21
			star.add_vertex(Vector3(sin(TAU * float(spoke) / 10.0) * reach, 0.0, -cos(TAU * float(spoke) / 10.0) * reach))
	var shape := MeshInstance3D.new()
	shape.mesh = star.commit()
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.albedo_color = Color(0.93, 0.9, 1.0)
	shape.material_override = white
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.position = at
	add_child(shape)


## Beside the way, on the side away from the camera.
func _aside(tile: int, far: float) -> Vector3:
	var at: Vector3 = game.data.tiles[tile].at
	var to: Vector3 = game.data.tiles[game.data.tiles[tile].next[0]].at - at
	var side: Vector3 = Vector3(to.z, 0.0, -to.x).normalized()
	if side.z > 0.05 or absf(side.z) <= 0.05 and side.x * at.x < 0.0:
		side = -side
	return at + side * far


## A little stall: a crate with a striped roof.
func _build_shop(tile: int) -> void:
	var stall := Node3D.new()
	stall.position = _aside(tile, 1.75)
	add_child(stall)
	var color: Color = game.data.theme.tile_colors[TileNodeData.Kind.SHOP]
	Look.add_box(stall, Vector3(1.7, 0.8, 0.8), Vector3(0.0, 0.4, 0.0), Color("8a5f45"), false)
	Look.add_box(stall, Vector3(1.85, 0.1, 0.95), Vector3(0.0, 0.84, 0.0), CREAM, false)
	for side: float in [-1.0, 1.0]:
		Look.add_box(stall, Vector3(0.09, 1.0, 0.09), Vector3(0.8 * side, 1.35, -0.3), CREAM, false)
	for stripe: int in 5:
		var roof: Node3D = Look.add_box(stall, Vector3(0.4, 0.09, 1.15), Vector3(-0.8 + 0.4 * float(stripe), 1.9, 0.0), color if stripe % 2 == 0 else CREAM, false)
		roof.rotation_degrees.x = 16.0
	RoomKit.prop(stall, "soda", Vector3(-0.45, 0.89, 0.0), 0.0, 0.32)
	RoomKit.prop(stall, "banana", Vector3(0.05, 0.89, 0.05), 40.0, 0.6)
	RoomKit.prop(stall, "gear", Vector3(0.5, 0.89, 0.0), 0.0, 0.25)


func _build_gate(tile: int) -> void:
	var at: Vector3 = game.data.tiles[tile].at
	for side: float in [-1.0, 1.0]:
		Look.add_box(self, Vector3(0.22, 1.5, 0.22), at + Vector3(1.25 * side, 0.75, 0.0), Color("e8574f"), false)
		Look.add_box(self, Vector3(0.24, 0.3, 0.24), at + Vector3(1.25 * side, 0.85, 0.0), CREAM, false)
	var fare: Label3D = words(str(game.data.tiles[tile].toll), 90, GOLD, self)
	fare.position = at + Vector3(1.25, 2.0, 0.0)


func _build_arrow() -> Node3D:
	var arrow := Node3D.new()
	arrow.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var shape := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(1.0, 0.9, 0.22)
	shape.mesh = prism
	shape.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	shape.material_override = Look.glow_material(GOLD, 0.8)
	arrow.add_child(shape)
	arrow.visible = false
	add_child(arrow)
	return arrow


func words(text: String, size: int, color: Color, parent: Node3D) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = load(BoardShow.FONT)
	label.font_size = size
	label.outline_size = 26
	label.pixel_size = 0.0068
	label.modulate = color
	label.outline_modulate = BoardShow.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(label)
	return label


## The light: a ring, a beam you see from everywhere, and what is for sale in it.
func _build_goal() -> Node3D:
	var goal := Node3D.new()
	goal.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(goal)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.0
	ring.outer_radius = 1.2
	ring.rings = 40
	ring.ring_segments = 8
	var glow := MeshInstance3D.new()
	glow.mesh = ring
	glow.material_override = Look.glow_material(game.data.theme.light, 1.5)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position.y = 0.12
	goal.add_child(glow)
	var beam := CylinderMesh.new()
	beam.top_radius = 1.0
	beam.bottom_radius = 1.0
	beam.height = 9.0
	beam.cap_top = false
	beam.cap_bottom = false
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.albedo_color = Color(game.data.theme.light, 0.2)
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	var column := MeshInstance3D.new()
	column.mesh = beam
	column.material_override = light
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	column.position.y = 4.5
	goal.add_child(column)
	var toy: Node3D = RoomKit.prop(goal, game.data.theme.goal_model, Vector3(0.0, 2.2, 0.0), 0.0, 0.5, 0.0, Vector3.ZERO, 0.25)
	toy.name = "Toy"
	var tag: Label3D = words("", 90, GOLD, goal)
	tag.position = Vector3(1.4, 2.6, 0.0)
	tag.name = "Price"
	return goal


# ---- Every frame ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if hud == null:
		return
	_clock += delta
	_draw_goals(delta)
	_draw_traps()
	_draw_dice(delta)
	_draw_arrows()
	_draw_tags()
	_draw_light(delta)
	if game.turns.state == TurnManager.State.LAUNCH:
		_draw_rockets(delta)
	for event: Array in game.events:
		if (event[0] as int) > _seen_event:
			_seen_event = event[0]
			_play(event[1] as int, event[2] as int, event[3] as String)
	_say()


func _draw_goals(delta: float) -> void:
	while _goals.size() < game.goals.size():
		_goals.append(_build_goal())
	for index: int in game.goals.size():
		var node: Node3D = _goals[index]
		var tile: int = game.goals[index]
		node.visible = tile >= 0 and not game.dark and game.turns.state < TurnManager.State.AWARDS
		if tile < 0:
			continue
		var at: Vector3 = game.data.tiles[tile].at
		if node.position.distance_to(at) > 0.5:
			node.position = at
			node.scale = Vector3.ONE * 0.05
			if node.visible:
				Fx.ring(self, at, game.data.theme.light, 3.0, 0.7)
				Fx.burst(self, at + Vector3.UP, game.data.theme.light, 22, 8.0)
				Sfx.play("select", -4.0)
		node.scale = node.scale.lerp(Vector3.ONE, 1.0 - exp(-6.0 * delta))
		(node.get_node("Price") as Label3D).text = str(game.price())
		var toy: Node3D = node.get_node("Toy") as Node3D
		toy.rotation.y += 1.6 * delta
		toy.position.y = 2.2 + 0.14 * sin(_clock * 2.4)


func _draw_traps() -> void:
	for tile: int in _traps.keys():
		if not game.traps.has(tile):
			_traps[tile].queue_free()
			_traps.erase(tile)
	for tile: int in game.traps:
		if not _traps.has(tile):
			_traps[tile] = RoomKit.prop(self, game.data.theme.trap_model, game.data.tiles[tile].at + Vector3(0.25, 0.06, 0.3), float(tile) * 40.0, 1.15)


func _draw_dice(delta: float) -> void:
	var alien: Alien = game.alien_of(game.turns.whose())
	var state: TurnManager.State = game.turns.state
	var spinning: bool = state == TurnManager.State.SPIN and game.die_shown.is_empty() or state == TurnManager.State.READY
	var many: int = maxi(game._dice_now, 1)
	var show: bool = alien != null and game.phase == Minigame.Phase.PLAYING
	for index: int in _dice.size():
		_dice[index].visible = show and spinning and index < many
		if not _dice[index].visible:
			continue
		var head: Vector3 = alien.picture_position()
		_dice[index].position = head + Vector3((float(index) - float(many - 1) * 0.5) * 1.0, DIE_AT + 0.08 * sin(_clock * 5.0 + float(index)), 0.0)
		_dice[index].rotation += Vector3(7.0, 5.0 + float(index), 3.0) * delta * (1.0 if state == TurnManager.State.SPIN else 0.25)
	var walking: bool = state in [TurnManager.State.WALK, TurnManager.State.FORK, TurnManager.State.SHOP]
	_number.visible = show and (state == TurnManager.State.SPIN and not game.die_shown.is_empty() or walking and game.steps > 0)
	if _number.visible:
		_number.text = str(game.steps)
		_number.position = alien.picture_position() + Vector3(0.0, 2.5, 0.0)
		var pop: float = clampf((game.turns.left - game.number_seconds / game.turns.pace + 0.18) / 0.18, 0.0, 1.0) if state == TurnManager.State.SPIN else 0.0
		_number.scale = Vector3.ONE * (1.0 + 0.7 * pop)
	var on: int = game.tile_of.get(game.turns.whose(), -1) as int
	if on != _last_tile:
		_last_tile = on
		if state == TurnManager.State.WALK:
			Sfx.play("tick", -9.0, 1.0 + 0.03 * float(12 - mini(game.steps, 12)))


func _draw_arrows() -> void:
	var fork: bool = game.menu == TurnManager.Menu.FORK and game.turns.state == TurnManager.State.FORK
	var from: int = game.tile_of.get(game.turns.whose(), 0) as int
	for index: int in _arrows.size():
		_arrows[index].visible = fork and index < game.choices.size()
		if not _arrows[index].visible:
			continue
		var at: Vector3 = game.data.tiles[from].at
		var to: Vector3 = game.data.tiles[game.data.tiles[from].next[index]].at
		var way: Vector3 = (to - at).normalized()
		var mine: bool = index == game.cursor
		_arrows[index].position = at + way * (1.75 + (0.18 * sin(_clock * 8.0) if mine else 0.0)) + Vector3.UP * 0.55
		_arrows[index].rotation.y = atan2(-way.x, -way.z)
		_arrows[index].scale = Vector3.ONE * (1.5 if mine else 0.9)


func _draw_tags() -> void:
	for seat: int in game.here():
		var alien: Alien = game.alien_of(seat)
		var mine: bool = alien.is_mine() and not Session.is_bot(seat)
		alien.set_tag("YOU" if mine and seat != game.turns.whose() and game.turns.state != TurnManager.State.LAUNCH else "", Color("ffd84a"), 2.1)


## LIGHTS OUT: the lamps go down, not off; everybody still sees where they are.
func _draw_light(delta: float) -> void:
	var goal: float = 0.34 if game.dark else 1.0
	if is_equal_approx(_dim, goal):
		return
	_dim = move_toward(_dim, goal, delta * 1.4)
	for index: int in _sun.size():
		if is_instance_valid(_sun[index]):
			_sun[index].light_energy = _energy[index] * _dim


func _play(seat: int, kind: TrekBoard.Kind, text: String) -> void:
	var alien: Alien = game.alien_of(seat)
	if alien == null:
		return
	var at: Vector3 = alien.picture_position()
	var mine: bool = alien.is_mine() and not Session.is_bot(seat)
	var loud: float = 0.0 if mine else -5.0
	var color: Color = Color.WHITE
	match kind:
		TrekBoard.Kind.GOOD:
			color = Color("9ff0a8")
			Sfx.play("score", -5.0 + loud)
		TrekBoard.Kind.BAD:
			color = Color("ff9a8f")
			Sfx.play("steal", -5.0 + loud)
		TrekBoard.Kind.GUESS:
			color = Color("9ff0a8")
			Sfx.play("pick", -7.0 + loud)
		TrekBoard.Kind.INFO:
			color = GOLD
			Sfx.play("select", -5.0 + loud)
		TrekBoard.Kind.DICE:
			Fx.burst(self, at + Vector3.UP * DIE_AT, CREAM, 16, 6.0)
			Sfx.play("clack", -2.0)
			return
		TrekBoard.Kind.PART:
			color = GOLD
			Sfx.play("win", -8.0 + loud)
			Fx.burst(self, at + Vector3.UP, GOLD, 34, 9.0)
			Fx.ring(self, at, GOLD, 3.0, 0.6)
			game.add_shake(0.25)
		TrekBoard.Kind.SHIELD:
			color = Color("a8d8ff")
			Sfx.play("pop", -2.0 + loud)
			Fx.ring(self, at + Vector3.UP * 0.6, Color("a8d8ff"), 2.0, 0.5)
		TrekBoard.Kind.THROW, TrekBoard.Kind.SWEEP:
			color = GOLD
			Sfx.play("whoosh", -3.0 + loud)
			if kind == TrekBoard.Kind.SWEEP:
				_sweep()
		TrekBoard.Kind.MOVE:
			color = GOLD
			Sfx.play("whoosh", -5.0 + loud)
			Fx.dust(self, at)
		TrekBoard.Kind.TRAP:
			Sfx.play("pop", -4.0 + loud)
		TrekBoard.Kind.CAT:
			color = Color("ffb27a")
			_paw(game.data.tiles[game.tile_of[seat]].at)
	if text.is_empty():
		return
	var now: int = Time.get_ticks_msec()
	var before: Array = [now - (_popups.get(seat, -9999) as int)]
	_popups[seat] = now
	Fx.popup(self, at + Vector3(0.0, 2.0 + (0.8 if (before[0] as int) < 500 else 0.0), 0.0), text, color, 92)


## The cat's paw comes down on somebody, and up again.
func _paw(at: Vector3) -> void:
	var paw: Node3D = RoomKit.prop(self, game.data.theme.hazard_model, at + Vector3.UP * 9.0)
	paw.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var slam: Tween = paw.create_tween()
	slam.tween_property(paw, "position:y", at.y, 0.16).set_ease(Tween.EASE_IN)
	slam.tween_callback(func() -> void:
		Sfx.play("bump", 0.0, 0.6)
		Fx.dust(self, at, Color(1.0, 0.96, 0.9, 0.7), 18)
		Fx.ring(self, at, Color("ffb27a"), 3.0, 0.4)
		game.add_shake(0.6))
	slam.tween_interval(0.35)
	slam.tween_property(paw, "position:y", at.y + 9.0, 0.5).set_ease(Tween.EASE_IN)
	slam.tween_callback(paw.queue_free)


## The skateboard rolls along every tile it can hit, last one first.
func _sweep() -> void:
	var way: Array[Vector3] = []
	for tile: TileNodeData in game.data.tiles:
		if tile.swept:
			way.append(tile.at)
	way.reverse()
	if way.size() < 2:
		return
	var board: Node3D = RoomKit.prop(self, game.data.theme.sweeper_model, way[0], 0.0, 1.3)
	board.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ride: Tween = board.create_tween()
	for index: int in range(1, way.size()):
		var to: Vector3 = way[index] - way[index - 1]
		ride.tween_property(board, "rotation:y", atan2(-to.z, to.x), 0.02)
		ride.tween_property(board, "position", way[index], 1.5 / float(way.size()))
	ride.tween_callback(board.queue_free)


func _draw_rockets(delta: float) -> void:
	for seat: int in game.here():
		if not _rockets.has(seat):
			var made: Node3D = RoomKit.prop(self, game.data.theme.goal_model, Vector3.ZERO, 180.0, 0.3 + 0.06 * float(mini(game.parts[seat], 8)))
			made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			_rockets[seat] = made
		var rocket: Node3D = _rockets[seat]
		var at: Vector3 = game.launch_spot(seat)
		if seat == game.launched:
			rocket.position = at + Vector3.UP * game.lift()
			rocket.rotation.z = 0.05 * sin(_clock * 2.2)
			_smoke_clock -= delta
			if game.lift() > 0.05 and _smoke_clock <= 0.0:
				_smoke_clock = 0.09
				Fx.burst(self, rocket.position + Vector3.UP * 0.1, Color("ffb347"), 6, 4.0, Vector3.DOWN)
			continue
		rocket.position = at + Vector3(0.0, 0.0, -1.1)
		var fallen: float = clampf((3.6 - game.turns.left - 0.25 * float(seat % 4)) / 0.5, 0.0, 1.0)
		rocket.rotation.z = (1.25 if seat % 2 == 0 else -1.25) * fallen * fallen
		if fallen > 0.0 and not rocket.has_meta("coughed"):
			rocket.set_meta("coughed", true)
			Fx.dust(self, rocket.position + Vector3.UP * 0.6, Color(0.4, 0.38, 0.45, 0.7), 12)
			Sfx.play("pop", -8.0, 0.7)
			Fx.popup(self, at + Vector3.UP * 2.0, ["Pffft", "Oh.", "Cough", "Nope"][seat % 4], CREAM, 70)


## Big words make a sound, once.
func _say() -> void:
	var now: String = game.banner[0] if game.phase == Minigame.Phase.PLAYING else ""
	if now == _said:
		return
	_said = now
	if not now.is_empty():
		Sfx.play("go" if game.turns.state != TurnManager.State.AWARDS else "score", -6.0)
