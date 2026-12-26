extends "res://tests/net_flow.gd"
## Online evenings where everything goes wrong. Run by tests/run_net_chaos.sh. Every copy presses random
## buttons all the time. A role is one kind of person:
##   host      starts game after game, and checks that the others are still there
##   friend    a normal friend
##   quitter   leaves in every game (before GO, while playing, at the results), knocks while it runs, comes back
##   nasty     sends rubbish: impossible numbers, endless words, messages only a host may send
##   victim    its program is killed in the first game (nobody says goodbye)
##   lonely    the host vanishes in the middle of a game: is this friend back in the menu, with a reason?
##   diehost   the host for that: --how=quit leaves politely, --how=kill just stops

const BOARDS: PackedStringArray = ["big_little_house", "great_bedroom"]

var _how: String = "quit"
var _join_port: int = 0
var _seed: int = 1
var _fuzz: bool = true
var _first_ids: Array = []
var _clock: float = 0.0
var _dice := RandomNumberGenerator.new()
var _looked: int = 0
var _held_back: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--how="):
			_how = arg.substr(6)
		elif arg.begins_with("--join-port="):
			_join_port = int(arg.substr(12))
		elif arg.begins_with("--seed="):
			_seed = int(arg.substr(7))
	super()
	_dice.seed = _seed + hash(_role)
	Options.rounds = 2
	seed(_dice.seed)


func _run_role() -> void:
	match _role:
		"host":
			await _host()
		"diehost":
			await _die_as_host()
		"lonely":
			await _lonely()
		_:
			await _friend()


# ---- Random buttons, for everybody ----------------------------------------------------------

func _physics_process(delta: float) -> void:
	_clock -= delta
	if not _fuzz or _clock > 0.0:
		return
	_clock = _dice.randf_range(0.05, 0.3)
	var scene: Node = get_tree().current_scene
	var world: NetWorld = scene.get("net_world") as NetWorld if scene is Lobby or scene is Minigame else null
	if world == null or not world.is_inside_tree():
		return
	var move: Vector2 = Vector2.from_angle(_dice.randf() * TAU) * _dice.randf_range(0.0, 1.0)
	var action: String = NetWorld.ACTIONS[_dice.randi() % NetWorld.ACTIONS.size()]
	if Net.mode == Net.Mode.HOST:
		var mine: Alien = world.alien_for_seat(0)
		if mine != null and scene is Minigame:  # in the lobby the host's walk would open the list of games
			mine.queue_action(action)
			for side: String in ["left", "right", "up", "down"]:
				if _dice.randf() < 0.4:
					Input.action_press(PlayerInput.action_name(0, side))
				else:
					Input.action_release(PlayerInput.action_name(0, side))
	elif Net.mode == Net.Mode.CLIENT and Net.is_online_ready() and Net.players.has(multiplayer.get_unique_id()):
		world.set_test_move(move)
		world.send_action(action)
		if _dice.randf() < 0.3:
			world.send_answer(_dice.randf())
		if _role == "nasty":
			_send_rubbish(world)


func _send_rubbish(world: NetWorld) -> void:
	match _dice.randi() % 10:
		0:
			Net._rpc_move.rpc_id(1, world.tag, 9000000000000, -9000000000000)
		1:
			Net.rpc_id(1, "_rpc_move", world.tag, NAN, INF)
		2:
			Net.rpc_id(1, "_rpc_action", world.tag, "x".repeat(4000))
		3:
			Net._rpc_action.rpc_id(1, world.tag, 12345)
			Net._rpc_action.rpc_id(1, world.tag, -5)
		9:
			for press: int in 60:
				world.send_answer(0.6)
		4:
			for press: int in 60:
				world.send_action("shove")
		5:
			(multiplayer as SceneMultiplayer).send_bytes(PackedByteArray([1, 2, 3, 250, 0, 9]), 1)
		6:
			Net._rpc_cycle_color.rpc_id(1)
			Net._rpc_cycle_character.rpc_id(1)
			Net._rpc_wear_hat.rpc_id(1, _dice.randi_range(-2, 40))
			Net._rpc_wear_look.rpc_id(1, _dice.randi_range(-2, 12), _dice.randi_range(-2, 14), _dice.randi_range(-2, 40), _dice.randi_range(-2, 40))
			Net._rpc_give_name.rpc_id(1, "[color=red]".repeat(_dice.randi_range(0, 3000)))
		7:
			Net.rpc_id(1, "_rpc_move")
		8:
			# Only the host may send these. The host must not even blink.
			Net._rpc_load_scene.rpc_id(1, "res://scenes/menu.tscn")
			Net._rpc_results.rpc_id(1, world.tag, [], "")
			Net._rpc_snapshot.rpc_id(1, world.tag, PackedByteArray([1, 2, 3]))


# ---- Host -----------------------------------------------------------------------------------

## Does the network layer throw away what may get lost? See Net._never_hold_back.
func _process(_delta: float) -> void:
	var direct := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if _role != "host" or Net.mode != Net.Mode.HOST or direct == null:
		return
	for id: int in multiplayer.get_peers():
		var peer: ENetPacketPeer = direct.get_peer(id)
		if peer != null:
			_looked += 1
			if peer.get_statistic(ENetPacketPeer.PEER_PACKET_THROTTLE) < ENetPacketPeer.PACKET_THROTTLE_SCALE / 2.0:
				_held_back += 1


func _host() -> void:
	_check(RoomLink.host() == OK, "hosting")
	get_tree().change_scene_to_file(Minigame.LOBBY_PATH)
	_check(await _wait_until(_all_here), "everybody is in the lobby")
	for cpu: int in _cpus:
		Net.add_cpu()
	_first_ids = Net.players.keys()
	for index: int in _games.size():
		var file: String = _games[index]
		await get_tree().create_timer(_dice.randf_range(0.0, 0.4)).timeout
		var lobby := get_tree().current_scene as Lobby
		if lobby == null:
			_check(false, "%s: still in a lobby" % file)
			return
		lobby._start(_path_of(file), false)
		_check(await _wait_until(_game_is.bind(file)), "%s starts" % file)
		if BOARDS.has(file):
			await _hurry_through_board(file)
			_check(await _wait_until(_all_here, 40.0), "the board: everybody is back in the lobby (%d of %d)" % [Net.people(), _friends + 1])
			continue
		var game := get_tree().current_scene as Minigame
		if game == null:
			return
		await get_tree().create_timer(0.7).timeout
		var fair: Array[bool] = [false]
		game.finished.connect(func(rows: Array) -> void: fair[0] = not rows.is_empty() and rows.size() == game.seats().size())
		game.skip_intro()
		await get_tree().create_timer(3.4).timeout
		if game.phase == Minigame.Phase.PLAYING:
			game.time_left = 0.0
		_check(await _wait_until(func() -> bool: return game.phase == Minigame.Phase.FINISHED, 5.0), "%s: has an end" % file)
		_check(fair[0], "%s: results for exactly those who were left" % file)
		await get_tree().create_timer(0.9).timeout
		if index % 3 == 2:
			game.time_left = 0.0  # the normal way back
		else:
			game._to_lobby()
		if index == 0 and _how == "wait-new":
			var before: Array = _first_ids
			_check(await _wait_until(func() -> bool: return _all_here() and Net.players.keys().any(func(id: int) -> bool: return not before.has(id)), 40.0),
					"whoever crashed is gone, and is let in again")
			await get_tree().create_timer(1.0).timeout
		_check(await _wait_until(_all_here), "%s: everybody is back in the lobby (%d of %d)" % [file, Net.people(), _friends + 1])
	_check(_held_back <= _looked / 50, "nothing is held back on purpose (%d of %d looks)" % [_held_back, _looked])
	# Everybody else sees the lobby a little later than we do. Whoever just came back must still hear that they are in.
	await get_tree().create_timer(2.0).timeout


func _path_of(file: String) -> String:
	return "res://scenes/board/%s.tscn" % file if BOARDS.has(file) else "res://scenes/minigames/%s.tscn" % file


## A whole board match, two rounds and their minigames, every stage as short as it can be while people come and go.
func _hurry_through_board(file: String) -> void:
	var stages: Dictionary = {}
	var played: Dictionary = {}
	var until: int = Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < until and not _in_lobby():
		var game := get_tree().current_scene as Minigame
		if game != null and game.built:
			if game.phase == Minigame.Phase.GUIDE or game.phase == Minigame.Phase.INTRO:
				await get_tree().create_timer(0.4).timeout
				if is_instance_valid(game) and game.phase != Minigame.Phase.PLAYING:
					game.skip_intro()
			elif game is BoardGame and game.phase == Minigame.Phase.PLAYING:
				var board := game as BoardGame
				stages[board.stage] = true
				if board.stage == BoardGame.Stage.RUN:
					board.cat_awake = true
					for seat: int in board.seats():
						board.steps[seat] = maxi(board.steps[seat], 1)
						board.marbles[seat] = maxi(board.marbles[seat], 10)
						if board.gadgets[seat] == BoardGame.Gadget.NONE:
							board.gadgets[seat] = _dice.randi_range(1, 5)
					board.stage_left = minf(board.stage_left, BoardGame.CAT_TIMES[1])
				else:
					board.stage_left = minf(board.stage_left, 3.5 if board.stage == BoardGame.Stage.LAUNCH else 0.8)
			elif game is TrekBoard and game.phase == Minigame.Phase.PLAYING:
				var trek := game as TrekBoard
				stages[trek.turns.state] = true
				trek.data.walk_speed = 1.0  # at the real speed two rounds take longer than this test has
				for seat: int in trek.here():
					trek.coins[seat] = maxi(trek.coins[seat], 25)
					if trek.items[seat].is_empty():
						trek.give_item(seat, _dice.randi_range(0, trek.data.items.size() - 1))
				if trek.turns.state != TurnManager.State.WALK:
					trek.turns.left = minf(trek.turns.left, 2.5 if trek.turns.state == TurnManager.State.LAUNCH else 0.35)
			elif not game.is_board() and game.phase == Minigame.Phase.PLAYING:
				played[game.scene_file_path] = true
				await get_tree().create_timer(1.2).timeout
				if is_instance_valid(game) and game.phase == Minigame.Phase.PLAYING:
					game.time_left = 0.0
			elif game.phase == Minigame.Phase.FINISHED:
				game.time_left = minf(game.time_left, 1.0)
		await get_tree().process_frame
	_check(_in_lobby() and not BoardMatch.running, "the board: it comes to an end")
	if _friends > 1:  # with enough people left it is played to its end
		_check(stages.has(BoardGame.Stage.LAUNCH if file == BOARDS[0] else TurnManager.State.LAUNCH) and played.size() == 2, "the board: two minigames and a launch (%s, %s)" % [stages.keys(), played.size()])


func _all_here() -> bool:
	return get_tree().current_scene is Lobby and Net.people() == _friends + 1 \
			and (get_tree().current_scene as Lobby).get_aliens().size() == _friends + 1 + Net.cpu_seats().size()


func _game_is(file: String) -> bool:
	var game := get_tree().current_scene as Minigame
	return game != null and game.built and game.scene_file_path.get_file().get_basename() == file


func _die_as_host() -> void:
	RoomLink.host()
	get_tree().change_scene_to_file(Minigame.LOBBY_PATH)
	_check(await _wait_until(_all_here), "everybody is in the lobby")
	(get_tree().current_scene as Lobby)._start(_path_of(_games[0]), false)
	await _wait_until(_game_is.bind(_games[0]))
	(get_tree().current_scene as Minigame).skip_intro()
	await get_tree().create_timer(4.0).timeout  # a busy PC needs a moment to load the game on the other side
	if _how == "kill":
		print("[diehost] RESULT: ALL PASSED")
		OS.kill(OS.get_process_id())
	else:
		Net.leave()


# ---- Friends --------------------------------------------------------------------------------

## Keeps knocking until the host lets us in. True when we are in.
func _get_in(limit: float = PATIENCE) -> bool:
	var until: int = Time.get_ticks_msec() + int(limit * 1000.0)
	while Time.get_ticks_msec() < until:
		Net.last_message = ""
		if _join_port > 0:
			Net.port = _join_port
		RoomLink.join("127.0.0.1")
		await _wait_until(func() -> bool: return not Net.last_message.is_empty() or Net.is_online_ready() and Net.players.has(multiplayer.get_unique_id()), 6.0)
		if Net.mode == Net.Mode.CLIENT and Net.players.has(multiplayer.get_unique_id()):
			if get_tree().current_scene == null or not get_tree().current_scene is Lobby:
				get_tree().change_scene_to_file(Minigame.LOBBY_PATH)
			return true
		await get_tree().create_timer(0.35).timeout
	return false


func _friend() -> void:
	await get_tree().create_timer(0.5).timeout
	_check(await _get_in(50.0), "let in")
	var left: int = 0
	var seen: PackedStringArray = []
	get_tree().scene_changed.connect(func() -> void: seen.append(get_tree().current_scene.scene_file_path.get_file().get_basename()))
	for index: int in _games.size():
		var file: String = _games[index]
		if not await _wait_until(_game_is.bind(file), 60.0):
			_check(false, "%s starts here too (now in %s, %s), saw %s" % [file, get_tree().current_scene, Net.last_message, ", ".join(seen)])
			return
		if _role == "victim" and index == 0 and _how == "kill":
			await get_tree().create_timer(1.6).timeout
			OS.kill(OS.get_process_id())
		if _role == "quitter":
			var game := get_tree().current_scene as Minigame
			var moment: int = (index + _seed) % 3
			var since: int = Time.get_ticks_msec()
			if moment == 1:
				await _wait_until(func() -> bool: return not is_instance_valid(game) or game.phase in [Minigame.Phase.PLAYING, Minigame.Phase.FINISHED])
				print("[quitter] %s: GO came %d ms after it was built here" % [file, Time.get_ticks_msec() - since])
				await get_tree().create_timer(1.0 + _dice.randf()).timeout
			elif moment == 2:
				await _wait_until(_at_results, 80.0 if BOARDS.has(file) else PATIENCE)
			var in_between: bool = BOARDS.has(file) and get_tree().current_scene is Minigame  # a board makes way for a minigame
			if not is_instance_valid(game) and not in_between:  # so slow that this game is over already: leaving now would miss the next one
				print("[quitter] %s was over before I could leave" % file)
				continue
			left += 1
			Net._back_to_menu("I left")
			await get_tree().process_frame
			await get_tree().process_frame
			_check(await _get_in(70.0 if BOARDS.has(file) else PATIENCE), "%s: left (%s) and came back" % [file, ["before GO", "while playing", "at the results"][moment]])
		# On a bad connection "to the lobby" and "to the next game" can arrive together: then there is no lobby to see.
		elif not await _wait_until(func() -> bool: return _in_lobby() or index + 1 < _games.size() and _game_is(_games[index + 1]), 80.0 if BOARDS.has(file) else PATIENCE):
			_check(false, "%s: back in the lobby" % file)
			return
	if _role == "quitter":
		_check(left >= maxi(_games.size() - 1, 1), "left and came back in %d of %d games" % [left, _games.size()])
	_check(true, "all %d games survived" % _games.size())
	await _wait_until(func() -> bool: return Net.mode == Net.Mode.LOCAL, 40.0)


## The results of whatever is on now (between two rounds of a board that is a minigame), or it is all over.
func _at_results() -> bool:
	var now := get_tree().current_scene as Minigame
	return _in_lobby() or now != null and now.phase == Minigame.Phase.FINISHED


func _lonely() -> void:
	await get_tree().create_timer(0.5).timeout
	_check(await _get_in(), "let in")
	_check(await _wait_until(_game_is.bind(_games[0])), "the game starts")
	var began: int = Time.get_ticks_msec()
	_check(await _wait_until(func() -> bool: return get_tree().current_scene is Menu and Net.mode == Net.Mode.LOCAL, 30.0), "the host is gone: back in the menu")
	print("[lonely] that took %.1f s after the start of the game" % (float(Time.get_ticks_msec() - began) / 1000.0))
	_check((get_tree().current_scene as Menu)._status.text.contains("host"), "and it says why")
