class_name TrekShow
extends Node3D
## Draws a big board on every machine from what TrekBoard says: the light with the rocket parts, shops, dice, traps
## and what flies through the air. The tiles and the path are TrekTrack's. It never changes a rule or a number.

const CREAM := Color("fff3d6")
const GOLD := Brand.TITLE
const DIE_AT: float = 2.7

var game: TrekBoard
var hud: TrekHud
var _track: TrekTrack
var _bulb_paint: StandardMaterial3D
var _rolls: Array[Label3D] = []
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
	_track = TrekTrack.new()
	_track.game = game
	add_child(_track)
	_bulb_paint = Look.glow_material(Color("ffdf8a"), 1.6)
	for shop: ShopDefinition in game.data.shops:
		_build_shop(shop)
	for tile: int in game.data.tiles.size():
		if game.data.tiles[tile].toll > 0:
			_build_gate(tile)
	for index: int in 3:
		var die: Node3D = RoomKit.prop(self, "die", Vector3.ZERO, 0.0, 0.5)
		die.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		die.visible = false
		_dice.append(die)
	_number = words("", 190, CREAM, self)
	for index: int in 2:  # what both sides of a battle rolled
		_rolls.append(words("", 190, CREAM, self))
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

## A stall in the colours of its room: the goods lie on the counter, its name stands on the roof, where the camera sees it.
func _build_shop(shop: ShopDefinition) -> void:
	var stall := Node3D.new()
	stall.position = game.data.tiles[shop.tile].at + shop.offset
	stall.rotation_degrees.y = shop.yaw
	add_child(stall)
	RoomKit.prop(stall, shop.model, Vector3.ZERO)
	var name_board := Label3D.new()
	name_board.text = shop.title.to_upper()
	name_board.font = load(BoardShow.FONT)
	name_board.font_size = 120
	name_board.outline_size = 34
	name_board.outline_modulate = BoardShow.INK
	name_board.pixel_size = minf(0.0056, 0.047 / float(maxi(shop.title.length(), 1)))
	name_board.position = Vector3(0.0, 2.75, -0.25)
	name_board.rotation_degrees.x = -62.0
	name_board.modulate = CREAM
	stall.add_child(name_board)
	var goods: Array[int] = []
	for item: int in game.data.items.size():
		if shop.stock.is_empty() or shop.stock.has(item):
			goods.append(item)
	for place: int in 4:  # every stall shows something else
		var it: ItemDefinition = game.data.items[goods[(place * 3 + game.data.shops.find(shop) * 5) % goods.size()]]
		RoomKit.prop(stall, it.model, Vector3(-1.02 + 0.68 * float(place), 0.95, 0.38), 12.0 * sin(float(place) * 2.0), it.model_size)
	var bulb := SphereMesh.new()
	bulb.radius = 0.065
	bulb.height = 0.13
	bulb.radial_segments = 12
	bulb.rings = 6
	for place: int in 7:  # lights along the edge of the roof
		var lamp := MeshInstance3D.new()
		lamp.mesh = bulb
		lamp.material_override = _bulb_paint
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.position = Vector3(-1.56 + 0.52 * float(place), 2.30, 0.29)
		stall.add_child(lamp)


## Two posts with the money you need on top; how much stands on the card at the fork.
func _build_gate(tile: int) -> void:
	var at: Vector3 = game.data.tiles[tile].at
	for side: float in [-1.0, 1.0]:
		for ring: int in 5:
			Look.add_box(self, Vector3(0.26, 0.3, 0.26), at + Vector3(1.2 * side, 0.09 + 0.3 * float(ring), 0.0), Color("e8574f") if ring % 2 == 0 else CREAM, false)
		RoomKit.prop(self, game.data.theme.coin_model, at + Vector3(1.2 * side, 1.44, 0.0), 40.0 * side, 0.52)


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


## A small picture that always looks at the camera, this many metres high.
func picture(what: Texture2D, high: float, parent: Node3D) -> Sprite3D:
	var made := Sprite3D.new()
	made.texture = what
	made.pixel_size = high / float(what.get_height())
	made.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	made.no_depth_test = true
	made.shaded = false
	made.render_priority = 1
	made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(made)
	return made


## The light: a ring, a beam you see from everywhere, and what is for sale in it.
func _build_goal() -> Node3D:
	var goal := Node3D.new()
	goal.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(goal)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.86
	ring.outer_radius = 1.06
	ring.rings = 40
	ring.ring_segments = 8
	var glow := MeshInstance3D.new()
	glow.mesh = ring
	glow.material_override = Look.glow_material(game.data.theme.light, 1.5)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position.y = 0.06
	goal.add_child(glow)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.9
	beam.bottom_radius = 0.9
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
	tag.position = Vector3(1.75, 2.6, 0.0)
	tag.name = "Price"
	var money: Sprite3D = picture(game.data.theme.coin_icon, 0.62, goal)
	money.position = Vector3(1.1, 2.6, 0.0)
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
	var fight: bool = state == TurnManager.State.BATTLE and game.battle.size() == 4
	for place: int in 2:
		var fighter: Alien = game.alien_of(game.battle[place]) if fight else null
		_rolls[place].visible = fighter != null and game.battle[place + 2] > 0
		if _rolls[place].visible:
			_rolls[place].text = str(game.battle[place + 2])
			var ahead: bool = game.battle[place + 2] > game.battle[3 - place] and game.battle[3 - place] > 0
			_rolls[place].modulate = GOLD if ahead else CREAM
			_rolls[place].scale = _rolls[place].scale.lerp(Vector3.ONE * (1.35 if ahead else 1.0), 1.0 - exp(-10.0 * delta))
			_rolls[place].position = fighter.picture_position() + Vector3(0.0, 2.5, 0.0)
	for index: int in _dice.size():
		if fight and index < 2:
			var whose: Alien = game.alien_of(game.battle[index])
			_dice[index].visible = whose != null and game.battle[index + 2] == 0
			if _dice[index].visible:
				_dice[index].position = whose.picture_position() + Vector3.UP * DIE_AT
				_dice[index].rotation += Vector3(8.0, 6.0 + float(index), 3.0) * delta
			continue
		_dice[index].visible = show and spinning and index < many
		if not _dice[index].visible:
			continue
		var head: Vector3 = alien.picture_position()
		_dice[index].position = head + Vector3((float(index) - float(many - 1) * 0.5) * 1.0, DIE_AT + 0.08 * sin(_clock * 5.0 + float(index)), 0.0)
		_dice[index].rotation += Vector3(7.0, 5.0 + float(index), 3.0) * delta * (1.0 if state == TurnManager.State.SPIN else 0.25)
	var walking: bool = state in [TurnManager.State.WALK, TurnManager.State.FORK]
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
			color = Brand.GOOD
			Sfx.play("coin", -4.0 + loud)
		TrekBoard.Kind.BAD:
			color = Brand.BAD
			Sfx.play("steal", -5.0 + loud)
		TrekBoard.Kind.INFO:
			color = GOLD
			Sfx.play("select", -5.0 + loud)
		TrekBoard.Kind.DICE:
			Fx.burst(self, at + Vector3.UP * DIE_AT, CREAM, 16, 6.0)
			Sfx.play("dice", -2.0)
			return
		TrekBoard.Kind.HIT:
			Fx.burst(self, at + Vector3.UP * DIE_AT, CREAM, 16, 6.0)
			Sfx.play("clack", -2.0)
			return
		TrekBoard.Kind.PART:
			color = GOLD
			Sfx.play("trophy", -6.0 + loud)
			Fx.burst(self, at + Vector3.UP, GOLD, 34, 9.0)
			Fx.ring(self, at, GOLD, 3.0, 0.6)
			game.add_shake(0.25)
		TrekBoard.Kind.SHIELD:
			color = Color("a8d8ff")
			Sfx.play("block", -2.0 + loud)
			Fx.ring(self, at + Vector3.UP * 0.6, Color("a8d8ff"), 2.0, 0.5)
		TrekBoard.Kind.THROW, TrekBoard.Kind.SWEEP:
			color = GOLD
			Sfx.play("warn" if kind == TrekBoard.Kind.SWEEP else "whoosh", -3.0 + loud)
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
			Sfx.play("warn", -4.0 + loud)
			_paw(game.data.tiles[game.tile_of[seat]].at)
	if text.is_empty():
		return
	var now: int = Time.get_ticks_msec()
	var stack: float = 0.0  # words that come at the same time, for you or for whoever stands next to you, one above the other
	for other: int in _popups:
		var near: bool = other == seat or game.tile_of.get(other, -1) == game.tile_of.get(seat, -2)
		stack += 0.8 if near and now - _popups[other] < 500 else 0.0
	_popups[seat] = now
	Fx.popup(self, at + Vector3(0.0, 2.0 + minf(stack, 2.4), 0.0), text, color, 92)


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
		Sfx.play("cheer" if game.turns.state == TurnManager.State.LAUNCH else ("warn" if now.ends_with("ROUND!") or now.ends_with("ROUNDS!") else ("go" if game.turns.state != TurnManager.State.AWARDS else "score")), -6.0)
