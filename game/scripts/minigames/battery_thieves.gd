class_name BatteryThieves
extends Minigame
## Battery Thieves. Batteries lie spread evenly over the bench, every player has a goal. Whatever lies inside your circle
## when time runs out is yours, however it got there.
##
## Batteries are real physics objects on the host. Walk over one to snatch it (up to two), carry
## it home or THROW it (grab key). Shoving kicks loose ones about, and a shoved carrier spills
## the lot. So does a carrier who shoves or dashes: hands full means walk, throw, or let go.
## A robbed player gets a siren over their head, and the dash is ready at once.
## The bench joins in, more and more: rolling tape, a magnet, sparks (bench_trouble.gd).
## Clients get positions from the host and draw the carrying themselves, so it never lags.

const GAME_SECONDS: float = 60.0
## Pressing grab reaches this far; just walking over a battery is enough too.
const GRAB_RANGE: float = 2.0
const TOUCH_RANGE: float = 1.05
const KICK_RANGE: float = 2.1
const MAX_CARRY: int = 2
## Pause between two pick-ups, and after being shoved, so nobody scoops everything at once.
const PICKUP_GAP: float = 0.35
const DROP_GAP: float = 1.0
const BASE_RADIUS: float = 1.9
const CARRY_SLOWDOWN: float = 0.13  # per battery
const CARRY_HEIGHT: float = 1.95
const STACK_STEP: float = 0.72
const GRAVITY: float = 24.0
const AIR_DRAG: float = 0.4
const THROW_SPEED: float = 7.0
const THROW_LIFT: float = 5.0
## A throw roughly toward your own base is bent to land in it.
const THROW_HELP_DEGREES: float = 32.0
const THROW_HELP_RANGE: float = 8.0
const BONK_SPEED: float = 4.5
## Shoves are for making a thief spill, not for sending anyone flying: a light push, quickly back
## on your feet, and a moment in which nobody can knock you over again.
const HIT_SCALE: float = 0.6
const STUN_SCALE: float = 0.65
const SAFE_AFTER_HIT: float = 1.2
const SIREN_SECONDS: float = 5.0
const LAYER_WORLD: int = 1
const LAYER_BATTERY: int = 4
const LAYER_GUARD: int = 8
## One layout per number of players: two sides, a triangle, four corners. Five and more stand on an
## oval, so everybody has exactly two neighbours to rob and be robbed by.
const LAYOUTS: Array = [
	[Vector3(-5.0, 0.0, 0.0), Vector3(5.0, 0.0, 0.0)],
	[Vector3(-4.6, 0.0, 3.6), Vector3(4.6, 0.0, 3.6), Vector3(0.0, 0.0, -4.4)],
	[Vector3(-4.6, 0.0, 4.2), Vector3(4.6, 0.0, 4.2), Vector3(-4.6, 0.0, -4.2), Vector3(4.6, 0.0, -4.2)],
]
## Half the width and depth of the arena for each of them.
const HALVES: Array[Vector2] = [Vector2(7.4, 4.4), Vector2(7.0, 6.6), Vector2(7.0, 7.0)]


@export_group("Batteries")
@export_range(1, 6) var batteries_each: int = 3
## So many more for 2, 3, 4 and 8 players: with fewer rivals there is more to grab.
@export var batteries_extra: Vector4i = Vector4i(3, 2, 2, 4)
## How far from the goals and from the fence they lie at the start.
@export_range(0.0, 2.0, 0.05) var clear_of_goals: float = 0.6
@export_range(0.5, 2.5, 0.05) var clear_of_fence: float = 1.0
@export_group("The bench joins in")
## Seconds into the game when each kind of trouble begins, and seconds from one to the next.
@export_range(0.0, 60.0, 1.0) var tape_from: float = 12.0
@export_range(2.0, 30.0, 0.5) var tape_every: float = 7.0
@export_range(0.0, 60.0, 1.0) var magnet_from: float = 25.0
@export_range(4.0, 40.0, 0.5) var magnet_every: float = 13.0
@export_range(0.0, 60.0, 1.0) var sparks_from: float = 38.0
@export_range(2.0, 30.0, 0.5) var sparks_every: float = 5.0
## Everything shows itself this long before it does something.
@export_range(0.4, 3.0, 0.1) var warning_seconds: float = 1.3
@export_range(2.0, 15.0, 0.5) var tape_speed: float = 7.5
@export_range(1.0, 8.0, 0.1) var magnet_reach: float = 4.0
@export_range(1.0, 12.0, 0.5) var magnet_pull: float = 5.5
@export_range(0.5, 6.0, 0.1) var magnet_seconds: float = 2.6
@export_range(0.5, 3.0, 0.1) var spark_size: float = 1.15
@export_group("")


class Battery extends RefCounted:
	var id: int = 0
	var position: Vector3 = Vector3.ZERO
	var turn: Quaternion = Quaternion.IDENTITY
	var holder: int = -1  # seat carrying it, or -1
	var base: int = -1  # seat whose circle it lies in, or -1 when loose or carried
	var thrower: int = -1  # seat that threw it, while it can still bonk someone
	var danger: float = 0.0
	var body: RigidBody3D  # host only
	# The picture, on every machine:
	var node: Node3D
	var skin: StandardMaterial3D
	var shown_holder: int = -1
	var shown_base: int = -1
	var slip: Vector3 = Vector3.ZERO  # how far the picture still is from where it belongs
	var goal_before: Vector3 = Vector3.ZERO
	var fall: float = 0.0
	var pop := Spring.new(1.0)
	var lean_x := Spring.new()
	var lean_z := Spring.new()


var _batteries: Array[Battery] = []
var _centers: Array[Vector3] = []
var _pickup_wait: Dictionary = {}
var _siren_left: Dictionary = {}
var _siren_seats: PackedInt32Array = PackedInt32Array()
var _siren_nodes: Dictionary = {}
var _beacons: Dictionary = {}
var _count_labels: Dictionary = {}
var _clock: float = 0.0
var _elapsed: float = 0.0
var _trouble: BenchTrouble


func title() -> String:
	return "BATTERY THIEVES"


func rules() -> String:
	return "Bring the most batteries into your own circle!\nCarry or throw them, and snatch them from other circles.\nA shove or a dash makes you spill yours.\nWatch out: the workbench joins the fight."


func controls() -> Array:
	var mine: Alien = my_alien()
	var full_hands: bool = mine != null and mine.carrying
	return [["move", "Move"], ["grab", "Throw battery" if full_hands else "Grab battery"], ["shove", "Shove"], ["lunge", "Dive"], ["jump", "Jump"]]


func duration() -> float:
	return GAME_SECONDS


func spawn_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for center: Vector3 in _bases():
		points.append(center + Vector3(0.0, 0.1, 0.0))
	return points


func base_of(seat: int) -> Vector3:
	return _bases()[slot_of(seat) % crowd]


func _bases() -> Array[Vector3]:
	if _centers.is_empty():
		if crowd <= 4:
			_centers.assign(LAYOUTS[crowd - 2] as Array)
		else:
			for spot: Vector3 in oval_of_spots(3.9 + 0.44 * float(crowd), 3.8 + 0.2 * float(crowd)):
				_centers.append(spot * Vector3(1.0, 0.0, 1.0))
	return _centers


## Half the width and depth of the bench.
func _half() -> Vector2:
	if crowd <= 4:
		return HALVES[crowd - 2]
	return Vector2(3.9 + 0.44 * float(crowd) + 2.1, 3.8 + 0.2 * float(crowd) + 2.1)


func _battery_count() -> int:
	return batteries_each * crowd + roundi(by_crowd(batteries_extra.x, batteries_extra.y, batteries_extra.z, batteries_extra.w))


## Evenly over the whole bench, clear of the goals: every battery gets about the same piece of floor to itself.
## (Start far apart, then let each move to the middle of the floor that is nearest to it, a few times over.)
func spread_out(many: int) -> Array[Vector3]:
	const STEP: float = 0.55
	var half: Vector2 = _half() - Vector2.ONE * clear_of_fence
	var across: int = ceili(half.x / STEP)
	var deep: int = ceili(half.y / STEP)
	var floor_spots := PackedVector2Array()
	for x: int in range(-across, across + 1):
		for z: int in range(-deep, deep + 1):
			var at := Vector2(half.x * float(x) / float(across), half.y * float(z) / float(deep))
			if room_beside_goals(Vector3(at.x, 0.0, at.y)) > clear_of_goals:
				floor_spots.append(at)
	var chosen := PackedVector2Array([Vector2.ZERO])
	while chosen.size() < many:
		var far := Vector2.ZERO
		var most: float = -1.0
		for spot: Vector2 in floor_spots:
			var near: float = INF
			for other: Vector2 in chosen:
				near = minf(near, spot.distance_squared_to(other))
			if near > most + 0.001:
				most = near
				far = spot
		chosen.append(far)
	for turn: int in 14:
		var sums := PackedVector2Array()
		var counts := PackedInt32Array()
		sums.resize(many)
		counts.resize(many)
		for spot: Vector2 in floor_spots:
			var nearest: int = 0
			for index: int in range(1, many):
				if spot.distance_squared_to(chosen[index]) < spot.distance_squared_to(chosen[nearest]):
					nearest = index
			sums[nearest] += spot
			counts[nearest] += 1
		for index: int in many:
			if counts[index] > 0:
				chosen[index] = sums[index] / float(counts[index])
	var spots: Array[Vector3] = []
	for at: Vector2 in chosen:
		var spot := Vector3(at.x, 0.42, at.y)
		for seat: int in seats():  # the middle of a bent piece of floor can lie in a goal
			var off: Vector3 = (spot - base_of(seat)) * Vector3(1.0, 0.0, 1.0)
			if off.length() < BASE_RADIUS + clear_of_goals:
				spot = base_of(seat) + off.normalized() * (BASE_RADIUS + clear_of_goals) + Vector3(0.0, 0.42, 0.0)
		spots.append(spot)
	return spots


## Metres from here to the edge of the nearest goal (below zero: inside it).
func room_beside_goals(at: Vector3) -> float:
	var least: float = INF
	for seat: int in seats():
		least = minf(least, _flat_distance(at, base_of(seat)) - BASE_RADIUS)
	return least


## A duel happens on a wide, shallow court, so the camera can come closer.
func camera_from() -> Vector3:
	return camera_target() + (super() - super.camera_target()) * by_crowd(0.86, 0.96, 1.0, 1.2)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.2, by_crowd(0.2, -0.3, -0.5, -0.3))


func mood() -> String:
	return "bench"


func build_world() -> void:
	var half: Vector2 = _half()
	Look.add_mat(self, half.x, Color("4f8580"), Color("467a77"), 2, Color("a9d6c4"), half.y)
	RoomKit.fence(self, half.x, "blocks", [Color("7d8699"), Color("c9a77c")] as Array[Color], half.y)
	keep_inside(half.x, half.y)
	RoomKit.workbench(self, half.x)
	_build_guards(half)
	_trouble = BenchTrouble.new()
	add_child(_trouble)
	_trouble.setup(self, half)
	for seat: int in seats():
		_build_base(seat)
	var spots: Array[Vector3] = spread_out(_battery_count())
	for index: int in spots.size():
		var battery := Battery.new()
		battery.id = index
		_place_battery(battery, spots[index])


func _place_battery(battery: Battery, at: Vector3) -> void:
	battery.position = at
	battery.goal_before = at
	_build_battery(battery)
	_batteries.append(battery)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		alien.grab_pressed.connect(_on_grab)
		alien.was_shoved.connect(_on_shoved)
		alien.swung.connect(_on_swung)
		alien.dashed.connect(_spill)
		alien.hit_scale = HIT_SCALE
		alien.stun_scale = STUN_SCALE
		alien.safe_after_hit = SAFE_AFTER_HIT


## A word for each new kind of trouble.
func shout() -> String:
	for entry: Array in [[tape_from, "ROLLING TAPE!"], [magnet_from, "MAGNET!"], [sparks_from, "SPARKS!"]]:
		if _elapsed >= (entry[0] as float) and _elapsed < (entry[0] as float) + 1.5:
			return entry[1] as String
	return ""


## Nobody carries them and they lie in no goal: those the magnet can have.
func loose_batteries() -> Array[Battery]:
	return _batteries.filter(func(battery: Battery) -> bool: return battery.holder < 0 and _circle_at(battery.position) < 0)


func push_battery(battery: Battery, speed: Vector3) -> void:
	_unlock(battery)
	battery.body.linear_velocity = speed


func tick_host(delta: float) -> void:
	_elapsed += delta
	_trouble.tick(_elapsed, delta)
	for battery: Battery in _batteries:
		battery.danger = maxf(battery.danger - delta, 0.0)
		if battery.holder >= 0:
			_tick_carried(battery)
		else:
			_tick_free(battery)
	for seat: int in seats():
		_pickup_wait[seat] = maxf((_pickup_wait.get(seat, 0.0) as float) - delta, 0.0)
		_try_pick_up(alien_of(seat), TOUCH_RANGE)
	for seat: int in _siren_left.keys():
		_siren_left[seat] = (_siren_left[seat] as float) - delta
		if (_siren_left[seat] as float) <= 0.0:
			_siren_left.erase(seat)
	_siren_seats = PackedInt32Array(_siren_left.keys())


func _tick_carried(battery: Battery) -> void:
	var carrier: Alien = alien_of(battery.holder)
	if carrier == null:
		_release(battery, Vector3.ZERO)
		return
	battery.position = carrier.global_position + Vector3.UP * _carry_height(battery)
	battery.turn = Quaternion.IDENTITY
	battery.body.global_position = battery.position
	var home: Vector3 = base_of(battery.holder)
	if _flat_distance(carrier.global_position, home) < BASE_RADIUS - 0.2:
		# Hop off the head into a free spot in the circle.
		var slot: Vector3 = _free_slot(battery.holder)
		_release(battery, _ballistic(battery.position, slot, 0.38))
		battery.body.axis_lock_angular_x = true  # land on its feet
		battery.body.axis_lock_angular_z = true


func _tick_free(battery: Battery) -> void:
	battery.position = battery.body.global_position
	battery.turn = battery.body.global_basis.get_rotation_quaternion()
	if battery.body.collision_layer == 0 and battery.body.linear_velocity.y < 0.0 and battery.position.y < 0.75:
		battery.body.collision_layer = LAYER_BATTERY
		battery.body.collision_mask = LAYER_WORLD | LAYER_BATTERY | LAYER_GUARD
	var over: Vector2 = _half() + Vector2(0.6, 0.6)
	if battery.position.y < -1.0 or absf(battery.position.x) > over.x or absf(battery.position.z) > over.y:  # out of the arena somehow
		battery.body.linear_velocity = Vector3.ZERO
		battery.body.global_position = Vector3(0.0, 1.5, 0.0)
	# Flying over a circle does not count; lying in it does, also on top of another battery.
	var landed: bool = battery.position.y < 0.9 or battery.body.linear_velocity.length() < 0.5
	battery.base = _circle_at(battery.position) if landed else -1
	if battery.thrower >= 0 and battery.danger <= 0.0:
		battery.thrower = -1
	if battery.thrower >= 0:
		_try_bonk(battery)


## A flying battery knocks over the first rival it meets.
func _try_bonk(battery: Battery) -> void:
	var speed: Vector3 = battery.body.linear_velocity
	if speed.length() < BONK_SPEED:
		return
	for alien: Alien in net_world.alien_list():
		if alien.player_index == battery.thrower or alien.is_stunned() or Teams.together(alien.player_index, battery.thrower):
			continue
		if (alien.global_position + Vector3(0.0, 0.7, 0.0)).distance_to(battery.position) < 0.95:
			var way := Vector3(speed.x, 0.0, speed.z).normalized()
			alien.receive_shove.call_deferred(way * Alien.SHOVE_IMPULSE * 0.8)
			battery.thrower = -1
			battery.body.linear_velocity = -way * 2.0 + Vector3.UP * 4.0
			return


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(batteries_in_base(seat))
	return result


func batteries_in_base(seat: int) -> int:
	var count: int = 0
	for battery: Battery in _batteries:
		if battery.base == seat:
			count += 1
	return count


func is_carrying(seat: int) -> bool:
	return carried_by(seat) > 0


func carried_by(seat: int) -> int:
	var count: int = 0
	for battery: Battery in _batteries:
		count += int(battery.holder == seat)
	return count


func _carry_height(battery: Battery) -> float:
	return CARRY_HEIGHT + STACK_STEP * float(_stack_index(battery))


## 0 for the battery right above the head, 1 for the one on top of it.
func _stack_index(battery: Battery) -> int:
	var below: int = 0
	for other: Battery in _batteries:
		below += int(other.holder == battery.holder and other.id < battery.id)
	return below


## Per battery: position, rotation, who holds it and whose circle it counts for.
func collect_state() -> Dictionary:
	var places := PackedVector3Array()
	var turns := PackedFloat32Array()
	var holders := PackedInt32Array()
	var bases := PackedInt32Array()
	for battery: Battery in _batteries:
		places.append(battery.position)
		turns.append_array([battery.turn.x, battery.turn.y, battery.turn.z, battery.turn.w])
		holders.append(battery.holder)
		bases.append(battery.base)
	return {"p": places, "q": turns, "h": holders, "b": bases, "s": _siren_seats, "e": _elapsed, "t": _trouble.collect()}


func apply_state(game_state: Dictionary) -> void:
	var places: PackedVector3Array = game_state.get("p", PackedVector3Array())
	var turns: PackedFloat32Array = game_state.get("q", PackedFloat32Array())
	var holders: PackedInt32Array = game_state.get("h", PackedInt32Array())
	var bases: PackedInt32Array = game_state.get("b", PackedInt32Array())
	if places.size() != _batteries.size() or turns.size() != places.size() * 4 or holders.size() != places.size() or bases.size() != places.size():
		return
	for index: int in _batteries.size():
		var battery: Battery = _batteries[index]
		battery.position = places[index]
		battery.turn = Quaternion(turns[index * 4], turns[index * 4 + 1], turns[index * 4 + 2], turns[index * 4 + 3]).normalized()
		battery.holder = holders[index]
		battery.base = bases[index]
	_siren_seats = game_state.get("s", PackedInt32Array())
	_elapsed = game_state.get("e", _elapsed) as float
	_trouble.apply(game_state.get("t", PackedFloat32Array()) as PackedFloat32Array)


## Computer player: carrying -> go home. A thief nearby (or a siren on us) -> shove them.
## Otherwise walk to the nearest battery that is not in our own base and grab it.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	bot.effort = bot.by_level(0.6, 0.78, 0.95)
	var seat: int = alien.player_index
	var me: Vector3 = alien.global_position
	bot.polite = is_carrying(seat)  # a shove would cost it the batteries
	var out: Vector3 = _trouble.way_out(me)
	if out != Vector3.ZERO and fmod(_elapsed * 0.37 + float(seat) * 0.31, 1.0) < bot.by_level(0.35, 0.65, 0.92):
		bot.steer(Vector2(out.x, out.z))
		return
	if is_carrying(seat):
		bot.steer_to(base_of(seat), 0.2)
		# Someone on our heels and home straight ahead: throw it in.
		var home: Vector3 = (base_of(seat) - me) * Vector3(1.0, 0.0, 1.0)
		if bot.by_level(0.0, 1.0, 1.0) > 0.0 and home.length() > 2.6 and home.length() < 6.0 and alien.facing().dot(home.normalized()) > 0.9 and _rival_near(alien, 2.2):
			bot.press("grab", 1.0)
		return
	var thief: Alien = null
	var thief_distance: float = INF
	for other_seat: int in seats():
		if other_seat == seat or Teams.together(seat, other_seat) or not is_carrying(other_seat):
			continue
		var other: Alien = alien_of(other_seat)
		var gap: float = _flat_distance(me, other.global_position)
		if gap < thief_distance:
			thief_distance = gap
			thief = other
	# Only the one who was robbed gives chase; others shove a thief just when passing close by.
	if thief != null and (thief_distance < bot.by_level(1.4, 2.2, 3.2) or _siren_left.has(seat)):
		bot.steer_to(thief.global_position, 0.2)
		if thief_distance < 1.5:
			bot.press("shove", 1.6)
		return
	var best: Battery = null
	var best_score: float = INF
	for battery: Battery in _batteries:
		if battery.holder >= 0 or battery.base == seat or (battery.base >= 0 and Teams.together(seat, battery.base)):
			continue
		var score: float = _flat_distance(me, battery.position)
		if battery.base < 0:
			score -= 2.0  # loose batteries are an easy pick-up
		if score < best_score:
			best_score = score
			best = battery
	if best == null:
		bot.steer_to(base_of(seat), 0.5)
		return
	bot.steer_to(best.position, 0.3)
	if _flat_distance(me, best.position) < GRAB_RANGE - 0.4:
		bot.press("grab", 0.3)


func _rival_near(alien: Alien, reach: float) -> bool:
	for other: Alien in net_world.alien_list():
		if other != alien and _flat_distance(other.global_position, alien.global_position) < reach:
			return true
	return false


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Whose circle a point lies in (-1 for nobody's).
func _circle_at(at: Vector3) -> int:
	for seat: int in seats():
		if _flat_distance(at, base_of(seat)) < BASE_RADIUS:
			return seat
	return -1


# ---- What players do to batteries ----------------------------------------------------

## The grab key: take one within reach, otherwise throw what we carry.
func _on_grab(alien: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	# Just snatched one by walking? Then this press was meant to take it, not to throw it.
	if (_pickup_wait.get(alien.player_index, 0.0) as float) > 0.0:
		return
	if not _try_pick_up(alien, GRAB_RANGE):
		_throw(alien)


## Take the nearest battery within reach that is not already home in our own circle.
func _try_pick_up(alien: Alien, reach: float) -> bool:
	var seat: int = alien.player_index
	if alien.is_stunned() or (_pickup_wait.get(seat, 0.0) as float) > 0.0 or carried_by(seat) >= MAX_CARRY:
		return false
	var best: Battery = _nearest_takeable(alien, reach)
	if best == null:
		return false
	if best.base >= 0:
		_rob(best.base)
	best.holder = seat
	best.base = -1
	best.thrower = -1
	best.body.freeze = true
	best.body.collision_layer = 0
	best.body.collision_mask = 0
	_pickup_wait[seat] = PICKUP_GAP
	_update_load(alien)
	return true


func _nearest_takeable(alien: Alien, reach: float) -> Battery:
	var best: Battery = null
	var best_distance: float = reach
	for battery: Battery in _batteries:
		if battery.holder >= 0 or battery.position.y > 1.6:
			continue
		if _flat_distance(battery.position, base_of(alien.player_index)) < BASE_RADIUS:
			continue  # already home, or just hopping in
		if battery.base >= 0 and Teams.together(alien.player_index, battery.base):
			continue  # a team mate's circle
		if battery.thrower == alien.player_index:
			continue  # do not catch our own throw
		var distance: float = _flat_distance(battery.position, alien.global_position)
		if distance < best_distance:
			best_distance = distance
			best = battery
	return best


func _throw(alien: Alien) -> void:
	var top: Battery = null
	for battery: Battery in _batteries:
		if battery.holder == alien.player_index:
			top = battery  # they are in id order, so the last one is on top
	if top == null:
		return
	var way: Vector3 = alien.facing()
	var launch: Vector3 = way * THROW_SPEED + Vector3.UP * THROW_LIFT + Vector3(alien.velocity.x, 0.0, alien.velocity.z) * 0.6
	var home: Vector3 = (base_of(alien.player_index) - alien.global_position) * Vector3(1.0, 0.0, 1.0)
	var helped: bool = home.length() < THROW_HELP_RANGE and rad_to_deg(way.angle_to(home)) < THROW_HELP_DEGREES
	if helped:
		launch = _ballistic(top.position, _free_slot(alien.player_index), 0.45 + 0.05 * home.length())
	_release(top, launch, way.cross(Vector3.UP) * -9.0)
	if helped:  # sail over the ones already lying there (until it lands, see _tick_free)
		top.body.collision_layer = 0
		top.body.collision_mask = LAYER_WORLD | LAYER_GUARD
	top.thrower = alien.player_index
	top.danger = 1.2
	_pickup_wait[alien.player_index] = PICKUP_GAP


## A shove also kicks the loose batteries in front of us.
func _on_swung(alien: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	for battery: Battery in _batteries:
		if battery.holder >= 0 or battery.base == alien.player_index or Teams.together(alien.player_index, battery.base) or battery.position.y > 1.8:
			continue
		var offset: Vector3 = (battery.position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if offset.length() > KICK_RANGE or offset.normalized().dot(alien.facing()) < Alien.SHOVE_CONE_DOT:
			continue
		if battery.base >= 0:
			_rob(battery.base)
		var way: Vector3 = (offset.normalized() + alien.facing()).normalized()
		_unlock(battery)
		battery.body.linear_velocity = way * (alien.shove_power(way) + 2.0) + Vector3.UP * 3.5
		battery.body.angular_velocity = way.cross(Vector3.UP) * -8.0
		battery.thrower = alien.player_index
		battery.danger = 0.7
	_spill(alien)  # last, so this shove does not also kick our own


## Knocked over: everything we carried flies on in the direction of the hit.
func _on_shoved(alien: Alien) -> void:
	_pickup_wait[alien.player_index] = DROP_GAP
	_spill(alien, 0.7)


## Everything somebody carries falls. After a shove it flies on the way they were pushed; after a shove or dash of
## their own it drops behind them, so nobody dashes their loot home.
func _spill(alien: Alien, carry_on: float = -0.12) -> void:
	if not is_authority() or not is_carrying(alien.player_index):
		return
	_pickup_wait[alien.player_index] = DROP_GAP
	var spread: float = -0.5
	for battery: Battery in _batteries:
		if battery.holder == alien.player_index:
			var push := Vector3(alien.velocity.x, 0.0, alien.velocity.z).rotated(Vector3.UP, spread)
			_release(battery, push * carry_on + Vector3.UP * (5.0 if carry_on > 0.0 else 3.5), Vector3(randf_range(-9.0, 9.0), randf_range(-4.0, 4.0), randf_range(-9.0, 9.0)))
			spread += 1.0


## Let go of a carried battery and hand it to the physics.
func _release(battery: Battery, speed: Vector3, spin: Vector3 = Vector3.ZERO) -> void:
	var alien: Alien = alien_of(battery.holder)
	battery.holder = -1
	battery.base = -1
	battery.body.global_position = battery.position
	battery.body.collision_layer = LAYER_BATTERY
	battery.body.collision_mask = LAYER_WORLD | LAYER_BATTERY | LAYER_GUARD
	_unlock(battery)
	battery.body.freeze = false
	battery.body.linear_velocity = speed
	battery.body.angular_velocity = spin
	if alien != null:
		_update_load(alien)


func _unlock(battery: Battery) -> void:
	battery.body.axis_lock_angular_x = false
	battery.body.axis_lock_angular_z = false
	battery.body.sleeping = false


## The launch speed that lands exactly on `to` after `seconds`.
func _ballistic(from: Vector3, to: Vector3, seconds: float) -> Vector3:
	var way: Vector3 = (to - from) / seconds
	var drag: float = 1.0 + AIR_DRAG * seconds * 0.5
	return Vector3(way.x * drag, way.y + 0.5 * GRAVITY * seconds, way.z * drag)


## Being slower and holding the arms up both follow from how many we carry.
func _update_load(alien: Alien) -> void:
	var count: int = carried_by(alien.player_index)
	alien.speed_scale = 1.0 - CARRY_SLOWDOWN * float(count)
	alien.carrying = count > 0


func _rob(victim: int) -> void:
	_siren_left[victim] = SIREN_SECONDS
	var alien: Alien = alien_of(victim)
	if alien != null:
		alien.refill_dash()


func _free_slot(seat: int) -> Vector3:
	for index: int in 12:
		var slot: Vector3 = _slot_position(seat, index)
		var taken: bool = false
		for battery: Battery in _batteries:
			taken = taken or (battery.holder < 0 and _flat_distance(battery.position, slot) < 0.6)
		if not taken:
			return slot
	return base_of(seat)


## Rows of three: middle, behind, in front, and further behind.
func _slot_position(seat: int, index: int) -> Vector3:
	var row: float = [0.0, -0.8, 0.8, -1.4][index / 3]
	var across: float = (float(index % 3) - 1.0) * 0.8
	if crowd == 2:  # they come flying in from the side here, so the rows face the middle
		return base_of(seat) + Vector3(-row * signf(base_of(seat).x), 0.42, across)
	return base_of(seat) + Vector3(across, 0.42, row)


# ---- The picture, on every machine ---------------------------------------------------

func _process(delta: float) -> void:
	_clock += delta
	_trouble.draw(delta)
	var wanted: Battery = null
	var mine: Alien = my_alien()
	if mine != null and phase == Phase.PLAYING and carried_by(mine.player_index) < MAX_CARRY:
		wanted = _nearest_takeable(mine, GRAB_RANGE + 0.6)
	for battery: Battery in _batteries:
		_draw_battery(battery, delta, battery == wanted)
	for seat: int in _siren_nodes:
		var node: MeshInstance3D = _siren_nodes[seat]
		var alien: Alien = alien_of(seat)
		node.visible = _siren_seats.has(seat) and alien != null
		if node.visible:
			node.position = alien.picture_position() + Vector3(0.0, 2.1 + STACK_STEP * carried_by(seat), 0.0)
			var pulse: float = 0.5 + 0.5 * sin(_clock * 14.0)
			(node.mesh.material as StandardMaterial3D).emission_energy_multiplier = 0.5 + 3.0 * pulse


func _draw_battery(battery: Battery, delta: float, wanted: bool) -> void:
	var carrier: Alien = alien_of(battery.holder) if battery.holder >= 0 else null
	var goal: Vector3 = battery.position
	var turn: Quaternion = battery.turn
	if carrier != null:
		# Hung on the drawn alien, not on the last network message: it can never trail behind.
		goal = carrier.picture_position() + Vector3.UP * _carry_height(battery)
		turn = Quaternion(Vector3.UP, carrier.facing_yaw())
	elif battery.body != null:
		goal = battery.body.get_global_transform_interpolated().origin
	if battery.holder != battery.shown_holder or not is_authority() and battery.holder < 0:
		battery.slip = battery.node.position - goal
	if battery.holder != battery.shown_holder:
		_on_changed_hands(battery, carrier)
	# Snap into the hands within about a tenth of a second.
	battery.slip *= exp(-22.0 * delta)
	battery.node.position = goal + battery.slip

	# Carried ones lean back against every change of speed; the upper one swings more.
	var speed: Vector3 = (goal - battery.goal_before) / delta
	battery.goal_before = goal
	var sway: float = 0.05 * float(1 + _stack_index(battery)) if carrier != null else 0.0
	battery.lean_x.wobble(clampf(-speed.z * sway, -0.6, 0.6), 2.6, 0.22, delta)
	battery.lean_z.wobble(clampf(speed.x * sway, -0.6, 0.6), 2.6, 0.22, delta)
	if carrier != null:
		turn = Quaternion.from_euler(Vector3(battery.lean_x.x, 0.0, battery.lean_z.x)) * turn
	var facing: Quaternion = battery.node.quaternion.slerp(turn, 1.0 - exp(-28.0 * delta))
	var tall: float = clampf(battery.pop.wobble(1.0, 4.5, 0.3, delta), 0.6, 1.5)
	battery.node.basis = Basis(facing) * Basis.from_scale(Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall)))

	# Hitting the floor: a clack and a squash, louder from higher up.
	if carrier == null:
		if battery.fall < -3.0 and speed.y > -0.8:
			battery.pop.v -= 5.0
			Sfx.play("clack", clampf(-16.0 - battery.fall, -14.0, -4.0))
		battery.fall = speed.y
	else:
		battery.fall = 0.0
	if battery.holder < 0 and battery.base != battery.shown_base:
		_on_changed_circle(battery)
	battery.skin.emission_energy_multiplier = 0.35 + 0.35 * sin(_clock * 9.0) if wanted else 0.0


func _on_changed_hands(battery: Battery, carrier: Alien) -> void:
	battery.pop.v += 6.0
	if carrier != null:
		carrier.rig.play_grab()
		carrier.rig.kick(-3.0)
		Sfx.play("pick", 0.0 if carrier.is_mine() else -8.0)
		Fx.burst(self, battery.node.position, Color("ffe27a"), 6, 3.0)
		carrier.rumble(0.3, 0.0, 0.06)
		if battery.shown_base >= 0:
			_on_robbed(battery.shown_base)
		battery.shown_base = -1
	elif battery.shown_holder >= 0:
		var thrower: Alien = alien_of(battery.shown_holder)
		if thrower != null and not thrower.is_stunned():
			thrower.rig.play_shove()
			Sfx.play("throw", -4.0 if thrower.is_mine() else -10.0)
	battery.shown_holder = battery.holder


func _on_changed_circle(battery: Battery) -> void:
	if battery.shown_base >= 0:
		_on_robbed(battery.shown_base)
	battery.shown_base = battery.base
	if battery.base >= 0:
		var color: Color = seat_color(battery.base)
		var center: Vector3 = base_of(battery.base)
		Fx.ring(self, center, color.lightened(0.4), 2.3, 0.45)
		Fx.popup(self, center + Vector3(0.0, 1.4, 0.0), "+1", color.lightened(0.35))
		Sfx.play("score", -2.0 if battery.base == Net.local_seat() else -11.0)
	_refresh_counts()


func _on_robbed(seat: int) -> void:
	Fx.popup(self, base_of(seat) + Vector3(0.0, 1.4, 0.0), "-1", Color("ff6a5c"), 90)
	if seat == Net.local_seat():
		Sfx.play("steal", -4.0)
	_refresh_counts()


func _refresh_counts() -> void:
	for seat: int in _count_labels:
		var count: int = 0
		for battery: Battery in _batteries:
			count += int(battery.shown_base == seat)
		var label: Label3D = _count_labels[seat]
		if label.text != str(count):
			label.text = str(count)
			label.scale = Vector3.ONE * 1.6
			label.create_tween().tween_property(label, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		(_beacons[seat] as StandardMaterial3D).emission_energy_multiplier = 0.15 + float(count) * 0.25


# ---- Building ------------------------------------------------------------------------

## Tall invisible walls that only batteries feel, so a wild throw stays in play.
func _build_guards(half: Vector2) -> void:
	for side: int in 4:
		var guard := StaticBody3D.new()
		guard.collision_layer = LAYER_GUARD
		guard.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(half.x, half.y) * 2.0 + 2.0, 12.0, 1.0)
		shape.shape = box
		guard.add_child(shape)
		guard.rotation.y = PI / 2.0 * float(side)
		guard.position = Vector3(0.0, 6.0, -(half.y if side % 2 == 0 else half.x) - 0.5).rotated(Vector3.UP, guard.rotation.y)
		add_child(guard)


func _build_battery(battery: Battery) -> void:
	battery.skin = Look.toy_material(Color("ffd23a"), 0.35)
	battery.skin.emission_enabled = true
	battery.skin.emission = Color("ffb800")
	battery.skin.emission_energy_multiplier = 0.0
	battery.node = Node3D.new()
	battery.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	battery.node.position = battery.position
	add_child(battery.node)
	_add_can(battery.node, 0.33, 0.66, 0.0, battery.skin)
	_add_can(battery.node, 0.345, 0.16, -0.2, Look.toy_material(Color("3a3550"), 0.4))
	_add_can(battery.node, 0.14, 0.14, 0.39, Look.toy_material(Color("d5d8e2"), 0.25))
	if not is_authority():
		return
	var body := RigidBody3D.new()
	body.mass = 1.0
	body.gravity_scale = GRAVITY / 9.8
	body.angular_damp = 2.5
	body.linear_damp = AIR_DRAG
	body.continuous_cd = true
	body.collision_layer = LAYER_BATTERY
	body.collision_mask = LAYER_WORLD | LAYER_BATTERY | LAYER_GUARD
	var material := PhysicsMaterial.new()
	material.friction = 0.9
	material.bounce = 0.35
	body.physics_material_override = material
	var shape := CollisionShape3D.new()
	var can := CylinderShape3D.new()
	can.radius = 0.34
	can.height = 0.8
	shape.shape = can
	body.add_child(shape)
	body.position = battery.position
	add_child(body)
	battery.body = body


func _add_can(parent: Node3D, radius: float, height: float, y: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 32
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position.y = y
	parent.add_child(node)


func _build_base(seat: int) -> void:
	var color: Color = seat_color(seat)
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = BASE_RADIUS
	pad_mesh.bottom_radius = BASE_RADIUS
	pad_mesh.height = 0.06
	pad_mesh.material = Look.toy_material(color, 0.5)
	var pad := MeshInstance3D.new()
	pad.mesh = pad_mesh
	pad.position = base_of(seat) + Vector3(0.0, 0.03, 0.0)
	add_child(pad)
	var pillar_mesh := CylinderMesh.new()
	pillar_mesh.top_radius = 0.25
	pillar_mesh.bottom_radius = 0.35
	pillar_mesh.height = 1.6
	var glow: StandardMaterial3D = Look.glow_material(color, 0.8)
	pillar_mesh.material = glow
	var pillar := MeshInstance3D.new()
	pillar.mesh = pillar_mesh
	var toward_wall: Vector3 = Vector3(signf(base_of(seat).x), 0.0, signf(base_of(seat).z))
	pillar.position = base_of(seat) + Vector3(toward_wall.x * 1.3, 0.8, toward_wall.z * 1.3)
	add_child(pillar)
	_beacons[seat] = glow
	# Whose circle it is, as a shape too: at the near rim, where no battery is put down.
	add_shape(self, seat, 0.85, ink_on(color)).position = base_of(seat) + Vector3(0.0, 0.08, 1.38)
	var number := Label3D.new()
	number.text = "0"
	number.font = load("res://assets/fonts/fredoka_bold.tres")
	number.font_size = 130
	number.outline_size = 30
	number.pixel_size = 0.007
	number.modulate = Color.WHITE
	number.outline_modulate = color.darkened(0.55)
	number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	number.position = pillar.position + Vector3(0.0, 1.35, 0.0)
	add_child(number)
	_count_labels[seat] = number
	glow.emission_energy_multiplier = 0.15
	var siren_mesh := SphereMesh.new()
	siren_mesh.radius = 0.22
	siren_mesh.height = 0.44
	siren_mesh.material = Look.glow_material(Color(1.0, 0.15, 0.1), 2.0)
	var siren := MeshInstance3D.new()
	siren.mesh = siren_mesh
	siren.visible = false
	siren.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved every frame
	add_child(siren)
	_siren_nodes[seat] = siren
