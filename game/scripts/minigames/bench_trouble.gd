class_name BenchTrouble
extends Node3D
## What the workbench does during Battery Thieves, more and more of it: a roll of tape that rolls across, a magnet that
## comes down and pulls the loose batteries together (never one out of a goal), and patches of the floor that spark.
## Everything shows itself first. The host decides (tick), everybody draws (draw). All of it hits you while you are safe
## from the other players, too.

const EDGE: float = 1.6  # the tape comes in over the fence from this far out
const TAPE_SIZE: float = 0.82


class Tape extends RefCounted:
	var z: float = 0.0
	var way: float = 1.0
	var age: float = 0.0


class Spark extends RefCounted:
	var at: Vector3
	var age: float = 0.0


var game: BatteryThieves
var half: Vector2
var tapes: Array[Tape] = []
var sparks: Array[Spark] = []
var magnet_at: Vector3
var magnet_age: float = -1.0  # below 0: not there
var _next_tape: float = 0.0
var _next_magnet: float = 0.0
var _next_sparks: float = 0.0
# The picture.
var _tape_pictures: Array[Node3D] = []
var _tape_marks: Array[MeshInstance3D] = []
var _spark_pictures: Array[MeshInstance3D] = []
var _spark_lit: Array[bool] = []
var _magnet: Node3D
var _magnet_ring: MeshInstance3D
var _seen_pull: bool = false


func setup(of: BatteryThieves, size: Vector2) -> void:
	game = of
	half = size
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for index: int in 3:
		var mark: MeshInstance3D = _flat(BoxMesh.new(), Color(1.0, 0.35, 0.2, 0.3))
		(mark.mesh as BoxMesh).size = Vector3(half.x * 2.0, 0.02, TAPE_SIZE * 2.0)
		_tape_marks.append(mark)
		var holder := Node3D.new()
		add_child(holder)
		RoomKit.prop(holder, "tape", Vector3(0.0, 0.0, -0.3), 0.0, 1.3, 0.0, Vector3(90.0, 0.0, 0.0))
		_tape_pictures.append(holder)
	for index: int in 6:
		var disc := CylinderMesh.new()
		disc.top_radius = game.spark_size
		disc.bottom_radius = game.spark_size
		disc.height = 0.02
		_spark_pictures.append(_flat(disc, Color(1.0, 0.9, 0.3, 0.3)))
		_spark_lit.append(false)
	_build_magnet()
	draw(0.0)


func tape_seconds() -> float:
	return (half.x + EDGE) * 2.0 / game.tape_speed


func tape_x(tape: Tape) -> float:
	return tape.way * (-half.x - EDGE + maxf(tape.age - game.warning_seconds, 0.0) * game.tape_speed)


# ---- Host ------------------------------------------------------------------------------------

func tick(elapsed: float, delta: float) -> void:
	if elapsed >= game.tape_from and elapsed >= _next_tape:
		_next_tape = elapsed + game.tape_every * (0.7 if elapsed > game.sparks_from else 1.0)
		var tape := Tape.new()
		tape.z = randf_range(-1.0, 1.0) * (half.y - 1.4)
		tape.way = 1.0 if randf() < 0.5 else -1.0
		if tapes.size() < _tape_pictures.size():
			tapes.append(tape)
	if elapsed >= game.magnet_from and elapsed >= _next_magnet and magnet_age < 0.0:
		var place: Vector3 = _magnet_place()
		if place.is_finite():
			_next_magnet = elapsed + game.magnet_every
			magnet_at = place
			magnet_age = 0.0
		else:
			_next_magnet = elapsed + 2.0  # nothing lies loose: look again in a moment
	if elapsed >= game.sparks_from and elapsed >= _next_sparks:
		_next_sparks = elapsed + game.sparks_every
		_place_sparks()
	for tape: Tape in tapes.duplicate() as Array[Tape]:
		tape.age += delta
		if tape.age > game.warning_seconds + tape_seconds():
			tapes.erase(tape)
		elif tape.age > game.warning_seconds:
			_roll_over(tape)
	for spark: Spark in sparks.duplicate() as Array[Spark]:
		var before: float = spark.age
		spark.age += delta
		if before < game.warning_seconds and spark.age >= game.warning_seconds:
			_zap(spark)
		if spark.age > game.warning_seconds + 0.45:
			sparks.erase(spark)
	if magnet_age >= 0.0:
		magnet_age += delta
		if magnet_age > game.warning_seconds + game.magnet_seconds:
			magnet_age = -1.0
		elif magnet_age > game.warning_seconds:
			_pull(delta)


## Where the most loose batteries lie around, but clear of the goals. INF: none do.
func _magnet_place() -> Vector3:
	var loose: Array[BatteryThieves.Battery] = game.loose_batteries()
	var best := Vector3.INF
	var most: int = 0
	for centre: BatteryThieves.Battery in loose:
		var at: Vector3 = centre.position * Vector3(1.0, 0.0, 1.0)
		if game.room_beside_goals(at) < 1.0:
			at *= 0.6  # toward the middle
			if game.room_beside_goals(at) < 0.6:
				continue
		var many: int = 0
		for battery: BatteryThieves.Battery in loose:
			many += int(Vector2(battery.position.x - at.x, battery.position.z - at.z).length() < game.magnet_reach)
		if many > most:
			most = many
			best = at
	return best


func _place_sparks() -> void:
	var many: int = 2 + game.crowd / 3
	var aliens: Array[Alien] = game.net_world.alien_list()
	for index: int in many:
		if sparks.size() >= _spark_pictures.size():
			return
		var spark := Spark.new()
		spark.at = Vector3(randf_range(-1.0, 1.0) * (half.x - 1.4), 0.0, randf_range(-1.0, 1.0) * (half.y - 1.4))
		if index == 0 and not aliens.is_empty():  # one of them where somebody stands
			var chosen: Alien = aliens.pick_random()
			spark.at = chosen.global_position * Vector3(1.0, 0.0, 1.0)
		spark.age = -0.18 * float(index)
		sparks.append(spark)


## Only players: batteries stay where they are, it rolls over them.
func _roll_over(tape: Tape) -> void:
	var x: float = tape_x(tape)
	for alien: Alien in game.net_world.alien_list():
		var off: Vector3 = alien.global_position - Vector3(x, 0.0, tape.z)
		if absf(off.x) < TAPE_SIZE + 0.25 and absf(off.z) < 0.85 and off.y < 1.25:
			alien.hit_by_world(Vector3(tape.way * 6.5, 0.0, (signf(off.z) if absf(off.z) > 0.05 else 1.0) * 5.0))


func _zap(spark: Spark) -> void:
	for alien: Alien in game.net_world.alien_list():
		var off: Vector3 = alien.global_position - spark.at
		if Vector2(off.x, off.z).length() < game.spark_size + 0.15 and off.y < 0.5:
			var flat := Vector3(off.x, 0.0, off.z)
			alien.hit_by_world((flat.normalized() if flat.length() > 0.1 else alien.facing()) * 6.0)


func _pull(delta: float) -> void:
	for battery: BatteryThieves.Battery in game.loose_batteries():
		var off: Vector3 = magnet_at + Vector3(0.0, 1.5, 0.0) - battery.position
		if Vector2(off.x, off.z).length() < game.magnet_reach:
			var want: Vector3 = off.limit_length(1.0) * game.magnet_pull
			game.push_battery(battery, battery.body.linear_velocity.lerp(want, 1.0 - exp(-7.0 * delta)))


## Computer players: the way out of here, or zero when it is safe.
func way_out(at: Vector3) -> Vector3:
	for tape: Tape in tapes:
		if absf(at.z - tape.z) < TAPE_SIZE + 0.4 and tape.way * (at.x - tape_x(tape)) > -0.5:
			return Vector3(0.0, 0.0, 1.0 if (at.z > tape.z and tape.z < half.y - 2.4) or tape.z < 2.4 - half.y else -1.0)
	for spark: Spark in sparks:
		var off: Vector3 = (at - spark.at) * Vector3(1.0, 0.0, 1.0)
		if off.length() < game.spark_size + 0.4 and spark.age < game.warning_seconds + 0.1:
			return off.normalized() if off.length() > 0.1 else Vector3.RIGHT
	return Vector3.ZERO


## Small: a few numbers for everything that is there.
func collect() -> PackedFloat32Array:
	var rows := PackedFloat32Array([magnet_at.x, magnet_at.z, magnet_age, float(tapes.size())])
	for tape: Tape in tapes:
		rows.append_array([tape.z, tape.way, tape.age])
	for spark: Spark in sparks:
		rows.append_array([spark.at.x, spark.at.z, spark.age])
	return rows


func apply(rows: PackedFloat32Array) -> void:
	if rows.size() < 4 or (rows.size() - 4) % 3 != 0:
		return
	magnet_at = Vector3(rows[0], 0.0, rows[1])
	magnet_age = rows[2]
	tapes.clear()
	sparks.clear()
	for at: int in range(4, rows.size(), 3):
		if (at - 4) / 3 < int(rows[3]):
			var tape := Tape.new()
			tape.z = rows[at]
			tape.way = rows[at + 1]
			tape.age = rows[at + 2]
			tapes.append(tape)
		else:
			var spark := Spark.new()
			spark.at = Vector3(rows[at], 0.0, rows[at + 1])
			spark.age = rows[at + 2]
			sparks.append(spark)


# ---- The picture, on every machine -------------------------------------------------------------

func draw(delta: float) -> void:
	if not game.is_authority():  # between two messages from the host they go on by themselves
		for tape: Tape in tapes:
			tape.age += delta
		for spark: Spark in sparks:
			spark.age += delta
		if magnet_age >= 0.0:
			magnet_age += delta
	var time: float = Time.get_ticks_msec() * 0.001
	var blink: float = 0.5 + 0.5 * sin(time * 12.0)
	for index: int in _tape_pictures.size():
		var there: bool = index < tapes.size()
		_tape_marks[index].visible = there and tapes[index].age < game.warning_seconds + 0.2
		_tape_pictures[index].visible = there and tapes[index].age > game.warning_seconds
		if not there:
			continue
		var tape: Tape = tapes[index]
		_tape_marks[index].position = Vector3(0.0, 0.05, tape.z)
		_paint_of(_tape_marks[index]).albedo_color.a = 0.14 + 0.26 * blink
		var x: float = tape_x(tape)
		var over: float = clampf(1.0 - (half.x + EDGE - absf(x)) / (EDGE + 1.0), 0.0, 1.0)  # over the fence at both ends
		_tape_pictures[index].position = Vector3(x, TAPE_SIZE + 1.7 * over, tape.z)
		_tape_pictures[index].rotation.z = -x / TAPE_SIZE
	for index: int in _spark_pictures.size():
		var there: bool = index < sparks.size() and sparks[index].age > 0.0
		_spark_pictures[index].visible = there
		var lit: bool = there and sparks[index].age > game.warning_seconds
		if there:
			_spark_pictures[index].position = sparks[index].at + Vector3(0.0, 0.055 + 0.003 * float(index), 0.0)
			_paint_of(_spark_pictures[index]).albedo_color = Color(0.75, 0.93, 1.0, 0.55 + 0.4 * blink) if lit else Color(1.0, 0.86, 0.25, 0.14 + 0.3 * blink)
		if lit and not _spark_lit[index]:
			Fx.burst(game, sparks[index].at + Vector3(0.0, 0.3, 0.0), Color("cfeeff"), 14, 7.0)
			Fx.ring(game, sparks[index].at, Color("9fdcff"), game.spark_size + 0.4, 0.35)
			Sfx.play("smash", -7.0, 1.9)
		_spark_lit[index] = lit
	_draw_magnet(time, blink)


func _draw_magnet(time: float, blink: float) -> void:
	_magnet.visible = magnet_age >= 0.0
	_magnet_ring.visible = _magnet.visible
	var pulls: bool = magnet_age > game.warning_seconds
	if _magnet.visible:
		var down: float = smoothstep(0.0, game.warning_seconds * 0.9, magnet_age) * (1.0 - smoothstep(0.0, 0.5, magnet_age - game.warning_seconds - game.magnet_seconds + 0.5))
		_magnet.position = magnet_at + Vector3(0.0, lerpf(11.0, 3.1, down) + (0.06 * sin(time * 40.0) if pulls else 0.0), 0.0)
		_magnet.rotation.y = time * 0.7
		var shrink: float = 1.0 - fmod(time * 1.4, 1.0) if pulls else 1.0
		_magnet_ring.position = magnet_at + Vector3(0.0, 0.06, 0.0)
		_magnet_ring.scale = Vector3(shrink, 1.0, shrink)
		_paint_of(_magnet_ring).albedo_color = Color(1.0, 0.3, 0.35, 0.2 + 0.25 * (blink if not pulls else 1.0 - shrink))
	if pulls and not _seen_pull:
		Sfx.play("dive", -2.0, 0.5)
	_seen_pull = pulls


func _paint_of(node: MeshInstance3D) -> StandardMaterial3D:
	return node.material_override as StandardMaterial3D


func _flat(mesh: Mesh, color: Color) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = color
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	return node


## A toy horseshoe magnet on a string, its two feet down.
func _build_magnet() -> void:
	_magnet = Node3D.new()
	add_child(_magnet)
	var red: Color = Color("e4473f")
	Look.add_box(_magnet, Vector3(2.0, 0.6, 0.62), Vector3(0.0, 0.5, 0.0), red, false)
	for side: float in [-1.0, 1.0]:
		Look.add_box(_magnet, Vector3(0.6, 0.95, 0.62), Vector3(side * 0.7, -0.1, 0.0), red, false)
		Look.add_box(_magnet, Vector3(0.62, 0.4, 0.64), Vector3(side * 0.7, -0.72, 0.0), Color("dfe3ee"), false)
	var thread := CylinderMesh.new()
	thread.top_radius = 0.05
	thread.bottom_radius = 0.05
	thread.height = 16.0
	var line := MeshInstance3D.new()
	line.mesh = thread
	line.material_override = Look.toy_material(Color("4a4460"), 0.9)
	line.position.y = 8.8
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_magnet.add_child(line)
	var disc := CylinderMesh.new()
	disc.top_radius = game.magnet_reach
	disc.bottom_radius = game.magnet_reach
	disc.height = 0.02
	_magnet_ring = _flat(disc, Color(1.0, 0.3, 0.35, 0.25))
