extends Node
## How often does somebody sink through a shelf that should hold them? CPUs climb, we look at every step.
## godot --headless --path game --fixed-fps 60 res://tests/shelf_probe.tscn -- --games=6

func _ready() -> void:
	Options.use_file = false
	Session.set_players(1, 7)
	Session.demo = true
	var games: int = 6
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--games="):
			games = int(arg.substr(8))
	var sunk: int = 0
	var popped: int = 0
	var landings: int = 0
	var deepest: float = 0.0
	for number: int in games:
		seed(number + 1)
		var game := (load("res://scenes/minigames/shelf_scramble.tscn") as PackedScene).instantiate() as ShelfScramble
		game.auto_leave = false
		get_tree().root.add_child.call_deferred(game)
		await get_tree().process_frame
		await get_tree().process_frame
		game.skip_intro()
		var before: Dictionary[int, Vector3] = {}
		var on: Dictionary[int, ShelfScramble.Board] = {}
		var under: Dictionary[int, bool] = {}
		while game.phase != Minigame.Phase.FINISHED:
			await get_tree().physics_frame
			for alien: Alien in game.net_world.alien_list():
				var seat: int = alien.player_index
				var at: Vector3 = alien.global_position
				if alien.is_ghost():
					on.erase(seat)
					continue
				if on.has(seat):  # stood here a moment ago
					var board: ShelfScramble.Board = on[seat]
					var beside: float = absf(at.x - game._x_of(board)) - board.half
					var down: float = board.home.y - at.y
					if board.gone or beside > 0.0 or down < 0.02:
						if under.get(seat, false) as bool and down < 0.02 and not board.gone and beside <= 0.0:
							popped += 1
						under[seat] = false
						if board.gone or beside > 0.0 or down < -0.6:
							on.erase(seat)
					elif down > 0.12:
						if not under.get(seat, false) as bool:
							sunk += 1
						under[seat] = true
						deepest = maxf(deepest, down)
						if down > 1.0:
							on.erase(seat)
							under[seat] = false
				if not on.has(seat):
					var here: ShelfScramble.Board = game.board_under(alien)
					if here != null and absf(at.x - game._x_of(here)) < here.half - 0.1:
						on[seat] = here
						landings += 1
				before[seat] = at
		game.queue_free()
		await get_tree().process_frame
	print("SHELF %d games, %d landings: sank in %d times, popped back up %d times, deepest %.2f m" % [games, landings, sunk, popped, deepest])
	get_tree().quit()
