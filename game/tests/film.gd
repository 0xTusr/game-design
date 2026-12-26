extends Node
## Plays every minigame with computer players for a few seconds, without text on the screen, while Godot writes a
## movie. tools/films/make.sh cuts that into the short films of the how-to-play screen (assets/clips).
##   --films=a,b,c   only these games

const LENGTH: float = 7.0
## Seconds into the game where the film starts. The others: 3.
const FROM: Dictionary[String, float] = {
	"one_putt": 2.5, "memory_maze": 1.5, "lights_out": 1.0, "biscuit_tower": 6.0, "slick_rink": 7.0, "lava_carpet": 6.0,
	"shelf_scramble": 6.0, "bedroom_dash": 4.0, "card_flip": 6.0, "trace_race": 6.0, "snack_stack": 6.0, "slipper_derby": 2.0, "paper_pilots": 1.5,
	"high_tide": 5.0, "rollaway": 4.0, "blaster_coaster": 57.0,
	"big_little_house": 6.2, "great_bedroom": 0.9,
}


func _ready() -> void:
	Options.use_file = false
	Options.show_names = false
	_run.call_deferred()


func _run() -> void:
	var games: PackedStringArray = []
	for path: String in Lobby.GAME_PATHS:
		games.append(path.get_file().get_basename())
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--films="):
			games = arg.substr(8).split(",")
	Session.demo = true
	Session.player_count = 4
	Minigame.star = 0
	for file: String in games:
		var place: String = "res://scenes/minigames/%s.tscn" % file
		if not ResourceLoader.exists(place):
			place = "res://scenes/board/%s.tscn" % file
		var game := (load(place) as PackedScene).instantiate() as Minigame
		game.auto_leave = false
		var trek := game as TrekBoard
		if trek != null:
			BoardMatch.stop()
			seed(5)
			trek.with_minigames = false
		if game is BoardGame:  # with the cat awake
			BoardMatch.stop()
			seed(5)
			(game as BoardGame).twist = BoardGame.Twist.CAT
		get_tree().root.add_child(game)
		await get_tree().create_timer(0.3).timeout
		if game is BoardGame:
			(game as BoardGame)._show._layer.offset.x = 9000.0  # no score table in so small a picture
		if trek != null:
			trek._show.hud.offset.x = 9000.0
		game.skip_intro()
		if trek != null:  # a whole turn in one film: roll, walk past somebody, the fork, buy a rocket part
			await get_tree().create_timer(1.0).timeout
			for seat: int in 4:
				trek.coins[seat] = 26
				trek.tile_of[seat] = [6, 8, 12, 13][seat] as int
			trek.goals[0] = 11
			trek.turns.order = [0, 1, 2, 3] as Array[int]
			trek.turns.index = -1
			trek._next_turn()
			trek._picked = 6
		await get_tree().create_timer(FROM.get(file, 3.0) as float).timeout
		for layer: Node in game.find_children("*", "CanvasLayer", true, false):
			(layer as CanvasLayer).visible = false
		await get_tree().process_frame
		var from: int = Engine.get_process_frames()
		await get_tree().create_timer(LENGTH).timeout
		print("FILM %s %d %d" % [file, from, Engine.get_process_frames()])
		game.queue_free()
		await get_tree().process_frame
	get_tree().quit()
