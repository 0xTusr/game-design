class_name SlipperDerby
extends Minigame
## Slipper Derby: three laps round the bedroom floor on goofy rides. Push the stick where
## you want to go; the ride turns after it and slides in corners. Turbo on the dive button,
## zig-zag strips give a free boost, spilled milk is slippery (hop over it), and shoving works. Soft bumpers along both
## sides throw you back onto the track, and strips and milk lie somewhere else in every lap.

const LAPS: int = 3
const GAME_SECONDS: float = 100.0
const LAST_CALL: float = 10.0  # seconds the others get after the first one is in
const SPACING: float = 0.5
const LOST_AT: float = 5.0  # further than this from our stretch of track is lost
const LOST_SECONDS: float = 0.9
const EDGE := Vector2(17.5, 10.2)
const POINTS: Array[Vector2] = [
	Vector2(-5.0, 7.2), Vector2(2.0, 7.2), Vector2(9.0, 7.0), Vector2(13.2, 3.4), Vector2(11.6, -0.6), Vector2(7.4, -2.6),
	Vector2(5.6, -6.2), Vector2(1.6, -8.4), Vector2(-2.2, -6.4), Vector2(-3.6, -2.6), Vector2(-6.4, -1.0), Vector2(-8.6, -3.2),
	Vector2(-10.6, -6.8), Vector2(-14.0, -5.6), Vector2(-14.8, -0.6), Vector2(-13.0, 4.6), Vector2(-9.6, 6.8),
]
const RIDES: Array[String] = ["slipper", "duck", "rocket", "train"]
## For every lap: where along it (0 to 1) and how far to the side. The leader starts the next set.
const STRIPS: Array[Array] = [
	[Vector2(0.17, 0.0), Vector2(0.45, 0.6), Vector2(0.88, -0.5)],
	[Vector2(0.08, -0.7), Vector2(0.36, 0.6), Vector2(0.68, 0.0)],
	[Vector2(0.24, 0.7), Vector2(0.55, -0.6), Vector2(0.80, 0.2)],
]
const PUDDLES: Array[Array] = [
	[Vector2(0.27, 0.9), Vector2(0.385, -0.8), Vector2(0.60, 0.7), Vector2(0.73, -0.9), Vector2(0.52, -0.9), Vector2(0.80, 0.8), Vector2(0.33, 0.9), Vector2(0.665, -0.7)],
	[Vector2(0.15, 0.8), Vector2(0.47, 0.2), Vector2(0.77, 0.9), Vector2(0.23, -0.9), Vector2(0.56, -0.8), Vector2(0.86, -0.6), Vector2(0.93, 0.8), Vector2(0.41, -0.9)],
	[Vector2(0.12, -0.8), Vector2(0.31, 0.0), Vector2(0.64, 0.4), Vector2(0.90, -0.1), Vector2(0.44, 0.9), Vector2(0.71, -0.9), Vector2(0.05, 0.8), Vector2(0.49, -0.9)],
]
const PUDDLE_RADIUS: float = 0.95


@export_group("Track")
## How large the whole track is for 2, 3, 4 and 8 players, and half its width.
@export var track_sizes: Vector4 = Vector4(1.08, 1.17, 1.26, 1.45)
@export var half_widths: Vector4 = Vector4(2.0, 2.25, 2.45, 2.85)
@export_group("Bumpers")
## How much of the speed into a bumper comes back, and the least it throws you back with.
@export_range(0.0, 2.0, 0.05) var bumper_bounce: float = 0.75
@export_range(0.0, 10.0, 0.25) var bumper_least: float = 3.0
@export_group("Rides")
@export_range(4.0, 16.0, 0.1) var top_speed: float = 9.2
@export_group("")


class Racer extends RefCounted:
	var bumps: int = 0
	var seen_bumps: int = 0
	var progress: float = 0.0  # metres since the start line, all laps together
	var index: int = 0  # nearest point of the track
	var side: float = 0.0  # metres right of the middle
	var lost: float = 0.0
	var milk: float = 0.0
	var finish: float = -1.0
	var place: int = 1


var length: float = 0.0
var half_width: float = 2.1
var size: float = 1.0
## Which set of strips and milk lies there now.
var layout: int = 0
var _layouts: Array[Node3D] = []
var _shown_layout: int = -1
var _line: PackedVector2Array = []
var _elapsed: float = 0.0
var _racers: Dictionary[int, Racer] = {}
var _last_call: float = -1.0
var _seen_laps: Dictionary = {}
var _seen_boost: Dictionary = {}


func allows_block() -> bool:
	return false


func title() -> String:
	return "SLIPPER DERBY"


func rules() -> String:
	return "Three laps! Hold the way you want to go.\nZig-zags boost, hop over the milk: both move every lap."


func controls() -> Array:
	return [["move", "Steer"], ["lunge", "Turbo"], ["jump", "Hop"], ["shove", "Shove"]]


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "race"


func room_size() -> float:
	return by_crowd(track_sizes.x, track_sizes.y, track_sizes.z, track_sizes.w) * 1.08


func camera_from() -> Vector3:
	return camera_target() + Vector3(0.0, 15.0, 15.0) * by_crowd(0.96, 1.02, 1.08, 1.2)


func camera_target() -> Vector3:
	return Vector3(-2.0, 0.0, 5.6)


func spawn_points() -> Array[Vector3]:
	if _line.is_empty():
		# The whole track grows with them.
		half_width = by_crowd(half_widths.x, half_widths.y, half_widths.z, half_widths.w)
		size = by_crowd(track_sizes.x, track_sizes.y, track_sizes.z, track_sizes.w)
		_line = make_line(size)
		length = float(_line.size()) * SPACING
	var spots: Array[Vector3] = []
	for slot: int in crowd:
		var grid: Vector2 = _grid_of(slot)
		var at: Vector2 = point_at(grid.x, grid.y)
		spots.append(Vector3(at.x, 0.1, at.y))
	return spots


## Metres along the track (behind the line) and to the side. Two wide, or three with more than four players.
func _grid_of(slot: int) -> Vector2:
	if crowd > 4:
		return Vector2(-1.8 - 0.95 * float(slot), float(slot % 3 - 1) * 1.35)
	return Vector2(-1.8 - 1.5 * float(slot), 0.9 if slot % 2 == 0 else -0.9)


## A smooth closed line through POINTS, one point every SPACING metres.
static func make_line(scale_by: float = 1.0, points: Array[Vector2] = POINTS) -> PackedVector2Array:
	var rough := PackedVector2Array()
	var count: int = points.size()
	for index: int in count:
		for step: int in 20:
			rough.append(scale_by * points[index].cubic_interpolate(points[(index + 1) % count], points[(index - 1 + count) % count], points[(index + 2) % count], float(step) / 20.0))
	for turn: int in 90:
		var before: PackedVector2Array = rough.duplicate()
		for index: int in rough.size():
			rough[index] = before[index] * 0.5 + (before[index - 1] + before[(index + 1) % before.size()]) * 0.25
	rough.append(rough[0])
	var total: float = 0.0
	for index: int in rough.size() - 1:
		total += rough[index].distance_to(rough[index + 1])
	var steps: int = roundi(total / SPACING)
	var line := PackedVector2Array()
	var walked: float = 0.0
	var at: int = 0
	for step: int in steps:
		var goal: float = total * float(step) / float(steps)
		while walked + rough[at].distance_to(rough[at + 1]) < goal:
			walked += rough[at].distance_to(rough[at + 1])
			at += 1
		line.append(rough[at].move_toward(rough[at + 1], goal - walked))
	return line


func point_at(along: float, side: float = 0.0) -> Vector2:
	var way: Vector2 = way_at(along)
	var at: float = fposmod(along / SPACING, float(_line.size()))
	var index: int = int(at) % _line.size()
	return _line[index].lerp(_line[(index + 1) % _line.size()], at - floorf(at)) + Vector2(-way.y, way.x) * side


func way_at(along: float) -> Vector2:
	var index: int = int(fposmod(along / SPACING, float(_line.size()))) % _line.size()
	return (_line[(index + 2) % _line.size()] - _line[index - 1]).normalized()


func build_world() -> void:
	RoomKit.race_floor(self)
	_build_track()
	_build_walls()
	_build_roadside()
	# Toys on the grass-green rug inside the bends.
	var room := Node3D.new()
	room.scale = Vector3.ONE * size
	add_child(room)
	RoomKit.rug(room, Vector3(3.6, 0.0, 2.0), 3.3, Color("5f9a6a"), Color("8fc28a"))
	RoomKit.rug(room, Vector3(-8.6, 0.0, 2.2), 2.7, Color("d98f86"), Color("f3dfc6"))
	RoomKit.stack(room, Vector3(4.6, 0.1, 1.2), 20.0, ["block_star", "block_dot"], 0.8, 0.1)
	RoomKit.deco(room, "block_moon", Vector3(3.0, 0.1, 2.0), -14.0, 0.8, 0.1)
	RoomKit.deco(room, "rings", Vector3(-8.6, 0.1, 2.0), 0.0, 0.9, 0.1)
	RoomKit.deco(room, "crayon", Vector3(9.0, 0.0, 1.8), 40.0, 0.7, 0.1)
	RoomKit.scatter(room, Vector3(0.6, 0.0, 0.6), ["die", "button"], 0.6)
	RoomKit.deco(room, "ball", Vector3(11.4, 0.0, -7.2), 10.0, 1.0, 0.1)
	RoomKit.deco(room, "tape", Vector3(-5.4, 0.0, -7.6), 0.0, 1.0, 0.1)
	RoomKit.deco(room, "gear", Vector3(-10.6, 0.0, -2.4), 0.0, 0.7, 0.1)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var racer := Racer.new()
		racer.progress = _grid_of(slot_of(seat)).x
		racer.index = posmod(roundi(racer.progress / SPACING), _line.size())
		_racers[seat] = racer
		_seen_laps[seat] = 1
		alien.hit_scale = 0.75
		alien.safe_after_hit = 1.4
		alien.ride_speed = top_speed
		alien.ride_turn = 4.2
		alien.ride_grip = 5.0
		var way: Vector2 = way_at(racer.progress)
		alien.set_facing(Vector3(way.x, 0.0, way.y))
		alien.mount(_make_ride(RIDES[seat % RIDES.size()], seat_color(seat)), 0.52)
		alien.set_trail(Color(1.0, 0.98, 0.9, 0.55))


# ---- Rules (host) ----------------------------------------------------------------------

func tick_host(delta: float) -> void:
	_elapsed += delta
	if _last_call >= 0.0:  # stops at 0: below 0 means nobody is in yet
		_last_call = maxf(_last_call - delta, 0.0)
	for alien: Alien in net_world.alien_list():
		var racer: Racer = _racers[alien.player_index]
		if racer.finish < 0.0:
			_follow(alien, racer, delta)
	_rank_racers()
	for seat: int in _racers:
		layout = maxi(layout, clampi(floori(_racers[seat].progress / length), 0, LAPS - 1))


## Where is this racer along the track? Only the stretch near where it was counts, so
## cutting across the middle gains nothing.
func _follow(alien: Alien, racer: Racer, delta: float) -> void:
	var me := Vector2(alien.global_position.x, alien.global_position.z)
	var best: int = racer.index
	var best_distance: float = INF
	for offset: int in range(-8, 9):
		var index: int = posmod(racer.index + offset, _line.size())
		var distance: float = me.distance_to(_line[index])
		if distance < best_distance:
			best_distance = distance
			best = index
	var moved: int = posmod(best - racer.index + 30, _line.size()) - 30
	racer.index = best
	racer.progress += float(moved) * SPACING
	var way: Vector2 = way_at(float(best) * SPACING)
	racer.side = (me - _line[best]).dot(Vector2(-way.y, way.x))
	# Lost? Back onto the road, pointing the right way.
	racer.lost = racer.lost + delta if best_distance > LOST_AT else 0.0
	if racer.lost > LOST_SECONDS or alien.global_position.y < -2.0:
		racer.lost = 0.0
		alien.global_position = Vector3(_line[best].x, 0.3, _line[best].y)
		alien.reset_physics_interpolation()
		alien.velocity = Vector3.ZERO
		alien.set_facing(Vector3(way.x, 0.0, way.y))
	elif best_distance < half_width + 2.0:
		_bounce_back(alien, racer, way)
	racer.milk = maxf(racer.milk - delta, 0.0)
	if alien.is_on_floor() and not alien.is_stunned():
		var along: float = float(best) * SPACING
		for strip: Vector2 in STRIPS[layout]:
			if absf(along - strip.x * length) < 0.9 and absf(racer.side - strip.y) < 0.95 and not alien.is_boosting():
				alien.boost(0.8)
		for puddle: Vector2 in _puddles():
			if me.distance_to(point_at(puddle.x * length, puddle.y)) < PUDDLE_RADIUS:
				racer.milk = 0.55
	alien.ride_grip = 0.5 if racer.milk > 0.0 else 5.0
	alien.ride_turn = 1.2 if racer.milk > 0.0 else 4.2
	# Whoever is behind rolls a little faster, so the pack stays together.
	var catch_up: float = 1.0 + 0.035 * float(racer.place - 1)
	alien.speed_scale = catch_up * (0.8 if racer.milk > 0.0 else 1.0)
	if racer.progress >= length * float(LAPS):
		racer.finish = _elapsed
		alien.frozen = true
		if _last_call < 0.0:
			_last_call = LAST_CALL


## The bumpers: past them there is no way, whoever drives, hops or is shoved into one flies back.
func _bounce_back(alien: Alien, racer: Racer, way: Vector2) -> void:
	var limit: float = half_width - 0.35
	if absf(racer.side) <= limit:
		return
	var flat: Vector2 = Vector2(-way.y, way.x) * signf(racer.side)
	var out := Vector3(flat.x, 0.0, flat.y)
	alien.global_position -= out * (absf(racer.side) - limit)
	var into: float = alien.velocity.dot(out)
	if into > 0.3:
		alien.velocity -= out * (into + maxf(into * bumper_bounce, bumper_least))
		if into > 1.5:
			racer.bumps = (racer.bumps + 1) & 255
	if alien.facing().dot(out) > 0.2 and not alien.is_stunned():  # and the nose turns along the track
		alien.set_facing(alien.facing().lerp(Vector3(way.x, 0.0, way.y) * signf(alien.facing().dot(Vector3(way.x, 0.0, way.y)) + 0.3), 0.22))


func _rank_racers() -> void:
	var points: Dictionary = scores()
	for row: Array in Minigame.rank(points):
		_racers[row[0] as int].place = row[2]


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in _racers:
		var racer: Racer = _racers[seat]
		result[seat] = 2000.0 - racer.finish if racer.finish >= 0.0 else racer.progress
	return result


func is_over() -> bool:
	if _last_call < 0.0:
		return false
	for seat: int in _racers:
		if _racers[seat].finish < 0.0 and alien_of(seat) != null and _last_call > 0.0:
			return false
	return true


func collect_state() -> Dictionary:
	var rows := PackedFloat32Array()
	for seat: int in _racers:
		var racer: Racer = _racers[seat]
		rows.append_array([float(seat), racer.progress, racer.finish, float(racer.place), float(racer.bumps)])
	return {"r": rows, "l": layout}


func apply_state(game_state: Dictionary) -> void:
	var rows: PackedFloat32Array = game_state.get("r", PackedFloat32Array())
	layout = clampi(game_state.get("l", layout) as int, 0, LAPS - 1)
	for at: int in range(0, rows.size() - 4, 5):
		var racer: Racer = _racers.get(int(rows[at]))
		if racer != null:
			racer.progress = rows[at + 1]
			racer.finish = rows[at + 2]
			racer.place = int(rows[at + 3])
			racer.bumps = int(rows[at + 4])


## Computer player: aim a little ahead in its own lane, turbo on the straights, hop the milk.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING or not _racers.has(alien.player_index):
		return
	var seat: int = alien.player_index
	var racer: Racer = _racers[seat]
	bot.effort = bot.by_level(0.76, 0.86, 0.92) + 0.025 * float(seat)
	var speed: float = Vector2(alien.velocity.x, alien.velocity.z).length()
	var lane: float = (float(slot_of(seat)) / float(crowd - 1) - 0.5) * 2.0 * (half_width - 0.95)
	var along: float = float(racer.index) * SPACING
	var goal: Vector2 = point_at(along + 2.2 + speed * 0.22, lane)
	bot.steer(goal - Vector2(alien.global_position.x, alien.global_position.z))
	var bend: float = absf(way_at(along + 1.0).angle_to(way_at(along + 7.0)))
	if bend < 0.35 and _elapsed > 1.0 + float(seat) * 0.7:
		bot.press("lunge", bot.by_level(9.0, 2.0, 0.5))
	for puddle: Vector2 in _puddles():
		var to_milk: Vector2 = point_at(puddle.x * length, puddle.y) - Vector2(alien.global_position.x, alien.global_position.z)
		if to_milk.length() < 2.4 and to_milk.normalized().dot(Vector2(alien.facing().x, alien.facing().z)) > 0.75:
			if bot.is_ready("milk"):
				bot._cooldowns["milk"] = 1.5
				if randf() < bot.by_level(0.3, 0.65, 0.95):
					bot.press("jump", 0.8)
	for other: Alien in net_world.alien_list():
		var offset: Vector3 = (other.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if other != alien and offset.length() < 1.6 and offset.normalized().dot(alien.facing()) > 0.5:
			bot.press("shove", 3.0)


# ---- The picture -----------------------------------------------------------------------

func _process(delta: float) -> void:
	_move_camera(delta)
	_show_layout(delta)
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var racer: Racer = _racers.get(seat)
		if racer == null:
			continue
		var lap: int = clampi(floori(racer.progress / length) + 1, 1, LAPS)
		var text: String = ORDINALS[clampi(racer.place - 1, 0, ORDINALS.size() - 1)]
		if racer.finish >= 0.0:
			text = "%s  %.1f s" % [text, racer.finish]
		elif alien.is_mine():
			text += "\nLap %d / %d" % [lap, LAPS]
		alien.set_tag(text, seat_color(seat).lightened(0.35), 2.3)
		if lap > (_seen_laps[seat] as int):
			_seen_laps[seat] = lap
			if alien.is_mine():
				Sfx.play("score", -3.0)
				Fx.popup(self, alien.picture_position() + Vector3(0.0, 2.6, 0.0), "LAST LAP!" if lap == LAPS else "LAP %d" % lap, Color("ffe08a"), 120)
		if racer.bumps != racer.seen_bumps:
			racer.seen_bumps = racer.bumps
			Sfx.play("pop", -3.0 if alien.is_mine() else -14.0, 0.75)
			Fx.dust(self, alien.picture_position())
			alien.rumble(0.5, 0.2, 0.12)
			if alien.is_mine():
				add_shake(0.2)
		var boosting: bool = alien.is_boosting()
		if boosting and not (_seen_boost.get(seat, false) as bool):
			Sfx.play("dive", -3.0 if alien.is_mine() else -14.0, 0.8)
			Fx.burst(self, alien.picture_position() + Vector3(0.0, 0.3, 0.0), Color("ffb03a"), 16, 6.0, -alien.facing())
			alien.rumble(0.5, 0.3, 0.2)
		_seen_boost[seat] = boosting


## New lap for the leader: the old strips and milk sink away, the new ones come up.
func _show_layout(delta: float) -> void:
	if layout != _shown_layout:
		if _shown_layout >= 0:
			Sfx.play("whoosh", -5.0, 0.9)
		_shown_layout = layout
	for index: int in _layouts.size():
		var group: Node3D = _layouts[index]
		group.position.y = move_toward(group.position.y, 0.0 if index == layout else -0.2, delta * 0.4)
		group.visible = group.position.y > -0.12


## Follows whoever plays on this screen. With several people here it looks at all of them.
func _move_camera(delta: float) -> void:
	var middle := Vector3.ZERO
	var spread: float = 0.0
	var mine: Array[Alien] = []
	for alien: Alien in net_world.alien_list():
		if alien.is_mine():
			mine.append(alien)
	if mine.is_empty():
		mine.append(net_world.alien_list()[0])
	for alien: Alien in mine:
		middle += alien.picture_position() / float(mine.size())
	for alien: Alien in mine:
		spread = maxf(spread, alien.picture_position().distance_to(middle))
	if mine.size() == 1:
		var ahead: Vector2 = way_at(_racers[mine[0].player_index].progress + 2.0)
		middle += Vector3(ahead.x, 0.0, ahead.y) * 2.0
	var bigger: float = maxf(size, 1.0)
	middle.x = clampf(middle.x, -8.5 * bigger, 8.0 * bigger)
	middle.z = clampf(middle.z, -3.5 * bigger, 5.6 * bigger)
	var back: float = clampf(15.0 + maxf(spread - 5.0, 0.0), 15.0, 21.0) * by_crowd(0.88, 0.94, 1.0, 1.12)
	var goal := Vector3(middle.x, back, middle.z + back)
	_camera_home = _camera_home.lerp(goal, 1.0 - exp(-3.0 * delta))
	_confetti.position = Vector3(_camera_home.x, 7.0, _camera_home.z - back)


func _make_ride(toy: String, color: Color) -> Node3D:
	var holder := Node3D.new()
	match toy:
		"slipper":
			RoomKit.prop(holder, toy, Vector3(0.0, 0.05, 0.0), 180.0, 0.62)
		"duck":
			RoomKit.prop(holder, toy, Vector3(0.0, 0.05, -0.15), 180.0, 0.55)
		"rocket":
			RoomKit.prop(holder, toy, Vector3(0.0, 0.45, 0.95), 0.0, 0.5, 0.0, Vector3(-90.0, 0.0, 0.0))
		_:
			RoomKit.prop(holder, toy, Vector3(0.0, 0.05, 0.0), 90.0, 0.55)
	# A coloured ring under it, so you find yourself at a glance.
	var ring := TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.08
	var node := MeshInstance3D.new()
	node.mesh = ring
	node.scale.y = 0.2
	node.position.y = 0.06
	node.material_override = Look.glow_material(color, 0.8)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(node)
	return holder


func _build_track() -> void:
	_strip_mesh(-half_width, half_width, 0.03, [Color("e9d9b6")] as Array[Color], 1)
	for side: float in [-1.0, 1.0]:
		_bumper_mesh(side * (half_width + 0.18), 0.36, [Color("e2574c"), Color("fbf4e6")] as Array[Color], 3)
	for step: int in range(0, _line.size(), 6):
		_decal(float(step) * SPACING, 0.0, Vector3(0.09, 0.02, 1.1), Look.toy_material(Color("cbb68b"), 0.9), 0.035)
	# Checkered start line.
	for column: int in 8:
		for row: int in 2:
			var dark: bool = (column + row) % 2 == 0
			_decal((float(row) - 0.5) * 0.5, (float(column) - 3.5) * half_width * 0.25, Vector3(half_width * 0.25, 0.02, 0.5), Look.toy_material(Color("3a3350") if dark else Color("ffffff"), 0.7), 0.045)
	for index: int in LAPS:
		var group := Node3D.new()
		group.position.y = 0.0 if index == 0 else -0.2
		add_child(group)
		_layouts.append(group)
		_build_layout(group, index)


func _build_layout(group: Node3D, number: int) -> void:
	for strip: Vector2 in STRIPS[number]:
		var glow: StandardMaterial3D = Look.glow_material(Color("ff9d2e"), 0.9)
		for index: int in 3:
			for side: float in [-1.0, 1.0]:
				var arrow: MeshInstance3D = _decal(strip.x * length + (float(index) - 1.0) * 0.6, strip.y + side * 0.36, Vector3(0.22, 0.03, 0.95), glow, 0.05, group)
				arrow.rotate_object_local(Vector3.UP, side * 0.9)
		var pulse: Tween = create_tween().set_loops()
		pulse.tween_property(glow, "emission_energy_multiplier", 0.3, 0.35)
		pulse.tween_property(glow, "emission_energy_multiplier", 1.2, 0.35)
	var milk: StandardMaterial3D = Look.toy_material(Color("fdfcff"), 0.12)
	for puddle: Vector2 in PUDDLES[number].slice(0, crowd):
		for blob: Vector3 in [Vector3(0.0, 0.0, 0.85), Vector3(0.6, 0.35, 0.5), Vector3(-0.5, 0.5, 0.42), Vector3(-0.35, -0.6, 0.38)]:
			var disc := CylinderMesh.new()
			disc.top_radius = blob.z
			disc.bottom_radius = blob.z + 0.05
			disc.height = 0.05
			var node := MeshInstance3D.new()
			node.mesh = disc
			node.material_override = milk
			var at: Vector2 = point_at(puddle.x * length, puddle.y)
			node.position = Vector3(at.x + blob.x, 0.055, at.y + blob.y)
			node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			group.add_child(node)


func _decal(along: float, side: float, size: Vector3, paint: Material, height: float, parent: Node3D = self) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var node := MeshInstance3D.new()
	node.mesh = box
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var at: Vector2 = point_at(along, side)
	var way: Vector2 = way_at(along)
	node.position = Vector3(at.x, height, at.y)
	node.rotation.y = atan2(-way.x, -way.y)
	parent.add_child(node)
	return node


## An air-filled tube along one side of the track.
func _bumper_mesh(side: float, thick: float, colors: Array[Color], every: int) -> void:
	const AROUND: int = 8
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in _line.size():
		var here: float = float(index) * SPACING
		tool.set_color(colors[floori(float(index) / float(every)) % colors.size()])
		for step: int in AROUND:
			for pair: Array in [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]]:
				var angle: float = PI * 1.1 * float(step + (pair[1] as int)) / float(AROUND) - PI * 0.05
				var along: float = here + SPACING * float(pair[0] as int)
				var middle: Vector2 = point_at(along, side)
				var way: Vector2 = way_at(along)
				var out := Vector3(-way.y * cos(angle), sin(angle), way.x * cos(angle))
				tool.set_normal(out)
				tool.add_vertex(Vector3(middle.x, 0.16, middle.y) + out * thick)
	var paint: StandardMaterial3D = Look.toy_material(Color.WHITE, 0.35)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = paint
	add_child(node)


## Toys close to the track that you race past, and an arch over the start.
func _build_roadside() -> void:
	const TOYS: Array[String] = ["block_star", "crayon", "duck", "block_dot", "die", "rocket", "block_moon", "button", "robot", "block_plus"]
	var number: int = 0
	var along: float = 5.0
	while along < length - 4.0:
		for side: float in [-1.0, 1.0]:
			var out: float = half_width + 1.9 + 0.5 * float(number % 3)
			var at: Vector2 = point_at(along, side * out)
			var free: bool = absf(at.x) < EDGE.x * size and absf(at.y) < EDGE.y * size and at.distance_to(Vector2(4.0, 1.6) * size) > 3.0 and at.distance_to(Vector2(-8.6, 2.0) * size) > 2.6
			for point: Vector2 in _line:
				free = free and at.distance_to(point) > half_width + 1.45
			if free:
				RoomKit.deco(self, TOYS[number % TOYS.size()], Vector3(at.x, 0.0, at.y), float(number * 67 % 360), 0.62 + 0.14 * float(number % 3), 0.05)
			number += 1
		along += 6.5
	var way: Vector2 = way_at(0.0)
	var arch := Node3D.new()
	arch.position = Vector3(point_at(0.0).x, 0.0, point_at(0.0).y)
	arch.rotation.y = atan2(-way.x, -way.y)
	add_child(arch)
	for side: float in [-1.0, 1.0]:
		for level: int in 2:
			RoomKit.deco(arch, ["block_dot", "block_star"][level] as String, Vector3(side * (half_width + 1.15), 1.2 * float(level), 0.0), 0.0, 0.72)
	for index: int in 9:
		var wide: float = (half_width * 2.0 + 3.4) / 9.0
		Look.add_box(arch, Vector3(wide * 0.98, 0.5, 0.18), Vector3((float(index) - 4.0) * wide, 2.62, 0.0), Color("fbf4e6") if index % 2 == 0 else Color("3a3350"), false)


## A flat ribbon along the track; the colours take turns every `every` points.
func _strip_mesh(from: float, to: float, height: float, colors: Array[Color], every: int) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for index: int in _line.size():
		var here: float = float(index) * SPACING
		tool.set_color(colors[floori(float(index) / float(every)) % colors.size()])
		var corners: Array[Vector2] = [point_at(here, from), point_at(here, to), point_at(here + SPACING, from), point_at(here + SPACING, to)]
		for corner: int in [0, 2, 1, 1, 2, 3]:
			tool.add_vertex(Vector3(corners[corner].x, height, corners[corner].y))
	var paint: StandardMaterial3D = Look.toy_material(Color.WHITE, 0.85)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## The milk that lies there now. A small field needs less of it.
func _puddles() -> Array:
	return PUDDLES[layout].slice(0, crowd)


func _build_walls() -> void:
	var edge: Vector2 = EDGE * maxf(size, 1.0)
	var boxes: Array = [
		[Vector3(80.0, 1.0, 80.0), Vector3(0.0, -0.5, 0.0)],
		[Vector3(1.0, 6.0, 50.0), Vector3(-edge.x - 0.5, 3.0, 0.0)], [Vector3(1.0, 6.0, 50.0), Vector3(edge.x + 0.5, 3.0, 0.0)],
		[Vector3(60.0, 6.0, 1.0), Vector3(0.0, 3.0, -edge.y - 0.5)], [Vector3(60.0, 6.0, 1.0), Vector3(0.0, 3.0, edge.y + 0.5)],
		# The toys on the infield are solid.
		[Vector3(1.6, 3.0, 1.6), Vector3(4.6, 1.0, 1.2)], [Vector3(1.5, 3.0, 1.5), Vector3(3.0, 1.0, 2.0)], [Vector3(1.8, 3.0, 1.8), Vector3(-8.6, 1.0, 2.0)],
		[Vector3(2.0, 3.0, 2.0), Vector3(11.4, 1.0, -7.2)],
	]
	var body := StaticBody3D.new()
	for index: int in boxes.size():
		var box: Array = boxes[index]
		var shape := CollisionShape3D.new()
		var solid := BoxShape3D.new()
		solid.size = box[0] as Vector3
		shape.shape = solid
		shape.position = box[1] as Vector3
		if index >= 5:  # a toy on the infield: it moves in with the track
			solid.size *= size
			shape.position *= size
		body.add_child(shape)
	add_child(body)
