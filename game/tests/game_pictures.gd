extends Node
## Pictures of one game while computer players play it, its way in included. One window at a time.
##   godot --path game res://tests/game_pictures.tscn -- --game=paper_pilots --shots=0.5,3,5.5,9,14 --players=4 --into=D:/ProjectParty/pictures
## Seconds count from the start of the intro. As on a phone: `--resolution 1560x720` before the `--`, and `--touch` after it.
## `--teams`: two teams (after --game). `--guide`: the how-to-play screen.

var _game: String = "paper_pilots"
var _shots: PackedStringArray = ["1", "8", "15"]
var _into: String = "user://"
var _guide: bool = false


func _ready() -> void:
	Options.use_file = false
	Session.player_count = 4
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--game="):
			_game = arg.substr(7)
		elif arg.begins_with("--shots="):
			_shots = arg.substr(8).split(",")
		elif arg.begins_with("--players="):
			Session.player_count = int(arg.substr(10))
		elif arg.begins_with("--into="):
			_into = arg.substr(7)
		elif arg == "--touch":
			Touch.switch(true)
		elif arg == "--teams":
			Options.team_games = [_game]
		elif arg == "--guide":  # the how-to-play screen first (as long as nobody is ready)
			_guide = true
	_run.call_deferred()


func _run() -> void:
	Session.demo = not _guide
	Session.bot_count = Session.player_count - 1
	Minigame.star = 0
	seed(7)
	var game := (load("res://scenes/minigames/%s.tscn" % _game) as PackedScene).instantiate() as Minigame
	game.auto_leave = false
	get_tree().root.add_child(game)
	var began: int = Time.get_ticks_msec()
	for shot: String in _shots:
		await get_tree().create_timer(maxf(float(shot) - float(Time.get_ticks_msec() - began) / 1000.0, 0.02)).timeout
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		image.resize(roundi(720.0 * float(image.get_width()) / float(image.get_height())), 720, Image.INTERPOLATE_LANCZOS)
		image.save_jpg("%s/%s_%s.jpg" % [_into, _game, shot.replace(".", "_")], 0.88)
	get_tree().quit()
