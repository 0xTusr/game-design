class_name TrekBoard
extends Minigame
## A big board, one after the other (docs/design/11-great-bedroom.md). The rules are here and only run on the host.
## Everything a board is (map, prices, items, events, look) stands in a BoardData resource; a board itself is a small
## script with its furniture (great_bedroom.gd). TurnManager keeps the turns, TrekBrain plays for the CPUs, TrekShow, TrekHud
## and CameraDirector draw what collect_state() says, on every machine.

## What happened, for the show: a sound, a colour, a puff.
enum Kind { GOOD, BAD, INFO, PART, SHIELD, CAT, TRAP, THROW, DICE, MOVE, SWEEP, GUESS }

const T := TurnManager.State
const M := TurnManager.Menu
const NODE := TileNodeData.Kind
const ITEM := ItemDefinition.Effect
const EVENT := EventDefinition.Effect
## Without minigames (tests, measuring) everybody gets this instead.
const POCKET_MONEY: int = 8
const LIFT: float = 3.6
const AWARD_NAMES: PackedStringArray = ["Minigame hero", "Best shopper", "Most ? tiles", "Most marbles made", "Cat's favourite"]
const AWARD_KEYS: PackedStringArray = ["wins", "used", "events", "earned", "bitten"]

@export var data: BoardData
@export_group("Seconds")
@export var round_seconds: float = 2.4
@export var spin_seconds: float = 1.5
@export var number_seconds: float = 1.0
@export var buy_seconds: float = 2.2
@export var land_seconds: float = 1.25
@export var event_seconds: float = 3.0
@export var use_seconds: float = 1.5
@export var done_seconds: float = 0.45
@export var award_seconds: float = 2.0
@export var launch_seconds: float = 7.0
## A turn of a CPU goes this much faster.
@export_range(1.0, 3.0, 0.1) var cpu_pace: float = 1.35
## A turn goes this much faster when everybody who waits presses "Faster!".
@export_range(1.0, 4.0, 0.1) var hurry_pace: float = 2.0
## How long a CPU looks at a menu.
@export_range(0.2, 3.0, 0.1) var cpu_thinks: float = 0.8

var turns := TurnManager.new()
var round_number: int = 1
var rounds: int = 6
var tile_of: Dictionary[int, int] = {}
var coins: Dictionary[int, int] = {}
var parts: Dictionary[int, int] = {}
var items: Dictionary[int, PackedInt32Array] = {}
var traps: Dictionary[int, int] = {}  # tile -> who left it there
var goals: PackedInt32Array = []
var die_shown: PackedInt32Array = []  # the numbers of this roll, empty while it spins
var steps: int = 0
## The menu everybody sees, whoever's turn it is chooses: what it is about, [text, line, price, can] each, and where they are.
var menu: TurnManager.Menu = TurnManager.Menu.NONE
var choices: Array = []
var cursor: int = 0
var guesses: Dictionary[int, int] = {}  # waiting players: -1 low, 1 high
var banner: PackedStringArray = ["", ""]  # an event or an award, in big letters
var dark: bool = false
var sale: bool = false
var events: Array = []
var next_game: String = ""
var launched: int = -1
var count: Dictionary[String, Dictionary] = {}  # for the awards: what -> seat -> how often
var with_minigames: bool = true

var _resumed: bool = false
var _next_path: String = ""
var _next_event: int = 1
var _over: bool = false
var _brain: TrekBrain
var _show: TrekShow
var _director: CameraDirector
var _dice_now: int = 1
var _picked: int = 0  # the number of a loaded die
var _used_item: bool = false
var _using: int = -1  # the item that needs somebody to use it on
var _targets: Array[int] = []
var _shown: PackedInt32Array = []  # what the shop has
var _shopped: bool = false
var _stick_was: Dictionary[int, Vector2i] = {}
var _thought: float = 0.0
var _plan: int = -1
var _hop_from: Vector3 = Vector3.ZERO
var _hop: float = 1.0
var _hop_to: int = 0
var _waiting_goal: int = -1
var _step_done: int = 0
var _awards: Array[int] = []
var _sweeping: bool = false
var _in_a_hurry: Array[int] = []  # who pressed "Faster!" in this turn
var _asked: int = 0  # for measuring


# ---- What a board fills in --------------------------------------------------------------------

func build_place() -> void:
	pass


## The spot everything on this board is seen from at the start.
func overview() -> Vector3:
	return Vector3(0.0, 0.0, 0.0)


# ---- Minigame ---------------------------------------------------------------------------------

func title() -> String:
	return data.theme.title


func duration() -> float:
	return NO_LIMIT


func rules() -> String:
	return "Take turns: roll, pick a way, use your items.\n%d %ss in the light buy a %s. Most %ss win.\nWaiting? Call the roll, high or low." % [data.goal_price, data.theme.coin, data.theme.goal_long, data.theme.goal]


func controls() -> Array:
	return [["move", "Choose, or call high or low"], ["jump", "Yes, that one"], ["block", "Hold: the whole map"], ["lunge", "Faster! (somebody else's turn)"]]


func _all_controls() -> Array:
	if phase != Phase.PLAYING:
		return super()
	var map: Array = [["block", "Hold: the whole map"]]
	if turns.whose() < 0 or my_alien() == null:
		return map
	if turns.whose() != Net.local_seat():
		return [["move", "High or low"], ["lunge", "Faster!"]] + map
	if turns.is_menu():
		return [["move", "Choose"], ["jump", "Yes, that one"]] + ([["shove", "Back"]] if turns.state == T.CHOOSE else []) + map
	return map


## That button shows the whole map here (CameraDirector).
func allows_block() -> bool:
	return false


func is_board() -> bool:
	return true


func room_size() -> float:
	return 1.6


func intro_text() -> String:
	if not _resumed:
		return super()
	return "ROUND %d" % round_number if round_number <= rounds else "THE LAST SALE"


func wants_guide() -> bool:
	return super() and not _resumed


func pause_choices() -> Array:
	return [["End this board game", _to_lobby]] if home() == LOBBY_PATH else []


func camera_target() -> Vector3:
	return overview()


func camera_from() -> Vector3:
	return overview() + CameraDirector.BACK * 43.0


func _find_players() -> void:
	super()
	if OS.get_cmdline_user_args().has("--no-minigames"):
		with_minigames = false
	_resumed = BoardMatch.running and BoardMatch.board == scene_file_path and BoardMatch.size != Vector2i.ZERO
	if not _resumed:
		BoardMatch.start(scene_file_path, Vector2i(data.tiles.size(), 1))
	BoardMatch.duel_stake = data.duel_stake
	rounds = Options.rounds
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--rounds="):
			rounds = maxi(int(arg.substr(9)), 1)


func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var before: Dictionary = BoardMatch.saved.get("tile_of", {})
	for slot: int in crowd:
		var seat: int = _playing[slot] if slot < _playing.size() else -1
		spots.append(spot_on(before.get(seat, data.start) as int, slot, crowd))
	return spots


func build_world() -> void:
	build_place()
	_show = TrekShow.new()
	_show.game = self
	add_child(_show)
	_director = CameraDirector.new()
	_director.game = self
	add_child(_director)


func on_aliens_ready() -> void:
	_brain = TrekBrain.new(self)
	for key: String in AWARD_KEYS:
		count[key] = {}
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		tile_of[seat] = data.start
		coins[seat] = data.start_coins
		parts[seat] = 0
		items[seat] = PackedInt32Array()
		alien.collision_mask = 1
		if is_authority():
			alien.pressed.connect(_on_pressed)
	if is_authority():
		turns.entered.connect(_on_entered)
		if _resumed:
			_restore()
			time_left = BoardGame.INTRO_BETWEEN
		else:
			_more_goals()
	_show.setup()
	for alien: Alien in net_world.alien_list():
		alien.steered = is_authority()  # the board moves them, all the time


func on_playing_started() -> void:
	if turns.order.is_empty():
		turns.order = seats()
		turns.order.shuffle()
	for duel: Array in BoardMatch.settled:
		if coins.has(duel[0]):
			tell(duel[0] as int, Kind.GOOD if (duel[1] as int) > 0 else Kind.BAD, "Duel: %+d" % (duel[1] as int))
	BoardMatch.settled.clear()
	if round_number <= rounds:
		_begin_round()
	else:
		_begin_awards()


func save_match() -> void:
	BoardMatch.saved = {"round": round_number + 1, "rounds": rounds, "order": turns.order.duplicate(), "tile_of": tile_of.duplicate(), "marbles": coins.duplicate(),
			"parts": parts.duplicate(), "items": items.duplicate(true), "traps": traps.duplicate(), "goals": goals.duplicate(), "count": count.duplicate(true)}
	BoardMatch.double_pay = is_hot()


func _restore() -> void:
	var saved: Dictionary = BoardMatch.saved
	round_number = saved["round"]
	rounds = saved["rounds"]
	turns.order.assign(saved["order"] as Array)
	for seat: int in seats():
		for pair: Array in [[tile_of, "tile_of"], [coins, "marbles"], [parts, "parts"], [items, "items"]]:
			var before: Dictionary = saved[pair[1]]
			if before.has(seat):
				(pair[0] as Dictionary)[seat] = before[seat]
		if not turns.order.has(seat):
			turns.order.append(seat)
	traps.assign(saved["traps"] as Dictionary)
	goals = saved["goals"]
	count.assign(saved["count"] as Dictionary)
	for seat: Variant in BoardMatch.wins:
		count["wins"][seat] = BoardMatch.wins[seat]


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(parts[seat] * 1000 + coins[seat])
	if Session.demo:
		print("TREK ", JSON.stringify({"parts": parts, "coins": coins, "count": count, "items": items}))
	return result


func is_over() -> bool:
	return _over


func clock_text() -> String:
	return str(maxi(ceili(turns.left), 0)) if turns.is_menu() and turns.left < 5.5 else ""


func shout() -> String:
	if turns.state == T.LAUNCH:
		return "LIFT-OFF!" if turns.left < 4.2 and turns.left > 2.6 else ""
	return ""


func _next_scene() -> String:
	BoardMatch.stop()
	return home()


func _results_text() -> String:
	var text: String = "[table=%d]" % (ceili(float(results.size()) / 2.0) if results.size() > 4 else results.size())
	for row: Array in results:
		var seat: int = row[0]
		text += "[cell padding=24,2,24,2][center][b]%s  [color=#%s]●[/color] %s[/b]\n%s, %s[/center][/cell]" % [
				ORDINALS[clampi((row[2] as int) - 1, 0, ORDINALS.size() - 1)], seat_color(seat).lightened(0.15).to_html(false),
				Session.seat_name(seat), BoardGame.many(parts[seat], data.theme.goal), BoardGame.many(coins[seat], data.theme.coin)]
	return text + "[/table]"


# ---- Small questions everybody may ask --------------------------------------------------------

func here() -> Array[int]:
	var found: Array[int] = []
	for seat: int in seats():
		if coins.has(seat):
			found.append(seat)
	return found


## The seats, whoever is winning first.
func standing() -> Array[int]:
	var line: Array[int] = here()
	line.sort_custom(func(a: int, b: int) -> bool:
		return parts[a] * 1000 + coins[a] > parts[b] * 1000 + coins[b])
	return line


func leader(but: int = -1) -> int:
	for seat: int in standing():
		if seat != but:
			return seat
	return -1


## The last rounds count double.
func is_hot() -> bool:
	return round_number > rounds - mini(data.hot_rounds, rounds / 2)


func price() -> int:
	return data.goal_price / 2 if sale else data.goal_price


## What this one pays: a coupon halves it.
func price_for(seat: int) -> int:
	return price() / 2 if _find_item(seat, ITEM.HALF_PRICE) >= 0 else price()


func amount(tile: int) -> int:
	return (data.gain if data.tiles[tile].kind == NODE.GAIN else data.loss) * data.tiles[tile].times * (2 if is_hot() else 1)


## Where somebody stands on a tile: alone in the middle, with others in a ring.
func spot_on(tile: int, place: int, among: int) -> Vector3:
	var middle: Vector3 = data.tiles[tile].at
	if among <= 1:
		return middle
	return middle + Vector3.FORWARD.rotated(Vector3.UP, TAU * float(place) / float(among)) * (0.42 if among == 2 else 0.62 if among <= 5 else 0.85)


func _find_item(seat: int, effect: ItemDefinition.Effect) -> int:
	var mine: PackedInt32Array = items.get(seat, PackedInt32Array())
	for slot: int in mine.size():
		if data.items[mine[slot]].effect == effect:
			return slot
	return -1


func _take_item(seat: int, slot: int) -> int:
	var mine: PackedInt32Array = items[seat].duplicate()
	var gone: int = mine[slot]
	mine.remove_at(slot)
	items[seat] = mine
	return gone


func give_item(seat: int, item: int) -> bool:
	if items[seat].size() >= data.pockets:
		return false
	var mine: PackedInt32Array = items[seat].duplicate()
	mine.append(item)
	items[seat] = mine
	return true


func _random_item(but: PackedInt32Array = []) -> int:
	var total: float = 0.0
	for item: int in data.items.size():
		total += 0.0 if but.has(item) else data.items[item].weight
	var pick: float = randf() * total
	for item: int in data.items.size():
		if not but.has(item):
			pick -= data.items[item].weight
			if pick <= 0.0:
				return item
	return 0


func _add(what: String, seat: int, much: int = 1) -> void:
	count[what][seat] = (count[what].get(seat, 0) as int) + much


func tell(seat: int, kind: Kind, words: String) -> void:
	events.append([_next_event, seat, kind, words])
	_next_event += 1
	if events.size() > 24:
		events.pop_front()


func _pay(seat: int, much: int, words: String = "") -> void:
	coins[seat] += much
	_add("earned", seat, much)
	tell(seat, Kind.GOOD, "%s+%d" % [words, much])


## Takes up to `much`; gives back how much it was.
func _lose(seat: int, much: int, words: String = "", kind: Kind = Kind.BAD) -> int:
	var lost: int = mini(much, coins[seat])
	coins[seat] -= lost
	tell(seat, kind, "%s-%d" % [words, lost])
	return lost


func _shielded(seat: int) -> bool:
	var slot: int = _find_item(seat, ITEM.SHIELD)
	if slot < 0:
		return false
	_take_item(seat, slot)
	tell(seat, Kind.SHIELD, "Umbrella!")
	return true


# ---- The round (host) -------------------------------------------------------------------------

func tick_host(delta: float) -> void:
	if Net.mode == Net.Mode.HOST and seats().size() < 2 and turns.state != T.LAUNCH:
		_to_lobby()
		return
	var seat: int = turns.whose()
	var in_turn: bool = turns.state > T.ROUND and turns.state < T.NEXT
	if in_turn and not here().has(seat):  # gone in the middle of their turn
		_next_turn()
		return
	var up: bool = turns.tick(delta)
	_read_sticks()
	if turns.is_menu() and Session.is_bot(seat):
		_think(seat, delta)
		if not turns.is_menu():
			up = false
	match turns.state:
		T.ROUND:
			if up:
				_next_turn()
		T.READY, T.CHOOSE, T.FORK, T.SHOP:
			if up:
				_time_is_up()
		T.SPIN:
			if die_shown.is_empty() and turns.left <= number_seconds / turns.pace:
				_stop_dice(seat)
			elif up:
				_walk_on()
		T.WALK:
			_tick_walk(seat, delta)
		T.BUY:
			if up:
				_walk_on()
		T.LAND, T.EVENT:
			if up:
				_waiting_goal = -1
				turns.go(T.DONE, done_seconds)
		T.DONE:
			if up:
				_next_turn()
		T.NEXT:
			if up:
				_leave_for(_next_path)
		T.AWARDS:
			if up:
				_next_award()
		T.SALE:
			if up:
				_launch()
		T.LAUNCH:
			_hold_winner()
			if up:
				_over = true
	_place_everybody(delta)


func _begin_round() -> void:
	turns.index = -1
	dark = false
	sale = false
	banner = PackedStringArray(["", ""])
	_more_goals()
	turns.pace = _speed()
	turns.go(T.ROUND, round_seconds + (1.2 if is_hot() else 0.0))
	if round_number >= 2 and crowd >= 3:
		var line: Array[int] = standing()
		if not line.is_empty() and items[line.back()].is_empty():
			var gift: int = _random_item()
			give_item(line.back(), gift)
			tell(line.back(), Kind.GOOD, data.items[gift].title + "!")
	if is_hot():
		banner = PackedStringArray(["LAST ROUND!" if round_number == rounds else "FINAL ROUNDS!", "Green and red count double, and %s is awake" % data.theme.hazard.to_lower()])
		_bite(leader(), data.hazard_bite)


## More players, more lights: there is always something to choose. The last rounds have one more.
func _more_goals() -> void:
	while goals.size() < roundi(by_crowd(data.goals_for.x, data.goals_for.y, data.goals_for.z, data.goals_for.w)) + int(is_hot()):
		goals.append(-1)
		_move_goal(goals.size() - 1)


func _speed() -> float:
	return Options.BOARD_SPEEDS[Options.board_speed]


func _next_turn() -> void:
	menu = M.NONE
	choices = []
	guesses.clear()
	die_shown = []
	steps = 0
	banner = PackedStringArray(["", ""])
	if not turns.advance(here()):
		_end_round()
		return
	turns.pace = _speed() * (cpu_pace if Session.is_bot(turns.whose()) else 1.0)
	_used_item = false
	_in_a_hurry.clear()
	_dice_now = 1
	_picked = 0
	_ready_menu()


func _end_round() -> void:
	turns.index = -1
	if with_minigames:
		_next_path = BoardMatch.pick_game()
		next_game = Lobby.GAME_NAMES[Lobby.GAME_PATHS.find(_next_path)]
		turns.go(T.NEXT, 2.6)
		return
	for seat: int in here():
		_pay(seat, POCKET_MONEY)
	round_number += 1
	if round_number <= rounds:
		_begin_round()
	else:
		_begin_awards()


func _leave_for(minigame: String) -> void:
	if _leaving:
		return
	_leaving = true
	save_match()
	Net.change_scene_everywhere(minigame)


func _on_entered(_state: TurnManager.State) -> void:
	_thought = 0.0
	_plan = -1


# ---- Menus (host) -----------------------------------------------------------------------------

func _open(state: TurnManager.State, about: TurnManager.Menu, what: Array, first: int = 0) -> void:
	menu = about
	choices = what
	cursor = first
	_asked += 1
	turns.go(state, data.think_seconds, true)


## Before the dice: roll, or use one thing first.
func _ready_menu() -> void:
	var seat: int = turns.whose()
	var what: Array = [["Roll" if _dice_now == 1 else "Roll %d dice" % _dice_now, "1 to %d" % (data.die * _dice_now), 0, true]]
	for item: int in items[seat]:
		var it: ItemDefinition = data.items[item]
		what.append([it.title, it.help, 0, not _used_item and not it.is_passive() and _can_use(seat, it)])
	_open(T.READY, M.READY, what)


func _can_use(seat: int, item: ItemDefinition) -> bool:
	if item.effect == ITEM.TO_GOAL:
		return not dark
	return not item.needs_target() or not _reachable(seat, item).is_empty()


## Everybody this can be used on, the nearest ahead first.
func _reachable(seat: int, item: ItemDefinition) -> Array[int]:
	var found: Array[int] = []
	var away: Dictionary[int, int] = {}
	for other: int in here():
		if other == seat:
			continue
		var ahead: int = data.steps_to(tile_of[other])[tile_of[seat]]
		var behind: int = data.steps_to(tile_of[seat])[tile_of[other]]
		away[other] = mini(ahead if ahead >= 0 else 99, behind if behind >= 0 else 99)
		if item.reach > 0 and away[other] > item.reach:
			continue
		if item.effect == ITEM.STEAL_ITEM and items[other].is_empty() and coins[other] == 0:
			continue
		if item.effect == ITEM.TAKE_COINS and coins[other] == 0:
			continue
		if item.effect == ITEM.SWAP and tile_of[other] == tile_of[seat]:
			continue
		found.append(other)
	found.sort_custom(func(a: int, b: int) -> bool: return away[a] < away[b])
	return found


func _on_pressed(alien: Alien, action: String) -> void:
	if action == "lunge" and phase == Phase.PLAYING:
		_hurry(alien.player_index)
	if phase != Phase.PLAYING or alien.player_index != turns.whose() or not turns.is_menu() or Session.is_bot(alien.player_index):
		return
	if turns.length - turns.left < 0.18:  # the press that brought us here
		return
	if action == "jump":
		choose(cursor)
	elif action == "shove" and turns.state == T.CHOOSE:
		_ready_menu()


## Everybody who waits wants it faster? Then the rest of this turn goes twice as fast. Never the time somebody has to think.
func _hurry(seat: int) -> void:
	if turns.whose() < 0 or seat == turns.whose() or _in_a_hurry.has(seat) or Session.is_bot(seat):
		return
	_in_a_hurry.append(seat)
	tell(seat, Kind.INFO, "Faster!")
	for other: int in here():
		if other != turns.whose() and not Session.is_bot(other) and not _in_a_hurry.has(other):
			return
	turns.pace *= hurry_pace
	if not turns.is_menu():
		turns.left /= hurry_pace
		turns.length /= hurry_pace


## Left and right move through the menu; whoever waits calls the roll with the same stick.
func _read_sticks() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		if Session.is_bot(seat):
			continue
		var stick: Vector2 = alien.stick()
		var way := Vector2i(int(signf(stick.x)) if absf(stick.x) > 0.55 else 0, int(signf(stick.y)) if absf(stick.y) > 0.55 else 0)
		if absf(stick.x) < 0.3 and absf(stick.y) < 0.3:
			_stick_was[seat] = Vector2i.ZERO
			continue
		if way == Vector2i.ZERO or _stick_was.get(seat, Vector2i.ZERO) != Vector2i.ZERO:
			continue
		_stick_was[seat] = way
		if seat == turns.whose():
			if turns.is_menu() and not choices.is_empty():
				_move_cursor(way)
		elif can_guess() and way.x != 0:
			guesses[seat] = way.x


## At a fork the stick points where you want to go; everywhere else it goes through the row.
func _move_cursor(way: Vector2i) -> void:
	if menu == M.FORK:
		var from: Vector3 = data.tiles[tile_of[turns.whose()]].at
		var best: float = 0.35
		for index: int in choices.size():
			var there: Vector3 = (data.tiles[data.tiles[tile_of[turns.whose()]].next[index]].at - from).normalized()
			var fits: float = Vector2(there.x, there.z).dot(Vector2(way).normalized())
			if fits > best and choices[index][3]:
				best = fits
				cursor = index
		if best > 0.35:
			return
	if way.x == 0:
		return
	for tries: int in choices.size():
		cursor = posmod(cursor + way.x, choices.size())
		if choices[cursor][3]:
			return


func can_guess() -> bool:
	return turns.state in [T.READY, T.CHOOSE] or turns.state == T.SPIN and die_shown.is_empty()


func _think(seat: int, delta: float) -> void:
	_thought += delta * turns.pace
	if _plan < 0:
		_plan = _brain.decide(seat)
	if _thought > cpu_thinks * 0.5:
		cursor = _plan
	if _thought > cpu_thinks:
		choose(_plan)


func _time_is_up() -> void:
	match menu:
		M.SHOP:
			choose(choices.size() - 1)
		M.READY, M.TARGET:
			menu = M.READY
			choose(0)
		_:
			choose(cursor if choices[cursor][3] else 0)


func choose(which: int) -> void:
	if which < 0 or which >= choices.size() or not choices[which][3]:
		return
	var seat: int = turns.whose()
	match menu:
		M.READY:
			if which == 0:
				_spin()
			else:
				_use(seat, which - 1)
		M.NUMBER:
			_picked = which + 1
			_spend(seat, _using)
			_spin()
		M.TARGET:
			_use_on(seat, _targets[which])
		M.FORK:
			_step_to(seat, data.tiles[tile_of[seat]].next[which])
		M.SHOP:
			if which < _shown.size():
				var item: int = _shown[which]
				coins[seat] -= data.items[item].price
				give_item(seat, item)
				tell(seat, Kind.GOOD, data.items[item].title + "!")
			_walk_on()


# ---- Items (host) -----------------------------------------------------------------------------

func _spend(seat: int, item: int) -> void:
	var slot: int = items[seat].find(item)
	if slot >= 0:
		_take_item(seat, slot)
	_used_item = true
	_add("used", seat)


func _use(seat: int, slot: int) -> void:
	var item: int = items[seat][slot]
	var it: ItemDefinition = data.items[item]
	_using = item
	if it.needs_target():
		_targets = _reachable(seat, it)
		var what: Array = []
		for other: int in _targets:
			what.append([Session.seat_name(other, true), "%s, %s" % [BoardGame.many(parts[other], data.theme.goal), BoardGame.many(coins[other], data.theme.coin)], 0, true])
		_open(T.CHOOSE, M.TARGET, what)
		return
	match it.effect:
		ITEM.PICK_NUMBER:
			var numbers: Array = []
			for number: int in data.die:
				numbers.append([str(number + 1), "", 0, true])
			_open(T.CHOOSE, M.NUMBER, numbers, data.die - 1)
			return
		ITEM.MORE_DICE:
			_spend(seat, item)
			_dice_now = it.power
			tell(seat, Kind.INFO, it.title + "!")
			_spin()
			return
		ITEM.TRAP:
			_spend(seat, item)
			traps[tile_of[seat]] = seat
			tell(seat, Kind.TRAP, "")
		ITEM.TO_GOAL:
			_spend(seat, item)
			_fly_to_goal(seat, it.power)
	_ready_menu()


func _use_on(seat: int, other: int) -> void:
	var it: ItemDefinition = data.items[_using]
	_spend(seat, _using)
	tell(seat, Kind.THROW, "%s!" % it.title)
	if not _shielded(other):
		match it.effect:
			ITEM.SWAP:
				var mine: int = tile_of[seat]
				tile_of[seat] = tile_of[other]
				tile_of[other] = mine
				tell(seat, Kind.MOVE, "Swap!")
				tell(other, Kind.MOVE, "Swap!")
			ITEM.KNOCK_BACK:
				tile_of[other] = _back_from(tile_of[other], it.power)
				_lose(other, it.spill, "Oof! ")
			ITEM.STEAL_ITEM:
				if items[other].is_empty() or items[seat].size() >= data.pockets:
					coins[seat] += _lose(other, it.power, "Hey! ")
				else:
					var loot: int = _take_item(other, randi() % items[other].size())
					give_item(seat, loot)
					tell(other, Kind.BAD, "My %s!" % data.items[loot].title.to_lower())
					tell(seat, Kind.GOOD, data.items[loot].title + "!")
			ITEM.TAKE_COINS:
				var pulled: int = _lose(other, it.power, "Magnet! ")
				_pay(seat, pulled)
			ITEM.HAZARD:
				_bite(other, it.power, false)
	_ready_menu()


## Back along the way you came, always the first way that leads here.
func _back_from(tile: int, much: int) -> int:
	for step: int in much:
		tile = data.before(tile)[0]
	return tile


## To a tile this many steps before the nearest goal.
func _fly_to_goal(seat: int, before_it: int) -> void:
	tile_of[seat] = _back_from(goals[randi() % goals.size()], before_it)
	tell(seat, Kind.MOVE, "Wheee!")


func _bite(seat: int, much: int, can_block: bool = true) -> void:
	if seat < 0 or can_block and _shielded(seat):
		return
	_add("bitten", seat)
	_lose(seat, much, "%s! " % data.theme.hazard, Kind.CAT)


# ---- The dice and the way (host) --------------------------------------------------------------

func _spin() -> void:
	menu = M.NONE
	choices = []
	die_shown = []
	turns.go(T.SPIN, spin_seconds + number_seconds)
	for seat: int in here():
		if Session.is_bot(seat) and seat != turns.whose():
			guesses[seat] = [-1, 1].pick_random()


func _stop_dice(seat: int) -> void:
	steps = 0
	for die: int in _dice_now:
		var number: int = _picked if _picked > 0 else randi_range(1, data.die)
		die_shown.append(number)
		steps += number
	tell(seat, Kind.DICE, str(steps))
	if _picked > 0:
		return
	var high: bool = float(steps) > float(_dice_now) * float(data.die + 1) * 0.5
	for other: int in guesses:
		if here().has(other) and guesses[other] == (1 if high else -1):
			coins[other] += data.good_guess
			tell(other, Kind.GUESS, "+%d" % data.good_guess)


func _walk_on() -> void:
	menu = M.NONE
	choices = []
	var seat: int = turns.whose()
	if steps <= 0:
		_land(seat)
		return
	var ways: PackedInt32Array = data.tiles[tile_of[seat]].next
	var open: Array[int] = []
	for way: int in ways:
		if coins[seat] >= data.tiles[way].toll:
			open.append(way)
	if open.size() <= 1:
		_step_to(seat, open[0] if open.size() == 1 else ways[0])
		return
	var what: Array = []
	for way: int in ways:
		var toll: int = data.tiles[way].toll
		what.append([data.tiles[way].way_name, "%s to the light" % BoardGame.many(1 + _nearest_goal(way), "step") if not dark else "Somewhere in the dark", toll, open.has(way)])
	_open(T.FORK, M.FORK, what)


func _nearest_goal(tile: int) -> int:
	var best: int = 999
	for goal: int in goals:
		var far: int = data.steps_to(goal)[tile]
		best = mini(best, far if far >= 0 else 999)
	return best


func _step_to(seat: int, tile: int) -> void:
	menu = M.NONE
	choices = []
	var toll: int = data.tiles[tile].toll
	if toll > 0:
		coins[seat] -= toll
		tell(seat, Kind.INFO, "-%d" % toll)
		var last: int = standing().back()
		if last != seat:
			_pay(last, toll, "Toll: ")
	_hop_from = alien_of(seat).global_position
	_hop = 0.0
	_hop_to = tile
	turns.go(T.WALK, 99.0)


func _tick_walk(seat: int, delta: float) -> void:
	_hop += delta * turns.pace / data.step_seconds
	if _hop < 1.0:
		return
	tile_of[seat] = _hop_to
	steps -= 1
	_shopped = false
	if steps > 0:
		_pass_by(seat)
	if traps.has(_hop_to) and traps[_hop_to] != seat:
		traps.erase(_hop_to)
		if not _shielded(seat):
			steps = 0
			_lose(seat, _trap_spill(), "Whoops! ")
	if goals.has(_hop_to) and coins[seat] >= price_for(seat):
		_buy(seat, _hop_to)
		return
	if data.tiles[_hop_to].kind == NODE.SHOP and not _shopped and _open_shop(seat):
		return
	_walk_on()


## Whoever stands on a tile somebody walks over loses a marble to them.
func _pass_by(seat: int) -> void:
	if tile_of[seat] == data.start or data.pass_by <= 0:
		return
	for other: int in here():
		if other != seat and tile_of[other] == tile_of[seat] and coins[other] > 0:
			_pay(seat, _lose(other, data.pass_by, "Hey! "))


func _trap_spill() -> int:
	for item: ItemDefinition in data.items:
		if item.effect == ITEM.TRAP:
			return item.spill
	return 0


func _buy(seat: int, tile: int) -> void:
	var cost: int = price_for(seat)
	coins[seat] -= cost
	var coupon: int = _find_item(seat, ITEM.HALF_PRICE)
	if coupon >= 0:
		_take_item(seat, coupon)
	parts[seat] += 1
	tell(seat, Kind.PART, "%s!" % data.theme.goal_long.to_upper())
	_move_goal(goals.find(tile), seat)
	turns.go(T.BUY, buy_seconds)


## Not where it was, not close to whoever just bought, and not where the other one is.
func _move_goal(which: int, seat: int = -1) -> void:
	var from: int = tile_of.get(seat, data.start) as int
	var free: Array[int] = []
	var furthest: int = -1
	for spot: int in data.goal_spots():
		if goals.has(spot):
			continue
		var far: int = data.steps_to(spot)[from]
		if far >= data.goal_apart:
			free.append(spot)
		if furthest < 0 or far > data.steps_to(furthest)[from]:
			furthest = spot
	var now: PackedInt32Array = goals.duplicate()
	now[which] = free.pick_random() if not free.is_empty() else furthest
	goals = now


func _open_shop(seat: int) -> bool:
	if items[seat].size() >= data.pockets:
		return false
	_shown = []
	for index: int in 3:
		_shown.append(_random_item(_shown))
	var what: Array = []
	var any: bool = false
	for item: int in _shown:
		var it: ItemDefinition = data.items[item]
		var can: bool = coins[seat] >= it.price
		any = any or can
		what.append([it.title, it.help, it.price, can])
	if not any:
		return false
	what.append(["No, thanks", "Keep my %ss" % data.theme.coin, 0, true])
	_open(T.SHOP, M.SHOP, what, what.size() - 1)
	for index: int in _shown.size():
		if what[index][3]:
			cursor = index
			break
	return true


# ---- Where you end up (host) ------------------------------------------------------------------

func _land(seat: int) -> void:
	var tile: int = tile_of[seat]
	turns.go(T.LAND, land_seconds)
	match data.tiles[tile].kind:
		NODE.GAIN:
			_pay(seat, amount(tile))
		NODE.LOSS:
			_lose(seat, amount(tile), "Ouch! ")
		NODE.ITEM:
			var gift: int = _random_item()
			if give_item(seat, gift):
				tell(seat, Kind.GOOD, data.items[gift].title + "!")
			else:
				_pay(seat, data.gain, "Pockets full: ")
		NODE.DUEL:
			_duel(seat)
		NODE.EVENT:
			_add("events", seat)
			_happen(seat)
		_:
			turns.go(T.LAND, 0.2)


func _duel(seat: int) -> void:
	var rival: int = leader(seat)
	if rival < 0 or BoardMatch.duels.has(Vector2i(rival, seat)) or BoardMatch.duels.has(Vector2i(seat, rival)):
		_pay(seat, data.gain)
		return
	if with_minigames:
		BoardMatch.duels.append(Vector2i(seat, rival))
		tell(seat, Kind.INFO, "Duel with %s!" % Session.seat_name(rival, true))
		tell(rival, Kind.INFO, "Duel with %s!" % Session.seat_name(seat, true))
		return
	var winner: int = [seat, rival].pick_random()
	_pay(winner, _lose(rival if winner == seat else seat, data.duel_stake, "Duel: "), "Duel: ")


func _happen(seat: int) -> void:
	var total: float = 0.0
	for event: EventDefinition in data.events:
		total += event.weight
	var pick: float = randf() * total
	var it: EventDefinition = data.events[0]
	for event: EventDefinition in data.events:
		pick -= event.weight
		if pick <= 0.0:
			it = event
			break
	run_event(seat, it)


func run_event(seat: int, it: EventDefinition) -> void:
	banner = PackedStringArray([it.title, it.line])
	turns.go(T.EVENT, event_seconds)
	match it.effect:
		EVENT.DARK:
			dark = true
			tell(seat, Kind.INFO, "")
		EVENT.HAZARD:
			_bite(leader(), it.power)
		EVENT.SWEEP:
			tell(seat, Kind.SWEEP, "")
			for other: int in here():
				if data.tiles[tile_of[other]].swept and tile_of[other] != data.start:
					tile_of[other] = data.start
					_lose(other, it.power, "Whoosh! ")
		EVENT.SWAP:
			var others: Array[int] = here()
			others.erase(seat)
			if not others.is_empty():
				var other: int = others.pick_random()
				var mine: int = tile_of[seat]
				tile_of[seat] = tile_of[other]
				tile_of[other] = mine
				tell(seat, Kind.MOVE, "Swap!")
				tell(other, Kind.MOVE, "Swap!")
		EVENT.MOVE_GOAL:
			tell(seat, Kind.INFO, "")
			for which: int in goals.size():
				_move_goal(which)
		EVENT.EVERYBODY_GETS:
			for other: int in here():
				_pay(other, it.power)
		EVENT.SALE:
			sale = true
			tell(seat, Kind.INFO, "")
		EVENT.COLLECT:
			var poorest: int = here()[0]
			for other: int in here():
				if coins[other] < coins[poorest]:
					poorest = other
			var sum: int = 0
			for other: int in here():
				if other != poorest:
					sum += _lose(other, it.power)
			_pay(poorest, sum)


# ---- The end (host) ---------------------------------------------------------------------------

func _begin_awards() -> void:
	turns.index = -1
	_awards = [0, 1, 2, 3, 4]
	banner = PackedStringArray(["AWARDS!", "%d %ss each" % [data.award, data.theme.coin]])
	turns.go(T.AWARDS, award_seconds)


func _next_award() -> void:
	while not _awards.is_empty():
		var which: int = _awards.pop_front()
		var tally: Dictionary = count[AWARD_KEYS[which]]
		var most: int = 0
		for seat: int in here():
			most = maxi(most, tally.get(seat, 0) as int)
		if most == 0:
			continue
		var names: PackedStringArray = []
		for seat: int in here():
			if tally.get(seat, 0) == most:
				names.append(Session.seat_name(seat, true))
				_pay(seat, data.award)
		banner = PackedStringArray([AWARD_NAMES[which].to_upper(), " and ".join(names)])
		turns.go(T.AWARDS, award_seconds)
		return
	banner = PackedStringArray(["THE LAST SALE", "%d %ss buy a %s, %d at most" % [data.goal_price, data.theme.coin, data.theme.goal_long, data.last_sale]])
	turns.go(T.SALE, 3.4)
	for seat: int in here():
		var bought: int = mini(coins[seat] / data.goal_price, data.last_sale)
		if bought > 0:
			coins[seat] -= data.goal_price * bought
			parts[seat] += bought
			tell(seat, Kind.PART, "+%s" % BoardGame.many(bought, data.theme.goal))


func _launch() -> void:
	banner = PackedStringArray(["", ""])
	launched = leader()
	for seat: int in here():
		tile_of[seat] = data.start
	turns.go(T.LAUNCH, launch_seconds)


func _hold_winner() -> void:
	var alien: Alien = alien_of(launched)
	if alien != null:
		alien.steered = true
		alien.global_position = launch_spot(launched) + Vector3.UP * lift()


## Everybody in a row on the big rug, the winner in the middle.
func launch_spot(seat: int) -> Vector3:
	var place: int = standing().find(seat)
	return data.tiles[data.start].at + launch_offset() + Vector3(1.5 * float((place + 1) / 2) * (1.0 if place % 2 == 1 else -1.0), 0.0, 0.35 * float(place))


func launch_offset() -> Vector3:
	return Vector3.ZERO


func lift() -> float:
	var flown: float = launch_seconds - 2.8 - turns.left
	return LIFT * ease(clampf(flown / 2.4, 0.0, 1.0), -2.2) + (0.12 * sin(flown * 3.0) if flown > 2.4 else 0.0)


func _physics_process(delta: float) -> void:
	super(delta)
	if phase == Phase.FINISHED and turns.state == T.LAUNCH:
		turns.left -= delta
		if is_authority():
			_hold_winner()


# ---- Everybody in their place (host) ----------------------------------------------------------

func _place_everybody(delta: float) -> void:
	var walker: int = turns.whose() if turns.state in [T.WALK, T.FORK, T.SHOP, T.BUY] else -1
	var on: Dictionary[int, Array] = {}
	for seat: int in here():
		if seat != walker:
			on.get_or_add(tile_of[seat], []).append(seat)
	for seat: int in here():
		var alien: Alien = alien_of(seat)
		if turns.state == T.LAUNCH:
			if seat != launched:
				alien.global_position = launch_spot(seat)
			alien.set_facing(Vector3.BACK)
			continue
		if seat == walker:
			var to: Vector3 = data.tiles[_hop_to].at
			if turns.state == T.WALK:
				alien.global_position = _hop_from.lerp(to, _hop) + Vector3.UP * 0.42 * sin(PI * clampf(_hop, 0.0, 1.0))
				alien.set_facing((to - _hop_from) * Vector3(1.0, 0.0, 1.0))
			else:
				alien.global_position = to
				alien.set_facing(Vector3.BACK)
			continue
		var group: Array = on[tile_of[seat]]
		var goal: Vector3 = spot_on(tile_of[seat], group.find(seat), group.size())
		var gap: float = alien.global_position.distance_to(goal)
		if gap > 6.0 * delta:  # a small step aside, or a flight across the room
			var flat: Vector3 = (goal - alien.global_position) * Vector3(1.0, 0.0, 1.0)
			var next: Vector3 = alien.global_position.move_toward(goal, maxf(4.0, gap * 5.0) * delta)
			if gap > 2.5:
				next.y = maxf(next.y, minf(gap * 0.5, 4.0))
			alien.global_position = next
			alien.set_facing(flat)
		else:
			alien.global_position = goal
			if seat == turns.whose() and turns.state in [T.READY, T.CHOOSE, T.SPIN]:
				alien.set_facing(Vector3.BACK)


# ---- What clients need ------------------------------------------------------------------------

func collect_state() -> Dictionary:
	return {"g": turns.state, "l": snappedf(turns.left, 0.1), "L": turns.length, "o": turns.order, "i": turns.index, "r": round_number, "R": rounds, "t": tile_of, "m": coins,
			"p": parts, "h": items, "n": traps, "b": goals, "d": die_shown, "s": steps, "M": menu, "c": choices, "u": cursor, "G": guesses, "B": banner,
			"k": dark, "S": sale, "e": events, "x": next_game, "z": launched}


func apply_state(state: Dictionary) -> void:
	turns.state = clampi(state.get("g", turns.state) as int, 0, T.size() - 1) as TurnManager.State
	turns.left = state.get("l", turns.left) as float
	turns.length = state.get("L", turns.length) as float
	turns.order.assign(state.get("o", turns.order) as Array)
	turns.index = state.get("i", turns.index) as int
	round_number = state.get("r", round_number) as int
	rounds = state.get("R", rounds) as int
	tile_of.assign(state.get("t", tile_of) as Dictionary)
	coins.assign(state.get("m", coins) as Dictionary)
	parts.assign(state.get("p", parts) as Dictionary)
	items.assign(state.get("h", items) as Dictionary)
	traps.assign(state.get("n", traps) as Dictionary)
	goals = state.get("b", goals) as PackedInt32Array
	die_shown = state.get("d", die_shown) as PackedInt32Array
	steps = state.get("s", steps) as int
	menu = clampi(state.get("M", menu) as int, 0, M.size() - 1) as TurnManager.Menu
	choices = state.get("c", choices) as Array
	cursor = clampi(state.get("u", cursor) as int, 0, maxi(choices.size() - 1, 0))
	guesses.assign(state.get("G", guesses) as Dictionary)
	banner = state.get("B", banner) as PackedStringArray
	dark = state.get("k", dark) as bool
	sale = state.get("S", sale) as bool
	events = state.get("e", events) as Array
	next_game = state.get("x", next_game) as String
	launched = state.get("z", launched) as int
