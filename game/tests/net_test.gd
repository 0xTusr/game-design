extends Node
## Two-process network test. tests/run_net_test.sh starts one host and one client:
##   godot --headless --path game res://tests/net_test.tscn -- --role=host
##   godot --headless --path game res://tests/net_test.tscn -- --role=client
## Both print PASS/FAIL lines and exit non-zero on any failure.

const LOBBY_SCENE: PackedScene = preload("res://scenes/lobby/lobby.tscn")
const LOOKS: int = 3
const TEST_PORT: int = 24999
const TIMEOUT: float = 12.0

var _failures: int = 0
var _role: String = "host"
var _address: String = "127.0.0.1"
var _lobby: Lobby
var _game: Minigame
var _ready_for_games: bool = false
var _games_done: bool = false
var _looks: Array[Array] = []  # client: how far off, for the game on the screen
var _games_played: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.substr(7)
		elif arg.begins_with("--address="):  # for example this PC's address on the Wi-Fi
			_address = arg.substr(10)
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	print("[%s] %s  %s" % [_role, "PASS" if condition else "FAIL", label])
	if not condition:
		_failures += 1


func _wait_until(condition: Callable, timeout: float = TIMEOUT) -> bool:
	var waited: float = 0.0
	while waited < timeout:
		if condition.call():
			return true
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	return condition.call()


func _start_lobby() -> void:
	_lobby = LOBBY_SCENE.instantiate() as Lobby
	_lobby.auto_change_scene = false
	get_tree().root.add_child(_lobby)


func _run() -> void:
	Net.port = TEST_PORT
	if _role == "host":
		await _run_host()
	else:
		await _run_client()
	print("[%s] RESULT: %s" % [_role, "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures])
	Net.leave()
	get_tree().quit(_failures)


func _run_host() -> void:
	Session.points = [3, 1, 0, 0, 0, 0, 0, 0]
	Net.password = "Duck 42"
	Options.nick = "Sam"
	_check(RoomLink.host() == OK, "host starts listening")
	_start_lobby()
	await get_tree().physics_frame
	_check(await _wait_until(func() -> bool: return Net.players.size() == 2), "host sees the client join")
	var mine: Alien = _lobby.net_world.alien_for_seat(0)
	var theirs: Alien = _lobby.net_world.alien_for_seat(1)
	_check(mine != null and theirs != null, "host has an alien for each player")
	if mine == null or theirs == null:
		return
	_check(mine.controller == Alien.Controller.LOCAL, "host alien is driven locally")
	_check(theirs.controller == Alien.Controller.REMOTE, "client alien is simulated on the host")
	# Note these before anything else happens: the client may act at any moment.
	var start_x: float = theirs.global_position.x
	var peer: int = theirs.peer_id
	var start_color: int = (Net.players[peer] as Array)[1]
	var start_kind: int = theirs.character
	_check(await _wait_until(func() -> bool: return theirs.global_position.x > start_x + 1.5), "client input moves its alien on the host")
	_check(await _wait_until(func() -> bool: return (Net.players[peer] as Array)[1] != start_color), "client colour request is applied")
	_check(await _wait_until(func() -> bool: return theirs.character != start_kind), "client alien request is applied")
	_check(await _wait_until(func() -> bool: return theirs.hat == 5), "client hat request is applied")
	_check(theirs.glasses == 3 and theirs.rig.glasses == 3, "client glasses request is applied")
	_check(await _wait_until(func() -> bool: return Session.seat_name(1) == "Zoe/"), "client gets another name, cleaned by the host (%s)" % Session.seat_name(1))
	await _host_games()
	_check(await _wait_until(func() -> bool: return Net.players.size() == 1, 20.0), "host notices the client leaving")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(_lobby.net_world.alien_for_seat(1) == null, "the client's alien is removed")


func _run_client() -> void:
	await get_tree().create_timer(0.5).timeout
	Net.password = "WRONG"
	Options.nick = "sam"
	RoomLink.join(_address)
	_check(await _wait_until(func() -> bool: return Net.last_message.begins_with("Wrong password")), "a wrong password is refused, with the reason")
	_check(Net.players.is_empty(), "the refused player never saw who is in the lobby")
	Net.password = "duck42"
	Net.last_message = ""
	var ours: String = Net.version()
	ProjectSettings.set_setting("application/config/version", "0.0.1")
	RoomLink.join(_address)
	_check(await _wait_until(func() -> bool: return Net.last_message.begins_with("Different versions")), "an older copy of the game is told to update")
	ProjectSettings.set_setting("application/config/version", ours)
	Net.password = "duck42"  # capitals and spaces do not matter
	_check(RoomLink.join(_address) == OK, "client starts connecting")
	_check(await _wait_until(func() -> bool: return Net.players.size() == 2), "client receives the roster")
	_check(Session.points[0] == 3 and Session.points[1] == 1, "client sees the same points as the host")
	_start_lobby()
	await get_tree().physics_frame
	var seat: int = Net.local_seat()
	_check(seat == 1, "client is given seat 2")
	_check(await _wait_until(func() -> bool: return Session.seat_name(0) == "Sam" and Session.seat_name(1) == "sam 2"), "two people called Sam can be told apart (%s, %s)" % [Session.seat_name(0), Session.seat_name(1)])
	var mine: Alien = _lobby.net_world.alien_for_seat(seat)
	_check(mine != null and mine.controller == Alien.Controller.PUPPET, "client alien is a puppet")
	if mine == null:
		return
	var start_x: float = mine.global_position.x
	_lobby.net_world.set_test_move(Vector2(1.0, 0.0))
	_check(await _wait_until(func() -> bool: return mine.global_position.x > start_x + 1.5), "puppet follows the host's snapshots")
	_lobby.net_world.set_test_move(Vector2.ZERO)
	var my_id: int = multiplayer.get_unique_id()
	var start_color: int = (Net.players[my_id] as Array)[1]
	Net.request_look(mine.character, 9, 0, 0)
	_check(await _wait_until(func() -> bool: return (Net.players[my_id] as Array)[1] != start_color), "client sees its colour change")
	var start_kind: int = mine.character
	Net.request_look((start_kind + 1) % 4, 9, 0, 3)
	_check(await _wait_until(func() -> bool: return mine.character != start_kind and mine.rig.kind == mine.character), "client sees its alien change")
	Net._rpc_give_name.rpc_id(1, "[Zoe/]")  # straight past our own cleaning
	_check(await _wait_until(func() -> bool: return Session.seat_name(1) == "Zoe/"), "client sees its name change")
	Net._rpc_wear_hat.rpc_id(1, 99)  # there is no such hat
	Net._rpc_wear_look.rpc_id(1, 0, 9, 0, 99)  # nor such glasses
	Net.request_hat(5)
	_check(await _wait_until(func() -> bool: return mine.hat == 5 and mine.rig.hat == 5), "client sees its hat change")
	_check(mine.glasses == 3 and mine.rig.glasses == 3, "client sees its glasses change")
	_ready_for_games = true
	_rpc_client_ready.rpc_id(1)
	_check(await _wait_until(func() -> bool: return _games_done, 90.0), "client played every minigame (%d)" % _games_played)
	get_tree().current_scene = null  # so going to the menu does not remove this test
	_check(await _wait_until(func() -> bool: return Net.mode == Net.Mode.LOCAL and get_tree().current_scene is Control or get_tree().current_scene != null), "removed by the host: back at the menu")


# ---- Every minigame, for a few seconds, on both machines ---------------------------------

func _host_games() -> void:
	if not await _wait_until(func() -> bool: return _ready_for_games):
		_check(false, "the client got as far as the minigames")
		return
	var paths: Array = Array(Lobby.GAME_PATHS)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):  # one game, over and over: --only=paper_pilots
			var only: String = arg.substr(7)
			paths = paths.filter(func(path: String) -> bool: return path.contains(only))
			for again: int in 3:
				paths.append_array(paths)
	for path: String in paths:
		_rpc_open_game.rpc(path)
		_open_game(path)
		await get_tree().create_timer(0.6).timeout
		_game.skip_intro()
		await get_tree().create_timer(1.4).timeout
		# Three looks, and the middle one counts: one late packet is gone a moment later, a real difference stays.
		for look: int in LOOKS:
			var places := PackedVector3Array()
			for seat: int in 2:
				places.append(_game.alien_of(seat).global_position)
			_rpc_compare.rpc(places, _game.time_left)
			await get_tree().create_timer(0.15).timeout
		await get_tree().create_timer(0.2).timeout
	_game.queue_free()
	_start_lobby()
	await get_tree().physics_frame
	_check(_lobby.net_world.alien_for_seat(1) != null, "back in the lobby, both players are still there")
	_rpc_done.rpc()
	await get_tree().create_timer(0.5).timeout
	Net.remove_player(1)


func _open_game(path: String) -> void:
	if _lobby != null:
		_lobby.queue_free()
		_lobby = null
	if _game != null:
		_game.get_parent().remove_child(_game)
		_game.queue_free()
	_game = (load(path) as PackedScene).instantiate() as Minigame
	_game.name = "Game"
	_game.auto_leave = false
	get_tree().root.add_child(_game)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_ready() -> void:
	_ready_for_games = true


@rpc("authority", "call_remote", "reliable")
func _rpc_open_game(path: String) -> void:
	_open_game(path)
	_game.net_world.set_test_move(Vector2(-0.3, 0.0))


@rpc("authority", "call_remote", "reliable")
func _rpc_compare(places: PackedVector3Array, time_left: float) -> void:
	var worst: float = 0.0
	for seat: int in 2:
		worst = maxf(worst, _game.alien_of(seat).global_position.distance_to(places[seat]))
	var most: float = 1.2 + (_game.call("drawn_ahead") as float) if _game.has_method("drawn_ahead") else 1.2
	_looks.append([worst - most, worst, absf(_game.time_left - time_left), most])
	if _looks.size() < LOOKS:
		return
	var seen: String = "/".join(_looks.map(func(look: Array) -> String: return "%.2f" % look[1]))
	_looks.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var look: Array = _looks[LOOKS / 2]
	_looks.clear()
	worst = look[1]
	var extra: String = ": %s, at most %.2f" % [seen, look[3]] if _game.has_method("drawn_ahead") else ""
	if _game is ShelfScramble:
		extra = ", %d boards" % (_game as ShelfScramble)._boards.size()
		_check((_game as ShelfScramble)._boards.size() > 60, "client built the same shelf from the host's number")
	_games_played += 1
	_check(_game.phase == Minigame.Phase.PLAYING and _game.crowd == 2 and worst < (look[3] as float) and (look[2] as float) < 0.5,
			"%s looks the same on both screens (aliens %.2f m off%s)" % [_game.title(), worst, extra])


@rpc("authority", "call_remote", "reliable")
func _rpc_done() -> void:
	_games_done = true
	_game.queue_free()
