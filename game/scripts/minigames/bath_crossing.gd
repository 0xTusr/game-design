class_name BathCrossing
extends Minigame
## Bathtime Crossing: hop over what floats in the bath, from one mat to the other and back again.
## Every crossing is a point, and two on the mat that shines: the side nobody reached last. Rubber rings
## are steady, sponges sink under you, soap is slippery, bubbles throw you up and pop, the boat takes several.
## Now and then the plug comes out and everything swings round the drain.
## Where a toy floats depends only on the seed and the clock, so every screen works it out by itself.

enum Kind { RING, SPONGE, BOAT, SOAP, BUBBLE }

const GAME_SECONDS: float = 75.0
const LANES: int = 6
const LANE: float = 2.05
const MAT_DEPTH: float = 2.3
const TOP: float = 0.38  # how high a floating toy stands out of the water
const MAT_TOP: float = 0.42
const WET: float = -0.35
const PLUG_EVERY: float = 15.0
const PLUG_FIRST: float = 11.0
const PLUG_TIME: float = 5.0
const PLUG_TURN: float = 1.75
const SINK: float = 0.62
const RISE: float = 0.7
const POP_TIME: float = 2.4
const SIZES: Dictionary[Kind, Vector2] = {
	Kind.RING: Vector2(1.8, 1.7), Kind.SPONGE: Vector2(1.9, 1.5), Kind.BOAT: Vector2(3.6, 1.7), Kind.SOAP: Vector2(1.9, 1.4), Kind.BUBBLE: Vector2(1.6, 1.6),
}
const GAPS: Dictionary[Kind, float] = {Kind.RING: 3.7, Kind.SPONGE: 3.6, Kind.BOAT: 6.6, Kind.SOAP: 3.8, Kind.BUBBLE: 3.3}


class Toy extends RefCounted:
	var kind: Kind = Kind.RING
	var lane: int = 0
	var start: float = 0.0
	var body: AnimatableBody3D
	var shape: CollisionShape3D
	var picture: Node3D
	var sunk: float = 0.0
	var popped: float = 0.0
	var seen_popped: bool = false


var clock: float = 0.0
var points: Dictionary = {}
var shining: int = -1  # the side worth two: 1 = front, -1 = back
var _seed: int = 0
var _toys: Array[Toy] = []
var _pace: Array[float] = []
var _length: float = 20.0  # one round of a lane
var _side: Dictionary = {}  # seat -> the mat it came from last
var _splashes: Dictionary = {}  # seat -> how often it fell in
var _seen_splashes: Dictionary = {}
var _seen_points: Dictionary = {}
var _water: ShaderMaterial
var _glow: Dictionary = {}  # side -> the shine on that mat
var _bot_plan: Dictionary = {}
var _plugged: bool = false


func title() -> String:
	return "BATHTIME CROSSING"


func rules() -> String:
	return "Hop across the bath, then back again! Every crossing is a point,\nand 2 on the mat that shines. Fall in and you start that crossing again."


func controls() -> Array:
	return [["move", "Move"], ["jump", "Jump"], ["lunge", "Dive"], ["shove", "Shove"]]


func allows_catch() -> bool:
	return true


func duration() -> float:
	return GAME_SECONDS


func shout() -> String:
	var since: float = _plug_age()
	return "THE PLUG!" if since > -1.2 and since < 0.4 else ""


func mood() -> String:
	return "day"


func half_x() -> float:
	return by_crowd(9.2, 9.6, 10.2, 12.2)


## Where the water ends and a mat begins.
func shore() -> float:
	return float(LANES) * LANE / 2.0 + 0.15


func camera_from() -> Vector3:
	return Vector3(0.0, 15.0, 13.6) * by_crowd(1.16, 1.18, 1.22, 1.4)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.0, 0.6)


## From three on they start on both sides, so everybody meets in the middle.
func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var front: int = crowd if crowd == 2 else ceili(float(crowd) / 2.0)
	for index: int in crowd:
		var here: int = front if index < front else crowd - front
		var place: float = float(index if index < front else index - front) - float(here - 1) / 2.0
		spots.append(Vector3(place * minf(3.4, half_x() * 1.7 / float(maxi(here - 1, 1))), MAT_TOP + 0.05, (shore() + MAT_DEPTH * 0.55) * (1.0 if index < front else -1.0)))
	return spots


func build_world() -> void:
	RoomKit.corner(self, -1.1, RoomKit.WALL_Z, [Color("8cc4cc"), Color("98ced6"), Color("ffffff")], [
			["duck", Vector3(-7.4, 0.0, -11.6), 20.0, 1.9, 0.05], ["bunny", Vector3(7.0, 0.0, -11.8), -12.0, 1.5, 0.15],
			["mushroom_lamp", Vector3(15.4, 0.0, -10.4), 0.0, 1.6, 0.0], ["toy_box", Vector3(-16.2, 0.0, -8.4), 30.0, 1.3, 0.2],
			["slipper", Vector3(16.6, 0.0, 2.0), -40.0, 1.2, 0.2], ["pillow", Vector3(-16.6, 0.0, 3.0), 30.0, 1.2, 0.2]])
	var plane := PlaneMesh.new()
	plane.size = Vector2(half_x() * 2.0 + 1.4, shore() * 2.0 + 0.6)
	_water = ShaderMaterial.new()
	_water.shader = preload("res://shaders/water.gdshader")
	var water := MeshInstance3D.new()
	water.mesh = plane
	water.material_override = _water
	add_child(water)
	# The rim of the tub on both short sides, and a mat along both long ones.
	for x: float in [-1.0, 1.0]:
		Look.add_box(self, Vector3(1.0, 1.5, shore() * 2.0 + MAT_DEPTH * 2.0), Vector3(x * (half_x() + 1.1), 0.05, 0.0), Color("fbfbff"), false)
	for side: int in [-1, 1]:
		var middle: float = float(side) * (shore() + MAT_DEPTH / 2.0)
		Look.add_box(self, Vector3(half_x() * 2.0 + 1.2, 1.4, MAT_DEPTH), Vector3(0.0, MAT_TOP - 0.7, middle), Color("f4a7b9") if side > 0 else Color("9fc4f4"))
		for stripe: int in 9:
			Look.add_box(self, Vector3(0.5, 0.03, MAT_DEPTH - 0.5), Vector3((float(stripe) - 4.0) * half_x() * 0.22, MAT_TOP + 0.005, middle), Color(1.0, 1.0, 1.0), false)
		var shine: StandardMaterial3D = Look.glow_material(Color("ffd23e"), 0.9)
		var strip: Node3D = Look.add_box(self, Vector3(half_x() * 2.0 + 1.0, 0.16, 0.22), Vector3(0.0, MAT_TOP + 0.02, float(side) * (shore() + 0.14)), Color.WHITE, false)
		(strip.get_child(0) as MeshInstance3D).material_override = shine
		var star := Label3D.new()
		star.text = "x2"
		star.font = load("res://assets/fonts/fredoka_bold.tres")
		star.font_size = 130
		star.outline_size = 30
		star.pixel_size = 0.0085
		star.modulate = Color("ffe08a")
		star.outline_modulate = Color(0.12, 0.08, 0.22)
		star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		star.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		star.position = Vector3(-half_x() + 0.3, 1.5, middle)
		add_child(star)
		_glow[side] = [strip, star]
		# Nobody walks off the outside of a mat.
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(half_x() * 2.0 + 4.0, 8.0, 0.6)
		shape.shape = box
		wall.add_child(shape)
		wall.position = Vector3(0.0, 3.0, float(side) * (shore() + MAT_DEPTH + 0.3))
		add_child(wall)
	_length = (half_x() + 2.4) * 2.0
	if is_authority():
		_fill_bath(randi())


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		points[seat] = 0
		_seen_points[seat] = 0
		_splashes[seat] = 0
		_seen_splashes[seat] = 0
		_side[seat] = 1 if alien.spawn_position.z > 0.0 else -1
		alien.respawn_on_fall = false
		alien.hit_scale = 0.8
		alien.stun_scale = 0.75
		alien.safe_after_hit = 0.6


## The same number fills the same bath on every machine.
func _fill_bath(bath_seed: int) -> void:
	_seed = bath_seed
	var dice := RandomNumberGenerator.new()
	dice.seed = bath_seed
	var kinds: Array = [Kind.RING, Kind.SPONGE, Kind.BOAT, Kind.SOAP, Kind.BUBBLE]
	for index: int in range(kinds.size() - 1, 0, -1):
		var other: int = dice.randi_range(0, index)
		var kept: Kind = kinds[index]
		kinds[index] = kinds[other]
		kinds[other] = kept
	kinds.insert(dice.randi_range(1, 4), Kind.RING)  # the sixth lane: rings again, but never two next to each other
	if kinds.find(Kind.RING) + 1 == kinds.rfind(Kind.RING):
		kinds.erase(Kind.RING)
		if kinds.find(Kind.RING) < 3:
			kinds.append(Kind.RING)
		else:
			kinds.push_front(Kind.RING)
	for lane: int in LANES:
		var kind: Kind = kinds[lane]
		_pace.append(dice.randf_range(0.8, 1.5) * (1.0 if lane % 2 == 0 else -1.0) * (0.8 if kind == Kind.BUBBLE else 1.0))
		var many: int = floori(_length / GAPS[kind])
		for index: int in many:
			var toy := Toy.new()
			toy.kind = kind
			toy.lane = lane
			toy.start = _length * float(index) / float(many) + dice.randf_range(-0.3, 0.3)
			_build_toy(toy)
			_toys.append(toy)
	_place_toys()


# ---- Where things are ---------------------------------------------------------------------

## Seconds since the plug was last pulled. Negative: seconds until it is.
func _plug_age(when: float = -1.0) -> float:
	var time: float = (clock if when < 0.0 else when) - PLUG_FIRST
	if time < 0.0:
		return time
	var age: float = fposmod(time, PLUG_EVERY)
	return age if age < PLUG_EVERY - 1.5 else age - PLUG_EVERY


## 0 calm, 1 at the height of the whirl.
func _whirl(when: float) -> float:
	var age: float = _plug_age(when)
	return pow(sin(PI * age / PLUG_TIME), 2.0) if age > 0.0 and age < PLUG_TIME else 0.0


func lane_z(lane: int) -> float:
	return (float(LANES - 1) / 2.0 - float(lane)) * LANE


## The middle of a toy, on the water.
func place_of(toy: Toy, when: float) -> Vector3:
	var x: float = fposmod(toy.start + _pace[toy.lane] * when, _length) - _length / 2.0
	var flat := Vector2(x, lane_z(toy.lane))
	var whirl: float = _whirl(when)
	if whirl > 0.0:
		flat = flat.rotated(PLUG_TURN * whirl * exp(-flat.length_squared() / 11.0))
	return Vector3(flat.x, 0.0, flat.y)


func _place_toys() -> void:
	for toy: Toy in _toys:
		var at: Vector3 = place_of(toy, clock)
		at.y = TOP / 2.0 - 0.15 - toy.sunk + 0.03 * sin(clock * 2.0 + toy.start)
		toy.body.position = at
		toy.shape.disabled = toy.popped > 0.0 or absf(at.x) > half_x() + 1.0


# ---- Rules (host) -------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	clock += delta
	_place_toys()
	super(delta)


func tick_host(delta: float) -> void:
	for toy: Toy in _toys:
		toy.popped = maxf(toy.popped - delta, 0.0)
		toy.set_meta("load", 0)
	for alien: Alien in net_world.alien_list():
		var at: Vector3 = alien.global_position
		var seat: int = alien.player_index
		alien.friction_scale = 1.0
		alien.accel_scale = 1.0
		if at.y < WET or absf(at.x) > half_x() + 0.75 and absf(at.z) < shore():
			_splash(alien)
			continue
		if not alien.is_on_floor():
			continue
		if absf(at.z) > shore():
			var here: int = 1 if at.z > 0.0 else -1
			if here != (_side[seat] as int) and not alien.is_stunned():
				_side[seat] = here
				points[seat] = (points[seat] as int) + (2 if here == shining else 1)
				shining = -here
			continue
		var toy: Toy = toy_under(at)
		if toy == null:
			continue
		match toy.kind:
			Kind.SPONGE:
				toy.set_meta("load", (toy.get_meta("load") as int) + 1)
			Kind.SOAP:
				alien.friction_scale = 0.06
				alien.accel_scale = 0.3
			Kind.BUBBLE:
				if not alien.is_stunned():
					alien.launch(10.4)
				toy.popped = POP_TIME
	for toy: Toy in _toys:
		var many: int = toy.get_meta("load")
		toy.sunk = clampf(toy.sunk + (SINK * float(many) if many > 0 else -RISE) * delta, 0.0, 1.6)


func toy_under(at: Vector3) -> Toy:
	for toy: Toy in _toys:
		if toy.popped > 0.0:
			continue
		var off: Vector3 = (at - toy.body.position).abs()
		var size: Vector2 = SIZES[toy.kind]
		if off.x < size.x / 2.0 + 0.4 and off.z < size.y / 2.0 + 0.4:
			return toy
	return null


func _splash(alien: Alien) -> void:
	var seat: int = alien.player_index
	_splashes[seat] = (_splashes[seat] as int) + 1
	var side: float = float(_side[seat] as int)
	alien.global_position = Vector3(clampf(alien.global_position.x, -half_x() + 1.0, half_x() - 1.0), MAT_TOP + 1.8, side * (shore() + MAT_DEPTH * 0.6))
	alien.velocity = Vector3.ZERO
	alien.reset_physics_interpolation()
	alien.drop_guard()
	alien.receive_shove(Vector3.ZERO)  # sits there dripping for a moment
	alien._safe_left = 1.2


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(points.get(seat, 0) as int)
	return result


func collect_state() -> Dictionary:
	var sunk := PackedByteArray()
	for toy: Toy in _toys:
		sunk.append(255 if toy.popped > 0.0 else clampi(roundi(toy.sunk * 100.0), 0, 200))
	return {"s": _seed, "c": clock, "k": sunk, "p": points, "x": shining, "w": _splashes}


func apply_state(game_state: Dictionary) -> void:
	if _toys.is_empty() and (game_state.get("s", 0) as int) != 0:
		_fill_bath(game_state["s"] as int)
	var now: float = game_state.get("c", clock)
	clock = lerpf(clock, now, 0.2) if absf(clock - now) < 0.5 else now
	points = game_state.get("p", points) as Dictionary
	shining = game_state.get("x", shining) as int
	_splashes = game_state.get("w", _splashes) as Dictionary
	var sunk: PackedByteArray = game_state.get("k", PackedByteArray())
	for index: int in mini(sunk.size(), _toys.size()):
		_toys[index].popped = 1.0 if sunk[index] == 255 else 0.0
		if sunk[index] < 255:
			_toys[index].sunk = float(sunk[index]) / 100.0


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	if phase != Phase.PLAYING or alien.is_stunned():
		return
	var seat: int = alien.player_index
	var at: Vector3 = alien.global_position
	var plan: Dictionary = _bot_plan.get_or_add(seat, {"toy": null, "wait": randf() * bot.by_level(1.6, 0.7, 0.3), "air": 0.0, "stay": 0.0})
	var way: int = -(_side[seat] as int)  # where to: 1 = toward the front
	bot.effort = 1.0
	if not alien.is_on_floor():
		plan["air"] = maxf((plan["air"] as float) - delta, 0.0)
		var there: Vector3 = at + Vector3(0.0, 0.0, float(way) * 2.0)
		if plan["toy"] != null:
			there = place_of(plan["toy"] as Toy, clock + (plan["air"] as float) * 0.6)
		elif absf(at.z) < shore() + 1.0:
			var near: Toy = _bot_next(at, way, bot, null)
			there = Vector3(at.x, 0.0, float(way) * (shore() + 1.0)) if absf(at.z - float(way) * shore()) < 2.2 else (place_of(near, clock + 0.3) if near != null else there)
		bot.steer_to(there, 0.15)
		return
	plan["wait"] = (plan["wait"] as float) - delta
	var on_mat: bool = absf(at.z) > shore()
	var under: Toy = null if on_mat else toy_under(at)
	plan["stay"] = 0.0 if on_mat else (plan["stay"] as float) + delta
	var urgent: bool = not on_mat and (absf(at.x) > half_x() - 1.6 or (under != null and under.sunk > 0.45) or (plan["stay"] as float) > 3.5)
	# Is the other mat within reach?
	if not on_mat and absf(at.z - float(way) * (shore() + 0.5)) < 2.7:
		plan["toy"] = null
		bot.steer(Vector2(0.0, float(way)))
		if (plan["wait"] as float) <= 0.0 or urgent:
			alien.queue_action("jump")
			plan["wait"] = randf_range(0.1, 0.4) * bot.by_level(3.0, 1.4, 0.7)
		return
	var next: Toy = _bot_next(at, way, bot, under)
	if next != null and ((plan["wait"] as float) <= 0.0 or urgent):
		var land: Vector3 = place_of(next, clock + 0.55)
		var gap: float = Vector2(land.x - at.x, land.z - at.z).length()
		if gap < 3.5:
			plan["toy"] = next
			plan["air"] = 0.7
			plan["wait"] = randf_range(0.15, 0.5) * bot.by_level(3.0, 1.4, 0.7)
			bot.steer_to(land, 0.1)
			alien.queue_action("jump")
			return
	if on_mat:
		var edge: float = float(_side[seat] as int) * (shore() + 0.6)
		var across: float = place_of(next, clock + 0.7).x if next != null else at.x * 0.5
		bot.steer_to(Vector3(clampf(across, -half_x() + 1.0, half_x() - 1.0), 0.0, edge), 0.25)
	elif under != null:
		bot.steer_to(place_of(under, clock + 0.1), 0.2)


## The nearest toy to jump to, one lane further on. In trouble any other toy will do.
func _bot_next(at: Vector3, way: int, bot: Bot, under: Toy) -> Toy:
	var best: Toy = null
	var best_cost: float = INF
	for toy: Toy in _toys:
		if toy == under or toy.popped > 0.0 or toy.sunk > 0.5:
			continue
		var there: Vector3 = place_of(toy, clock + 0.55)
		var on: float = (there.z - at.z) * float(way)
		if on < 0.7 or on > 3.6 or absf(there.x) > half_x() - 0.6:
			continue
		var cost: float = Vector2(there.x - at.x, there.z - at.z).length() + (bot.by_level(0.0, 0.5, 1.0) if toy.kind in [Kind.SOAP, Kind.SPONGE] else 0.0)
		for other: Alien in net_world.alien_list():  # taken: only when there is nothing else
			if absf(other.global_position.z - there.z) < 0.9 and absf(other.global_position.x - toy.body.position.x) < 1.2 and toy.kind != Kind.BOAT:
				cost += bot.by_level(0.3, 1.2, 2.0)
		if cost < best_cost:
			best_cost = cost
			best = toy
	return best


# ---- The picture ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	var whirl: float = _whirl(clock)
	_water.set_shader_parameter("swirl", whirl)
	if (whirl > 0.0) != _plugged:
		_plugged = whirl > 0.0
		if _plugged and phase == Phase.PLAYING:
			Sfx.play("whoosh", 0.0, 0.5)
			add_shake(0.3)
	for side: int in _glow:
		for node: Node3D in _glow[side] as Array:
			node.visible = side == shining
		((_glow[side] as Array)[1] as Node3D).position.y = 1.5 + 0.12 * sin(clock * 4.0)
	for toy: Toy in _toys:
		_draw_toy(toy, delta)
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var at: Vector3 = alien.picture_position()
		var wet: int = _splashes.get(seat, 0)
		if wet != (_seen_splashes[seat] as int):
			_seen_splashes[seat] = wet
			Fx.burst(self, at, Color("bfe9ff"), 18, 6.0)
			Fx.popup(self, at + Vector3(0.0, 1.2, 0.0), "SPLASH!", Color("9fe0ff"), 84)
			Sfx.play("dive", -3.0, 0.8)
		var now: int = points.get(seat, 0)
		if now != (_seen_points[seat] as int):
			Fx.popup(self, at + Vector3(0.0, 1.7, 0.0), "+%d" % (now - (_seen_points[seat] as int)), Color("ffe08a"), 110)
			Fx.burst(self, at + Vector3(0.0, 0.6, 0.0), seat_color(seat), 16, 6.0)
			_seen_points[seat] = now
			Sfx.play("score", -4.0)
		alien.set_tag(str(now), seat_color(seat).lightened(0.35))


func _draw_toy(toy: Toy, delta: float) -> void:
	var here: bool = toy.popped <= 0.0
	var was: Vector3 = toy.picture.position
	toy.picture.position = toy.body.get_global_transform_interpolated().origin if absf(was.x - toy.body.position.x) < 3.0 else toy.body.position
	toy.picture.rotation.y = -PLUG_TURN * _whirl(clock) * exp(-Vector2(toy.picture.position.x, toy.picture.position.z).length_squared() / 11.0)
	toy.picture.scale = toy.picture.scale.lerp(Vector3.ONE if here else Vector3.ONE * 0.02, 1.0 - exp(-(9.0 if here else 40.0) * delta))
	if here == toy.seen_popped:
		toy.seen_popped = not here
		if not here:
			Fx.burst(self, toy.picture.position, Color("e8f8ff"), 14, 6.0)
			Sfx.play("pop", -5.0)


func _build_toy(toy: Toy) -> void:
	var size: Vector2 = SIZES[toy.kind]
	toy.body = AnimatableBody3D.new()
	toy.body.sync_to_physics = false
	toy.shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, TOP + 0.3, size.y)
	toy.shape.shape = box
	toy.body.add_child(toy.shape)
	add_child(toy.body)
	toy.picture = Node3D.new()
	toy.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(toy.picture)
	var up: float = TOP / 2.0 + 0.15
	match toy.kind:
		Kind.RING:
			var tube := TorusMesh.new()
			tube.inner_radius = 0.42
			tube.outer_radius = 1.0
			_part(toy.picture, tube, Vector3(0.0, up - 0.29, 0.0), Look.toy_material(Color("ffcf3e"), 0.35))
			var disc := CylinderMesh.new()
			disc.top_radius = 0.6
			disc.bottom_radius = 0.6
			disc.height = 0.1
			_part(toy.picture, disc, Vector3(0.0, up - 0.08, 0.0), Look.toy_material(Color("fff1c0"), 0.6))
			RoomKit.prop(toy.picture, "duck", Vector3(0.0, up - 0.12, -0.92), 0.0, 0.34)
		Kind.SPONGE:
			_part(toy.picture, Look.rounded_box(Vector3(size.x, 0.62, size.y), 0.14), Vector3(0.0, up - 0.31, 0.0), Look.toy_material(Color("f7a94a"), 0.95))
			for hole: int in 9:
				var dot := CylinderMesh.new()
				dot.top_radius = 0.07 + 0.04 * float(hole % 3)
				dot.bottom_radius = dot.top_radius
				dot.height = 0.02
				_part(toy.picture, dot, Vector3(sin(float(hole) * 2.4) * 0.72, up, cos(float(hole) * 1.9) * 0.54), Look.toy_material(Color("c97f2a"), 0.95))
		Kind.BOAT:
			_part(toy.picture, Look.rounded_box(Vector3(size.x, 0.6, size.y), 0.28), Vector3(0.0, up - 0.34, 0.0), Look.toy_material(Color("e4574f"), 0.4))
			_part(toy.picture, Look.rounded_box(Vector3(size.x - 0.4, 0.14, size.y - 0.34), 0.06), Vector3(0.0, up - 0.07, 0.0), Look.toy_material(Color("fff3dc"), 0.6))
			for stripe: float in [-1.0, 1.0]:
				_part(toy.picture, Look.rounded_box(Vector3(size.x - 0.7, 0.03, 0.12), 0.01), Vector3(0.0, up + 0.01, stripe * 0.4), Look.toy_material(Color("5aa7e0"), 0.5))
		Kind.SOAP:
			var bar: StandardMaterial3D = Look.toy_material(Color("f29ac4"), 0.06)
			bar.metallic_specular = 0.9
			_part(toy.picture, Look.rounded_box(Vector3(size.x, 0.6, size.y), 0.26), Vector3(0.0, up - 0.30, 0.0), bar)
			_part(toy.picture, Look.rounded_box(Vector3(size.x * 0.55, 0.03, size.y * 0.42), 0.01), Vector3(0.0, up + 0.005, 0.0), Look.toy_material(Color("ffd0e6"), 0.1))
			for foam: int in 6:
				var ball := SphereMesh.new()
				ball.radius = 0.12 + 0.05 * float(foam % 3)
				ball.height = ball.radius * 2.0
				_part(toy.picture, ball, Vector3(sin(float(foam) * 1.1) * 1.0, 0.02, cos(float(foam) * 1.1) * 0.78), Look.toy_material(Color("ffffff"), 0.4))
		Kind.BUBBLE:
			var ball := SphereMesh.new()
			ball.radius = 0.85
			ball.height = 1.5
			var skin := ShaderMaterial.new()
			skin.shader = load("res://shaders/block_bubble.gdshader")
			skin.set_shader_parameter("main_color", Color("ff6fd0"))
			# A pink heart inside, a clear skin round it, two bright spots and a ring of foam on the water.
			var core := SphereMesh.new()
			core.radius = 0.62
			core.height = 1.05
			_part(toy.picture, core, Vector3(0.0, up - 0.68, 0.0), Look.glow_material(Color("ff8fdc"), 0.55)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_part(toy.picture, ball, Vector3(0.0, up - 0.72, 0.0), skin).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for spot: Array in [[0.13, Vector3(-0.34, up - 0.16, 0.36)], [0.07, Vector3(-0.12, up - 0.05, 0.42)]]:
				var shine := SphereMesh.new()
				shine.radius = spot[0]
				shine.height = (spot[0] as float) * 1.2
				_part(toy.picture, shine, spot[1] as Vector3, Look.glow_material(Color("ffffff"), 1.0))
			var foam := TorusMesh.new()
			foam.inner_radius = 0.82
			foam.outer_radius = 1.08
			_part(toy.picture, foam, Vector3(0.0, 0.02, 0.0), Look.toy_material(Color("ffffff"), 0.6)).scale.y = 0.4


func _part(parent: Node3D, mesh: Mesh, at: Vector3, paint: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position = at
	parent.add_child(node)
	return node
