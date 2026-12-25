class_name EventCollect
extends EventDefinition
## Takes something from everybody and gives it all to whoever has the least.


func run(board: TrekBoard, _seat: int) -> void:
	var poorest: int = board.here()[0]
	for other: int in board.here():
		if board.coins[other] < board.coins[poorest]:
			poorest = other
	var sum: int = 0
	for other: int in board.here():
		if other != poorest:
			sum += board.lose(other, power)
	board.pay(poorest, sum)
