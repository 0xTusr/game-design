class_name BigCatch
extends Minigame
## Big Catch: everybody fishes in the same paddling pool. There is one thing to get right: the strength on the bar
## over your head. Stop it exactly in the bright middle and something big bites, just in the green gives a small one
## or an old boot, and next to it the line falls into empty water. Then a hit or more lands it, each in a small zone;
## one miss and it is gone. Nobody picks a fish: the cast does. At the end a golden whale swims by.
## The press is judged on the player's own PC (Alien.answered), so a slow connection never makes you miss.

enum Fish { MINNOW, FISH, BIG, BOOT, WHALE }

const GAME_SECONDS: float = 70.0
const WHALE_FROM: float = 18.0  # seconds before the end
const WHALE_HITS: int = 10
const WHALE_BONUS: int = 5
const CAST_TIME: float = 0.45
const SHAKE_TIME: float = 1.4
## Per kind: points, hits needed, width of the zone, sweeps a second, size of the shadow, swimming speed.
const KINDS: Array[Array] = [
	[1, 1, 0.24, 0.62, 0.42, 1.5], [2, 2, 0.21, 0.72, 0.62, 1.2], [4, 3, 0.17, 0.82, 0.95, 0.9], [0, 3, 0.17, 0.82, 0.95, 0.9], [1, 10, 0.20, 0.78, 1.9, 1.7],
]
const WATER_Y: float = 0.28


class Swimmer extends RefCounted:
	var kind: Fish = Fish.MINNOW
	var at: Vector2 = Vector2.ZERO
	var goal: Vector2 = Vector2.ZERO
	var speed: Vector2 = Vector2.ZERO
	var away: float = 0.0  # seconds until a new one swims up here
	var pulls: int = 0  # whale: hits so far
	var node: Node3D
	var seen_kind: int = -1
	var turn: float = 0.0


## One player's rod. `fish` is -1 while nothing bites.
class Rod extends RefCounted:
	var ring: Vector2 = Vector2.ZERO  # where the float is, or will come down
	var fish: int = -1
	var hits: int = 0
	var since: float = 0.0  # when this bar appeared: the marker starts at the left
	var middle: float = 0.5  # of the zone
	var bite: int = -1  # the fish the cast is flying to, -1 = empty water
	var cast: float = 0.0  # seconds until the float lands
	var wait: float = 0.0
	var shaken: float = 0.0
	var whale: int = 0
	var bot_wait: float = 0.0


@export_range(0.05, 0.6, 0.01) var cast_zone: float = 0.26  ## how wide the green part of the casting bar is
@export_range(0.2, 2.0, 0.05) var cast_speed: float = 0.68  ## sweeps of the marker in a second
@export_range(0.05, 1.0, 0.01) var perfect: float = 0.32  ## the share of a zone that counts as exact
@export var big_chance: float = 0.55  ## an exact cast hooks a big one this often, otherwise a middle one
@export var boot_chance: float = 0.3  ## a cast that is only just good hooks an old boot this often
@export var miss_wait: float = 1.1  ## seconds before you may cast again
@export var shake_strength: float = 0.026  ## how far the marker trembles after a neighbour's exact hit

var points: Dictionary = {}
var _elapsed: float = 0.0
var _rods: Dictionary[int, Rod] = {}
var _fish: Array[Swimmer] = []
var _news: Array = []  # the last things that happened: [number, seat, word, good]
var _news_count: int = 0
var _seen_news: int = 0
var _bars: Dictionary = {}
var _floats: Dictionary = {}
var _lines: Dictionary = {}


func allows_block() -> bool:
	return false


func title() -> String:
	return "BIG CATCH"


func rules() -> String:
	return "Catch the most fish!\nStop the marker in the bright middle of the bar: the closer, the bigger the fish. Then hit the zone again to land it. One miss and it is gone."


func controls() -> Array:
	var rod: Rod = _rods.get(Net.local_seat())
	if rod != null and rod.fish >= 0:
		return [["jump", "Now! In the green zone"], ["lunge", "Let go"]]
	return [["jump", "Cast at the right strength"], ["lunge", "Let go"]]


func duration() -> float:
	return GAME_SECONDS


func shout() -> String:
	return "GOLDEN WHALE!" if time_left < WHALE_FROM and time_left > WHALE_FROM - 1.8 else ""


func mood() -> String:
	return "day"


## Half the width and depth of the water.
func half() -> Vector2:
	return Vector2(by_crowd(5.4, 5.8, 6.2, 8.0), by_crowd(3.4, 3.8, 4.1, 5.2))


func camera_from() -> Vector3:
	return Vector3(0.0, 11.6, 11.6) * by_crowd(0.94, 1.0, 1.05, 1.32)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.3, 0.2)


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = oval_of_spots(half().x + 0.55, half().y + 0.55)
	if crowd == 2:
		spots = [Vector3(-half().x - 0.55, 0.0, 0.0), Vector3(half().x + 0.55, 0.0, 0.0)]
	for index: int in spots.size():
		spots[index].y = 0.62
	return spots


func build_world() -> void:
	RoomKit.corner(self, 0.0, RoomKit.WALL_Z, [Color("79b0a8"), Color("84bbb2"), Color("fff0c8")], [
			["duck", Vector3(-6.0, 0.0, -10.2), 24.0, 1.7, 0.05], ["bunny", Vector3(6.6, 0.0, -10.4), -14.0, 1.4, 0.15],
			["mushroom_lamp", Vector3(12.4, 0.0, -9.0), 0.0, 1.5, 0.0], ["toy_box", Vector3(-12.8, 0.0, -6.6), 36.0, 1.3, 0.2],
			["ball", Vector3(-12.2, 0.0, 2.0), 0.0, 1.2, 0.15], ["slipper", Vector3(12.4, 0.0, 1.6), -30.0, 1.1, 0.2],
			["rings", Vector3(2.6, 0.0, -10.8), 0.0, 1.2, 0.2]])
	# A flat towel. The furry rug under a pool this big cost half the graphics card's time.
	var towel := CylinderMesh.new()
	towel.top_radius = half().x + 2.6
	towel.bottom_radius = towel.top_radius
	towel.height = 0.06
	towel.radial_segments = 72
	for ring: int in 2:
		var cloth := MeshInstance3D.new()
		cloth.mesh = towel
		cloth.scale = Vector3(1.0 - 0.07 * float(ring), 1.0, 1.0 - 0.07 * float(ring))
		cloth.position.y = 0.02 + 0.015 * float(ring)
		cloth.material_override = Look.toy_material(Color("e98f7e") if ring == 0 else Color("f7dfbd"), 0.95)
		add_child(cloth)
	_build_pool()
	var many: int = int(by_crowd(8.0, 10.0, 12.0, 18.0))
	for index: int in many + 1:
		var fish := Swimmer.new()
		fish.node = Node3D.new()
		fish.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(fish.node)
		_fish.append(fish)
		if index == many:
			fish.kind = Fish.WHALE
			fish.away = INF
		else:
			_new_fish(index)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		alien.steered = true
		alien.set_facing(-alien.global_position)
		alien.pressed.connect(_on_press)
		alien.answered.connect(_on_answer)
		points[seat] = 0
		var rod := Rod.new()
		var at := Vector2(alien.global_position.x, alien.global_position.z)
		rod.ring = at * 0.55
		_rods[seat] = rod
		_new_cast(rod, 0.0)
		_build_rod(alien)


# ---- Rules (host) -------------------------------------------------------------------------

func tick_host(delta: float) -> void:
	_elapsed += delta
	for index: int in _fish.size():
		_swim(index, delta)
	for seat: int in _rods:
		var alien: Alien = alien_of(seat)
		if alien == null:
			continue
		var rod: Rod = _rods[seat]
		rod.wait = maxf(rod.wait - delta, 0.0)
		rod.shaken = maxf(rod.shaken - delta, 0.0)
		if rod.fish >= 0:
			if _fish[rod.fish].away > 0.0:
				_lose(seat, "GONE!")
			else:
				rod.ring = _fish[rod.fish].at
		elif rod.cast > 0.0:
			rod.cast -= delta
			if rod.bite >= 0:
				rod.ring = _fish[rod.bite].at
			if rod.cast <= 0.0:
				_land(seat)
		alien.set_facing(Vector3(rod.ring.x, 0.0, rod.ring.y) - alien.global_position)


func _in_water(at: Vector2, margin: float) -> Vector2:
	var size: Vector2 = half() - Vector2.ONE * margin
	var share: float = (at / size).length()
	return at if share <= 1.0 else at / share


func _new_fish(index: int) -> void:
	var fish: Swimmer = _fish[index]
	var dice: float = randf()
	fish.kind = Fish.MINNOW if dice < 0.40 else (Fish.FISH if dice < 0.72 else (Fish.BIG if dice < 0.90 else Fish.BOOT))
	fish.at = _in_water(Vector2.from_angle(randf() * TAU) * half() * sqrt(randf()), 0.9)
	fish.goal = fish.at
	fish.speed = Vector2.ZERO
	fish.pulls = 0


func _swim(index: int, delta: float) -> void:
	var fish: Swimmer = _fish[index]
	if fish.kind == Fish.WHALE:
		if fish.away == INF and time_left < WHALE_FROM:
			fish.away = 0.0
			fish.at = Vector2(-half().x * 0.7, 0.0)
	elif fish.away > 0.0:
		fish.away -= delta
		if fish.away <= 0.0:
			_new_fish(index)
	if fish.away > 0.0:
		return
	var hooked: bool = false
	for seat: int in _rods:
		hooked = hooked or _rods[seat].fish == index
	if fish.at.distance_to(fish.goal) < 0.4:
		fish.goal = _in_water(Vector2.from_angle(randf() * TAU) * half() * sqrt(randf()), 0.9 + (KINDS[fish.kind][4] as float) * 0.5)
	var pace: float = (KINDS[fish.kind][5] as float) * (0.35 if hooked else 1.0)
	fish.speed = fish.speed.move_toward((fish.goal - fish.at).normalized() * pace, 2.6 * delta)
	fish.at = _in_water(fish.at + fish.speed * delta, 0.5)


func _on_press(alien: Alien, action: String) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	var rod: Rod = _rods[seat]
	if action == "lunge" and rod.fish >= 0:
		_lose(seat, "")
	elif action == "jump" and alien.controller == Alien.Controller.LOCAL:
		_judge(seat, marker_of(seat))


## A friend's PC says where the marker was. Computer players come in here too.
func _on_answer(alien: Alien, value: float) -> void:
	if is_authority() and phase == Phase.PLAYING:
		_judge(alien.player_index, value)


## How well the marker was stopped decides what bites.
func _cast(seat: int, marker: float) -> void:
	var rod: Rod = _rods[seat]
	var off: float = absf(marker - rod.middle) / (cast_zone / 2.0)  # 0 = dead centre, 1 = the edge of the green
	rod.cast = CAST_TIME
	rod.bite = -1
	if off > 1.0:
		# Too soft falls short, too hard flies past everything.
		var home := Vector2(alien_of(seat).global_position.x, alien_of(seat).global_position.z)
		rod.ring = _in_water(home * (0.8 if marker < rod.middle else -0.85), 0.3)
		return
	if off <= perfect:
		_tell(seat, "PERFECT!", true)
		_shake_neighbours(seat)
	var whale: Swimmer = _fish[-1]
	if whale.away <= 0.0:
		rod.bite = _fish.size() - 1
	elif off <= perfect:
		rod.bite = _find_fish(rod, Fish.BIG if randf() < big_chance else Fish.FISH)
	elif randf() < boot_chance:
		rod.bite = _find_fish(rod, Fish.BOOT)
	else:
		rod.bite = _find_fish(rod, Fish.FISH if off < 0.6 and randf() < 0.3 else Fish.MINNOW)
	if rod.bite >= 0:
		rod.ring = _fish[rod.bite].at


## The nearest free one of that kind. When there is none, the nearest one turns out to be it.
func _find_fish(rod: Rod, kind: Fish) -> int:
	var best: int = -1
	var best_away: float = INF
	for index: int in _fish.size() - 1:
		var fish: Swimmer = _fish[index]
		if fish.away > 0.0 or _rods.values().any(func(other: Rod) -> bool: return other.fish == index or other.cast > 0.0 and other.bite == index):
			continue
		var away: float = fish.at.distance_to(rod.ring) + (0.0 if fish.kind == kind else 50.0)
		if away < best_away:
			best_away = away
			best = index
	if best >= 0:
		_fish[best].kind = kind
	return best


func _land(seat: int) -> void:
	var rod: Rod = _rods[seat]
	if rod.bite < 0 or _fish[rod.bite].away > 0.0:
		_new_cast(rod, miss_wait)
		_tell(seat, "NOTHING", false)
		return
	rod.fish = rod.bite
	rod.bite = -1
	rod.hits = 0
	_new_bar(rod)


## The bar with which you cast.
func _new_cast(rod: Rod, wait: float) -> void:
	rod.fish = -1
	rod.hits = 0
	rod.wait = wait
	rod.since = _elapsed + wait
	rod.middle = randf_range(0.55, 0.85)


## The bar with which you land it.
func _new_bar(rod: Rod) -> void:
	rod.since = _elapsed
	rod.middle = randf_range(0.35, 0.85)


## 0 to 1 and back. While shaken it trembles.
func marker_of(seat: int) -> float:
	var rod: Rod = _rods[seat]
	var time: float = maxf(_elapsed - rod.since, 0.0)
	var sweeps: float = cast_speed if rod.fish < 0 else (KINDS[_fish[rod.fish].kind][3] as float) * (1.0 + 0.08 * float(mini(rod.hits, 5)))
	return clampf(pingpong(time * sweeps * 2.0, 1.0) + (shake_strength * sin(_elapsed * 27.0) if rod.shaken > 0.0 else 0.0), 0.0, 1.0)


func zone_of(seat: int) -> Vector2:
	var rod: Rod = _rods[seat]
	var wide: float = cast_zone if rod.fish < 0 else (KINDS[_fish[rod.fish].kind][2] as float) * pow(0.92, float(mini(rod.hits, 4)))
	return Vector2(rod.middle - wide / 2.0, rod.middle + wide / 2.0)


func _judge(seat: int, marker: float) -> void:
	var rod: Rod = _rods[seat]
	if rod.cast > 0.0 or rod.wait > 0.0:
		return
	if rod.fish < 0:
		_cast(seat, marker)
		return
	var fish: Swimmer = _fish[rod.fish]
	var zone: Vector2 = zone_of(seat)
	rod.wait = 0.12
	if marker < zone.x or marker > zone.y:
		if fish.kind != Fish.WHALE:
			_lose(seat, "SLIPPED!")
		else:  # the whale is too fat to slip away
			_tell(seat, "MISS", false)
			_new_bar(rod)
			rod.wait = 0.4
		return
	rod.hits += 1
	if absf(marker - rod.middle) < (zone.y - zone.x) / 2.0 * perfect:
		_tell(seat, "PERFECT!", true)
		_shake_neighbours(seat)
	else:
		_tell(seat, "HIT!", true)
	if fish.kind == Fish.BOOT:
		fish.away = 2.5
		_lose(seat, "A BOOT!")
	elif fish.kind == Fish.WHALE:
		_pull_whale(seat, fish)
	elif rod.hits >= (KINDS[fish.kind][1] as int):
		var worth: int = KINDS[fish.kind][0]
		points[seat] = (points[seat] as int) + worth
		fish.away = randf_range(1.0, 2.5)
		_new_cast(rod, 0.6)
		_tell(seat, "+%d" % worth, true)
	else:
		_new_bar(rod)


## Everybody pulls on the same whale. Each hit is a point, and whoever pulled most gets the bonus.
func _pull_whale(seat: int, whale: Swimmer) -> void:
	var rod: Rod = _rods[seat]
	rod.whale += 1
	rod.hits = 1
	whale.pulls += 1
	points[seat] = (points[seat] as int) + 1
	_new_bar(rod)
	if whale.pulls < WHALE_HITS + 2 * maxi(crowd - 2, 0):
		return
	var most: int = 0
	for other: int in _rods:
		most = maxi(most, _rods[other].whale)
	for other: int in _rods:
		if _rods[other].whale == most:
			points[other] = (points[other] as int) + WHALE_BONUS
			_tell(other, "WHALE! +%d" % WHALE_BONUS, true)
	whale.away = 1000.0


func _lose(seat: int, word: String) -> void:
	_new_cast(_rods[seat], miss_wait)
	if not word.is_empty():
		_tell(seat, word, false)


## The wave of a perfect hit: the people sitting next to you cannot hold their line still.
func _shake_neighbours(seat: int) -> void:
	var order: Array[int] = seats()
	var here: int = order.find(seat)
	for side: int in [-1, 1]:
		var other: int = order[posmod(here + side, order.size())]
		if other != seat:
			_rods[other].shaken = SHAKE_TIME


func _tell(seat: int, word: String, good: bool) -> void:
	_news_count += 1
	_news.append([_news_count, seat, word, good])
	if _news.size() > 6:
		_news.pop_front()


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(points.get(seat, 0) as int)
	return result


func collect_state() -> Dictionary:
	var swimmers := PackedByteArray()  # six bytes a fish: they swim all the time, so this goes out all the time
	swimmers.resize(_fish.size() * 6)
	for index: int in _fish.size():
		var fish: Swimmer = _fish[index]
		swimmers[index * 6] = fish.kind if fish.away <= 0.0 else 255
		swimmers[index * 6 + 1] = mini(fish.pulls, 255)
		swimmers.encode_s16(index * 6 + 2, clampi(roundi(fish.at.x * 200.0), -32000, 32000))
		swimmers.encode_s16(index * 6 + 4, clampi(roundi(fish.at.y * 200.0), -32000, 32000))
	var state: Dictionary = {"f": swimmers, "p": points, "n": _news, "t": _elapsed}
	for seat: int in _rods:
		var rod: Rod = _rods[seat]
		state["r%d" % seat] = [rod.ring.snappedf(0.01), rod.fish, rod.hits, rod.since, rod.middle, rod.cast > 0.0, rod.shaken > 0.0]
	return state


func apply_state(game_state: Dictionary) -> void:
	# Our own clock runs on smoothly: the marker must not stutter with the internet.
	var now: float = game_state.get("t", _elapsed)
	if absf(now - _elapsed) > 0.35:
		_elapsed = now
	points = game_state.get("p", points) as Dictionary
	_news = game_state.get("n", _news) as Array
	var swimmers: PackedByteArray = game_state.get("f", PackedByteArray())
	for index: int in mini(swimmers.size() / 6, _fish.size()):
		var fish: Swimmer = _fish[index]
		fish.away = 1.0 if swimmers[index * 6] == 255 else 0.0
		if fish.away <= 0.0:
			fish.kind = clampi(swimmers[index * 6], 0, KINDS.size() - 1) as Fish
		var there := Vector2(swimmers.decode_s16(index * 6 + 2), swimmers.decode_s16(index * 6 + 4)) / 200.0
		fish.speed = there - fish.at if there.distance_to(fish.at) > 0.01 else fish.speed
		fish.at = there
		fish.pulls = swimmers[index * 6 + 1]
	for seat: int in _rods:
		var rod: Rod = _rods[seat]
		var row: Array = game_state.get("r%d" % seat, [])
		if row.is_empty():
			continue
		rod.ring = row[0]
		rod.fish = clampi(row[1] as int, -1, _fish.size() - 1)
		rod.hits = row[2]
		# A new bar starts on this screen now, not when the host made it.
		if rod.get_meta("bar", -1.0) != row[3]:
			rod.set_meta("bar", row[3])
			rod.since = _elapsed + maxf((row[3] as float) - now, 0.0)
		rod.middle = row[4]
		rod.cast = 1.0 if row[5] else 0.0
		rod.shaken = 1.0 if row[6] else 0.0


# ---- Computer player -----------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	var rod: Rod = _rods[seat]
	bot.effort = bot.by_level(0.6, 0.85, 1.0)
	if rod.cast <= 0.0 and rod.wait <= 0.0:
		# Watches the marker and presses when it looks right, with a hand that is never quite steady.
		rod.bot_wait -= delta
		var zone: Vector2 = zone_of(seat)
		var marker: float = marker_of(seat)
		if rod.bot_wait <= 0.0 and absf(marker - rod.middle) < (zone.y - zone.x) * 0.2:
			rod.bot_wait = bot.by_level(1.1, 0.75, 0.5) * randf_range(0.8, 1.4)
			alien.answered.emit(alien, clampf(rod.middle + randfn(0.0, bot.by_level(0.12, 0.075, 0.045)), 0.0, 1.0))


# ---- The picture ---------------------------------------------------------------------------

## The answer of a friend: measured here, on the marker this screen shows.
func _input(event: InputEvent) -> void:
	if Net.mode != Net.Mode.CLIENT or phase != Phase.PLAYING or not event.is_action_pressed(PlayerInput.action_name(0, "jump")) or event.is_echo():
		return
	var seat: int = Net.local_seat()
	var rod: Rod = _rods.get(seat)
	if rod != null and _bar_is_up(rod):
		net_world.send_answer(marker_of(seat))


## There is something to press for.
func _bar_is_up(rod: Rod) -> bool:
	return rod.cast <= 0.0 and _elapsed >= rod.since and phase == Phase.PLAYING


func _process(delta: float) -> void:
	if not is_authority() and phase == Phase.PLAYING:
		_elapsed += delta
	for fish: Swimmer in _fish:
		_draw_fish(fish, delta)
	for alien: Alien in net_world.alien_list():
		_draw_rod(alien, delta)
	for news: Array in _news:
		if (news[0] as int) > _seen_news:
			_seen_news = news[0]
			_show_news(news[1] as int, news[2] as String, news[3] as bool)


func _show_news(seat: int, word: String, good: bool) -> void:
	var alien: Alien = alien_of(seat)
	if alien == null:
		return
	var mine: bool = is_me(alien)
	if mine or word.begins_with("+") or word.begins_with("WHALE") or word == "A BOOT!":
		Fx.popup(self, alien.picture_position() + Vector3(0.0, 2.0, 0.0), word, Brand.TITLE if good else Color("ff9a8a"), 96 if mine else 74)
	var rod: Rod = _rods[seat]
	var at := Vector3(rod.ring.x, WATER_Y + 0.1, rod.ring.y)
	if word.begins_with("+") or word.begins_with("WHALE"):
		Fx.burst(self, at, Color("bfe9ff"), 22, 7.0)
		Fx.burst(self, at, seat_color(seat), 10, 6.0)
		Sfx.play("score", -2.0 if mine else -10.0)
		alien.rig.play_grab()
	elif good:
		Fx.ring(self, at, Color("ffffff") if word == "PERFECT!" else Color("9fe0ff"), 3.0 if word == "PERFECT!" else 1.4, 0.45)
		Sfx.play("pick" if word != "PERFECT!" else "steal", -4.0 if mine else -14.0, 1.0 + 0.12 * float(rod.hits))
	elif mine:
		Sfx.play("bump", -5.0, 0.8)


func _draw_fish(fish: Swimmer, delta: float) -> void:
	var up: bool = fish.away <= 0.0
	if up and fish.seen_kind != fish.kind:
		fish.seen_kind = fish.kind
		_build_shadow(fish)
		fish.node.position = Vector3(fish.at.x, WATER_Y, fish.at.y)
		fish.node.scale = Vector3.ONE * 0.05
	if not up:
		fish.seen_kind = -1
	fish.node.visible = up or fish.node.scale.x > 0.08
	fish.node.scale = fish.node.scale.lerp(Vector3.ONE if up else Vector3.ONE * 0.05, 1.0 - exp(-6.0 * delta))
	fish.node.position = fish.node.position.lerp(Vector3(fish.at.x, WATER_Y, fish.at.y), 1.0 - exp(-14.0 * delta))
	if fish.speed.length() > 0.02:
		fish.turn = lerp_angle(fish.turn, -fish.speed.angle(), 1.0 - exp(-4.0 * delta))
	fish.node.rotation.y = fish.turn + 0.16 * sin(Time.get_ticks_msec() * 0.006 + fish.at.x)


## A dark fish shape under the water. A boot looks exactly like a big one.
func _build_shadow(fish: Swimmer) -> void:
	for child: Node in fish.node.get_children():
		child.queue_free()
	var size: float = KINDS[fish.kind][4]
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color("1f6596")
	if fish.kind == Fish.WHALE:
		paint = Look.glow_material(Color("ffc83a"), 0.7)
	for part: Array in [[Vector3(size, 0.02, size * 0.52), 0.0, 0.0], [Vector3(size * 0.36, 0.02, size * 0.34), -size * 0.98, 0.0]]:
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		var node := MeshInstance3D.new()
		node.mesh = ball
		node.material_override = paint
		node.scale = part[0]
		node.position.x = part[1]
		node.position.y = 0.02
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fish.node.add_child(node)


func _draw_rod(alien: Alien, delta: float) -> void:
	var seat: int = alien.player_index
	var rod: Rod = _rods[seat]
	var time: float = Time.get_ticks_msec() * 0.001
	var out: bool = rod.fish >= 0 or rod.cast > 0.0
	var mine: bool = is_me(alien)
	var place := Vector3(rod.ring.x, WATER_Y + 0.05, rod.ring.y)
	var tip: Vector3 = alien.picture().to_global(Vector3(0.32, 1.75, -0.85))
	var bob: Node3D = _floats[seat]
	var goal: Vector3 = place + Vector3(0.0, 0.05 + 0.05 * sin(time * 9.0) if rod.fish >= 0 else 0.05, 0.0) if out else tip + Vector3(0.0, -0.45, 0.0)
	bob.position = bob.position.lerp(goal, 1.0 - exp(-13.0 * delta))
	if rod.cast > 0.0:
		bob.position.y += 1.6 * delta * 6.0
	var line: MeshInstance3D = _lines[seat]
	var way: Vector3 = bob.position - tip
	line.global_position = tip + way / 2.0
	if way.length() > 0.05:
		line.global_basis = Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(Vector3(1.0, way.length(), 1.0))
	var bar: TimingBar = _bars[seat]
	bar.visible = _bar_is_up(rod)
	if bar.visible and rod.fish < 0:
		_place_bar(bar, alien, mine)
		bar.show_zone(marker_of(seat), zone_of(seat), perfect, "CAST!" if mine else "")
	elif bar.visible:
		var kind: Fish = _fish[rod.fish].kind
		var needed: int = KINDS[kind][1]
		var text: String = "●".repeat(rod.hits) + "○".repeat(maxi(needed - rod.hits, 0))
		if kind == Fish.WHALE:
			text = "WHALE %d" % maxi(WHALE_HITS + 2 * maxi(crowd - 2, 0) - _fish[rod.fish].pulls, 0)
		_place_bar(bar, alien, mine)
		bar.show_zone(marker_of(seat), zone_of(seat), perfect, text)
	alien.set_tag("" if bar.visible else str(points.get(seat, 0)), seat_color(seat).lightened(0.35))


func _place_bar(bar: TimingBar, alien: Alien, mine: bool) -> void:
	bar.global_basis = _camera.global_basis.scaled_local(Vector3.ONE * (1.5 if mine else 0.55))
	bar.global_position = alien.picture_position() + Vector3(0.0, 2.35 if mine else 1.9, 0.0)


func _build_rod(alien: Alien) -> void:
	var seat: int = alien.player_index
	var color: Color = seat_color(seat)
	var stick := CylinderMesh.new()
	stick.top_radius = 0.02
	stick.bottom_radius = 0.05
	stick.height = 1.7
	var pole := MeshInstance3D.new()
	pole.mesh = stick
	pole.material_override = Look.toy_material(Color("a8744a"), 0.6)
	pole.position = Vector3(0.32, 1.1, -0.45)
	pole.rotation_degrees.x = -32.0
	alien.picture().add_child(pole)
	var bob := Node3D.new()
	bob.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	bob.position = alien.global_position + Vector3.UP
	add_child(bob)
	for half_ball: int in 2:
		var ball := SphereMesh.new()
		ball.radius = 0.17
		ball.height = 0.17
		ball.is_hemisphere = true
		var node := MeshInstance3D.new()
		node.mesh = ball
		node.material_override = Look.toy_material(color if half_ball == 0 else Color("fff8ea"), 0.4)
		node.rotation.x = PI * float(half_ball)
		bob.add_child(node)
	_floats[seat] = bob
	var thread := CylinderMesh.new()
	thread.top_radius = 0.014
	thread.bottom_radius = 0.014
	thread.height = 1.0
	thread.radial_segments = 5
	var line := MeshInstance3D.new()
	line.mesh = thread
	line.material_override = Look.toy_material(Color("fffaf0"), 0.8)
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(line)
	_lines[seat] = line
	var bar := TimingBar.new()
	bar.visible = false
	add_child(bar)
	_bars[seat] = bar


## A paddling pool: fat rings of blown-up plastic, and water in it.
func _build_pool() -> void:
	var surface := CylinderMesh.new()
	surface.top_radius = 1.0
	surface.bottom_radius = 1.0
	surface.height = 0.05
	surface.radial_segments = 72
	var wet := ShaderMaterial.new()
	wet.shader = preload("res://shaders/water.gdshader")
	var water := MeshInstance3D.new()
	water.mesh = surface
	water.material_override = wet
	water.scale = Vector3(half().x + 0.2, 1.0, half().y + 0.2)
	water.position.y = WATER_Y - 0.03
	add_child(water)
	for ring: int in 2:
		var tube := TorusMesh.new()
		tube.inner_radius = 1.0
		tube.outer_radius = 1.2
		tube.rings = 72
		tube.ring_segments = 18
		var node := MeshInstance3D.new()
		node.mesh = tube
		node.material_override = Look.toy_material(Color("ff8f7a") if ring == 0 else Color("fff1d8"), 0.3)
		node.scale = Vector3((half().x + 1.15) / 1.2, 3.0, (half().y + 1.15) / 1.2)
		node.position.y = 0.04 + 0.30 * float(ring)
		add_child(node)
