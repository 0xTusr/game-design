class_name CardFlip
extends Minigame
## Card Flip: a memory game you run on. All cards show their toy for a moment, then turn over.
## Stand on a card and flip it; find its twin to keep the pair. A shove closes your open card,
## flipping the twin of a rival's open card snatches the pair, and later two cards swap places.

const GAME_SECONDS: float = 75.0
## For 2 to 8 players: about five cards each. 7 x 5 has an empty place in the middle, or one card would have no twin.
const GRIDS: Array[Vector2i] = [Vector2i(4, 4), Vector2i(5, 4), Vector2i(6, 4), Vector2i(7, 4), Vector2i(8, 4), Vector2i(7, 5), Vector2i(8, 5)]
const STEP := Vector2(2.15, 2.2)
const CARD := Vector3(1.75, 0.12, 1.85)
const PEEK: float = 3.0  # everything face up after GO
const SHOW_MISS: float = 0.9
const OPEN_FOR: float = 7.0
const SWAP_FROM: float = 22.0
const SWAP_EVERY: float = 8.0
const TOYS: Array[String] = ["duck", "robot", "rocket", "ball", "star_light", "bunny", "train", "snow_globe", "rings", "mushroom_lamp", "gear", "slipper",
	"books", "pillow", "crayon", "tape", "die", "flashlight", "button", "bed"]
## Most toys are about the size of a card. These are not.
const SIZES: Dictionary[String, float] = {"button": 2.1, "die": 1.8, "bed": 0.34}


class Card extends RefCounted:
	var symbol: int = 0
	var slot: int = 0
	var owner: int = -1
	var opened_by: int = -1
	var close_in: float = -1.0
	var picture: Node3D
	var toy: Node3D
	var back: StandardMaterial3D
	var up: float = 1.0  # what the picture shows: 1 = face up
	var seen_owner: int = -1
	var seen_open: bool = false


var pairs: Dictionary = {}
var _cards: Array[Card] = []
var _elapsed: float = 0.0
var _wait: Dictionary = {}  # seat -> seconds until it may flip again
var _swap_clock: float = SWAP_FROM
var _swaps: int = 0
var _seen_swaps: int = 0
var _news: String = ""  # "seat:word" of the last snatch, so every screen can shout it
var _seen_news: String = ""
var _bot_knows: Dictionary = {}
var _bot_goal: Dictionary = {}
var _bot_think_left: Dictionary = {}


func title() -> String:
	return "CARD FLIP"


func rules() -> String:
	return "Remember the cards! Flip two of the same to keep them.\nShove a rival to close their card, or flip its twin to snatch it."


func controls() -> Array:
	return [["move", "Move"], ["grab", "Flip the card"], ["shove", "Shove"], ["lunge", "Dive"], ["jump", "Jump"]]


func duration() -> float:
	return GAME_SECONDS


func mood() -> String:
	return "day"


func half() -> Vector2:
	return Vector2(GRIDS[crowd - 2]) * STEP / 2.0 + Vector2(0.55, 0.45)


func camera_from() -> Vector3:
	return Vector3(0.0, 13.2, 14.6) * by_crowd(0.86, 0.95, 1.06, 1.27)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.2, 0.3)


func spawn_points() -> Array[Vector3]:
	if crowd > 4:
		var places: Array[Vector3] = []
		for slot: int in card_count():
			places.append(place_of(slot) + Vector3(0.0, 0.1, 0.0))
		return far_apart(places, crowd)
	var far: Vector2 = half() - Vector2(0.6, 0.6)
	if crowd == 2:
		return [Vector3(-far.x, 0.1, 0.0), Vector3(far.x, 0.1, 0.0)]
	return [Vector3(-far.x, 0.1, far.y), Vector3(far.x, 0.1, far.y), Vector3(-far.x, 0.1, -far.y), Vector3(far.x, 0.1, -far.y)]


func card_count() -> int:
	return GRIDS[crowd - 2].x * GRIDS[crowd - 2].y / 2 * 2


func place_of(slot: int) -> Vector3:
	var grid: Vector2i = GRIDS[crowd - 2]
	if grid.x * grid.y % 2 == 1 and slot >= grid.x * grid.y / 2:
		slot += 1
	return Vector3((float(slot % grid.x) - float(grid.x - 1) / 2.0) * STEP.x, 0.0, (float(slot / grid.x) - float(grid.y - 1) / 2.0) * STEP.y)


func build_world() -> void:
	RoomKit.corner(self, Look.BEDROOM_FLOOR, RoomKit.WALL_Z, [Color("5f9a86"), Color("69a691"), Color("f3e3ae")], [
			["bed", Vector3(-3.0, 0.0, -13.0), 0.0, 1.1, 0.25], ["toy_box", Vector3(7.6, 0.0, -10.6), -16.0, 1.3, 0.15],
			["mushroom_lamp", Vector3(12.4, 0.0, -9.0), 0.0, 1.4, 0.0], ["books", Vector3(-11.6, 0.0, -7.6), 26.0, 1.3, 0.2],
			["block_star", Vector3(-11.0, 0.0, -0.6), 15.0, 1.1, 0.2], ["block_moon", Vector3(11.4, 0.0, -1.0), -20.0, 1.1, 0.2],
			["die", Vector3(-10.4, 0.0, 4.2), 30.0, 1.0, 0.2], ["pillow", Vector3(12.0, 0.0, 4.4), 60.0, 1.2, 0.3]])
	Look.add_mat(self, half().x, Color("4c8a74"), Color("468069"), 0, Color("3a6b58"), half().y)
	RoomKit.fence(self, half().x, "blocks", [Color("f2c45b"), Color("e4775f"), Color("6fa8d6"), Color("b48ad0")] as Array[Color], half().y)
	var symbols: Array[int] = []
	for index: int in card_count():
		symbols.append(index / 2)
	symbols.shuffle()  # a friend's machine gets the host's order with the first message
	for index: int in symbols.size():
		_build_card(index, symbols[index])


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		pairs[alien.player_index] = 0
		_wait[alien.player_index] = 0.0
		alien.safe_after_hit = 0.9
		alien.hit_scale = 0.8
		alien.grab_pressed.connect(_on_flip)
		alien.was_shoved.connect(_on_shoved)


func tick_host(delta: float) -> void:
	_elapsed += delta
	for seat: int in _wait:
		_wait[seat] = maxf((_wait[seat] as float) - delta, 0.0)
	for card: Card in _cards:
		if card.close_in >= 0.0:
			card.close_in -= delta
			if card.close_in < 0.0:
				card.opened_by = -1
	_swap_clock -= delta
	if _swap_clock <= 0.0:
		_swap_clock = SWAP_EVERY
		_swap_two()


func _swap_two() -> void:
	var closed: Array[Card] = _cards.filter(func(card: Card) -> bool: return card.owner < 0 and card.opened_by < 0)
	if closed.size() < 5:
		return
	closed.shuffle()
	var kept: int = closed[0].slot
	closed[0].slot = closed[1].slot
	closed[1].slot = kept
	_swaps += 1
	for seat: int in _bot_knows:  # CPUs lose track of them too, unless they are good
		if randf() > [0.1, 0.4, 0.75][Session.cpu_level(seat)]:
			(_bot_knows[seat] as Dictionary).erase(_cards.find(closed[0]))
			(_bot_knows[seat] as Dictionary).erase(_cards.find(closed[1]))


func card_under(at: Vector3) -> Card:
	for card: Card in _cards:
		var away: Vector3 = at - place_of(card.slot)
		if absf(away.x) < STEP.x / 2.0 and absf(away.z) < STEP.y / 2.0:
			return card
	return null


func open_card_of(seat: int) -> Card:
	for card: Card in _cards:
		if card.opened_by == seat and card.owner < 0:
			return card
	return null


func _on_flip(alien: Alien) -> void:
	var seat: int = alien.player_index
	if not is_authority() or phase != Phase.PLAYING or _elapsed < PEEK or (_wait[seat] as float) > 0.0:
		return
	var card: Card = card_under(alien.global_position)
	if card == null or card.owner >= 0 or card.opened_by >= 0:
		return
	_bots_see(card)
	var mine: Card = open_card_of(seat)
	for twin: Card in _cards:
		if twin != card and twin.symbol == card.symbol and twin.owner < 0 and twin.opened_by >= 0:
			# Our own open card, or a rival's: either way the pair is ours now.
			if twin.opened_by != seat:
				_news = "%d:%d" % [seat, _elapsed * 10.0]
			if mine != null and mine != twin:
				mine.close_in = 0.3
			for taken: Card in [card, twin] as Array[Card]:
				taken.owner = seat
				taken.opened_by = seat
				taken.close_in = -1.0
			pairs[seat] = (pairs[seat] as int) + 1
			return
	card.opened_by = seat
	card.close_in = OPEN_FOR
	if mine != null:
		card.close_in = SHOW_MISS
		mine.close_in = SHOW_MISS
		_wait[seat] = SHOW_MISS + 0.05


func _on_shoved(alien: Alien) -> void:
	if not is_authority():
		return
	var mine: Card = open_card_of(alien.player_index)
	if mine != null:
		mine.close_in = 0.0


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(pairs[seat] as int)
	return result


func is_over() -> bool:
	return _cards.all(func(card: Card) -> bool: return card.owner >= 0)


func collect_state() -> Dictionary:
	var symbols := PackedByteArray()
	var slots := PackedByteArray()
	var marks := PackedByteArray()  # 0 closed, 1..9 opened by seat, 11.. owned by seat
	for card: Card in _cards:
		symbols.append(card.symbol)
		slots.append(card.slot)
		marks.append(20 + card.owner if card.owner >= 0 else (1 + card.opened_by if card.opened_by >= 0 else 0))
	return {"y": symbols, "s": slots, "m": marks, "p": pairs, "t": _elapsed, "w": _swaps, "n": _news}


func apply_state(game_state: Dictionary) -> void:
	_elapsed = game_state.get("t", _elapsed) as float
	pairs = game_state.get("p", pairs) as Dictionary
	_swaps = game_state.get("w", _swaps) as int
	_news = game_state.get("n", _news) as String
	var symbols: PackedByteArray = game_state.get("y", PackedByteArray())
	var slots: PackedByteArray = game_state.get("s", PackedByteArray())
	var marks: PackedByteArray = game_state.get("m", PackedByteArray())
	for index: int in mini(symbols.size(), _cards.size()):
		var card: Card = _cards[index]
		if card.symbol != symbols[index]:
			card.symbol = symbols[index]
			_put_toy(card)
		card.slot = slots[index]
		card.owner = marks[index] - 20 if marks[index] >= 20 else -1
		card.opened_by = card.owner if card.owner >= 0 else marks[index] - 1


# ---- Computer player ------------------------------------------------------------------------

func _bots_see(card: Card) -> void:
	for alien: Alien in net_world.alien_list():
		if Session.is_bot(alien.player_index) and randf() < [0.18, 0.4, 0.7][Session.cpu_level(alien.player_index)]:
			_memory_of(alien.player_index)[_cards.find(card)] = card.symbol


## What this CPU remembers: card -> toy. It starts with a few from the first look.
func _memory_of(seat: int) -> Dictionary:
	if not _bot_knows.has(seat):
		var known: Dictionary = {}
		for index: int in _cards.size():
			if randf() < [0.0, 0.05, 0.16][Session.cpu_level(seat)]:
				known[index] = _cards[index].symbol
		_bot_knows[seat] = known
	return _bot_knows[seat]


func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	if phase != Phase.PLAYING or _elapsed < PEEK:
		return
	var seat: int = alien.player_index
	bot.effort = bot.by_level(0.55, 0.72, 0.9)
	if (_wait[seat] as float) > 0.0:
		_bot_think_left[seat] = randf_range(0.9, 2.2) * bot.by_level(1.6, 1.1, 0.7)  # hm, where was it...
		return
	_bot_think_left[seat] = (_bot_think_left.get(seat, 0.0) as float) - delta
	if (_bot_think_left[seat] as float) > 0.0:
		return
	var goal: Card = _bot_goal.get(seat)
	if goal == null or goal.owner >= 0 or goal.opened_by >= 0:
		goal = _bot_pick(alien)
		_bot_goal[seat] = goal
	if goal == null:
		return
	var place: Vector3 = place_of(goal.slot)
	bot.steer_to(place, 0.35)
	if ((alien.global_position - place) * Vector3(1.0, 0.0, 1.0)).length() < 0.6:
		if bot.press("grab", bot.by_level(0.9, 0.55, 0.35)):
			_bot_goal.erase(seat)
		return
	for other: Alien in net_world.alien_list():
		var offset: Vector3 = (other.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if other != alien and offset.length() < 1.4 and open_card_of(other.player_index) != null and alien.facing().dot(offset.normalized()) > 0.5:
			bot.press("shove", 2.5)


func _bot_pick(alien: Alien) -> Card:
	var known: Dictionary = _memory_of(alien.player_index)
	var mine: Card = open_card_of(alien.player_index)
	var free: Array[int] = []
	for index: int in _cards.size():
		if _cards[index].owner < 0 and _cards[index].opened_by < 0:
			free.append(index)
	if free.is_empty():
		return null
	# The twin of an open card (ours first, then a rival's), then a pair we know, then a guess.
	for open: Card in ([mine] if mine != null else _cards.filter(func(card: Card) -> bool: return card.opened_by >= 0 and card.owner < 0)):
		for index: int in free:
			if known.get(index, -1) == open.symbol:
				return _cards[index]
	if mine == null:
		for index: int in free:
			for other: int in free:
				if other != index and known.has(index) and known.get(other, -2) == known[index]:
					return _cards[index]
	var guesses: Array[int] = free.filter(func(index: int) -> bool: return not known.has(index))
	if guesses.is_empty():
		guesses = free
	var best: int = guesses[0]
	var best_away: float = INF
	for index: int in guesses:
		var away: float = place_of(_cards[index].slot).distance_to(alien.global_position) + randf() * 3.0
		if away < best_away:
			best_away = away
			best = index
	return _cards[best]


# ---- The picture ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	var time: float = Time.get_ticks_msec() * 0.001
	var peek: bool = phase == Phase.INTRO or phase == Phase.GUIDE or _elapsed < PEEK
	for card: Card in _cards:
		var open: bool = peek or card.opened_by >= 0 or card.owner >= 0
		card.up = lerpf(card.up, 1.0 if open else 0.0, 1.0 - exp(-13.0 * delta))
		var home: Vector3 = place_of(card.slot)
		var flat: Vector3 = card.picture.position.lerp(home, 1.0 - exp(-6.0 * delta))
		var hop: float = clampf((home - card.picture.position).length(), 0.0, 1.5) * 0.6 + sin(card.up * PI) * 0.5
		card.picture.position = Vector3(flat.x, 0.06 + hop, flat.z)
		card.picture.rotation.x = (1.0 - card.up) * PI
		card.toy.visible = card.up > 0.5
		var size: float = smoothstep(0.5, 1.0, card.up) * (0.5 if card.owner < 0 else 0.34)
		card.toy.scale = Vector3.ONE * maxf(size, 0.01)
		card.toy.rotation.y = sin(time * 1.4 + float(card.symbol)) * 0.5
		if open != card.seen_open and not peek:
			Sfx.play("clack", -6.0, 1.1 if open else 0.85)
		card.seen_open = open
		if card.owner != card.seen_owner:
			card.seen_owner = card.owner
			card.back.albedo_color = seat_color(card.owner)
			Fx.burst(self, home + Vector3(0.0, 0.4, 0.0), seat_color(card.owner), 14, 6.0)
			Fx.ring(self, home, seat_color(card.owner).lightened(0.3), 1.5, 0.45)
			Sfx.play("score", -4.0, 1.1)
	if _swaps != _seen_swaps:
		_seen_swaps = _swaps
		Sfx.play("whoosh", -2.0, 0.8)
	if _news != _seen_news:
		_seen_news = _news
		var thief: Alien = alien_of(_news.get_slice(":", 0).to_int())
		if thief != null:
			Fx.popup(self, thief.picture_position() + Vector3(0.0, 1.7, 0.0), "SNATCH!", Color("ffd07a"), 110)
			Sfx.play("steal", -2.0)
	for alien: Alien in net_world.alien_list():
		alien.set_tag(str(pairs.get(alien.player_index, 0)), seat_color(alien.player_index).lightened(0.35))


func shout() -> String:
	if _elapsed < PEEK:
		return "LOOK!"
	return "SWAP!" if _swaps > 0 and _swap_clock > SWAP_EVERY - 0.9 else ""


func _build_card(slot: int, symbol: int) -> void:
	var card := Card.new()
	card.slot = slot
	card.symbol = symbol
	card.picture = Node3D.new()
	card.picture.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	card.picture.position = place_of(slot)
	add_child(card.picture)
	card.back = Look.toy_material(Color("fff3da"), 0.6)
	_layer(card.picture, CARD * Vector3(1.0, 0.5, 1.0), Vector3(0.0, 0.03, 0.0), card.back)
	_layer(card.picture, CARD * Vector3(1.0, 0.5, 1.0), Vector3(0.0, -0.03, 0.0), Look.toy_material(Color("d95f5a"), 0.6))
	_layer(card.picture, CARD * Vector3(0.8, 0.1, 0.8), Vector3(0.0, -0.062, 0.0), Look.toy_material(Color("f2b84b"), 0.6))
	_layer(card.picture, CARD * Vector3(0.66, 0.1, 0.66), Vector3(0.0, -0.066, 0.0), Look.toy_material(Color("d95f5a"), 0.6))
	card.toy = Node3D.new()
	card.toy.position.y = 0.06
	card.picture.add_child(card.toy)
	_cards.append(card)
	_put_toy(card)


func _put_toy(card: Card) -> void:
	for child: Node in card.toy.get_children():
		child.free()
	var toy: String = TOYS[card.symbol % TOYS.size()]
	RoomKit.prop(card.toy, toy, Vector3.ZERO, 0.0, SIZES.get(toy, 1.0) as float)


func _layer(parent: Node3D, size: Vector3, at: Vector3, paint: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = Look.rounded_box(size, 0.03)
	node.material_override = paint
	node.position = at
	parent.add_child(node)
