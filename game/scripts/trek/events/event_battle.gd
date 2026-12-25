class_name EventBattle
extends EventDefinition
## You against somebody else, right here: both dice spin, everybody stops their own, and the higher number takes the money.


func able(board: TrekBoard, seat: int) -> bool:
	return board.here().any(func(other: int) -> bool: return other != seat and board.coins[other] > 0) or board.coins[seat] > 0 and board.here().size() > 1


func run(board: TrekBoard, seat: int) -> void:
	var others: Array[int] = board.here()
	others.erase(seat)
	if not others.is_empty():
		board.begin_battle(seat, others.pick_random() as int, power)
