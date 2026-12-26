extends Node
## Plays the big board with computer players in a window and saves pictures of the moments that matter:
##   godot --path game res://tests/trek_pictures.tscn -- --local --quiet --crowd=4 --into=D:/ProjectParty/pictures [--me]
## One window at a time. --stage: only the big announcements. With --me seat 1 is a person who does nothing (to see the texts for a person).

var _into: String = "user://"
var _crowd: int = 4
var _me: bool = false
var _stage: bool = false


func _ready() -> void:
	Options.use_file = false
	Options.guide = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--into="):
			_into = arg.substr(7)
		elif arg.begins_with("--crowd="):
			_crowd = arg.substr(8).to_int()
	_me = OS.get_cmdline_user_args().has("--me")
	_stage = OS.get_cmdline_user_args().has("--stage")
	_run.call_deferred()


func _run() -> void:
	var T := TurnManager.State
	Session.demo = not _me
	Session.player_count = _crowd
	Session.bot_count = _crowd - 1 if _me else _crowd
	Options.rounds = 4
	var board := (load("res://scenes/board/great_bedroom.tscn") as PackedScene).instantiate() as TrekBoard
	board.auto_leave = false
	board.with_minigames = false
	get_tree().root.add_child(board)
	await get_tree().create_timer(1.0).timeout
	await _save("all")
	board.skip_intro()
	if _stage:
		while board.turns.state == T.ROUND or board.turns.index < 0:
			await get_tree().process_frame
		await _announcements(board)
		return
	if _me:  # my turn first
		board.turns.order = board.here()
	for seat: int in board.here():
		board.coins[seat] = 24
		board.give_item(seat, 5)
		board.give_item(seat, 6)
	var wanted: Dictionary[int, String] = {T.READY: "ready", T.SPIN: "spin", T.WALK: "walk", T.FORK: "fork", T.SHOP: "shop", T.CHOOSE: "choose", T.BUY: "buy", T.DRAW: "draw", T.EVENT: "event", T.BATTLE: "battle", T.LAND: "land"}
	var until: int = Time.get_ticks_msec() + 45000
	Engine.time_scale = 1.6
	while not wanted.is_empty() and Time.get_ticks_msec() < until and board.turns.state < T.AWARDS:
		var state: TurnManager.State = board.turns.state
		if wanted.has(state) and board.turns.length - board.turns.left > (0.35 if board.turns.is_menu() else 0.7):
			await _save(wanted[state])
			wanted.erase(state)
		await get_tree().process_frame
	for event: EventDefinition in board.data.events:
		if event is EventBattle and wanted.has(T.BATTLE):
			board.run_event(board.here()[1], event)
			await get_tree().create_timer(0.9).timeout
			await _save("battle")
			await get_tree().create_timer(3.5).timeout
			await _save("battle_won")
	board.run_event(board.here()[0], board.data.events[0])
	await get_tree().create_timer(1.6).timeout
	await _save("dark")
	board.round_number = 9
	board.dark = false
	board._begin_awards()
	await get_tree().create_timer(3.0).timeout
	await _save("award")
	while board.turns.state != T.LAUNCH or board.turns.left > 1.6:
		await get_tree().process_frame
	await _save("launch")
	get_tree().quit()


func _announcements(board: TrekBoard) -> void:
	var A := TrekBoard.Act
	var theme: BoardThemeConfig = board.data.theme
	for scene: Array in [["round", A.ROUND, "ROUND 7", "18 to go", [], 0], ["item", A.ITEM, "BANANA PEEL", "Mia is in for it", [0, 1], 5], ["duel", A.DUEL, "DUEL!", "8 marbles, settled in the next minigame", [0, 2], 0],
			["event", A.EVENT, "TEAM UP!", "The next two minigames are played in teams", [0], 3], ["teams", A.TEAMS, "TEAMS!", "The whole winning team is paid", [0, 2, -1, 1, 3], 0],
			["trophy_asks", A.TROPHY, theme.awards[0], "goes to...", [], 0], ["trophy", A.TROPHY, theme.awards[1], "41 marbles earned", [1, 3], 1], ["winner", A.WINNER, "CPU 1 WINS!", "3 rocket parts and 41 marbles", [0], 0]]:
		var about: Array[int] = []
		about.assign(scene[4] as Array)
		board.turns.go(TurnManager.State.USED, 30.0)
		board.show_act(scene[1] as TrekBoard.Act, scene[2] as String, scene[3] as String, about, scene[5] as int)
		await get_tree().create_timer(0.22).timeout
		await _save("%s_a" % scene[0])
		await get_tree().create_timer(1.3).timeout
		await _save("%s_b" % scene[0])
	get_tree().quit()


func _save(word: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/trek_%s.jpg" % [_into, word], 0.9)
	print("saved ", word)
