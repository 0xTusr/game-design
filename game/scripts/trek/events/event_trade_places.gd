class_name EventTradePlaces
extends EventDefinition
## You change places with somebody, whether you like it or not.


func able(board: TrekBoard, seat: int) -> bool:
	return board.here().any(func(other: int) -> bool: return other != seat and board.tile_of[other] != board.tile_of[seat])


func run(board: TrekBoard, seat: int) -> void:
	var others: Array[int] = board.here().filter(func(other: int) -> bool: return other != seat and board.tile_of[other] != board.tile_of[seat])
	if not others.is_empty():
		board.trade_places(seat, others.pick_random() as int)
