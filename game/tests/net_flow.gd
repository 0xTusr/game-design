extends Node
## The real way through an online evening, with real scene changes (the other network tests swap scenes by hand):
## lobby, a minigame, back to the lobby, the next one. Run by tests/run_net_flow.sh:
##   --role=host | friend   --games=a,b,c   --by=pad | picker | board | trek   --friends=N   --cpus=N (computer players the host adds)
## It lives directly under the root, so it survives the changes.

const PATIENCE: float = 25.0

var _port: int = 24997
var _role: String = "host"
var _games: PackedStringArray = []
var _friends: int = 1
var _cpus: int = 0
var _by: String = "pad"
var _failures: int = 0


func _ready() -> void:
	Options.use_file = false
	Options.nick = ""
	Options.skipped = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.substr(7)
		elif arg.begins_with("--games="):
			_games = arg.substr(8).split(",")
		elif arg.begins_with("--friends="):
			_friends = int(arg.substr(10))
		elif arg.begins_with("--cpus="):
			_cpus = int(arg.substr(7))
		elif arg.begins_with("--port="):
			_port = int(arg.substr(7))
		elif arg.begins_with("--by="):
			_by = arg.substr(5)
	# In the release build this scene is the only way in (project setting main_scene.flowtest).
	if OS.get_cmdline_user_args().has("--chaos") and scene_file_path.ends_with("net_flow.tscn"):
		get_tree().change_scene_to_file.call_deferred("res://tests/net_chaos.tscn")
		return
	if get_parent() == get_tree().root and get_tree().current_scene == self:
		_move_out.call_deferred()


func _move_out() -> void:
	var tree: SceneTree = get_tree()
	tree.current_scene = null
	Net.port = _port
	Net.password = "FLOW1"
	await _run_role()
	print("[%s] RESULT: %s" % [_role, "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures])
	tree.quit(_failures)


func _run_role() -> void:
	if _role == "host":
		Options.nick = "Hostess"  # or the lobby asks for a name first, and every key is for that question
		await _host()
	else:
		await _friend()


func _check(condition: bool, label: String) -> void:
	print("[%s] %s  %s  (%.1f s)" % [_role, "PASS" if condition else "FAIL", label, fposmod(Time.get_unix_time_from_system(), 1000.0)])
	if not condition:
		_failures += 1


func _wait_until(condition: Callable, limit: float = PATIENCE) -> bool:
	var until: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < until:
		if condition.call():
			return true
		await get_tree().process_frame
	return false


func _in_lobby() -> bool:
	return get_tree().current_scene is Lobby


## Everybody is on the list: us, the friends and the computer players.
func _complete() -> bool:
	return Net.people() == _friends + 1 and Net.cpu_seats().size() == _cpus


func _in_game(file: String) -> bool:
	var game := get_tree().current_scene as Minigame
	return game != null and game.built and game.scene_file_path.get_file().get_basename() == file and game.net_world.aliens.size() == _friends + 1 + _cpus


## Any minigame, no board, and all of it is there (a scene is built in pieces, Net.build_in_pieces).
func _in_a_minigame() -> bool:
	var game := get_tree().current_scene as Minigame
	return game != null and game.built and not game.is_board()


func _host() -> void:
	_check(RoomLink.host() == OK, "hosting")
	get_tree().change_scene_to_file(Net.MENU_PATH.replace("menu", "lobby/lobby"))
	_check(await _wait_until(func() -> bool: return _in_lobby() and Net.people() == _friends + 1), "everybody is in the lobby")
	if _cpus > 0:
		await _add_cpus(get_tree().current_scene as Lobby)
	if _by == "board":
		await _host_board()
		return
	if _by == "trek":
		await _host_trek()
		return
	for file: String in _games:
		var lobby := get_tree().current_scene as Lobby
		var path: String = "res://scenes/minigames/%s.tscn" % file
		if _by == "picker":
			lobby.open_picker()
			await get_tree().create_timer(0.3).timeout
			lobby._picker.play_asked.emit(PackedStringArray([path]))
		else:
			await _walk_onto_pad(lobby, path)
		_check(await _wait_until(_in_game.bind(file)), "%s starts" % file)
		var game := get_tree().current_scene as Minigame
		if game == null:
			return
		_check(game.net_world.alien_list().all(func(alien: Alien) -> bool: return alien.steered or alien.global_position.y > game.net_world.spawn_points[alien.player_index].y - 0.6), "%s: nobody sank while it was built" % file)
		if file == _games[0]:  # the real way in: everybody presses Ready
			_check(game.phase == Minigame.Phase.GUIDE, "the how-to-play screen is there")
			await get_tree().create_timer(0.8).timeout
			game.alien_of(Net.local_seat()).queue_action("jump")
			_check(await _wait_until(func() -> bool: return game.phase == Minigame.Phase.PLAYING, 12.0), "everybody ready, %s goes live" % file)
		game.skip_intro()
		await get_tree().create_timer(1.5).timeout
		game._to_lobby()
		_check(await _wait_until(func() -> bool: return _in_lobby() and _complete()), "%s goes back to the lobby, nobody lost" % file)
		await get_tree().create_timer(0.5).timeout


## The host stands at the stand for computer players, gets one too many, and takes that one out again.
func _add_cpus(lobby: Lobby) -> void:
	var mine: Alien = lobby.net_world.alien_for_seat(Net.local_seat())
	mine.global_position = Lobby.spot(Lobby.Pad.ADD_CPU) + Vector3(0.0, 0.2, 0.0)
	mine.reset_physics_interpolation()
	while Net.cpu_seats().size() <= _cpus:
		var before: int = Net.cpu_seats().size()
		await get_tree().create_timer(0.3).timeout
		for down: bool in [true, false]:  # as an event, like a real key: it arrives at the start of a frame and is not missed
			var key := InputEventAction.new()
			key.action = "p0_jump"
			key.pressed = down
			Input.parse_input_event(key)
			await get_tree().create_timer(0.1).timeout
		if not await _wait_until(func() -> bool: return Net.cpu_seats().size() > before, 4.0):
			break
	_check(Net.cpu_seats().size() > _cpus, "the stand adds computer players")
	mine.global_position = Lobby.SPAWNS[0]
	mine.reset_physics_interpolation()
	_check(Net.remove_cpu() and _complete(), "and the menu takes one out again")
	await get_tree().create_timer(0.3).timeout
	var cpu: Alien = lobby.net_world.alien_for_seat(PlayerInput.MAX_PLAYERS - 1)
	_check(cpu != null and cpu.has_node("Bot") and Session.seat_name(7) == "CPU %d" % _cpus and Session.seat_name(1) in ["Player 2", "Here"], "a computer player has the last seat, the friend is still in the second")


## The host turns the lobby into the one for the board; everybody on the big pad; a round, a minigame, the next round,
## a minigame that is skipped, the last sale, the launch and home. The numbers must be the same on both screens.
func _host_board() -> void:
	var lobby := get_tree().current_scene as Lobby
	await _wait_until(func() -> bool: return Session.seat_name(1) == "Here")  # the friend may still be loading the lobby
	lobby.call_everybody(LobbyRooms.Room.BOARD)
	await get_tree().create_timer(0.5).timeout
	_check(lobby._shown == LobbyRooms.Room.BOARD, "the host calls everybody to the board games")
	for alien: Alien in lobby._people():
		alien.global_position = Lobby.spot(Lobby.Pad.BOARD) + Vector3(-0.8 + 1.1 * float(alien.player_index), 0.2, 0.0)
		alien.reset_physics_interpolation()
	Options.rounds = 2
	var name_of_board: String = Lobby.BOARD_PATHS[0].get_file().get_basename()
	for turn: int in 2:
		_check(await _wait_until(_in_game.bind(name_of_board)), "round %d: the board is there" % (turn + 1))
		var board := get_tree().current_scene as BoardGame
		if board == null:
			return
		board.skip_intro()
		_check(board.round_number == turn + 1, "round %d: it knows which round it is" % (turn + 1))
		if turn == 0:
			board.marbles[1] = 33
			board.parts[1] = 2
			board.gadgets[1] = BoardGame.Gadget.MAGNET
			BoardMatch.duels.append(Vector2i(0, 1))
		else:
			_check(board.marbles[1] >= 33 and board.parts[1] == 2, "round 2: the purses came along (%s)" % board.marbles)
		await get_tree().create_timer(1.0).timeout
		if turn == 0:
			board._enter(BoardGame.Stage.RUN)
			board.steps[1] = 5
			board.stage_left = 3.0
			await get_tree().create_timer(2.0).timeout  # the friend uses the magnet
			_check(board.gadgets[1] == BoardGame.Gadget.NONE, "the friend's gadget button works")
		board._enter(BoardGame.Stage.NEXT)
		_check(await _wait_until(_in_a_minigame), "round %d: off to a minigame" % (turn + 1))
		var game := get_tree().current_scene as Minigame
		await _wait_until(func() -> bool: return game.net_world.aliens.size() == _friends + 1 + _cpus)
		game.skip_intro()
		await get_tree().create_timer(1.0).timeout
		if turn == 0:
			game._finish()
			_check((game.results[0][3] as int) >= 6, "its results are marbles")
		else:
			game._skip()
	_check(await _wait_until(_in_game.bind(name_of_board)), "back for the closing sale")
	var last := get_tree().current_scene as BoardGame
	last.skip_intro()
	await get_tree().create_timer(0.5).timeout
	_check(last.stage == BoardGame.Stage.SALE, "it is the closing sale")
	last.stage_left = 0.0
	await get_tree().create_timer(0.8).timeout
	_check(last.stage == BoardGame.Stage.LAUNCH and last.launched >= 0, "the launch")
	last.stage_left = 0.0
	_check(await _wait_until(func() -> bool: return _in_lobby() and _complete(), 30.0), "after the results everybody is back in the lobby")
	_check(not BoardMatch.running and (get_tree().current_scene as Lobby)._shown == LobbyRooms.Room.BOARD, "the match is over, the lobby is ready for another one")
	await get_tree().create_timer(1.0).timeout


func _friend_board() -> void:
	var name_of_board: String = Lobby.BOARD_PATHS[0].get_file().get_basename()
	for turn: int in 2:
		_check(await _wait_until(_in_game.bind(name_of_board)), "round %d: the board is here too" % (turn + 1))
		var board := get_tree().current_scene as BoardGame
		if turn == 0:
			_check(await _wait_until(func() -> bool: return board.stage == BoardGame.Stage.RUN and board.gadgets.get(1, 0) == BoardGame.Gadget.MAGNET), "my gadget is on my screen")
			await get_tree().create_timer(0.4).timeout
			board.net_world.send_action("grab")
		else:
			_check(await _wait_until(func() -> bool: return board.round_number == 2 and board.parts.get(1, 0) == 2, 5.0), "round 2: my parts are still mine")
		_check(await _wait_until(_in_a_minigame), "round %d: a minigame here too" % (turn + 1))
	_check(await _wait_until(_in_game.bind(name_of_board)), "back for the closing sale")
	var last := get_tree().current_scene as BoardGame
	_check(await _wait_until(func() -> bool: return last.stage == BoardGame.Stage.LAUNCH and last.launched >= 0), "the launch is here too")
	_check(await _wait_until(_in_lobby, 30.0), "back in the lobby")
	_check(not BoardMatch.running, "the match is over here too")


## The big board, where people take turns: the friend rolls, a minigame, the next round, the awards, the launch, home.
func _host_trek() -> void:
	var lobby := get_tree().current_scene as Lobby
	await _wait_until(func() -> bool: return Session.seat_name(1) == "Here")  # the friend may still be loading the lobby
	lobby.call_everybody(LobbyRooms.Room.BOARD)
	await get_tree().create_timer(0.5).timeout
	for alien: Alien in lobby._people():
		alien.global_position = Lobby.spot(Lobby.Pad.TREK) + Vector3(-0.8 + 1.1 * float(alien.player_index), 0.2, 0.0)
		alien.reset_physics_interpolation()
	Options.rounds = 1
	var T := TurnManager.State
	_check(await _wait_until(_in_game.bind(Lobby.BOARD_PATHS[1].get_file().get_basename())), "the big board is there")
	var board := get_tree().current_scene as TrekBoard
	if board == null:
		return
	board.skip_intro()
	await get_tree().create_timer(1.0).timeout
	board.coins[1] = 55
	board.parts[1] = 1
	board.items[1] = PackedInt32Array([0, 11])
	board.turns.order = [1, 0] as Array[int]
	board.turns.index = -1
	board._next_turn()
	_check(await _wait_until(func() -> bool: return board.turns.state == T.SPIN and board.turns.whose() == 1, 8.0), "the friend rolls the die from their own screen")
	_check(await _wait_until(func() -> bool: return board.turns.state != T.SPIN and board.tile_of[1] != board.data.start, 12.0), "and walks (tile %d, %s, seat %d, %.1f s left, roll %s)" % [board.tile_of[1], T.keys()[board.turns.state], board.turns.whose(), board.turns.left, board.die_shown])
	board._end_round()
	_check(await _wait_until(_in_a_minigame), "off to a minigame")
	var game := get_tree().current_scene as Minigame
	await _wait_until(func() -> bool: return game.net_world.aliens.size() == _friends + 1 + _cpus)
	game.skip_intro()
	await get_tree().create_timer(0.8).timeout
	game._skip()
	_check(await _wait_until(_in_game.bind(Lobby.BOARD_PATHS[1].get_file().get_basename())), "back for the awards")
	var last := get_tree().current_scene as TrekBoard
	last.skip_intro()
	await get_tree().create_timer(0.6).timeout
	_check(last.turns.state >= T.AWARDS and last.parts[1] >= 1, "the awards, with everybody's parts (%s)" % last.parts)
	last._launch()
	_check(last.launched == 1, "the launch")
	await get_tree().create_timer(1.0).timeout
	last.turns.left = 0.0
	_check(await _wait_until(func() -> bool: return _in_lobby() and _complete(), 30.0), "after the results everybody is back in the lobby")
	_check(not BoardMatch.running, "the match is over")
	await get_tree().create_timer(1.0).timeout


func _friend_trek() -> void:
	var file: String = Lobby.BOARD_PATHS[1].get_file().get_basename()
	_check(await _wait_until(_in_game.bind(file)), "the big board is here too")
	var board := get_tree().current_scene as TrekBoard
	if board == null:
		return
	_check(await _wait_until(func() -> bool: return board.turns.state == TurnManager.State.READY and board.turns.whose() == 1 and board.coins.get(1, 0) == 55), "it is my turn, with my marbles")
	_check(board.items[1] == PackedInt32Array([0, 11]) and board.choices.size() == 3, "my items are in the menu (%d)" % board.choices.size())
	await get_tree().create_timer(0.5).timeout
	board.net_world.send_action("jump")
	_check(await _wait_until(func() -> bool: return board.steps > 0 or not board.die_shown.is_empty(), 6.0), "the die shows a number here")
	_check(await _wait_until(_in_a_minigame), "a minigame here too")
	_check(await _wait_until(_in_game.bind(file)), "and back")
	var last := get_tree().current_scene as TrekBoard
	_check(await _wait_until(func() -> bool: return last.turns.state == TurnManager.State.LAUNCH and last.launched == 1), "I fly, on my screen too")
	_check(await _wait_until(_in_lobby, 30.0), "back in the lobby")


## Only this game is in the shuffle, and everybody stands on the gold button until the countdown is over, as people do.
func _walk_onto_pad(lobby: Lobby, path: String) -> void:
	lobby.all_games = PackedStringArray([path])
	lobby._countdown_left = -1.0
	for alien: Alien in lobby._people():
		alien.global_position = Lobby.spot(Lobby.Pad.MIX) + Vector3(-0.8 + 1.1 * float(alien.player_index), 0.2, 0.0)
		alien.reset_physics_interpolation()


func _friend() -> void:
	await get_tree().create_timer(0.8).timeout
	_check(RoomLink.join("127.0.0.1") == OK, "joining")
	_check(await _wait_until(func() -> bool: return Net.players.has(multiplayer.get_unique_id())), "let in")
	get_tree().change_scene_to_file(Net.MENU_PATH.replace("menu", "lobby/lobby"))
	_check(await _wait_until(_in_lobby), "in the lobby")
	if _by in ["board", "trek"]:  # the friend's own screen shows the room the host put them in
		Net._rpc_give_name.rpc_id(1, "Here")
		var room := func() -> bool: return _in_lobby() and (get_tree().current_scene as Lobby)._shown == LobbyRooms.Room.BOARD
		_check(await _wait_until(room), "called to the board games, and my camera is there")
	if _cpus > 0:
		_check(await _wait_until(_complete), "the computer players are here too")
		# The host adds one too many and takes it out again (_add_cpus), so the right number is there twice: wait until it stays.
		var settled := func() -> bool:
			var cpu: Alien = (get_tree().current_scene as Lobby).net_world.alien_for_seat(PlayerInput.MAX_PLAYERS - 1) if _in_lobby() else null
			return _complete() and cpu != null and not cpu.has_node("Bot") and Session.seat_name(7) == "CPU %d" % _cpus
		_check(await _wait_until(settled), "but only the host thinks for them")
	if _by == "board":
		await _friend_board()
		_games = []
	if _by == "trek":
		await _friend_trek()
		_games = []
	for file: String in _games:
		_check(await _wait_until(_in_game.bind(file)), "%s starts here too" % file)
		if file == _games[0]:
			_check(await _wait_until(func() -> bool: return (get_tree().current_scene as Minigame)._guide != null, 5.0), "the how-to-play screen is here too")
			await get_tree().create_timer(1.0).timeout
			(get_tree().current_scene as Minigame).net_world.send_action("jump")
		_check(await _wait_until(_in_lobby), "%s: back in the lobby" % file)
	await _wait_until(func() -> bool: return Net.mode == Net.Mode.LOCAL, 6.0)
