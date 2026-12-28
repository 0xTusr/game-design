class_name TrekBoard
extends Minigame
## A big board, one after the other (docs/design/11-great-bedroom.md). The rules are here and only run on the host.
## Everything a board is (map, prices, items, events, look) stands in a BoardData resource; a board itself is a small
## script with its furniture (great_bedroom.gd). TurnManager keeps the turns, TrekBrain plays for the CPUs, TrekShow, TrekHud
## and CameraDirector draw what collect_state() says, on every machine.

## What happened, for the show: a sound, a colour, a puff.
enum Kind { GOOD, BAD, INFO, PART, SHIELD, CAT, TRAP, THROW, DICE, MOVE, SWEEP, HIT }
## What everybody should look at now: TrekStage draws it big.
enum Act { NONE, ROUND, EVENT, ITEM, DUEL, TEAMS, SALE, TROPHY, WINNER }

const T := TurnManager.State
const M := TurnManager.Menu
const NODE := TileNodeData.Kind
const ITEM := ItemDefinition.Effect
## Without minigames (tests, measuring) everybody gets this instead.
const POCKET_MONEY: int = 8
const LIFT: float = 3.6
## What we count for the prizes at the end; their names stand in the theme.
const AWARD_KEYS: PackedStringArray = ["wins", "earned", "walked", "lost"]
## And what we count to balance prices (printed at the end of a --demo).
const OTHER_KEYS: PackedStringArray = ["used", "events", "bitten", "shopped", "bought"]

@export var data: BoardData
@export_group("Seconds")
@export var round_seconds: float = 3.0
@export var spin_seconds: float = 1.7
@export var number_seconds: float = 1.3
@export var buy_seconds: float = 2.8
@export var land_seconds: float = 1.8
@export var event_seconds: float = 4.0
## How long the big words of a pillow fight stay up.
@export var battle_words: float = 1.8
## How long everybody sees what the cards of a "?" tile stopped at, and how a battle ended.
@export var draw_shows: float = 1.6
@export var battle_shows: float = 2.6
## Who used what on whom, and who has a duel with whom.
@export var use_seconds: float = 2.0
@export var duel_seconds: float = 3.4
## A breath at the end of every turn, while the camera goes ahead to whoever is next.
@export var done_seconds: float = 1.0
## Which minigame comes, and with whom you play it.
@export var next_seconds: float = 3.4
@export var teams_seconds: float = 5.0
## One trophy: first everybody guesses who it will be, then we see it.
@export var award_seconds: float = 4.4
@export var award_suspense: float = 1.7
@export var sale_seconds: float = 4.2
@export var launch_seconds: float = 8.5
## A turn of a CPU goes this much faster.
@export_range(1.0, 3.0, 0.1) var cpu_pace: float = 1.0
## A turn goes this much faster when everybody who waits presses "Faster!".
@export_range(1.0, 4.0, 0.1) var hurry_pace: float = 2.0
## How long a CPU looks at a menu.
@export_range(0.2, 3.0, 0.1) var cpu_thinks: float = 1.3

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
## Which tile of the file lies where: the floor can turn over (shuffle_tiles). Only what a tile does moves, not its place or its ways.
var tile_is: PackedInt32Array = PackedInt32Array()
var drawn: int = -1  # the event the cards of a "?" tile stopped at, -1 while they turn
## A battle: the two seats, and what each of them rolled (0 = still rolling). Empty = none.
var battle: PackedInt32Array = PackedInt32Array()
var banner: PackedStringArray = ["", ""]  # an event or an award, in big letters
## What is shown big, who it is about, and the number of the event, item or trophy.
var act: Act = Act.NONE
var act_seats: PackedInt32Array = PackedInt32Array()
var act_number: int = -1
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
var _award_given: bool = true
var _battle_stake: int = 0
var _battle_bots: Dictionary[int, float] = {}  # when a CPU stops its die
var _walk_seconds: float = 0.2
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
	return "Take turns: roll, pick a way, use your items. Green gives, red takes.\nShops sell items for %s. %s in the light buy a %s: most %s win." % [data.theme.coins, data.theme.money(data.goal_price), data.theme.goal_long, data.theme.goals]


func controls() -> Array:
	return [["move", "Choose"], ["jump", "Yes, that one"], ["block", "Hold: the whole map"], ["lunge", "Faster! (somebody else's turn)"]]


func _all_controls() -> Array:
	if phase != Phase.PLAYING:
		return super()
	var map: Array = [["block", "Hold: the whole map"]]
	if turns.whose() < 0 or my_alien() == null:
		return map
	if turns.state == T.BATTLE:
		return [["jump", "Stop your die!"]] if battle.size() == 4 and battle.slice(0, 2).has(Net.local_seat()) else map
	if turns.state == T.DRAW:
		return [["jump", "Stop the cards"]] if turns.whose() == Net.local_seat() and drawn < 0 else map
	if turns.whose() != Net.local_seat():
		return [["lunge", "Faster!"]] + map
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
	BoardMatch.places = data.place_pay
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
	for key: String in AWARD_KEYS + OTHER_KEYS:
		count[key] = {}
	tile_is = PackedInt32Array(range(data.tiles.size()))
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
	Teams.clear()
	if round_number <= rounds:
		_begin_round()
	else:
		_begin_awards()


func save_match() -> void:
	BoardMatch.saved = {"round": round_number + 1, "rounds": rounds, "order": turns.order.duplicate(), "tile_of": tile_of.duplicate(), "marbles": coins.duplicate(),
			"parts": parts.duplicate(), "items": items.duplicate(true), "traps": traps.duplicate(), "goals": goals.duplicate(), "tile_is": tile_is.duplicate(), "count": count.duplicate(true)}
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
	tile_is = saved["tile_is"]
	for key: String in saved["count"] as Dictionary:
		count[key] = (saved["count"] as Dictionary)[key]
	for seat: Variant in BoardMatch.wins:
		count["wins"][seat] = BoardMatch.wins[seat]


func rounds_played() -> int:
	return rounds


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(parts[seat] * 1000 + coins[seat])
	if Session.demo:
		print("TREK ", JSON.stringify({"parts": parts, "coins": coins, "count": count, "items": items}))
		print("TIME %.0f" % (float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second))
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
				Session.seat_name(seat), BoardGame.many(parts[seat], data.theme.goal), data.theme.money(coins[seat])]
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


## What a tile does right now.
func kind_of(tile: int) -> TileNodeData.Kind:
	return data.tiles[tile_is[tile] if tile < tile_is.size() else tile].kind


func amount(tile: int) -> int:
	return (data.gain if kind_of(tile) == NODE.GAIN else data.loss) * times_of(tile) * (2 if is_hot() else 1)


func times_of(tile: int) -> int:
	return data.tiles[tile_is[tile] if tile < tile_is.size() else tile].times


## The middle of a tile, where feet go.
func top_of(tile: int) -> Vector3:
	return data.tiles[tile].at + Vector3.UP * (TrekTrack.TOP - 0.01)


## Where somebody stands on a tile: alone in the middle, with others in a ring.
func spot_on(tile: int, place: int, among: int) -> Vector3:
	var middle: Vector3 = top_of(tile)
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


func pay(seat: int, much: int, words: String = "") -> void:
	coins[seat] += much
	_add("earned", seat, much)
	tell(seat, Kind.GOOD, "%s+%d" % [words, much])


## Takes up to `much`; gives back how much it was.
func lose(seat: int, much: int, words: String = "", kind: Kind = Kind.BAD) -> int:
	var lost: int = mini(much, coins[seat])
	coins[seat] -= lost
	_add("lost", seat, lost)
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
		T.DRAW:
			_thought += delta
			if drawn < 0 and (up or Session.is_bot(seat) and _thought > cpu_thinks * 1.4):
				_stop_cards(seat)
			elif up:
				run_event(seat, data.events[drawn])
		T.BATTLE:
			_tick_battle(up)
		T.DUEL:
			if up:
				turns.go(T.DONE, done_seconds)
		T.USED:
			if up:
				_clear_act()  # or it hangs over the whole turn
				_ready_menu()
		T.DONE:
			if up:
				_next_turn()
		T.NEXT:
			if up:
				_leave_for(_next_path)
		T.AWARDS:
			if not _award_given and turns.length - turns.left >= award_suspense:
				_give_award()
			if up:
				_next_award()
		T.SALE:
			if up:
				_begin_trophies()
		T.LAUNCH:
			_hold_winner()
			if up:
				_over = true
	_place_everybody(delta)


func _begin_round() -> void:
	turns.index = -1
	dark = false
	sale = false
	_clear_act()
	_more_goals()
	turns.pace = _speed()
	turns.go(T.ROUND, round_seconds + (1.2 if is_hot() else 0.0))
	banner = PackedStringArray(["ROUND %d" % round_number, "of %d" % rounds])
	act = Act.ROUND
	if round_number >= 2 and crowd >= 3:
		var line: Array[int] = standing()
		if not line.is_empty() and items[line.back()].is_empty():
			var gift: int = _random_item()
			give_item(line.back(), gift)
			tell(line.back(), Kind.GOOD, data.items[gift].title + "!")
	if is_hot():
		banner = PackedStringArray(["LAST ROUND!" if round_number == rounds else "FINAL ROUNDS!", data.theme.fill("Green and red count double. {hazard} is awake!")])
		bite(leader(), data.hazard_bite)


## More players, more lights: there is always something to choose. The last rounds have one more.
func _more_goals() -> void:
	while goals.size() < roundi(by_crowd(data.goals_for.x, data.goals_for.y, data.goals_for.z, data.goals_for.w)) + int(is_hot()):
		goals.append(-1)
		move_goal(goals.size() - 1)


## Everybody's eyes on one thing: big words, who it is about, and which event, item or trophy it is.
func show_act(what: Act, title_text: String, line: String, about: Array[int] = [], number: int = -1) -> void:
	banner = PackedStringArray([title_text, line])
	act = what
	act_seats = PackedInt32Array(about)
	act_number = number


func _clear_act() -> void:
	show_act(Act.NONE, "", "")


func _speed() -> float:
	return Options.BOARD_SPEEDS[Options.board_speed]


func _next_turn() -> void:
	menu = M.NONE
	choices = []
	die_shown = []
	steps = 0
	drawn = -1
	battle = PackedInt32Array()
	_clear_act()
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
		var in_teams: bool = BoardMatch.team_games > 0 and here().size() >= Teams.FEWEST
		_next_path = BoardMatch.pick_game(in_teams)
		Net.prepare_everywhere(_next_path)
		next_game = Lobby.GAME_NAMES[Lobby.GAME_PATHS.find(_next_path)]
		if in_teams:
			BoardMatch.team_games -= 1
			Teams.draw(here())
			var line: Array[int] = []
			for side: int in Teams.count():  # -1 between one team and the next
				if side > 0:
					line.append(-1)
				line.append_array(Array(Teams.members(side)))
			show_act(Act.TEAMS, "TEAM UP!", "%s: the whole winning team gets %s each" % [next_game, data.theme.money(BoardMatch.places[0] * (2 if is_hot() else 1))], line)
			turns.go(T.NEXT, teams_seconds)
			return
		show_act(Act.NONE, "", "")
		turns.go(T.NEXT, next_seconds)
		return
	for seat: int in here():
		pay(seat, POCKET_MONEY)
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
	var what: Array = [["Roll" if _dice_now == 1 else "Roll %d dice" % _dice_now, "1 to %d" % (data.die * _dice_now), 0, true, -1]]
	for item: int in items[seat]:
		var it: ItemDefinition = data.items[item]
		what.append([it.title, data.theme.fill(it.help), 0, not _used_item and not it.is_passive() and _can_use(seat, it), item])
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
	if action == "jump" and phase == Phase.PLAYING and not Session.is_bot(alien.player_index) and turns.length - turns.left > 0.35:
		if turns.state == T.DRAW and drawn < 0 and alien.player_index == turns.whose():
			_stop_cards(alien.player_index)
			return
		if turns.state == T.BATTLE:
			_stop_battle_die(alien.player_index)
			return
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


## Left and right move through the menu.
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
				coins[seat] -= data.price_of(item)
				_add("shopped", seat, data.price_of(item))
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
			what.append([Session.seat_name(other, true), "%s, %s" % [BoardGame.many(parts[other], data.theme.goal), data.theme.money(coins[other])], 0, true, -1])
		_open(T.CHOOSE, M.TARGET, what)
		return
	match it.effect:
		ITEM.PICK_NUMBER:
			var numbers: Array = []
			for number: int in data.die:
				numbers.append([str(number + 1), "", 0, true, -1])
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
	_show_used(seat, item)


func _use_on(seat: int, other: int) -> void:
	var it: ItemDefinition = data.items[_using]
	_spend(seat, _using)
	tell(seat, Kind.THROW, "%s!" % it.title)
	if not _shielded(other):
		match it.effect:
			ITEM.SWAP:
				trade_places(seat, other)
			ITEM.KNOCK_BACK:
				tile_of[other] = _back_from(tile_of[other], it.power)
				lose(other, it.spill, "Oof! ")
			ITEM.STEAL_ITEM:
				if items[other].is_empty() or items[seat].size() >= data.pockets:
					coins[seat] += lose(other, it.power, "Hey! ")
				else:
					var loot: int = _take_item(other, randi() % items[other].size())
					give_item(seat, loot)
					tell(other, Kind.BAD, "My %s!" % data.items[loot].title.to_lower())
					tell(seat, Kind.GOOD, data.items[loot].title + "!")
			ITEM.TAKE_COINS:
				var pulled: int = lose(other, it.power, "Magnet! ")
				pay(seat, pulled)
			ITEM.HAZARD:
				bite(other, it.power, false)
	_show_used(seat, _using, other)


## Everybody sees who used what, and on whom. Then the menu comes back.
func _show_used(seat: int, item: int, on: int = -1) -> void:
	var about: Array[int] = [seat]
	if on >= 0:
		about.append(on)
	menu = M.NONE
	choices = []
	show_act(Act.ITEM, data.items[item].title, "", about, item)
	turns.go(T.USED, use_seconds)


## Back along the way you came, always the first way that leads here.
func _back_from(tile: int, much: int) -> int:
	for step: int in much:
		tile = data.before(tile)[0]
	return tile


## To a tile this many steps before the nearest goal.
func _fly_to_goal(seat: int, before_it: int) -> void:
	tile_of[seat] = _back_from(goals[randi() % goals.size()], before_it)
	tell(seat, Kind.MOVE, "Wheee!")


func bite(seat: int, much: int, can_block: bool = true) -> void:
	if seat < 0 or can_block and _shielded(seat):
		return
	_add("bitten", seat)
	lose(seat, much, "%s! " % data.theme.hazard, Kind.CAT)


# ---- The dice and the way (host) --------------------------------------------------------------

func _spin() -> void:
	menu = M.NONE
	choices = []
	die_shown = []
	turns.go(T.SPIN, spin_seconds + number_seconds)


func _stop_dice(seat: int) -> void:
	steps = 0
	for die: int in _dice_now:
		var number: int = _picked if _picked > 0 else randi_range(1, data.die)
		die_shown.append(number)
		steps += number
	tell(seat, Kind.DICE, str(steps))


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
		what.append([data.tiles[way].way_name, "%s to the light" % BoardGame.many(1 + _nearest_goal(way), "step") if not dark else "Somewhere in the dark", toll, open.has(way), -1])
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
		_add("lost", seat, toll)
		tell(seat, Kind.INFO, "-%d" % toll)
		var last: int = standing().back()
		if last != seat:
			pay(last, toll, "Toll: ")
	_hop_from = alien_of(seat).global_position
	_hop = 0.0
	_hop_to = tile
	_walk_seconds = data.walk_seconds(_hop_from, data.tiles[tile].at)
	turns.go(T.WALK, 99.0)


func _tick_walk(seat: int, delta: float) -> void:
	_hop += delta * turns.pace / _walk_seconds
	if _hop < 1.0:
		return
	tile_of[seat] = _hop_to
	_add("walked", seat)
	steps -= 1
	_shopped = false
	if steps > 0:
		_pass_by(seat)
	if traps.has(_hop_to) and traps[_hop_to] != seat:
		traps.erase(_hop_to)
		if not _shielded(seat):
			steps = 0
			lose(seat, _trap_spill(), "Whoops! ")
	if goals.has(_hop_to) and coins[seat] >= price_for(seat):
		_buy(seat, _hop_to)
		return
	if kind_of(_hop_to) == NODE.SHOP and not _shopped and _open_shop(seat):
		return
	_walk_on()


## Whoever stands on a tile somebody walks over loses a marble to them.
func _pass_by(seat: int) -> void:
	if tile_of[seat] == data.start or data.pass_by <= 0:
		return
	for other: int in here():
		if other != seat and tile_of[other] == tile_of[seat] and coins[other] > 0:
			pay(seat, lose(other, data.pass_by, "Hey! "))


func _trap_spill() -> int:
	for item: ItemDefinition in data.items:
		if item.effect == ITEM.TRAP:
			return item.spill
	return 0


func _buy(seat: int, tile: int) -> void:
	var cost: int = price_for(seat)
	coins[seat] -= cost
	_add("bought", seat, cost)
	var coupon: int = _find_item(seat, ITEM.HALF_PRICE)
	if coupon >= 0:
		_take_item(seat, coupon)
	parts[seat] += 1
	tell(seat, Kind.PART, "%s!" % data.theme.goal_long.to_upper())
	move_goal(goals.find(tile), seat)
	turns.go(T.BUY, buy_seconds)


## Not where it was, not close to whoever just bought, and not where the other one is.
func move_goal(which: int, seat: int = -1) -> void:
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
	var shop: ShopDefinition = data.shop_on(tile_of[seat])
	var not_here: PackedInt32Array = []
	if shop != null and not shop.stock.is_empty():
		for item: int in data.items.size():
			if not shop.stock.has(item):
				not_here.append(item)
	_shown = []
	for index: int in mini(data.shelf, data.items.size() - not_here.size()):
		_shown.append(_random_item(_shown + not_here))
	var shelf: Array = Array(_shown)
	shelf.sort_custom(func(a: int, b: int) -> bool: return data.items[a].price < data.items[b].price)
	_shown = PackedInt32Array(shelf)
	var what: Array = []
	var any: bool = false
	for item: int in _shown:
		var it: ItemDefinition = data.items[item]
		var can: bool = coins[seat] >= data.price_of(item)
		any = any or can
		what.append([it.title, data.theme.fill(it.help), data.price_of(item), can, item])
	if not any:
		return false
	what.append(["No, thanks", "Keep my %s" % data.theme.coins, 0, true, -1])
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
	match kind_of(tile):
		NODE.GAIN:
			pay(seat, amount(tile))
		NODE.LOSS:
			lose(seat, amount(tile), "Ouch! ")
		NODE.ITEM:
			find_item(seat, data.gain)
		NODE.DUEL:
			_duel(seat)
		NODE.EVENT:
			_add("events", seat)
			_draw_cards()
		_:
			turns.go(T.LAND, 0.2)


func _duel(seat: int) -> void:
	var rival: int = leader(seat)
	if rival < 0 or BoardMatch.duels.has(Vector2i(rival, seat)) or BoardMatch.duels.has(Vector2i(seat, rival)):
		pay(seat, data.gain)
		return
	show_act(Act.DUEL, "DUEL!", "%s, settled in the next minigame" % data.theme.money(data.duel_stake), [seat, rival] as Array[int])
	turns.go(T.DUEL, duel_seconds)
	if with_minigames:
		BoardMatch.duels.append(Vector2i(seat, rival))
		return
	var winner: int = [seat, rival].pick_random()
	pay(winner, lose(rival if winner == seat else seat, data.duel_stake, "Duel: "), "Duel: ")


## An item for whoever has room for it, otherwise this much money.
func find_item(seat: int, instead: int) -> void:
	var gift: int = _random_item()
	if give_item(seat, gift):
		tell(seat, Kind.GOOD, data.items[gift].title + "!")
	else:
		pay(seat, instead, "Pockets full: ")


func trade_places(seat: int, other: int) -> void:
	var mine: int = tile_of[seat]
	tile_of[seat] = tile_of[other]
	tile_of[other] = mine
	tell(seat, Kind.MOVE, "Swap!")
	tell(other, Kind.MOVE, "Swap!")


## This many tiles change what they do with each other. Shops and gates stay, and so does the start.
func shuffle_tiles(many: int) -> void:
	var loose: Array[int] = []
	for tile: int in data.tiles.size():
		if kind_of(tile) != NODE.SHOP and data.tiles[tile].toll == 0 and tile != data.start:
			loose.append(tile)
	loose.shuffle()
	var chosen: Array[int] = []
	var kinds: Dictionary[int, int] = {}
	for tile: int in loose:  # not four green ones: nobody would see a difference
		var same: int = kinds.get(kind_of(tile), 0) as int
		if chosen.size() < many and same < maxi(many / 3, 1):
			kinds[kind_of(tile)] = same + 1
			chosen.append(tile)
	chosen.sort_custom(func(a: int, b: int) -> bool: return kind_of(a) < kind_of(b))
	var now: PackedInt32Array = tile_is.duplicate()
	var step: int = maxi(chosen.size() / 3, 1)
	for index: int in chosen.size():
		now[chosen[index]] = tile_is[chosen[(index + step) % chosen.size()]]
	tile_is = now


## The cards of a "?" tile start to turn; whoever stands on it stops them.
func _draw_cards() -> void:
	drawn = -1
	turns.go(T.DRAW, data.draw_seconds, true)


func _stop_cards(seat: int) -> void:
	drawn = pick_event(seat)
	turns.go(T.DRAW, draw_shows)


## One of the events that can happen now, the heavy ones more often.
func pick_event(seat: int) -> int:
	var total: float = 0.0
	var able: Array[int] = []
	for index: int in data.events.size():
		if data.events[index].able(self, seat):
			able.append(index)
			total += data.events[index].weight
	var pick: float = randf() * total
	for index: int in able:
		pick -= data.events[index].weight
		if pick <= 0.0:
			return index
	return able.back() if not able.is_empty() else 0


func words_of(event: EventDefinition) -> PackedStringArray:
	var line: String = data.theme.fill(event.line.replace("{power}", str(event.power)))
	return PackedStringArray([data.theme.fill(event.title), line.substr(0, 1).to_upper() + line.substr(1)])


func run_event(seat: int, it: EventDefinition) -> void:
	var words: PackedStringArray = words_of(it)
	show_act(Act.EVENT, words[0], words[1], [seat] as Array[int], data.events.find(it))
	turns.go(T.EVENT, it.seconds if it.seconds > 0.0 else event_seconds)
	it.run(self, seat)


# ---- A battle (host) --------------------------------------------------------------------------

func begin_battle(seat: int, other: int, stake: int) -> void:
	battle = PackedInt32Array([seat, other, 0, 0])
	_battle_stake = stake
	_battle_bots = {seat: randf_range(0.7, 1.9), other: randf_range(0.9, 2.2)}
	tell(other, Kind.THROW, "")
	turns.go(T.BATTLE, data.battle_seconds, true)


func _tick_battle(up: bool) -> void:
	if battle.size() != 4 or not here().has(battle[0]) or not here().has(battle[1]):
		battle = PackedInt32Array()
		turns.go(T.DONE, done_seconds)
		return
	if act != Act.NONE and (turns.length - turns.left > battle_words or battle[2] > 0 or battle[3] > 0):
		_clear_act()  # read: now it is about the two of them
	if battle[2] > 0 and battle[3] > 0:
		if up:
			battle = PackedInt32Array()
			turns.go(T.DONE, done_seconds)
		return
	for place: int in 2:
		var seat: int = battle[place]
		if battle[place + 2] == 0 and (up or Session.is_bot(seat) and turns.length - turns.left > _battle_bots.get(seat, 1.0)):
			_stop_battle_die(seat)


func _stop_battle_die(seat: int) -> void:
	var place: int = battle.slice(0, 2).find(seat)
	if place < 0 or battle[place + 2] > 0:
		return
	battle[place + 2] = randi_range(1, data.die)
	if battle[3 - place] == battle[place + 2]:  # no draws: somebody has to win
		battle[place + 2] += 1 if battle[place + 2] == 1 or battle[place + 2] < data.die and randf() < 0.5 else -1
	tell(seat, Kind.HIT, "")
	if battle[2] == 0 or battle[3] == 0:
		return
	var winner: int = battle[0] if battle[2] > battle[3] else battle[1]
	var loser: int = battle[1] if winner == battle[0] else battle[0]
	turns.go(T.BATTLE, battle_shows)
	pay(winner, lose(loser, _battle_stake, "Oof! "))


## The two of them stand on the tile, nose to nose.
func _face_rival(alien: Alien, delta: float) -> void:
	var side: float = -1.0 if alien.player_index == battle[0] else 1.0
	var goal: Vector3 = top_of(tile_of[battle[0]]) + Vector3(0.95 * side, 0.0, 0.0)
	var gap: float = alien.global_position.distance_to(goal)
	var next: Vector3 = alien.global_position.move_toward(goal, maxf(3.0, gap * 7.0) * delta)
	if gap > 2.5:
		next.y = maxf(next.y, minf(gap * 0.5, 4.0))
	alien.global_position = next
	alien.set_facing(Vector3(-side, 0.0, 0.45))


# ---- The end (host) ---------------------------------------------------------------------------

## The last sale first, then the trophies: each counts as a part, so nobody knows who has won before the last one is out.
func _begin_awards() -> void:
	turns.index = -1
	turns.pace = _speed()
	show_act(Act.SALE, "THE LAST SALE", "%s buy a %s, %d at most" % [data.theme.money(data.goal_price), data.theme.goal_long, data.last_sale])
	turns.go(T.SALE, sale_seconds)
	for seat: int in here():
		var bought: int = mini(coins[seat] / data.goal_price, data.last_sale)
		if bought > 0:
			coins[seat] -= data.goal_price * bought
			parts[seat] += bought
			tell(seat, Kind.PART, "+%s" % BoardGame.many(bought, data.theme.goal))


func _begin_trophies() -> void:
	_awards.assign(range(AWARD_KEYS.size()))
	_award_given = true
	show_act(Act.TROPHY, "TROPHIES!", "Each one counts as %s" % BoardGame.many(data.trophy_parts, data.theme.goal_long))
	turns.go(T.AWARDS, sale_seconds)


## Who has the most of this? With a tie, all of them.
func best_at(which: int) -> Array[int]:
	var tally: Dictionary = count[AWARD_KEYS[which]]
	var most: int = 0
	for seat: int in here():
		most = maxi(most, tally.get(seat, 0) as int)
	return here().filter(func(seat: int) -> bool: return most > 0 and tally.get(seat, 0) == most)


func _next_award() -> void:
	while not _awards.is_empty():
		var which: int = _awards.pop_front()
		if best_at(which).is_empty():
			continue
		_award_given = false
		show_act(Act.TROPHY, data.theme.fill(data.theme.awards[which]).to_upper(), "And the trophy goes to...", [] as Array[int], which)
		turns.go(T.AWARDS, award_seconds)
		return
	_launch()


func _give_award() -> void:
	_award_given = true
	var best: Array[int] = best_at(act_number)
	if best.is_empty():  # left in this very second
		return
	show_act(Act.TROPHY, banner[0], data.theme.fill(data.theme.award_lines[act_number]).format({"much": count[AWARD_KEYS[act_number]][best[0]]}), best, act_number)
	for seat: int in best:
		parts[seat] += data.trophy_parts
		tell(seat, Kind.PART, "+%s" % BoardGame.many(data.trophy_parts, data.theme.goal))


func _launch() -> void:
	launched = leader()
	show_act(Act.WINNER, Session.seat_name(launched, true).to_upper() if launched >= 0 else "", "%s, %s" % [BoardGame.many(parts[launched], data.theme.goal), data.theme.money(coins[launched])] if launched >= 0 else "", [launched] as Array[int])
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
		if turns.state == T.BATTLE and battle.size() == 4 and battle.slice(0, 2).has(seat):
			_face_rival(alien, delta)
			continue
		if turns.state == T.LAUNCH:
			if seat != launched:
				alien.global_position = launch_spot(seat)
			alien.set_facing(Vector3.BACK)
			continue
		if seat == walker:
			var to: Vector3 = top_of(_hop_to)
			if turns.state == T.WALK:
				var climb: float = absf(to.y - _hop_from.y)  # onto a book he has to jump; down the slide he does not
				var high: float = data.hop + (0.45 if climb > 0.2 and climb < 1.2 else 0.0)
				alien.global_position = _hop_from.lerp(to, clampf(_hop, 0.0, 1.0)) + Vector3.UP * high * sin(PI * clampf(_hop, 0.0, 1.0))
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
			"p": parts, "h": items, "n": traps, "b": goals, "d": die_shown, "s": steps, "M": menu, "c": choices, "u": cursor, "B": banner, "a": [act, act_number, act_seats],
			"k": dark, "S": sale, "e": events, "x": next_game, "z": launched, "w": tile_is, "D": drawn, "f": battle}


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
	banner = state.get("B", banner) as PackedStringArray
	var show: Array = state.get("a", [act, act_number, act_seats]) as Array
	act = clampi(show[0] as int, 0, Act.size() - 1) as Act
	act_number = show[1] as int
	act_seats = show[2] as PackedInt32Array
	dark = state.get("k", dark) as bool
	sale = state.get("S", sale) as bool
	events = state.get("e", events) as Array
	next_game = state.get("x", next_game) as String
	launched = state.get("z", launched) as int
	var floor_now: PackedInt32Array = state.get("w", tile_is) as PackedInt32Array
	if floor_now.size() == data.tiles.size():
		tile_is = floor_now
	drawn = clampi(state.get("D", drawn) as int, -1, data.events.size() - 1)
	var fight: PackedInt32Array = state.get("f", battle) as PackedInt32Array
	battle = fight if fight.size() == 4 and here().has(fight[0]) and here().has(fight[1]) else PackedInt32Array()
