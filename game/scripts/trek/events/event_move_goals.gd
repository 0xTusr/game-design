class_name EventMoveGoals
extends EventDefinition
## What wins the game is suddenly for sale somewhere else.


func run(board: TrekBoard, seat: int) -> void:
	board.tell(seat, TrekBoard.Kind.INFO, "")
	for which: int in board.goals.size():
		board.move_goal(which)
