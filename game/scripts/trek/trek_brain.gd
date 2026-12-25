class_name TrekBrain
extends RefCounted
## Plays a big board for a CPU: which entry of the menu it takes. Easy ones judge badly, hard ones nearly always right.

const NODE := TileNodeData.Kind
const ITEM := ItemDefinition.Effect

var game: TrekBoard
var _value: Dictionary[int, float] = {}


func _init(board: TrekBoard) -> void:
	game = board


func decide(seat: int) -> int:
	var worth: Array[float] = []
	var blur: float = _by_level(seat, 16.0, 6.0, 0.5)
	for index: int in game.choices.size():
		if not game.choices[index][3]:
			worth.append(-INF)
			continue
		worth.append(_worth(seat, index) + randf_range(-blur, blur))
	return worth.find(worth.max())


func _by_level(seat: int, easy: float, normal: float, hard: float) -> float:
	return [easy, normal, hard][clampi(Session.cpu_level(seat), 0, 2)]


func _worth(seat: int, index: int) -> float:
	match game.menu:
		TurnManager.Menu.READY:
			return 4.0 if index == 0 else use_worth(seat, game.items[seat][index - 1])
		TurnManager.Menu.NUMBER:
			return _landing(seat, game.tile_of[seat], index + 1, game.coins[seat])
		TurnManager.Menu.TARGET:
			return target_worth(seat, game._targets[index])
		TurnManager.Menu.FORK:
			var way: int = game.data.tiles[game.tile_of[seat]].next[index]
			return _landing(seat, way, game.steps - 1, game.coins[seat] - game.data.tiles[way].toll) - float(game.data.tiles[way].toll) * 0.7
		TurnManager.Menu.SHOP:
			return 0.0 if index >= game._shown.size() else shop_worth(seat, game._shown[index])
	return 0.0


## The best way on from here with this many steps, in coins: the goal on the way, the tile at the end, how close we are then.
func _landing(seat: int, tile: int, left: int, money: int) -> float:
	var gain: float = 0.0
	if game.goals.has(tile) and money >= game.price_for(seat):
		gain = 40.0
		money -= game.price_for(seat)
	if game.traps.has(tile) and game.traps[tile] != seat:
		return gain - 6.0
	if left <= 0:
		return gain + _tile_worth(tile) + _near_goal(tile, money, seat)
	var best: float = -INF
	for next: int in game.data.tiles[tile].next:
		if game.data.tiles[next].toll <= money:
			best = maxf(best, _landing(seat, next, left - 1, money - game.data.tiles[next].toll))
	return gain + (best if best > -INF else 0.0)


func _tile_worth(tile: int) -> float:
	match game.kind_of(tile):
		NODE.GAIN:
			return float(game.amount(tile))
		NODE.LOSS:
			return -float(game.amount(tile))
		NODE.EVENT:
			return 1.0
		NODE.DUEL, NODE.SHOP:
			return 2.0
		NODE.ITEM:
			return 5.0
	return 0.0


## With enough in our pockets the light pulls, without it hardly.
func _near_goal(tile: int, money: int, seat: int) -> float:
	var far: int = game._nearest_goal(tile)
	return maxf(20.0 - float(far), 0.0) * (0.8 if money >= game.price_for(seat) - 4 else 0.15)


func use_worth(seat: int, item: int) -> float:
	var it: ItemDefinition = game.data.items[item]
	var far: int = game._nearest_goal(game.tile_of[seat])
	var rich: bool = game.coins[seat] >= game.price_for(seat)
	match it.effect:
		ITEM.MORE_DICE:
			return 9.0 if rich and far > game.data.die / 2 else 3.0
		ITEM.PICK_NUMBER:
			return 14.0 if rich and far <= game.data.die else 2.0
		ITEM.TO_GOAL:
			return 16.0 if rich and far > it.power else -5.0
		ITEM.TRAP:
			return 6.0
	var best: float = -INF
	for other: int in game._reachable(seat, it):
		best = maxf(best, target_worth(seat, other, it))
	return best


## How much it helps to do this to them: rather to whoever is winning.
func target_worth(seat: int, other: int, it: ItemDefinition = null) -> float:
	if it == null:
		it = game.data.items[game._using]
	var ahead: float = 3.0 if other == game.leader(seat) else 0.0
	match it.effect:
		ITEM.SWAP:
			var mine: int = game._nearest_goal(game.tile_of[seat])
			var theirs: int = game._nearest_goal(game.tile_of[other])
			return float(mine - theirs) * (0.8 if game.coins[seat] >= game.price_for(seat) else 0.3)
		ITEM.TAKE_COINS, ITEM.HAZARD:
			return float(mini(it.power, game.coins[other])) + ahead - (1.0 if it.effect == ITEM.HAZARD else 0.0)
		ITEM.KNOCK_BACK:
			return float(mini(it.spill, game.coins[other])) + ahead + 1.0
		ITEM.STEAL_ITEM:
			return ahead + (6.0 if not game.items[other].is_empty() and game.items[seat].size() <= game.data.pockets else 2.0)
	return 0.0


## Never so much that the next rocket part gets out of reach.
func shop_worth(seat: int, item: int) -> float:
	var it: ItemDefinition = game.data.items[item]
	var cost: int = game.data.price_of(item)
	var left: int = game.coins[seat] - cost
	var worth: float = 8.0 + it.weight * 2.0
	if game.coins[seat] >= game.price_for(seat) and left < game.price_for(seat) and it.effect != ITEM.HALF_PRICE:
		worth -= 9.0
	return worth - float(cost) * 0.4 if left >= 0 else -INF
