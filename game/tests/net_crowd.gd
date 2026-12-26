extends Node
## A full lobby: one host and seven clients play every minigame for a moment, and a ninth is turned away.
## It begins with seven computer players; each friend who comes in takes the place of one.
## tests/run_net_crowd.sh starts them all. Every copy prints PASS/FAIL lines.

const TEST_PORT: int = 24997
const PLAYERS: int = PlayerInput.MAX_PLAYERS

var _failures: int = 0
var _role: String = "host"
var _game: Minigame
var _done: bool = false
var _played: int = 0
var _worst_text: String = ""
var _all_text: String = ""
var _off: int = 0


func _ready() -> void:
	Options.use_file = false
	Options.skipped = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			_role = arg.substr(7)
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	print("[%s] %s  %s" % [_role, "PASS" if condition else "FAIL", label])
	if not condition:
		_failures += 1


func _wait_until(condition: Callable, timeout: float) -> bool:
	var waited: float = 0.0
	while waited < timeout and not condition.call():
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
	return condition.call()


func _run() -> void:
	Net.port = TEST_PORT
	Net.password = "FULL8"
	if _role == "host":
		await _run_host()
	elif _role == "ninth":
		RoomLink.join("127.0.0.1")
		_check(await _wait_until(func() -> bool: return Net.last_message.contains("full"), 10.0), "a ninth player is told the lobby is full (%s)" % Net.last_message)
	else:
		RoomLink.join("127.0.0.1")
		_check(await _wait_until(func() -> bool: return Net.people() == PLAYERS, 25.0), "sees all %d players" % PLAYERS)
		await _wait_until(func() -> bool: return _done, 80.0)
		_check(_played == Lobby.GAME_PATHS.size() and _off == 0, "all %d minigames look the same as at the host's (%d off%s)" % [_played, _off, _worst_text])
	print("[%s] RESULT: %s" % [_role, "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures])
	Net.leave()
	get_tree().quit(_failures)


func _run_host() -> void:
	_check(RoomLink.host() == OK, "host starts listening")
	Net.joinable = true
	while Net.add_cpu():
		pass
	_check(Net.players.size() == PLAYERS and Net.cpu_seats().size() == PLAYERS - 1, "computer players fill the lobby")
	_check(await _wait_until(func() -> bool: return Net.people() == PLAYERS, 25.0), "%d people joined, each took the place of a computer player" % Net.people())
	var seats: Array[int] = []
	var colors: Array[int] = []
	for entry: Array in Net.players.values():
		if not seats.has(entry[0] as int):
			seats.append(entry[0] as int)
		if not colors.has(entry[1] as int):
			colors.append(entry[1] as int)
	_check(seats.size() == PLAYERS and colors.size() == PLAYERS, "everybody has an own seat and an own colour")
	await get_tree().create_timer(2.5).timeout  # the ninth knocks now
	_check(Net.people() == PLAYERS and Net.players.size() == PLAYERS, "still %d after the ninth" % PLAYERS)
	var direct := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var messages: int = 0
	var most: float = 0.0
	var most_in: String = ""
	for path: String in Lobby.GAME_PATHS:
		_rpc_open.rpc(path)
		_open(path)
		await get_tree().create_timer(0.7).timeout
		_game.skip_intro()
		_bytes_out(direct)
		messages -= Net.room.sent_messages if Net.room != null else 0
		var began: int = Time.get_ticks_msec()
		await get_tree().create_timer(1.3).timeout
		var sent: float = _bytes_out(direct) * 8.0 / float(Time.get_ticks_msec() - began) / 1000.0
		messages += Net.room.sent_messages if Net.room != null else 0
		_all_text += "%s %.2f, " % [_game.title(), sent]
		if sent > most:
			most = sent
			most_in = _game.title()
		var places := PackedVector3Array()
		for seat: int in PLAYERS:
			places.append(_place_of(seat))
		_rpc_compare.rpc(places)
		await get_tree().create_timer(0.2).timeout
	print("[host] most data out: %.2f Mbit/s in %s, for %d friends" % [most, most_in, PLAYERS - 1])
	print("[host] most data out, per game: " + _all_text)
	if Net.room != null:
		print("[host] messages out: %.0f a second" % (messages / 1.3 / Lobby.GAME_PATHS.size()))
	_check(most < 6.0, "a normal home connection can host eight")
	_rpc_done.rpc()
	await get_tree().create_timer(1.0).timeout


## Sent since the last time we asked.
func _bytes_out(direct: ENetMultiplayerPeer) -> float:
	if direct != null:
		return direct.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
	var sent: int = Net.room.sent_bytes
	Net.room.sent_bytes = 0
	return sent


func _open(path: String) -> void:
	if _game != null:
		_game.get_parent().remove_child(_game)
		_game.queue_free()
	_game = (load(path) as PackedScene).instantiate() as Minigame
	_game.name = "Game"
	_game.auto_leave = false
	get_tree().root.add_child(_game)


@rpc("authority", "call_remote", "reliable")
func _rpc_open(path: String) -> void:
	_open(path)
	_game.net_world.set_test_move(Vector2.from_angle(TAU * float(Net.local_seat()) / float(PLAYERS)) * 0.25)


## A game that draws things elsewhere on every screen, on purpose, says itself where they really are.
func _place_of(seat: int) -> Vector3:
	return _game.call("true_place", seat) if _game.has_method("true_place") else _game.alien_of(seat).global_position


@rpc("authority", "call_remote", "reliable")
func _rpc_compare(places: PackedVector3Array) -> void:
	var worst: float = 0.0
	for seat: int in PLAYERS:
		var alien: Alien = _game.alien_of(seat)
		var off: float = 99.0 if alien == null else _place_of(seat).distance_to(places[seat])
		# Our own ride never stops and is drawn one trip ahead of the host, on purpose. All others must be where they are.
		if _game is SlipperDerby and alien != null and alien.is_mine():
			off -= Vector2(alien.velocity.x, alien.velocity.z).length() * minf(float(Net.stats.trip_ms()) / 1000.0, 0.2)
		worst = maxf(worst, off)
	if _game is SlipperDerby:
		var own: Alien = _game.alien_of(Net.local_seat())
		var fast: float = Vector2(own.velocity.x, own.velocity.z).length()
		print("[%s] rides %.2f m off, own ride %.2f m at %.1f m a second, trip %d ms" % [_role, worst, own.global_position.distance_to(places[Net.local_seat()]), fast, Net.stats.trip_ms()])
	if _game.has_method("drawn_ahead"):
		print("[%s] planes %.2f m off, drawn %.2f m ahead, trip %d ms" % [_role, worst, _game.call("drawn_ahead") as float, Net.stats.trip_ms()])
	_played += 1
	# Planes are drawn one trip further than the host said, on purpose: that far they may differ.
	var allowed: float = 1.5 + (_game.call("drawn_ahead") as float) if _game.has_method("drawn_ahead") else 1.5
	if worst > allowed or _game.crowd != PLAYERS or _game.phase != Minigame.Phase.PLAYING:
		_off += 1
		_worst_text += ", %s %.2f m" % [_game.title(), worst] + (" (%.2f m allowed)" % allowed)


@rpc("authority", "call_remote", "reliable")
func _rpc_done() -> void:
	_done = true
