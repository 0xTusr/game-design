class_name EventMoney
extends EventDefinition
## You alone win money, or lose it.

@export var lose: bool = false


func able(board: TrekBoard, seat: int) -> bool:
	return not lose or board.coins[seat] > 0


func run(board: TrekBoard, seat: int) -> void:
	if lose:
		board.lose(seat, power)
	else:
		board.pay(seat, power)
