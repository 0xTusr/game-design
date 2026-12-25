class_name EventSale
extends EventDefinition
## Half the price for the rest of the round.


func able(board: TrekBoard, _seat: int) -> bool:
	return not board.sale


func run(board: TrekBoard, seat: int) -> void:
	board.sale = true
	board.tell(seat, TrekBoard.Kind.INFO, "")
