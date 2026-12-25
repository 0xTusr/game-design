class_name EventTileSwap
extends EventDefinition
## `power` tiles turn over and lie down in each other's places. Shops, gates and the start stay where they are.


func run(board: TrekBoard, seat: int) -> void:
	board.tell(seat, TrekBoard.Kind.INFO, "")
	board.shuffle_tiles(power)
