class_name EventEverybody
extends EventDefinition
## Money for everybody.


func run(board: TrekBoard, _seat: int) -> void:
	for other: int in board.here():
		board.pay(other, power)
