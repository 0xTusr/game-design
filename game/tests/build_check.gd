extends Node
## Plays against a built game: joins one that is hosting, or (with --role=host) hosts for one that joins.
## tools/build.sh runs both.
##   godot --headless --path game res://tests/build_check.tscn -- --address=127.0.0.1 --word=PASSWORD

var _failures: int = 0


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	print("%s  %s" % ["PASS" if condition else "FAIL", label])
	_failures += int(not condition)


func _wait_until(condition: Callable) -> bool:
	for tick: int in 100:
		if condition.call():
			return true
		await get_tree().create_timer(0.1).timeout
	return false


func _run() -> void:
	var address: String = "127.0.0.1"
	var hosting: bool = OS.get_cmdline_user_args().has("--role=host")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--address="):
			address = arg.substr(10)
		elif arg.begins_with("--word="):
			Net.password = arg.substr(7)
	if hosting:
		Net.host_game()
	else:
		Net.join_game(address)
		_check(await _wait_until(func() -> bool: return Net.players.size() == 2), "the built game lets a friend in (%s)" % Net.last_message)
	var lobby := (load("res://scenes/lobby/lobby.tscn") as PackedScene).instantiate() as Lobby
	get_tree().root.add_child(lobby)
	if hosting:
		_check(await _wait_until(func() -> bool: return Net.players.size() == 2 and lobby.net_world.alien_for_seat(1) != null), "the built game can join")
		await get_tree().create_timer(2.0).timeout
		_check(Net.players.size() == 2, "and it stays connected")
		_done()
		return
	await get_tree().create_timer(1.0).timeout
	var mine: Alien = lobby.net_world.alien_for_seat(Net.local_seat())
	_check(mine != null, "the friend has an alien")
	if mine != null:
		var start_x: float = mine.global_position.x
		lobby.net_world.set_test_move(Vector2(1.0, 0.0))
		_check(await _wait_until(func() -> bool: return mine.global_position.x > start_x + 1.5), "the built game moves the friend's alien")
	_done()


func _done() -> void:
	print("RESULT: %s" % ("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures))
	Net.leave()
	get_tree().quit(_failures)
