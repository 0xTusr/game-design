extends Node
## Tests the big board where people take turns (scripts/trek). Runs by itself, no window:
##   godot --headless --path game --fixed-fps 60 res://tests/trek_test.tscn      must print ALL PASSED

const T := TurnManager.State
const M := TurnManager.Menu
const ITEM := ItemDefinition.Effect

var _failures: int = 0


func _ready() -> void:
	Options.use_file = false
	Options.guide = false
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	print("PASS  " if condition else "FAIL  ", label)
	_failures += int(not condition)


func _frames(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


func _open(players: int, fresh: bool = true) -> TrekBoard:
	if fresh:
		BoardMatch.stop()
	Session.player_count = players
	Session.bot_count = 0
	Session.reset_points()
	var game := (load("res://scenes/board/great_bedroom.tscn") as PackedScene).instantiate() as TrekBoard
	game.auto_leave = false
	game.with_minigames = false
	get_tree().root.add_child(game)
	await _frames(5)
	game.skip_intro()
	await _frames(5)
	return game


func _close(game: TrekBoard) -> void:
	game.queue_free()
	await _frames(3)


## Straight to the turn of seat 0, with this in the pockets.
func _turn_of_first(game: TrekBoard, coins: int, items: PackedInt32Array = []) -> void:
	game.turns.order = game.here()
	game.turns.index = -1
	game.coins[0] = coins
	game.items[0] = items
	game._next_turn()
	await _frames(15)


## Until the feet touch the next tile, and a little longer.
func _arrive(game: TrekBoard) -> void:
	while game.turns.state == T.WALK and game._hop < 0.99:
		await _frames(1)
	await _frames(3)


func _item(game: TrekBoard, effect: ItemDefinition.Effect) -> int:
	for index: int in game.data.items.size():
		if game.data.items[index].effect == effect:
			return index
	return -1


func _tile(game: TrekBoard, kind: TileNodeData.Kind, times: int = 1) -> int:
	for index: int in game.data.tiles.size():
		if game.data.tiles[index].kind == kind and game.data.tiles[index].times == times:
			return index
	return -1


func _run() -> void:
	await _test_map()
	await _test_turn()
	await _test_way()
	await _test_items()
	await _test_tiles_and_events()
	await _test_waiting()
	await _test_memory()
	await _test_teams()
	await _test_end()
	await _test_friend()
	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)


func _test_map() -> void:
	var data := load("res://boards/great_bedroom.tres") as BoardData
	_check(data.problems().is_empty(), "map: every way leads on, every goal can be reached (%s)" % ", ".join(data.problems()))
	var close: float = 99.0
	var forks: int = 0
	for index: int in data.tiles.size():
		forks += int(data.tiles[index].next.size() > 1)
		for other: int in index:
			close = minf(close, data.tiles[index].at.distance_to(data.tiles[other].at))
	_check(forks >= 3 and close > 1.75, "map: %d forks, no two tiles on top of each other (%.2f m)" % [forks, close])
	_check(data.items.size() >= 10 and data.events.size() >= 10 and data.shops.size() == 4, "map: %d items and %d events" % [data.items.size(), data.events.size()])
	for players: int in [2, 5, 8] as Array[int]:
		var game: TrekBoard = await _open(players)
		_check(game.here().size() == players and not game.goals.has(-1) and game.goals.size() == roundi(game.by_crowd(1.0, 2.0, 2.0, 4.0)), "map: %d players, %d lights" % [players, game.goals.size()])
		await _close(game)


func _test_turn() -> void:
	var game: TrekBoard = await _open(3)
	await _turn_of_first(game, 10)
	_check(game.turns.state == T.READY and game.turns.whose() == 0, "turn: it begins with the menu")
	game.alien_of(1).queue_action("jump")
	await _frames(3)
	_check(game.turns.state == T.READY, "turn: nobody else can roll for you")
	game.alien_of(0).queue_action("jump")
	await _frames(4)
	_check(game.turns.state == T.SPIN and game.steps == 0, "turn: jump rolls")
	while game.die_shown.is_empty():
		await _frames(1)
	_check(game.steps >= 1 and game.steps <= 10, "turn: 1 to 10 steps (%d)" % game.steps)
	await _turn_of_first(game, 10)
	game.turns.left = 0.01
	await _frames(3)
	_check(game.turns.state == T.SPIN, "turn: whoever sleeps rolls all the same")
	await _close(game)


func _test_way() -> void:
	var game: TrekBoard = await _open(2)
	var fork: int = 0
	while game.data.tiles[fork].next.size() < 2:
		fork += 1
	var gate: int = -1
	for next: int in game.data.tiles[fork].next:
		if game.data.tiles[next].toll > 0:
			gate = next
	game.goals = PackedInt32Array([game.data.goal_spots()[game.data.goal_spots().size() - 1]])
	await _turn_of_first(game, 10)
	game.tile_of[0] = fork
	game.steps = 1
	game._walk_on()
	_check(game.turns.state == T.FORK and game.choices.size() == 2, "way: at a fork you choose")
	game.coins[1] = 0
	game.choose(game.data.tiles[fork].next.find(gate))
	_check(game._hop_to == gate and game.coins[0] == 10 - game.data.tiles[gate].toll and game.coins[1] == game.data.tiles[gate].toll, "way: the gate costs, and the last one gets it")
	await _turn_of_first(game, 0)
	game.tile_of[0] = fork
	game.steps = 1
	game._walk_on()
	_check(game.turns.state == T.WALK and game._hop_to != gate, "way: without money there is only one way")
	# A part in passing, and the light moves.
	var goal: int = game.goals[0]
	await _turn_of_first(game, 25)
	game.tile_of[0] = game.data.before(goal)[0]
	game.steps = 3
	game._step_to(0, goal)
	await _arrive(game)
	_check(game.parts[0] == 1 and game.coins[0] == 5 and game.turns.state == T.BUY and game.steps == 2, "way: a rocket part in passing, and you walk on")
	_check(game.goals[0] != goal and not game.goals.has(-1), "way: the light goes somewhere else")
	# A shop, also in passing.
	var shop: int = _tile(game, TileNodeData.Kind.SHOP)
	await _turn_of_first(game, 40)
	game.goals = PackedInt32Array([goal if goal != shop else game.data.goal_spots()[0]])
	game.tile_of[0] = game.data.before(shop)[0]
	game.steps = 2
	game._step_to(0, shop)
	await _arrive(game)
	_check(game.turns.state == T.SHOP and game.choices.size() == game.data.shelf + 1, "way: a shop shows four things and a way out")
	var sorted: bool = true
	for index: int in game.data.shelf - 1:
		sorted = sorted and game.choices[index][2] <= game.choices[index + 1][2]
	_check(sorted, "way: the cheapest thing lies first")
	var price: int = game.choices[0][2]
	game.choose(0)
	_check(game.items[0].size() == 1 and game.coins[0] == 40 - price, "way: buying costs what it says")
	await _close(game)


func _test_items() -> void:
	var game: TrekBoard = await _open(3)
	for item: int in game.data.items.size():
		var it: ItemDefinition = game.data.items[item]
		game.goals = game.goals.duplicate()
		for seat: int in 3:
			game.coins[seat] = 15
			game.items[seat] = PackedInt32Array()
		game.items[1] = PackedInt32Array([_item(game, ITEM.TRAP)])
		game.traps.clear()
		await _turn_of_first(game, 15, PackedInt32Array([item]))
		game.tile_of = {0: 15, 1: 17, 2: 17}
		game._ready_menu()
		if it.is_passive():
			_check(not game.choices[1][3], "item: %s works by itself" % it.title)
			continue
		game.choose(1)
		if it.needs_target():
			var fine: bool = game.turns.state == T.CHOOSE and game.choices.size() == 2
			game.choose(game._targets.find(1))
			match it.effect:
				ITEM.SWAP:
					fine = fine and game.tile_of[0] == 17 and game.tile_of[1] == 15
				ITEM.KNOCK_BACK:
					fine = fine and game.tile_of[1] == game._back_from(17, it.power) and game.coins[1] == 15 - it.spill
				ITEM.STEAL_ITEM:
					fine = fine and game.items[1].is_empty() and game.items[0].size() == 1
				ITEM.TAKE_COINS:
					fine = fine and game.coins[1] == 15 - it.power and game.coins[0] == 15 + it.power
				ITEM.HAZARD:
					fine = fine and game.coins[1] == 15 - it.power
			fine = fine and game.turns.state == T.USED and game.act == TrekBoard.Act.ITEM and game.act_seats == PackedInt32Array([0, 1]) and game.act_number == item
			while game.turns.state == T.USED:
				await _frames(1)
			_check(fine and game.turns.state == T.READY and game._used_item, "item: %s does what it says, and everybody sees it" % it.title)
			continue
		match it.effect:
			ITEM.MORE_DICE:
				_check(game.turns.state == T.SPIN and game._dice_now == it.power, "item: %s" % it.title)
			ITEM.PICK_NUMBER:
				game.choose(6)
				while game.die_shown.is_empty():
					await _frames(1)
				_check(game.steps == 7, "item: the loaded die shows what you want")
			ITEM.TRAP:
				_check(game.traps == {15: 0}, "item: the peel lies on your tile")
				game.tile_of[1] = game.data.before(15)[0]
				game.turns.index = 1
				game.steps = 5
				game._step_to(1, 15)
				while game.turns.state == T.WALK:
					await _frames(1)
				_check(game.steps == 0 and (game.tile_of[1] == 15 or game.turns.state == T.EVENT) and game.traps.is_empty(), "item: whoever comes by stops there and pays (steps %d, tile %d, traps %s, %s, goals %s)" % [game.steps, game.tile_of[1], game.traps, T.keys()[game.turns.state], game.goals])
			ITEM.TO_GOAL:
				_check(game._nearest_goal(game.tile_of[0]) <= it.power, "item: the paper plane lands close to the light")
	# The answer to all of them.
	await _turn_of_first(game, 15, PackedInt32Array([_item(game, ITEM.TAKE_COINS)]))
	game.items[1] = PackedInt32Array([_item(game, ITEM.SHIELD)])
	game.coins[1] = 15
	game.choose(1)
	game.choose(game._targets.find(1))
	_check(game.coins[1] == 15 and game.items[1].is_empty(), "item: an umbrella stops one attack, then it is gone")
	game.coins[0] = 12
	game.items[0] = PackedInt32Array([_item(game, ITEM.HALF_PRICE)])
	_check(game.price_for(0) == game.price() / 2, "item: a coupon halves the price")
	await _close(game)


func _test_tiles_and_events() -> void:
	var game: TrekBoard = await _open(4)
	game.round_number = 1
	game.rounds = 6
	await _turn_of_first(game, 10)
	game.tile_of[0] = _tile(game, TileNodeData.Kind.GAIN)
	game._land(0)
	var green: int = game.coins[0]
	game.tile_of[0] = _tile(game, TileNodeData.Kind.LOSS)
	game._land(0)
	_check(green == 13 and game.coins[0] == 10, "tile: green gives three, red takes three")
	game.tile_of[0] = _tile(game, TileNodeData.Kind.GAIN, 2)
	game.round_number = 6
	game._land(0)
	_check(game.coins[0] == 10 + 3 * 2 * 2, "tile: past the monsters, in the last round, four times as much")
	game.round_number = 1
	game.tile_of[0] = _tile(game, TileNodeData.Kind.ITEM)
	game._land(0)
	_check(game.items[0].size() == 1, "tile: purple gives an item")
	game.with_minigames = true
	game.parts[2] = 3
	game.tile_of[0] = _tile(game, TileNodeData.Kind.DUEL)
	game._land(0)
	_check(BoardMatch.duels.has(Vector2i(0, 2)) and game.turns.state == T.DUEL and game.act == TrekBoard.Act.DUEL and game.act_seats == PackedInt32Array([0, 2]), "tile: blue is a duel with whoever is winning, announced")
	game.with_minigames = false
	for event: EventDefinition in game.data.events:
		for seat: int in 4:
			game.coins[seat] = 10 + seat
			game.items[seat] = PackedInt32Array()
		game.tile_of = {0: 14, 1: 2, 2: 40, 3: 12}
		var goals: PackedInt32Array = game.goals.duplicate()
		game.run_event(0, event)
		var fine: bool = game.banner[0] == game.words_of(event)[0] and not game.banner[1].contains("{")
		if event is EventBattle:
			await _test_battle(game, fine, event.power)
			continue
		fine = fine and game.turns.state == T.EVENT
		if event is EventDark:
			fine = fine and game.dark
		elif event is EventHazard:
			fine = fine and game.coins[2] == 12 - event.power
		elif event is EventSweep:
			fine = fine and game.tile_of[1] == game.data.start and game.tile_of[2] == 40
		elif event is EventTradePlaces:
			fine = fine and game.tile_of[0] != 14
		elif event is EventMoveGoals:
			fine = fine and goals != game.goals
		elif event is EventEverybody:
			fine = fine and game.coins[3] == 13 + event.power
		elif event is EventSale:
			fine = fine and game.price() == game.data.goal_price / 2
		elif event is EventCollect:
			fine = fine and game.coins[0] == 10 + 3 * event.power and game.coins[1] == 11 - event.power
		elif event is EventMoney:
			fine = fine and game.coins[0] == 10 + (-event.power if (event as EventMoney).lose else event.power)
		elif event is EventGift:
			fine = fine and game.items[0].size() == 1
		elif event is EventTeams:
			fine = fine and BoardMatch.team_games == event.power and not event.able(game, 0)
			BoardMatch.team_games = 0
		elif event is EventTileSwap:
			fine = fine and _floor_is_whole(game, event.power)
		else:
			fine = false  # a new event needs a line here
		_check(fine, "event: %s" % event.title)
	# The cards of a "?" tile.
	await _turn_of_first(game, 10)
	game.tile_of[0] = range(game.data.tiles.size()).filter(func(tile: int) -> bool: return game.kind_of(tile) == TileNodeData.Kind.EVENT)[0]
	game._land(0)
	_check(game.turns.state == T.DRAW and game.drawn < 0, "cards: a yellow tile starts them turning")
	await _frames(30)
	game._on_pressed(game.alien_of(1), "jump")
	_check(game.drawn < 0, "cards: nobody else can stop them")
	game._on_pressed(game.alien_of(0), "jump")
	_check(game.drawn >= 0 and game.data.events[game.drawn].able(game, 0), "cards: you can")
	while game.turns.state == T.DRAW:
		await _frames(1)
	_check(game.turns.state in [T.EVENT, T.BATTLE], "cards: and then it happens")
	await _close(game)


## After the floor turned over: some tiles do something else, and it is still the same floor.
func _floor_is_whole(game: TrekBoard, power: int) -> bool:
	var sorted: Array = Array(game.tile_is)
	sorted.sort()
	var changed: int = 0
	for tile: int in game.data.tiles.size():
		var other: bool = game.tile_is[tile] != tile
		changed += int(other)
		if other and (game.data.tiles[tile].kind == TileNodeData.Kind.SHOP or game.data.tiles[tile].toll > 0 or tile == game.data.start):
			return false
	return sorted == range(game.data.tiles.size()) and changed >= power - 2 and changed <= power


func _test_battle(game: TrekBoard, fine: bool, stake: int) -> void:
	fine = fine and game.turns.state == T.BATTLE and game.battle.size() == 4 and game.battle[0] == 0
	_check(fine, "battle: two of them, on one tile")
	if not fine:
		return
	var rival: int = game.battle[1]
	var before: Array[int] = [game.coins[0], game.coins[rival]]
	await _frames(30)
	game._on_pressed(game.alien_of(0), "jump")
	_check(game.battle[2] > 0 and game.battle[3] == 0, "battle: everybody stops their own die")
	game._on_pressed(game.alien_of(rival), "jump")
	var won: bool = game.battle[2] > game.battle[3]
	_check(game.battle[3] > 0 and game.battle[2] != game.battle[3] and game.coins[0] - before[0] == (stake if won else -stake) and game.coins[rival] - before[1] == (-stake if won else stake),
			"battle: the higher number takes %d (%s)" % [stake, game.battle])
	while game.turns.state == T.BATTLE:
		await _frames(1)
	_check(game.battle.is_empty(), "battle: and it is over")


## What you can do while somebody else has their turn, and what happens when they walk past you.
func _test_waiting() -> void:
	var game: TrekBoard = await _open(3)
	await _turn_of_first(game, 10)
	var pace: float = game.turns.pace
	game._on_pressed(game.alien_of(0), "lunge")
	game._on_pressed(game.alien_of(1), "lunge")
	game._on_pressed(game.alien_of(1), "lunge")
	_check(game.turns.pace == pace, "waiting: one of two in a hurry changes nothing")
	game._on_pressed(game.alien_of(2), "lunge")
	_check(is_equal_approx(game.turns.pace, pace * game.hurry_pace), "waiting: both, and the turn goes faster")
	game._next_turn()
	_check(is_equal_approx(game.turns.pace, pace), "waiting: the next turn is a normal one again")
	await _turn_of_first(game, 10)
	game.coins[1] = 10
	game.tile_of[1] = 2
	game.tile_of[2] = 5
	game.steps = 3
	game.tile_of[0] = 1
	game._step_to(0, 2)
	while game.tile_of[0] != 3:
		await _frames(1)
	_check(game.coins[1] == 10 - game.data.pass_by and game.coins[0] == 10 + game.data.pass_by, "waiting: whoever walks past takes a marble (%s)" % game.coins)
	await _close(game)


## Off to a minigame and back.
func _test_memory() -> void:
	var game: TrekBoard = await _open(3)
	game.turns.order = [2, 0, 1] as Array[int]
	game.tile_of[0] = 20
	game.coins = {0: 11, 1: 30, 2: 0}
	game.parts = {0: 1, 1: 2, 2: 0}
	game.items[2] = PackedInt32Array([4, 11])
	game.traps[3] = 1
	var goals: PackedInt32Array = game.goals.duplicate()
	game.shuffle_tiles(8)
	var tiles: PackedInt32Array = game.tile_is.duplicate()
	BoardMatch.duels.append(Vector2i(0, 1))
	game.count["earned"] = {0: 5}
	game.save_match()
	await _close(game)
	BoardMatch.settle([[0, 9.0, 1, 3], [2, 5.0, 2, 2], [1, 1.0, 3, 1]])
	game = await _open(3, false)
	_check(game.round_number == 2 and game.tile_of[0] == 20 and game.parts == {0: 1, 1: 2, 2: 0} and game.traps == {3: 1} and game.goals == goals
			and game.turns.order == ([2, 0, 1] as Array[int]), "match: everything is where it was, one round later")
	_check(game.coins == {0: 11 + 5 + 8, 1: 30 + 1 - 8, 2: 2}, "match: 5 marbles for the first, 2 for the second, 1 for the rest, and the duel (%s)" % game.coins)
	_check(game.count["wins"] == {0: 1} and game.count["earned"] == {0: 5 + 5 + 8, 1: 1, 2: 2} and game.count["lost"] == {1: 8}, "match: all of it counts for the trophies (%s)" % game.count)
	_check(game.tile_is == tiles, "match: tiles that changed places stay there")
	_check(game.items[2].size() == 2, "match: and the pockets are as full as before")
	await _close(game)


## The event that puts the next minigames in teams.
func _test_teams() -> void:
	var game: TrekBoard = await _open(5)
	game.with_minigames = true
	BoardMatch.team_games = 1
	game._leaving = true  # stay here
	game._end_round()
	_check(game.act == TrekBoard.Act.TEAMS and Teams.are_on() and absi(Teams.members(0).size() - Teams.members(1).size()) == 1 and BoardMatch.team_games == 0,
			"teams: three against two, shown to everybody (%s)" % Teams.sides)
	_check(Teams.suits(game._next_path), "teams: in a game that is made for it")
	Teams.sides.assign({0: 0, 1: 1, 2: 0, 3: 1})
	var rows: Array = Teams.share(Minigame.rank({0: 9.0, 1: 5.0, 2: 7.0, 3: 1.0}))
	_check(rows.map(func(row: Array) -> int: return row[2]) == [1, 1, 2, 2] and rows[0][3] == 6 and rows[1][3] == 6 and rows[2][3] == 3, "teams: the whole team wins (%s)" % [rows])
	await _close(game)
	game = await _open(3)
	_check(not game.data.events.filter(func(event: EventDefinition) -> bool: return event is EventTeams)[0].able(game, 0), "teams: not with three")
	Teams.clear()
	await _close(game)


func _test_end() -> void:
	var game: TrekBoard = await _open(4)
	_check(game.rounds == 25, "end: a match is 25 rounds")
	game.round_number = game.rounds
	for key: String in TrekBoard.AWARD_KEYS:
		game.count[key] = {}
	game.count["earned"] = {0: 40, 1: 12, 2: 12, 3: 5}
	game.count["walked"] = {0: 40, 1: 12, 2: 12, 3: 40}
	game.coins = {0: 13, 1: 61, 2: 5, 3: 0}
	game.parts = {0: 1, 1: 0, 2: 3, 3: 0}
	Engine.time_scale = 4.0
	game._begin_awards()
	_check(game.parts == {0: 1, 1: 2, 2: 3, 3: 0} and game.coins[1] == 21, "end: the last sale sells two at most (%s)" % game.parts)
	var spoiled: bool = false
	var seen: Array[int] = []
	while not game.is_over() and game.phase == Minigame.Phase.PLAYING:
		if game.turns.state == T.AWARDS and game.act_number >= 0:
			spoiled = spoiled or not game._award_given and not game.act_seats.is_empty()
			if game._award_given and not seen.has(game.act_number):
				seen.append(game.act_number)
		await _frames(2)
	Engine.time_scale = 1.0
	_check(seen == ([1, 2] as Array[int]) and not spoiled, "end: a trophy for everything that happened, first the question, then the name (%s)" % [seen])
	_check(game.parts == {0: 3, 1: 2, 2: 3, 3: 1}, "end: with a tie everybody gets the trophy (%s)" % game.parts)
	_check(game.launched == 0 and game.act == TrekBoard.Act.WINNER, "end: most parts fly, then most marbles")
	await _frames(20)
	_check(game.phase == Minigame.Phase.FINISHED and (game.results[0] as Array)[0] == 0, "end: and win")
	await _close(game)


## What the host says is enough for a friend's screen, also when only a part of it arrives.
func _test_friend() -> void:
	var game: TrekBoard = await _open(4)
	await _turn_of_first(game, 30, PackedInt32Array([5]))
	game.shuffle_tiles(8)
	game.drawn = 2
	game.battle = PackedInt32Array([0, 1, 4, 0])
	var state: Dictionary = bytes_to_var(var_to_bytes(game.collect_state()))
	var other: TrekBoard = await _open(4)
	other.apply_state(state)
	_check(other.coins == game.coins and other.items == game.items and other.turns.whose() == 0 and other.choices == game.choices and other.goals == game.goals
			and other.tile_is == game.tile_is and other.drawn == 2 and other.battle == game.battle, "friend: sees the same board")
	other.apply_state({"g": 99, "u": 77, "l": 1.0, "w": PackedInt32Array([500, 3]), "D": 4000, "f": PackedInt32Array([77, 9, 3])})
	await _frames(5)
	_check(other.cursor < maxi(other.choices.size(), 1) and other.tile_is == game.tile_is and int(other.turns.state) < T.size(), "friend: rubbish does no harm")
	await _close(other)
	await _close(game)
