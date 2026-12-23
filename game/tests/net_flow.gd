extends Node
## The real way through an online evening, with real scene changes (the other network tests swap scenes by hand):
## lobby, a minigame, back to the lobby, the next one. Run by tests/run_net_flow.sh:
##   --role=host | friend   --games=a,b,c   --by=pad | picker   --friends=N
## It lives directly under the root, so it survives the changes.

const PATIENCE: float = 25.0

var _port: int = 24997
var _role: String = "host"
var _games: PackedStringArray = []
var _friends: int = 1
var _by: String = "pad"
var _failures: int = 0


func _ready() -> void:
	Options.use_file = false
	Options.skipped = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.substr(7)
		elif arg.begins_with("--games="):
			_games = arg.substr(8).split(",")
		elif arg.begins_with("--friends="):
			_friends = int(arg.substr(10))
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
		await _host()
	else:
		await _friend()


func _check(condition: bool, label: String) -> void:
	print("[%s] %s  %s" % [_role, "PASS" if condition else "FAIL", label])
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


func _in_game(file: String) -> bool:
	var game := get_tree().current_scene as Minigame
	return game != null and game.scene_file_path.get_file().get_basename() == file and game.net_world.aliens.size() == _friends + 1


func _host() -> void:
	_check(Net.host_game() == OK, "hosting")
	get_tree().change_scene_to_file(Net.MENU_PATH.replace("menu", "lobby/lobby"))
	_check(await _wait_until(func() -> bool: return _in_lobby() and Net.players.size() == _friends + 1), "everybody is in the lobby")
	for file: String in _games:
		var lobby := get_tree().current_scene as Lobby
		var path: String = "res://scenes/minigames/%s.tscn" % file
		if _by == "picker":
			lobby.open_picker()
			await get_tree().create_timer(0.3).timeout
			lobby._picker.play_asked.emit(PackedStringArray([path]))
		else:
			await _walk_onto_pad(lobby, Lobby.GAME_PATHS.find(path))
		_check(await _wait_until(_in_game.bind(file)), "%s starts" % file)
		var game := get_tree().current_scene as Minigame
		if game == null:
			return
		if file == _games[0]:  # the real way in: everybody presses Ready
			_check(game.phase == Minigame.Phase.GUIDE, "the how-to-play screen is there")
			await get_tree().create_timer(0.8).timeout
			game.alien_of(Net.local_seat()).queue_action("jump")
			_check(await _wait_until(func() -> bool: return game.phase == Minigame.Phase.PLAYING, 12.0), "everybody ready, %s goes live" % file)
		game.skip_intro()
		await get_tree().create_timer(1.5).timeout
		game._to_lobby()
		_check(await _wait_until(func() -> bool: return _in_lobby() and Net.players.size() == _friends + 1), "%s goes back to the lobby, nobody lost" % file)
		await get_tree().create_timer(0.5).timeout


## Everybody stands on the first pad until the countdown is over, as people do.
func _walk_onto_pad(lobby: Lobby, game: int) -> void:
	lobby.show_offer(PackedInt32Array([game, (game + 1) % Lobby.GAME_PATHS.size(), (game + 2) % Lobby.GAME_PATHS.size(), Lobby.GAME_PATHS.size()]))
	lobby._countdown_left = -1.0
	for alien: Alien in lobby.get_aliens():
		alien.global_position = Lobby.PAD_SPOTS[0] + Vector3(-0.8 + 1.1 * float(alien.player_index), 0.2, 0.0)
		alien.reset_physics_interpolation()


func _friend() -> void:
	await get_tree().create_timer(0.8).timeout
	_check(Net.join_game("127.0.0.1") == OK, "joining")
	_check(await _wait_until(func() -> bool: return Net.players.has(multiplayer.get_unique_id())), "let in")
	get_tree().change_scene_to_file(Net.MENU_PATH.replace("menu", "lobby/lobby"))
	_check(await _wait_until(_in_lobby), "in the lobby")
	for file: String in _games:
		_check(await _wait_until(_in_game.bind(file)), "%s starts here too" % file)
		if file == _games[0]:
			_check(await _wait_until(func() -> bool: return (get_tree().current_scene as Minigame)._guide != null, 5.0), "the how-to-play screen is here too")
			await get_tree().create_timer(1.0).timeout
			(get_tree().current_scene as Minigame).net_world.send_action("jump")
		_check(await _wait_until(_in_lobby), "%s: back in the lobby" % file)
	await _wait_until(func() -> bool: return Net.mode == Net.Mode.LOCAL, 6.0)
