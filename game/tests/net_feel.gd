extends "res://tests/net_flow.gd"
## How online play FEELS for a friend, on a slow connection: after turning the stick, how long until your own alien
## goes the other way on your own screen, and how much does it have to be put right afterwards?
## Run by tests/run_net_feel.sh. --as-before: without OwnSteps, to compare.

var _join_port: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--join-port="):
			_join_port = int(arg.substr(12))
	OwnSteps.wanted = not OS.get_cmdline_user_args().has("--as-before")
	super()


func _host() -> void:
	_check(RoomLink.host() == OK, "hosting")
	get_tree().change_scene_to_file(Minigame.LOBBY_PATH)
	_check(await _wait_until(func() -> bool: return _in_lobby() and Net.people() == 2), "the friend is here")
	await get_tree().create_timer(1.5).timeout  # until they are in the lobby themselves
	for file: String in _games:
		(get_tree().current_scene as Lobby)._start("res://scenes/minigames/%s.tscn" % file, false)
		_check(await _wait_until(func() -> bool: return _in_game(file)), "%s starts" % file)
		var game := get_tree().current_scene as Minigame
		await get_tree().create_timer(0.7).timeout
		game.skip_intro()
		await _wait_until(func() -> bool: return game.phase == Minigame.Phase.PLAYING)
		var until: int = Time.get_ticks_msec() + 7000
		while Time.get_ticks_msec() < until and game.phase == Minigame.Phase.PLAYING:
			await get_tree().process_frame
		game._to_lobby()
		await _wait_until(_in_lobby)
		await get_tree().create_timer(0.3).timeout
	Net.leave()
	await get_tree().create_timer(0.5).timeout


func _friend() -> void:
	if _join_port > 0:
		Net.port = _join_port
	await get_tree().create_timer(1.5).timeout
	RoomLink.join("127.0.0.1")
	_check(await _wait_until(func() -> bool: return Net.players.has(multiplayer.get_unique_id())), "let in")
	get_tree().change_scene_to_file(Minigame.LOBBY_PATH)
	for file: String in _games:
		if not await _wait_until(func() -> bool: return _in_game(file) and (get_tree().current_scene as Minigame).phase == Minigame.Phase.PLAYING):
			_check(false, "%s starts here" % file)
			return
		await _measure(file, get_tree().current_scene as Minigame)
		await _wait_until(func() -> bool: return Net.mode == Net.Mode.LOCAL or not _in_game(file))
	var words: String = Net.stats.report()
	_check(words.contains("P2 ") and Net.stats.trip_ms() > 0, "the connection report has numbers (%d ms to the host and back, %d rows)" % [Net.stats.trip_ms(), Net.stats.rows.size()])
	if OS.get_cmdline_user_args().has("--show"):
		print(words)


func _measure(file: String, game: Minigame) -> void:
	var alien: Alien = game.my_alien()
	var waits: Array[float] = []
	var jumps: int = 0
	var gone: float = 0.0
	alien.take_corrected()
	var corrected: float = 0.0
	var way: Vector2 = Vector2.RIGHT
	var turned: int = 0
	var seen: bool = true
	var last: Vector3 = alien.global_position
	var until: int = Time.get_ticks_msec() + 5000
	var next_turn: int = 0
	var turns: int = 0
	var usual: float = 0.0  # metres a step
	while Time.get_ticks_msec() < until and is_instance_valid(game) and game.is_inside_tree() and game.phase == Minigame.Phase.PLAYING and is_instance_valid(alien):
		var now: int = Time.get_ticks_msec()
		if now >= next_turn:
			next_turn = now + 550
			way = -way if turns % 4 != 3 else way.orthogonal()
			turns += 1
			game.net_world.set_test_move(way)
			turned = now
			seen = not alien.heard_free()
			if turns % 5 == 0:
				game.net_world.send_action("lunge")
			elif turns % 5 == 2:
				game.net_world.send_action("jump")
		await get_tree().physics_frame
		if not is_instance_valid(alien) or not alien.is_inside_tree():
			break
		var step: Vector3 = alien.global_position - last
		last = alien.global_position
		var flat := Vector2(step.x, step.z)
		gone += minf(flat.length(), 1.0)
		usual = lerpf(usual, flat.length(), 0.1)
		if flat.length() > maxf(0.45, usual * 3.4):  # a boat does 0.25 m a step, and now and then we only see every second or third
			jumps += 1
		if not seen and flat.dot(way) * 60.0 > 1.0:
			seen = true
			waits.append(float(Time.get_ticks_msec() - turned))
	corrected = alien.take_corrected() if is_instance_valid(alien) else 0.0
	waits.sort()
	print("FEEL %-16s turn seen after %4.0f ms (%d turns)   walked %4.1f m, put right %4.1f m, leaps %d" % [
			file, waits[waits.size() / 2] if not waits.is_empty() else -1.0, waits.size(), gone, corrected, jumps])
