class_name EventDark
extends EventDefinition
## The lights go out for the rest of the round: nobody sees where the goals are.


func able(board: TrekBoard, _seat: int) -> bool:
	return not board.dark


func run(board: TrekBoard, seat: int) -> void:
	board.dark = true
	board.tell(seat, TrekBoard.Kind.INFO, "")
