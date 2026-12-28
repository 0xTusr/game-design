class_name BoardShow
extends Node3D
## Draws a board game on every machine from what BoardGame says: tiles, flags, dice, the rocket stand,
## rolling marbles, the score list and the words over the heads. It never changes a rule or a number.

## In the list with the numbers.
const WIDEST_NAME: float = 124.0
const COLORS: Dictionary[String, Color] = {
	"g": Color("4fc266"), "r": Color("ee5049"), "p": Color("9a62e8"), "b": Color("4aa8f0"), "y": Color("ffc93c"),
}
const SIGNS: Dictionary[String, String] = {"g": "+6", "r": "!", "p": "", "b": "VS", "y": "?"}
const MEANINGS: Array[Array] = [["g", "+6 marbles"], ["r", "lose 5"], ["p", "gadget"], ["b", "duel the leader"], ["y", "surprise"]]
const CREAM := Color("fff3d6")
const GOLD := Brand.TITLE
const INK := Brand.OUTLINE
## Where the top of a tile is drawn: a hair under the feet, so rings and shadows stay visible.
const TOP: float = -0.01
const DIE_HEIGHT: float = 2.55
const ROLL_SECONDS: float = 0.75
const FONT: String = "res://assets/fonts/fredoka_bold.tres"

var game: BoardGame
var _frames: Array[StandardMaterial3D] = []
var _flags: Dictionary[int, Node3D] = {}
var _seen_flags: PackedInt32Array = []
var _stands: Array[Node3D] = []
var _dice: Dictionary[int, Array] = {}  # seat -> [left die, right die, left number, right number]
var _seen_dice: Dictionary[int, Vector2i] = {}
var _marbles: Dictionary[int, Node3D] = {}
var _marble_age: Dictionary[int, float] = {}
var _seen_event: int = 0
var _seen_tiles: Dictionary[int, int] = {}
var _popups: Dictionary[int, int] = {}  # seat -> when the last words went up, so two do not cover each other
var _rows: Dictionary[int, Array] = {}
var _layer: CanvasLayer
var _hint: Label
var _clock: float = 0.0
var _peels: Dictionary[int, Node3D] = {}
var _cat: Node3D
var _cat_asleep: Node3D
var _cat_up: Node3D
var _paw: Node3D
var _paw_drop: float = 1.0  # 1 = out of sight above, 0 = on the floor
var _aim: Node3D
var _vacuums: Array[Node3D] = []
var _rockets: Dictionary[int, Node3D] = {}
var _rocket_size: Dictionary[int, float] = {}
var _smoke_clock: float = 0.0
var _last_words: String = ""


func _ready() -> void:
	for tile: int in game.path.size():
		_frames.append(build_tile(self, game.path, tile))
	_seen_flags.resize(game.path.size())
	_seen_flags.fill(-1)
	_build_vacuums()
	_build_cat()


## Once the aliens and the numbers exist.
func setup() -> void:
	for seat: int in game.seats():
		var pair: Array = []
		for side: float in [-1.0, 1.0]:
			var die: MeshInstance3D = RoomKit.prop(self, "die", Vector3.ZERO, 0.0, 0.42)
			die.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			pair.append(die)
		for side: float in [-1.0, 1.0]:
			pair.append(_words("", 110, CREAM))
		_dice[seat] = pair
		_seen_tiles[seat] = game.tile_of[seat]
	_build_panel()


# ---- The board --------------------------------------------------------------------------------

## One tile of the path. Gives back the paint of its rim.
static func build_tile(parent: Node3D, path: BoardPath, tile: int) -> StandardMaterial3D:
	var at: Vector3 = path.middle(tile)
	var color: String = path.colors[tile]
	# The rim takes the colour of whoever owns the tile, so the house fills up with everybody's colours.
	var rim := Look.add_box(parent, Vector3(1.86, 0.1, 1.86), at + Vector3(0.0, TOP - 0.075, 0.0), CREAM, false)
	var paint: StandardMaterial3D = Look.toy_material(CREAM, 0.6)
	(rim.get_child(0) as MeshInstance3D).material_override = paint
	Look.add_box(parent, Vector3(1.5, 0.1, 1.5), at + Vector3(0.0, TOP - 0.05, 0.0), COLORS[color], false)
	var sign_label := Label3D.new()
	sign_label.text = SIGNS[color]
	sign_label.font = load(FONT)
	sign_label.font_size = 110
	sign_label.outline_size = 0
	sign_label.pixel_size = 0.0066
	sign_label.modulate = Color(1.0, 1.0, 1.0, 0.92) if color != "y" else Color(0.45, 0.25, 0.05, 0.85)
	sign_label.rotation_degrees.x = -90.0
	sign_label.position = at + Vector3(0.0, TOP + 0.006, 0.0)
	parent.add_child(sign_label)
	if color == "p":  # a star; our letters have none, and a browser does not borrow one
		var points := PackedVector3Array()
		for corner: int in 10:
			var reach: float = 0.42 if corner % 2 == 0 else 0.19
			points.append(Vector3(sin(TAU * corner / 10.0) * reach, 0.0, -cos(TAU * corner / 10.0) * reach))
		var star := SurfaceTool.new()
		star.begin(Mesh.PRIMITIVE_TRIANGLES)
		star.set_normal(Vector3.UP)
		for corner: int in 10:
			for point: Vector3 in [Vector3.ZERO, points[corner], points[(corner + 1) % 10]] as Array[Vector3]:
				star.add_vertex(point)
		var shape := MeshInstance3D.new()
		shape.mesh = star.commit()
		var white := StandardMaterial3D.new()
		white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		white.albedo_color = Color(0.93, 0.9, 1.0)
		shape.material_override = white
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shape.position = sign_label.position
		parent.add_child(shape)
	return paint


func _build_flag(tile: int, seat: int) -> Node3D:
	var flag: Node3D = build_flag(self, game.path, tile, game.seat_color(seat))
	flag.scale = Vector3(1.0, 0.05, 1.0)
	var rise: Tween = flag.create_tween()
	rise.tween_property(flag, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return flag


static func build_flag(parent: Node3D, path: BoardPath, tile: int, color: Color) -> Node3D:
	var flag := Node3D.new()
	var side: Vector3 = path.outward(tile)
	if side.z > 0.0:  # in the front row the flags stand on the inside, or they would hide the aliens
		side.z = -1.0
	flag.position = path.middle(tile) + Vector3(side.x * 0.84, 0.0, side.z * 0.84)
	parent.add_child(flag)
	Look.add_box(flag, Vector3(0.09, 1.25, 0.09), Vector3(0.0, 0.62, 0.0), CREAM, false)
	Look.add_box(flag, Vector3(0.62, 0.42, 0.07), Vector3(0.33, 1.02, 0.0), color, false)
	return flag


func _build_stand() -> Node3D:
	var stand := Node3D.new()
	add_child(stand)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.95
	ring.outer_radius = 1.12
	ring.rings = 40
	ring.ring_segments = 8
	var glow := MeshInstance3D.new()
	glow.mesh = ring
	glow.material_override = Look.glow_material(Color("ffd35a"), 1.5)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position.y = 0.12
	stand.add_child(glow)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.95
	beam.bottom_radius = 0.95
	beam.height = 3.0
	beam.cap_top = false
	beam.cap_bottom = false
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.albedo_color = Color(1.0, 0.86, 0.45, 0.2)
	light.cull_mode = BaseMaterial3D.CULL_DISABLED
	var column := MeshInstance3D.new()
	column.mesh = beam
	column.material_override = light
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	column.position.y = 1.5
	stand.add_child(column)
	var toy: MeshInstance3D = RoomKit.prop(stand, "rocket", Vector3(0.0, 2.0, 0.0), 0.0, 0.42, 0.0, Vector3.ZERO, 0.25)
	toy.name = "Toy"
	var price: Label3D = _words("%d" % BoardGame.PART_PRICE, 80, GOLD, stand)
	price.position = Vector3(1.25, 2.3, 0.0)  # beside the rocket: above it, the clock is in the way on the big board
	price.name = "Price"
	return stand


func _words(text: String, size: int, color: Color, parent: Node3D = self) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font = load(FONT)
	label.font_size = size
	label.outline_size = 26
	label.pixel_size = 0.0068
	label.modulate = color
	label.outline_modulate = INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(label)
	return label


# ---- The list with everybody's numbers --------------------------------------------------------

func _build_panel() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	var panel: PanelContainer = UiKit.panel()
	var skin := StyleBoxFlat.new()
	skin.bg_color = Brand.PANEL
	skin.set_corner_radius_all(18)
	skin.set_content_margin_all(12.0)
	panel.add_theme_stylebox_override("panel", skin)
	panel.position = Vector2(14.0, 14.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	Phone.keep_clear(panel)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3 if game.crowd <= 4 else -4)
	panel.add_child(grid)
	for head: String in ["", "Parts", "Marbles", "Flags", "Gadget"]:
		_cell(grid, head, 15, Brand.SOFT)
	for seat: int in game.seats():
		var row: Array = []
		for column: int in 5:
			row.append(_cell(grid, "", (21 if column < 4 else 15) - (0 if game.crowd <= 4 else 4), _readable(game.seat_color(seat)) if column == 0 else Color.WHITE))
		(row[0] as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_rows[seat] = row
	_hint = game._make_label(root, 27, Control.PRESET_CENTER_BOTTOM, Vector2(0.0, -108.0))
	# What the colours do, always in sight: that is most of what a new player has to know.
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", 16)
	legend.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	legend.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	Phone.keep_clear(legend)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	legend.add_child(column)
	for meaning: Array in MEANINGS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var dot := Panel.new()
		var round_box := StyleBoxFlat.new()
		round_box.bg_color = COLORS[meaning[0]]
		round_box.set_corner_radius_all(6)
		dot.add_theme_stylebox_override("panel", round_box)
		dot.custom_minimum_size = Vector2(20.0, 20.0)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(dot)
		_cell(line, meaning[1] as String, 17, Color.WHITE)
		column.add_child(line)
	root.add_child(legend)


## The colour of a player, light enough for a dark panel.
static func _readable(color: Color) -> Color:
	return color.lightened(clampf(0.95 - color.get_luminance() * 1.2, 0.0, 0.65))


func _cell(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 5)
	parent.add_child(label)
	return label


func _update_panel() -> void:
	var playing: bool = game.phase != Minigame.Phase.GUIDE
	_layer.visible = playing
	var best_parts: int = 1
	var most_flags: int = 1
	for seat: int in _rows.keys():
		if game.alien_of(seat) == null or not game.parts.has(seat):  # gone
			for cell: Label in _rows[seat]:
				cell.visible = false
			continue
		best_parts = maxi(best_parts, game.parts[seat])
		most_flags = maxi(most_flags, game.flags.count(seat))
	for seat: int in _rows:
		var row: Array = _rows[seat]
		if not (row[0] as Label).visible:
			continue
		var flags: int = game.flags.count(seat)
		var numbers: Array[int] = [game.parts[seat], game.marbles[seat], flags]
		var who := row[0] as Label
		who.text = Session.seat_name(seat, true)
		var wide: float = who.get_theme_font("font").get_string_size(who.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, who.get_theme_font_size("font_size")).x
		who.custom_minimum_size.x = minf(wide + 6.0, WIDEST_NAME)  # a very long name may not push the list into the title
		for index: int in 3:
			(row[index + 1] as Label).text = str(numbers[index])
		(row[1] as Label).add_theme_color_override("font_color", GOLD if game.parts[seat] == best_parts else Color.WHITE)
		(row[2] as Label).add_theme_color_override("font_color", Brand.GOOD if game.marbles[seat] >= game.price() else Color.WHITE)
		(row[4] as Label).text = BoardGame.GADGET_NAMES[game.gadgets.get(seat, 0)]
		(row[3] as Label).add_theme_color_override("font_color", GOLD if flags == most_flags else Color.WHITE)
	if playing and game.phase == Minigame.Phase.PLAYING:
		game._title_label.text = "%s   round %d of %d" % [game.title(), mini(game.round_number, game.rounds), game.rounds]
	_hint.text = _advice() if game.phase == Minigame.Phase.PLAYING else ""


func _about_gadget(seat: int) -> String:
	var mine: int = game.gadgets.get(seat, 0)
	return "" if mine == BoardGame.Gadget.NONE or Session.is_bot(seat) else "%s: %s" % [BoardGame.GADGET_NAMES[mine], BoardGame.GADGET_HELP[mine]]


## One short line that says what to do now.
func _advice() -> String:
	var seat: int = Net.local_seat()
	var me: bool = game.steps.has(seat) and not Session.is_bot(seat)
	match game.stage:
		BoardGame.Stage.ROLL:
			return "Jump into the dice!" if me and game.dice[seat].y == 0 else _about_gadget(seat)
		BoardGame.Stage.LOOK:
			if game.twist != BoardGame.Twist.NONE:
				return BoardGame.TWIST_NAMES[game.twist]
			if me and game.gadgets.get(seat, 0) != BoardGame.Gadget.NONE:
				return _about_gadget(seat)
			return "The rocket parts are in the light. %d marbles each" % game.price()
		BoardGame.Stage.RUN:
			if not me:
				return ""
			if game.cat_left > 0.0 and game.hunted() == seat:
				return "The cat is after you! Jump, dive or hide behind the others"
			if game.steps[seat] == 0:
				return "No steps left. Shove the others!"
			return "%s left%s" % [BoardGame.many(game.steps[seat], "step"), "" if game.marbles[seat] < game.price() else ": go and buy a rocket part!"]
		BoardGame.Stage.NEXT:
			return "%s  Minigame: %s" % ["Double marbles!" if game.round_number >= game.rounds else "", game.next_game]
		BoardGame.Stage.SALE:
			return "Closing sale: one more part for everybody with %d marbles" % game.price() if game.stage_left > 3.2 else "Most flags: one more part"
		BoardGame.Stage.LAUNCH:
			return "Whose rocket flies?" if game.stage_left > 4.2 else ""
	return ""


# ---- Every frame ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _rows.is_empty():
		return
	_clock += delta
	_update_panel()
	_draw_flags()
	_draw_stands(delta)
	_draw_dice(delta)
	_draw_marbles(delta)
	_draw_peels()
	_draw_vacuums(delta)
	_draw_cat(delta)
	if game.stage == BoardGame.Stage.LAUNCH:
		_draw_rockets(delta)
	_say_stage()
	for event: Array in game.events:
		if (event[0] as int) > _seen_event:
			_seen_event = event[0]
			_play_event(event[1] as int, event[2] as int, event[3] as String)


func _draw_flags() -> void:
	for tile: int in mini(game.flags.size(), _seen_flags.size()):
		var seat: int = game.flags[tile]
		if seat == _seen_flags[tile]:
			continue
		_seen_flags[tile] = seat
		if _flags.has(tile):
			_flags[tile].queue_free()
			_flags.erase(tile)
		_frames[tile].albedo_color = CREAM if seat < 0 else game.seat_color(seat)
		if seat >= 0:
			_flags[tile] = _build_flag(tile, seat)


func _draw_stands(delta: float) -> void:
	while _stands.size() < game.stands.size():
		_stands.append(_build_stand())
	for index: int in game.stands.size():
		var stand: Node3D = _stands[index]
		stand.visible = game.stands[index] >= 0 and game.stage < BoardGame.Stage.SALE
		(stand.get_node("Price") as Label3D).text = str(game.price())
		var goal: Vector3 = game.path.middle(game.stands[index])
		if stand.position.distance_to(goal) > 0.5:
			stand.position = goal
			stand.scale = Vector3.ONE * 0.05
			Fx.ring(self, goal, Color("ffd35a"), 2.6, 0.6)
			Fx.burst(self, goal + Vector3.UP, Color("ffd35a"), 18, 7.0)
			Sfx.play("select", -4.0)
		stand.scale = stand.scale.lerp(Vector3.ONE, 1.0 - exp(-7.0 * delta))
		var toy: Node3D = stand.get_node("Toy") as Node3D
		toy.rotation.y += 1.6 * delta
		toy.position.y = 2.0 + 0.14 * sin(_clock * 2.4)


## Two dice turn over every head while rolling; the ones you hit become a number. After that: steps left.
func _draw_dice(delta: float) -> void:
	var rolling: bool = game.phase == Minigame.Phase.PLAYING and game.stage == BoardGame.Stage.ROLL
	for seat: int in _dice:
		var alien: Alien = game.alien_of(seat)
		var pair: Array = _dice[seat]
		if alien == null:
			for part: Node3D in pair:
				part.visible = false
			continue
		var head: Vector3 = alien.picture_position()
		var now: Vector2i = game.dice[seat]
		var was: Vector2i = _seen_dice.get(seat, Vector2i.ZERO)
		for side: int in 2:
			var die := pair[side] as Node3D
			var number := pair[side + 2] as Label3D
			var spot := Vector3(head.x + (float(side) - 0.5) * 0.86, DIE_HEIGHT, head.z)
			die.visible = rolling and now[side] == 0
			die.position = spot + Vector3(0.0, 0.07 * sin(_clock * 5.0 + float(side)), 0.0)
			die.rotation += Vector3(7.0, 5.0 + float(side), 3.0) * delta
			number.visible = rolling and now[side] > 0
			number.text = str(now[side])
			number.position = spot + Vector3(0.0, 0.6 if Options.show_names else 0.25, 0.0)
			if rolling and now[side] > 0 and was[side] == 0:
				Fx.burst(self, spot, CREAM, 12, 5.0)
				Sfx.play("dice", -3.0 if alien.is_mine() else -10.0)
		_seen_dice[seat] = now
		var counting: bool = game.phase == Minigame.Phase.PLAYING and game.stage in [BoardGame.Stage.LOOK, BoardGame.Stage.RUN]
		var mine: bool = alien.is_mine() and not Session.is_bot(seat)
		var name_tag: String = ("YOU" if Session.human_count() == 1 or Net.mode != Net.Mode.LOCAL else "P%d" % (seat + 1)) if mine and not rolling \
				and game.phase == Minigame.Phase.PLAYING else ""
		alien.set_tag(str(game.steps[seat]) if counting and game.steps[seat] > 0 else name_tag, Color("ffd84a") if mine else CREAM, 2.1)
		if game.tile_of[seat] != _seen_tiles[seat]:
			_seen_tiles[seat] = game.tile_of[seat]
			if counting and mine:
				Sfx.play("tick", -8.0, 1.0 + 0.04 * float(12 - mini(game.steps[seat], 12)))


func _draw_marbles(delta: float) -> void:
	for id: int in _marbles.keys():
		if not game.loose.has(id):
			_marbles[id].queue_free()
			_marbles.erase(id)
			_marble_age.erase(id)
	for id: int in game.loose:
		if not _marbles.has(id):
			var ball := SphereMesh.new()
			ball.radius = 0.17
			ball.height = 0.34
			ball.radial_segments = 16
			ball.rings = 8
			var node := MeshInstance3D.new()
			node.mesh = ball
			node.material_override = Look.glow_material([Color("66d9ff"), Color("ff8fd0"), Color("9dff8a"), Color("ffe066")][id % 4], 0.45)
			node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(node)
			_marbles[id] = node
			_marble_age[id] = 0.0
		_marble_age[id] = minf(_marble_age[id] + delta, ROLL_SECONDS)
		var done: float = _marble_age[id] / ROLL_SECONDS
		var way: PackedVector3Array = game.loose[id]
		var at: Vector3 = way[0].lerp(way[1], ease(done, 0.45))
		at.y = 0.24 + absf(sin(done * PI * 2.0)) * 1.3 * (1.0 - done)
		_marbles[id].position = at


func _play_event(seat: int, kind: BoardGame.Kind, words: String) -> void:
	var alien: Alien = game.alien_of(seat)
	if alien == null:
		return
	var at: Vector3 = alien.picture_position()
	var mine: bool = alien.is_mine() and not Session.is_bot(seat)
	var loud: float = 0.0 if mine else -7.0
	var color: Color = Color.WHITE
	match kind:
		BoardGame.Kind.GOOD:
			color = Brand.GOOD
			Sfx.play("coin", -4.0 + loud)
		BoardGame.Kind.BAD:
			color = Brand.BAD
			Sfx.play("steal", -5.0 + loud)
		BoardGame.Kind.PICK:
			color = Brand.GOOD
			Sfx.play("coin", -6.0 + loud)
		BoardGame.Kind.PART:
			color = GOLD
			Sfx.play("trophy", -7.0 + loud)
			Fx.burst(self, at + Vector3(0.0, 1.0, 0.0), GOLD, 30, 8.0)
			Fx.ring(self, at, GOLD, 2.6, 0.6)
			if mine:
				game.add_shake(0.25)
		BoardGame.Kind.INFO:
			color = GOLD
			Sfx.play("select", -4.0 + loud)
		BoardGame.Kind.SHIELD:
			color = Color("a8d8ff")
			Sfx.play("block", -2.0 + loud)
			Fx.ring(self, at + Vector3.UP * 0.6, Color("a8d8ff"), 1.8, 0.5)
		BoardGame.Kind.DROP:
			Sfx.play("pop", -4.0 + loud)
		BoardGame.Kind.CLOUD:
			Sfx.play("whoosh", -4.0)
			_rain_on(alien)
		BoardGame.Kind.WAKE:
			color = Color("ffb27a")
			Sfx.play("warn", -3.0)
			game.add_shake(0.3)
		BoardGame.Kind.SLAM:
			var spot := Vector3(game.cat_spot.x, 0.0, game.cat_spot.y)
			_paw_drop = 0.0
			Sfx.play("bump", 0.0, 0.6)
			Fx.dust(self, spot, Color(1.0, 0.96, 0.9, 0.7), 18)
			Fx.ring(self, spot, Color("ffb27a"), 3.0, 0.4)
			game.add_shake(0.6)
		BoardGame.Kind.FLAG:
			Sfx.play("pop", -6.0 + loud)
			Fx.ring(self, game.path.middle(game.tile_of[seat]), game.seat_color(seat), 1.5, 0.45)
	if words.is_empty():
		return
	var now: int = Time.get_ticks_msec()
	var higher: float = 0.75 if now - (_popups.get(seat, -9999) as int) < 500 else 0.0
	_popups[seat] = now
	Fx.popup(self, at + Vector3(0.0, 1.9 + higher, 0.0), words, color, 78)


# ---- Peels, vacuum, cat -----------------------------------------------------------------------

func _draw_peels() -> void:
	for tile: int in _peels.keys():
		if not game.bananas.has(tile):
			_peels[tile].queue_free()
			_peels.erase(tile)
	for tile: int in game.bananas:
		if not _peels.has(tile):
			_peels[tile] = RoomKit.prop(self, "banana", game.path.middle(tile) + Vector3(0.0, 0.0, 0.1), float(tile) * 40.0, 1.15)


## A striped runner through the house with a robot vacuum at each end. Walk into one and it takes you across.
func _build_vacuums() -> void:
	var from: Vector3 = _dock_spot(0)
	var to: Vector3 = _dock_spot(1)
	Look.add_box(self, Vector3(absf(to.x - from.x) + 1.7, 0.06, 1.5), (from + to) / 2.0 + Vector3(0.0, -0.035, 0.0), Color("7fc4bd"), false)
	Look.add_box(self, Vector3(absf(to.x - from.x) + 1.7, 0.06, 1.1), (from + to) / 2.0 + Vector3(0.0, -0.028, 0.0), Color("a6dcd5"), false)
	for index: int in 2:
		var machine: Node3D = RoomKit.prop(self, "vacuum", _dock_spot(index), 90.0 if index == 1 else -90.0, 0.88)
		machine.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_vacuums.append(machine)
		var fare: Label3D = _words(str(BoardGame.FARE), 60, GOLD)
		fare.position = _dock_spot(index) + Vector3.UP * 0.95
		fare.name = "Fare%d" % index


func _dock_spot(index: int) -> Vector3:
	var tile: int = game.path.docks[index]
	return game.path.middle(tile) - game.path.outward(tile) * (BoardPath.PITCH - 0.15)


func _draw_vacuums(delta: float) -> void:
	for index: int in 2:
		var goal: Vector3 = _dock_spot(index)
		var busy: bool = false
		for seat: int in game.riders:
			var alien: Alien = game.alien_of(seat)
			if alien != null and game.riders[seat].x == game.path.docks[index]:
				var at: Vector3 = alien.picture_position()
				_vacuums[index].position = Vector3(at.x, 0.0, at.z)
				busy = true
		if not busy:
			_vacuums[index].position = _vacuums[index].position.move_toward(goal, 7.0 * delta)
		(get_node("Fare%d" % index) as Label3D).visible = not busy and game.stage == BoardGame.Stage.RUN


func _build_cat() -> void:
	_cat = Node3D.new()
	var size: float = [0.62, 0.78, 0.95][(game.path.columns - 7) / 2]
	_cat.position = Vector3(0.0, -0.03, -game.path.half_z() * 0.2 - 0.1)
	_cat.scale = Vector3.ONE * size
	_cat.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cat)
	_cat_asleep = RoomKit.prop(_cat, "cat_sleep", Vector3.ZERO)
	_cat_up = RoomKit.prop(_cat, "cat_awake", Vector3.ZERO)
	_cat_up.visible = false
	_paw = RoomKit.prop(self, "cat_paw", Vector3.ZERO)
	_paw.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_paw.visible = false
	# Where it comes down: a dark round shadow with a bright edge.
	_aim = Node3D.new()
	_aim.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_aim)
	var disc := CylinderMesh.new()
	disc.top_radius = BoardGame.CAT_REACH
	disc.bottom_radius = BoardGame.CAT_REACH
	disc.height = 0.01
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(0.2, 0.06, 0.1, 0.42)
	var ring := TorusMesh.new()
	ring.inner_radius = BoardGame.CAT_REACH - 0.07
	ring.outer_radius = BoardGame.CAT_REACH + 0.07
	ring.rings = 40
	ring.ring_segments = 8
	for part: Array in [[disc, dark], [ring, Look.glow_material(Color("ff7a4a"), 1.2)]]:
		var shape := MeshInstance3D.new()
		shape.mesh = part[0] as Mesh
		shape.material_override = part[1] as Material
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aim.add_child(shape)
	_aim.visible = false


func _draw_cat(delta: float) -> void:
	var up: bool = game.cat_awake and game.phase == Minigame.Phase.PLAYING
	if _cat_up.visible != up:
		_cat_up.visible = up
		_cat_asleep.visible = not up
		var pop: Tween = _cat.create_tween()
		var size: Vector3 = Vector3.ONE * ([0.62, 0.78, 0.95][(game.path.columns - 7) / 2] as float)
		_cat.scale = size * Vector3(1.25, 0.6, 1.25)
		pop.tween_property(_cat, "scale", size, 0.6).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_cat_asleep.scale = Vector3(1.0, 1.0 + 0.025 * sin(_clock * 1.8), 1.0)
	if up:
		# She looks at whoever smells of rocket parts.
		var prey: Alien = game.alien_of(game.hunted())
		if prey != null:
			var way: Vector3 = prey.picture_position() - _cat.position
			_cat_up.rotation.y = lerp_angle(_cat_up.rotation.y, clampf(atan2(way.x, way.z), -1.1, 1.1), 1.0 - exp(-4.0 * delta))
	var aiming: bool = game.cat_left >= 0.0 and game.phase == Minigame.Phase.PLAYING
	_aim.visible = aiming
	if aiming:
		_aim.position = _aim.position.lerp(Vector3(game.cat_spot.x, 0.02, game.cat_spot.y), 1.0 - exp(-18.0 * delta))
		_aim.scale = Vector3.ONE * (1.0 + 0.05 * sin(_clock * 14.0))
		# The paw hangs above and comes down in the last tenth of a second.
		_paw_drop = clampf(game.cat_left / 0.12, 0.0, 1.0)
	else:
		_paw_drop = minf(_paw_drop + delta * 1.4, 1.0) if _paw_drop < 1.0 else 1.0
	_paw.visible = aiming or _paw_drop < 1.0
	_paw.position = Vector3(_aim.position.x, 9.0 * _paw_drop - (2.6 if aiming and _paw_drop >= 1.0 else 0.0), _aim.position.z)


func _rain_on(alien: Alien) -> void:
	var cloud := Node3D.new()
	add_child(cloud)
	for puff: Vector3 in [Vector3(-0.45, 0.0, 0.0), Vector3(0.0, 0.18, 0.0), Vector3(0.45, 0.0, 0.0), Vector3(0.1, -0.05, 0.25)] as Array[Vector3]:
		var ball := SphereMesh.new()
		ball.radius = 0.42
		ball.height = 0.72
		var part := MeshInstance3D.new()
		part.mesh = ball
		part.material_override = Look.toy_material(Color("8f9ac4"), 0.8)
		part.position = puff
		cloud.add_child(part)
	cloud.position = alien.picture_position() + Vector3.UP * 2.4
	cloud.scale = Vector3.ONE * 0.1
	var life: Tween = cloud.create_tween()
	life.tween_property(cloud, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	life.tween_callback(func() -> void: Fx.burst(self, cloud.position, Color("7fc4ff"), 24, 4.0, Vector3.DOWN))
	life.tween_interval(0.9)
	life.tween_property(cloud, "scale", Vector3.ONE * 0.05, 0.2)
	life.tween_callback(cloud.queue_free)


# ---- The end ----------------------------------------------------------------------------------

## Everybody stands by their own rocket, as big as the parts they have. One flies, the others cough.
func _draw_rockets(delta: float) -> void:
	for seat: int in game.seats():
		var alien: Alien = game.alien_of(seat)
		if not _rockets.has(seat):
			var size: float = 0.26 + 0.045 * float(mini(game.parts[seat], 8))
			var made: Node3D = RoomKit.prop(self, "rocket", Vector3.ZERO, 180.0, size)
			made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			_rockets[seat] = made
			_rocket_size[seat] = size
		var rocket: Node3D = _rockets[seat]
		var home: Vector3 = game.path.middle(game.tile_of[seat])
		if seat == game.launched:
			rocket.position = Vector3(home.x, game.lift(), home.z)
			rocket.rotation.z = 0.03 * sin(_clock * 30.0) if game.stage_left < 4.4 and game.lift() < 0.1 else 0.05 * sin(_clock * 2.2)
			if game.lift() > 0.05:
				_smoke_clock -= delta
				if _smoke_clock <= 0.0:
					_smoke_clock = 0.09
					Fx.burst(self, rocket.position + Vector3.UP * 0.1, Color("ffb347"), 6, 4.0, Vector3.DOWN)
		else:
			rocket.position = home + Vector3(0.0, 0.0, -0.95)
			var fallen: float = clampf((3.6 - game.stage_left - 0.25 * float(seat % 4)) / 0.5, 0.0, 1.0)
			rocket.rotation.z = (1.25 if seat % 2 == 0 else -1.25) * fallen * fallen
			if fallen > 0.0 and not rocket.has_meta("coughed"):
				rocket.set_meta("coughed", true)
				Fx.dust(self, rocket.position + Vector3.UP * 0.6, Color(0.4, 0.38, 0.45, 0.7), 12)
				Sfx.play("pop", -8.0, 0.7)
				if alien != null:
					Fx.popup(self, home + Vector3.UP * 2.0, ["Pffft", "Oh.", "Cough", "Nope"][seat % 4], CREAM, 70)


## The big words of a round make a sound, once.
func _say_stage() -> void:
	var words: String = game.shout() if game.phase == Minigame.Phase.PLAYING else ""
	if words == _last_words:
		return
	_last_words = words
	if words == "RUN!" or words == "LIFT-OFF!":
		Sfx.play("go" if words == "RUN!" else "cheer", -5.0)
	elif words == "STOP!":
		Sfx.play("whoosh", -2.0)
	elif words.is_valid_int():
		Sfx.play("count", -7.0, 1.3)
