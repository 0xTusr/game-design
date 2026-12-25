class_name EventHazard
extends EventDefinition
## The hazard of the board (the cat) goes for whoever is winning.


func run(board: TrekBoard, _seat: int) -> void:
	board.bite(board.leader(), power)
