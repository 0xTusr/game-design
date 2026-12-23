extends Node
## Plays the board with computer players in a window and saves pictures of the moments that matter:
##   godot --path game res://tests/board_pictures.tscn -- --local --crowd=4 --into=D:/ProjectParty/pictures [--rounds=1,4] [--me]
## One window at a time. With --me seat 1 is a person who does nothing (to see the texts for a person).

var _into: String = "user://"
var _crowd: int = 4
var _rounds: PackedInt32Array = [1, 4]
var _me: bool = false


func _ready() -> void:
	Options.use_file = false
	Options.guide = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--into="):
			_into = arg.substr(7)
		elif arg.begins_with("--crowd="):
			_crowd = arg.substr(8).to_int()
		elif arg.begins_with("--rounds="):
			_rounds.clear()
			for word: String in arg.substr(9).split(","):
				_rounds.append(word.to_int())
	_me = OS.get_cmdline_user_args().has("--me")
	_run.call_deferred()


func _run() -> void:
	Session.demo = not _me
	Session.player_count = _crowd
	Session.bot_count = _crowd - 1 if _me else _crowd
	var board := (load("res://scenes/board/big_little_house.tscn") as PackedScene).instantiate() as BoardGame
	board.auto_leave = false
	board.with_minigames = false
	get_tree().root.add_child(board)
	await get_tree().create_timer(0.4).timeout
	board.skip_intro()
	for wanted: int in _rounds:
		Engine.time_scale = 4.0
		while board.round_number < wanted:
			await get_tree().process_frame
		Engine.time_scale = 1.0
		await _shoot(board, BoardGame.Stage.ROLL, 1.3, "%d_roll" % wanted)
		await _shoot(board, BoardGame.Stage.LOOK, 1.0, "%d_look" % wanted)
		await _shoot(board, BoardGame.Stage.RUN, 2.6, "%d_run" % wanted)
		if board.cat_awake:
			await _shoot(board, BoardGame.Stage.RUN, 15.0 - BoardGame.CAT_TIMES[0] + 1.5, "%d_cat" % wanted)
			await _shoot(board, BoardGame.Stage.RUN, 15.0 - BoardGame.CAT_TIMES[0] + 2.04, "%d_paw" % wanted)
		await _shoot(board, BoardGame.Stage.STOP, 1.95, "%d_stop" % wanted)
		await _shoot(board, BoardGame.Stage.STOP, 4.8, "%d_flags" % wanted)
	if OS.get_cmdline_user_args().has("--end"):
		while board.stage != BoardGame.Stage.ROLL:
			await get_tree().process_frame
		board.round_number = board.rounds + 1
		_rounds.append(99)
		board._enter(BoardGame.Stage.SALE)
		await _shoot(board, BoardGame.Stage.LAUNCH, 1.5, "end_1")
		await _shoot(board, BoardGame.Stage.LAUNCH, 5.8, "end_2")
	get_tree().quit()


func _shoot(board: BoardGame, stage: BoardGame.Stage, after: float, called: String) -> void:
	while board.phase != Minigame.Phase.PLAYING or board.stage != stage or BoardGame.SECONDS[stage] - board.stage_left < after:
		if board.phase == Minigame.Phase.FINISHED or board.round_number > _rounds[-1]:
			return
		if _me:  # presses jump now and then, or it would have to wait for the clock
			if board.stage == BoardGame.Stage.ROLL and board.stage_left < 4.0:
				board.alien_of(0).queue_action("jump")
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/board%d_%s.jpg" % [_into, _crowd, called], 0.9)
