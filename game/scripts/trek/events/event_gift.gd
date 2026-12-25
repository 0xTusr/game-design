class_name EventGift
extends EventDefinition
## An item for you, or money when your pockets are full.


func run(board: TrekBoard, seat: int) -> void:
	board.find_item(seat, power)
