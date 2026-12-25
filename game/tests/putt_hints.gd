extends Node
## Finds a putt that goes in for every hole of One Putt, and says how hard the holes are.
## godot --headless --path game res://tests/putt_hints.tscn
## Copy the numbers into OnePutt._design() when a hole or the way a ball rolls has changed.

const TRIES: int = 1500


func _ready() -> void:
	Options.use_file = false
	Session.player_count = 2
	var game := (load("res://scenes/minigames/one_putt.tscn") as PackedScene).instantiate() as OnePutt
	game.auto_leave = false
	add_child(game)
	for hole: int in OnePutt.HOLES:
		game.hole = hole
		var start: float = (game.holes[hole].course.route[1] - game.holes[hole].tee).angle()
		var good: Array[Vector2] = []
		for number: int in TRIES:
			var idea := Vector2(start + randf_range(-1.1, 1.1), randf_range(0.1, 1.0))
			if game.imagine(idea, 1.0 / 60.0) == 0.0:
				good.append(idea)
		# The best hint is one that still goes in when you are a little off.
		var best: Vector2 = Vector2.ZERO
		var most: int = -1
		for idea: Vector2 in good:
			var hits: int = 0
			for number: int in 24:
				hits += int(game.imagine(idea + Vector2(randfn(0.0, 0.03), randfn(0.0, 0.028)), 1.0 / 60.0) == 0.0)
			if hits > most:
				most = hits
				best = idea
		print("hole %d: %.1f%% of all putts go in, hint Vector2(%.3f, %.3f) (%d of 24 near it)" % [hole + 1, 100.0 * float(good.size()) / float(TRIES), best.x, best.y, most])
	get_tree().quit()
