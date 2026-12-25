class_name CameraHand
extends Node
## Puts the camera of a minigame where it belongs, once in every drawn frame and after everything else has moved. Doing
## it in the physics steps (60 a second) made the picture tremble on a screen that shows 120.

var game: Minigame


func _init(whose: Minigame) -> void:
	game = whose
	name = "CameraHand"
	process_priority = 100


func _process(delta: float) -> void:
	if game.built:
		game.place_camera(delta)
