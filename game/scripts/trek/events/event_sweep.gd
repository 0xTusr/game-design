class_name EventSweep
extends EventDefinition
## Something rolls along the swept tiles and takes everybody on them back to the start.


func run(board: TrekBoard, seat: int) -> void:
	board.tell(seat, TrekBoard.Kind.SWEEP, "")
	for other: int in board.here():
		if board.data.tiles[board.tile_of[other]].swept and board.tile_of[other] != board.data.start:
			board.tile_of[other] = board.data.start
			board.lose(other, power, "Whoosh! ")
