extends Node
## Headless smoke test: movement and shoving, colours, ranking, the lobby pads,
## and the minigames' rules. It runs as a scene (not --script) so the Net autoload exists. Run:
##   godot --headless --path game res://tests/smoke_test.tscn

const LOBBY_SCENE: PackedScene = preload("res://scenes/lobby/lobby.tscn")
const SLICK_SCENE: PackedScene = preload("res://scenes/minigames/slick_rink.tscn")
const BATTERY_SCENE: PackedScene = preload("res://scenes/minigames/battery_thieves.tscn")
const TRACE_SCENE: PackedScene = preload("res://scenes/minigames/trace_race.tscn")

var _failures: int = 0
var _start_path: String = ""


func _ready() -> void:
	Options.use_file = false
	Options.nick = ""
	Options.skipped = []
	Options.set_players(1, 3)
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS  ", label)
	else:
		print("FAIL  ", label)
		_failures += 1


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _run() -> void:
	Session.player_count = 2
	Session.reset_points()
	# Parts that do not depend on each other: `--part=1` to `--part=6` (tests/run_smoke.sh runs all).
	var part: int = 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			part = arg.trim_prefix("--part=").to_int()
	if part in [0, 1]:
		_test_ranking()
		_test_colors()
		_test_brand()
		_test_guard()
		_test_web_pace()
		_test_pointer()
		await _test_invite()
		_test_cpu_level()
		await _test_lobby()
		await _test_slick_rink()
		await _test_tilt()
		await _test_battery_thieves()
		await _test_trace_race()
		await _test_bots()
		await _test_characters()
		await _test_controller()
		await _test_pause()
		await _test_menu_with_pad()
	if part in [0, 3]:
		await _test_board()
	if part in [0, 2]:
		await _test_moves()
		await _test_safe_moves()
		await _test_sock_bop()
		await _test_lava_carpet()
		await _test_shelf_scramble()
		await _test_slipper_derby()
		await _test_mix()
	if part in [0, 3]:
		await _test_laser_hop()
		await _test_bedroom_dash()
		await _test_biscuit_tower()
		await _test_snack_stack()
		await _test_card_flip()
		await _test_teams()
		_test_team_sizes()
		await _test_leavers()
		await _test_team_rules()
		await _test_hot_core()
		await _test_toy_traffic()
		await _test_brick_breach()
		await _test_tumble_room()
		await _test_clone_audit()
	if part in [0, 2]:
		await _test_guide()
		await _test_one_putt()
		await _test_big_catch()
		await _test_lights_out()
		await _test_bath_crossing()
		await _test_memory_maze()
		await _test_paper_pilots()
		await _test_own_steps()
	for third: int in 3:  # the most work, so three parts
		if part in [0, 4 + third]:
			await _test_every_crowd([[2, 3, 4], [5, 6], [7, 8]][third] as Array)
	if part in [0, 6]:
		await _test_high_tide()
		await _test_rollaway()
		await _test_blaster_coaster()
	print("RESULT: ", "ALL PASSED" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(_failures)


func _test_teams() -> void:
	Session.reset_points()
	var bots_before: int = Session.bot_count
	Session.bot_count = 0
	Options.team_games = ["sock_bop", "clone_audit"]
	var game := await _open_with("sock_bop", 4) as SockBop
	game.skip_intro()
	await _frames(3)
	_check(Teams.are_on() and Teams.members(0).size() == 2 and Teams.members(1).size() == 2, "teams: two against two (%s)" % Teams.sides)
	Teams.sides.assign({0: 0, 1: 0, 2: 1, 3: 1})
	await _frames(3)
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	_check(first._team_ring != null and game.sentences(game.rules()).size() == 4, "teams: a ring in the colour of the team, and rules that read a line at a time")
	_put(first, Vector3(0.0, 0.05, 2.0), Vector3.RIGHT)
	_put(second, Vector3(1.1, 0.05, 2.0), Vector3.BACK)
	_check(first._nearby_aliens(2.0, true).is_empty(), "teams: you cannot punch your own team")
	game.knock_out(game.alien_of(2))
	await _frames(2)
	_check(game.rest == Rounds.Rest.NONE, "teams: one of the others is still in")
	game.knock_out(game.alien_of(3))
	await _frames(2)
	_check(game.rest == Rounds.Rest.WINNER and game.wins[0] == 1 and game.wins[1] == 1 and game.wins[2] == 0, "teams: only one team left, the round is theirs, all of them")
	await _close(game)
	game = null
	var audit: Minigame = await _open_with("clone_audit", 4)
	_check(not Teams.are_on(), "teams: not in a game where nobody knows who is who")
	await _close(audit)
	Options.team_games = []
	Session.bot_count = bots_before
	Session.player_count = 2


func _test_ranking() -> void:
	var rows: Array = Minigame.rank({0: 5.0, 1: 9.0, 2: 5.0, 3: 1.0})
	_check(rows[0][0] == 1 and rows[0][2] == 1 and rows[0][3] == 6 and rows[1][3] == 3, "ranking: best score is 1st with 6 points, 3 more than 2nd")
	_check(rows[1][2] == 2 and rows[2][2] == 2, "ranking: equal scores share a rank")
	_check(rows[3][0] == 3 and rows[3][2] == 4 and rows[3][3] == 1, "ranking: last place gets 1 point")
	var four: Array = Minigame.rank({0: 4.0, 1: 3.0, 2: 2.0, 3: 1.0}).map(func(row: Array) -> int: return row[3])
	_check(four == [6, 3, 2, 1], "ranking: four players get 6, 3, 2, 1 (%s)" % [four])
	_check(range(2, 9).all(func(many: int) -> bool: return Minigame.points_for(1, many) - Minigame.points_for(2, many) == 3), "ranking: the first gets 3 more than the second, with 2 to 8")


## The colours of the menus: readable, and all from one file (docs/design/12-brand.md).
func _test_brand() -> void:
	for color: Color in [Brand.GO, Brand.FRIENDS, Brand.YES, Brand.LEAVE, Brand.PICKED, Brand.CHOICE] as Array[Color]:
		_check(Brand.contrast(color, Brand.on(color)) >= 4.5, "brand: letters on #%s can be read" % color.to_html(false))
		_check(Brand.contrast(Brand.shade(color), color) >= 1.4, "brand: #%s has an edge you can see" % color.to_html(false))
	for color: Color in [Brand.TITLE, Brand.TEXT, Brand.SOFT, Brand.GOOD, Brand.BAD] as Array[Color]:
		_check(Brand.contrast(color, Color(Brand.PANEL, 1.0)) >= 4.5, "brand: #%s can be read on a panel" % color.to_html(false))
	var own_paint := RegEx.create_from_string("(UiKit|font_color|outline|bg_color|border_color).*Color\\(\"[0-9a-f]{6}")
	for file: String in ["ui_kit", "menu", "game_picker", "lobby_panel", "name_box", "pause_menu", "stepper", "tabs", "how_to", "controls_bar", "net_stats", "trek/trek_hud"]:
		var strays: int = own_paint.search_all(FileAccess.get_file_as_string("res://scripts/%s.gd" % file)).size()
		_check(strays == 0, "brand: %s takes its colours from Brand" % file)


func _test_guard() -> void:
	Guard.judge(65, 45)
	_check(Guard.step == 0 and Perf.target_fps == 120, "guard: a cool card changes nothing")
	Guard.judge(79, 50)
	_check(Guard.step == 1 and Perf.target_fps == 60, "guard: a warm card drops the cap to 60")
	Perf.set_target(500)
	_check(Perf.target_fps == 60 and Engine.max_fps == 60, "guard: nothing can raise the cap again")
	for check: int in 20:
		Guard.judge(79, 50)
	_check(Guard.step == 3 and Perf.target_fps == 30 and Look.quality == 0, "guard: still warm ends at 30 FPS and low graphics")
	_check(not Guard._stopping, "guard: warm alone does not stop the game")
	Guard.judge(85, 50)
	Guard.judge(85, 50)
	_check(Guard._stopping, "guard: a hot card stops the game")
	Look.quality = 1


func _test_pointer() -> void:
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_A
	button.pressed = true
	Pointer._input(button)
	_check(not Pointer.shown, "pointer: gone with the first button on a controller")
	var shake := InputEventMouseMotion.new()
	shake.relative = Vector2(1.0, 0.0)
	Pointer._input(shake)
	_check(not Pointer.shown, "pointer: a rumbling table does not bring it back")
	shake.relative = Vector2(20.0, 5.0)
	Pointer._input(shake)
	_check(Pointer.shown, "pointer: a real move does")
	var stick := InputEventJoypadMotion.new()
	stick.axis_value = 0.1
	Pointer._input(stick)
	_check(Pointer.shown, "pointer: a stick that hangs a little changes nothing")
	stick.axis_value = -0.9
	Pointer._input(stick)
	_check(not Pointer.shown, "pointer: gone when somebody steers")
	Pointer._input(InputEventMouseButton.new())
	_check(Pointer.shown, "pointer: back with a click")


## The browser version finds the finest picture a PC can hold (WebPace).
func _test_web_pace() -> void:
	WebPace.reset()
	_check(WebPace.guess("ANGLE (NVIDIA, NVIDIA GeForce RTX 4070 Laptop GPU Direct3D11)") == 4 and WebPace.guess("Apple M2") == 4, "web pace: a strong card starts with the finest picture")
	_check(WebPace.guess("ANGLE (Intel, Intel(R) UHD Graphics Direct3D11)") == 2 and WebPace.guess("ANGLE (Google, SwiftShader)") == 0, "web pace: a weak one starts lower, none at the bottom")
	var level: int = 4
	level = WebPace.weigh(level, 59.0, 0.3)
	_check(level == 4, "web pace: one bad stretch changes nothing")
	level = WebPace.weigh(level, 59.0, 0.3)
	_check(level == 3, "web pace: two in a row go one level down")
	for stretch: int in 30:
		level = WebPace.weigh(level, 60.0, 0.0)
	_check(level == 3, "web pace: it never goes back to what did not hold")
	WebPace.reset()
	level = 2
	for stretch: int in 8:
		level = WebPace.weigh(level, 60.0, 0.0)
	_check(level == 3, "web pace: a quiet while goes one level up")
	WebPace.reset()
	level = 4
	for stretch: int in 8:
		level = WebPace.weigh(level, 60.0, 0.0)
	_check(level == WebPace.FINEST and Look.WEB_LEVELS.size() == WebPace.FINEST + 1, "web pace: a strong card gets the finest picture after a quiet while")
	WebPace.reset()
	WebPace.big_screen = false
	level = 4
	for stretch: int in 20:
		level = WebPace.weigh(level, 60.0, 0.0)
	_check(level == 4, "web pace: on a normal screen that would be the same picture")
	WebPace.big_screen = true
	WebPace.reset(4)
	level = 4
	for stretch: int in 20:
		level = WebPace.weigh(level, 60.0, 0.0)
	_check(level == 4, "web pace: built-in graphics never do")
	WebPace.reset()
	level = 4
	for stretch: int in 4:
		level = WebPace.weigh(level, 30.0, 1.0)
	_check(level == 4 and not WebPace.is_bad(30.0, 0.0), "web pace: a slow screen is not a slow PC")
	Options.picture = Options.Picture.SHARP
	_check(WebPace.weigh(4, 20.0, 1.0) == 4 and WebPace.weigh(4, 20.0, 1.0) == 4, "web pace: the player's own choice stays")
	Options.picture = Options.Picture.AUTO
	WebPace.reset()


func _test_colors() -> void:
	Session.player_count = 4
	Session.color_indices = [0, 1, 2, 3, 4, 5, 6, 7]
	Session.cycle_color(0)
	_check(Session.color_indices[0] == 4, "colors: cycling skips colours other players use")
	Session.cycle_color(0)
	_check(Session.color_indices[0] == 5, "colors: cycling moves on to the next free colour")
	for step: int in Session.PALETTE.size() - 5:
		Session.cycle_color(0)
	_check(Session.color_indices[0] == 0, "colors: cycling wraps around the palette")
	Session.color_indices = [0, 1, 2, 3, 4, 5, 6, 7]
	Session.player_count = 2


## Pushes the stick for so many steps, or until it is enough.
func _walk(alien: Alien, way: Vector2, most: int, enough: Callable) -> void:
	alien.controller = Alien.Controller.REMOTE
	for step: int in most:
		alien.set_remote_move(way)
		await get_tree().physics_frame
		if enough.call():
			break
	alien.set_remote_move(Vector2.ZERO)
	alien.controller = Alien.Controller.LOCAL


func _test_lobby() -> void:
	_start_path = ""
	var lobby := LOBBY_SCENE.instantiate() as Lobby
	lobby.auto_change_scene = false
	lobby.start_requested.connect(func(path: String) -> void: _start_path = path)
	get_tree().root.add_child(lobby)
	await _frames(30)
	_check(lobby.offer == PackedInt32Array([Lobby.GAME_PATHS.size(), Options.cpu_level]), "lobby: all games are in the shuffle")
	var aliens: Array[Alien] = lobby.get_aliens()
	_check(aliens.size() == 2, "lobby: one alien per local player")
	for house: LobbyRooms.Room in LobbyRooms.HOUSES:
		aliens[1].global_position = Vector3(0.0, 0.1, 7.0)
		aliens[0].global_position = LobbyRooms.before_door(house) + Vector3(0.0, 0.1, 0.0)
		await _frames(3)
		var toward: Vector3 = LobbyRooms.house_transform(house).origin - LobbyRooms.before_door(house)
		var before: bool = LobbyRooms.room_of(aliens[0].global_position) == LobbyRooms.Room.HALL
		await _walk(aliens[0], Vector2(toward.x, toward.z).normalized(), 90, func() -> bool: return LobbyRooms.room_of(aliens[0].global_position) == house)
		_check(before and LobbyRooms.room_of(aliens[0].global_position) == house, "lobby: you walk through the door of %s" % LobbyRooms.NAMES[house])
		await _frames(3)
		_check(lobby._shown == house and lobby._rooms[house].visible and not lobby._rooms[0].visible, "lobby: and the camera comes along")
		await _walk(aliens[0], Vector2(0.0, 1.0), 120, func() -> bool: return LobbyRooms.room_of(aliens[0].global_position) == LobbyRooms.Room.HALL)
		await _frames(20)
		_check(LobbyRooms.room_of(aliens[0].global_position) == LobbyRooms.Room.HALL, "lobby: over the green mat you are back")
	var on := func(who: int, pad: Lobby.Pad, off: float = 0.0) -> void:
		aliens[who].global_position = Lobby.spot(pad) + Vector3(off, 0.1, 0.0)
	# Into the ring, then the jump button: nothing opens by just walking past.
	var press := func(who: int, pad: Lobby.Pad) -> void:
		on.call(who, pad)
		await _frames(20)
		OS.delay_msec(PlayerInput.AFTER_MENU_MS)  # the wait after a menu counts real time
		Input.action_press("p%d_jump" % who)
		await _frames(3)
		Input.action_release("p%d_jump" % who)
		await _frames(8)
	on.call(1, Lobby.Pad.CHOOSE)
	await _frames(70)
	_check(lobby._picker == null, "lobby: standing in a ring opens nothing by itself")
	await press.call(1, Lobby.Pad.CHOOSE)
	_check(lobby._picker != null and PlayerInput.is_typing(), "lobby: the choose stand opens the list of games")
	lobby._picker.close()
	await _frames(3)
	_check(lobby._picker == null and not PlayerInput.is_typing(), "lobby: closing the list goes on in the lobby")
	await press.call(0, Lobby.Pad.LOOK)
	_check(lobby._panel != null and PlayerInput.is_typing(), "lobby: the stand in the wardrobe opens your own panel")
	_check(lobby._panel.find_children("*", "Button", true, false).filter(func(one: Node) -> bool: return one is ToyCard and (one as ToyCard).is_visible_in_tree()).size() == AlienRig.KINDS.size(), "lobby: all aliens are there to choose from")
	for what: Array in [[1, 2], [0, 8], [2, 5], [3, 4]]:
		lobby._change_look(what[0] as int, what[1] as int)
	_check(aliens[0].glasses == 4 and aliens[0].rig.glasses == 4 and Options.glasses == 4, "lobby: glasses go on at once, and are remembered")
	_check(aliens[0].character == 2 and aliens[0].hat == 5 and aliens[0].body_color == Session.PALETTE[8] and aliens[1].hat == 0, "lobby: alien, colour and hat change at once, only yours")
	await _frames(3)
	await _frames(60)
	_check(absf(angle_difference(aliens[0].picture().rotation.y, atan2(-Lobby.LOOK_VIEW[0].x, -Lobby.LOOK_VIEW[0].z))) < 0.6, "lobby: your alien turned round to the camera, and swings a little on its plate")
	_check(not aliens[1].visible and aliens[0].visible, "lobby: nobody stands in front of you while you dress")
	lobby._panel.close()
	await _frames(70)
	_check(lobby._panel == null and not PlayerInput.is_typing(), "lobby: Done, and it does not open again while you stand there")
	_check(aliens[1].visible, "lobby: and there are the others again")
	await press.call(0, Lobby.Pad.STATS)
	_check(lobby._panel is ProgressPanel, "lobby: the stand in the trophy room shows your level and badges")
	lobby._panel.close()
	await _frames(3)
	Session.color_indices = [0, 1, 2, 3, 4, 5, 6, 7]
	Session.character_indices = AlienRig.BY_SEAT.duplicate()
	Session.hats[0] = 0
	Options.alien = -1
	Options.color = -1
	Options.hat = 0
	Session.glasses[0] = 0
	Options.glasses = 0
	var level: int = Options.cpu_level
	await press.call(0, Lobby.Pad.LEVEL)
	_check(Options.cpu_level == (level + 1) % 3 and lobby.offer[1] == Options.cpu_level, "lobby: the level stand changes how good the CPUs are")
	Options.cpu_level = level
	await press.call(0, Lobby.Pad.SETUP)
	_check(lobby._panel != null, "lobby: the settings stand opens the settings")
	lobby._panel.close()
	lobby.call_everybody(LobbyRooms.Room.GAMES)
	await _frames(3)
	_check(LobbyRooms.room_of(aliens[0].global_position) == LobbyRooms.Room.GAMES and LobbyRooms.room_of(aliens[1].global_position) == LobbyRooms.Room.GAMES, "lobby: call everybody, and they are here")
	_check(not lobby.is_counting_down(), "lobby: no countdown while nobody is in a ring")
	on.call(0, Lobby.Pad.MIX)
	await _frames(20)
	_check(not lobby.is_counting_down(), "lobby: no countdown with only one of two on it")
	on.call(1, Lobby.Pad.BOARD)
	await _frames(20)
	_check(not lobby.is_counting_down(), "lobby: two different rings do not start a game")
	on.call(0, Lobby.Pad.BOARD, 1.0)
	await _frames(20)
	_check(lobby.is_counting_down(), "lobby: countdown starts when everyone is in the same ring")
	await _frames(int(lobby.countdown_seconds) * 60 + 40)
	_check(_start_path == Lobby.BOARD_PATHS[0] and Lobby.come_back_to == LobbyRooms.Room.BOARD, "lobby: the experimental board starts, and afterwards you are back among the board games")
	lobby._starting = false
	on.call(0, Lobby.Pad.TREK)
	on.call(1, Lobby.Pad.TREK, 1.0)
	await _frames(int(lobby.countdown_seconds) * 60 + 60)
	_check(_start_path == Lobby.BOARD_PATHS[1] and Lobby.come_back_to == LobbyRooms.Room.BOARD, "lobby: the ring in the room of the board games starts the big board")
	Lobby.come_back_to = LobbyRooms.Room.HALL
	lobby.queue_free()
	await _frames(2)


func _test_slick_rink() -> void:
	Session.reset_points()
	var game := SLICK_SCENE.instantiate() as SlickRink
	game.auto_leave = false
	get_tree().root.add_child(game)
	await _frames(30)
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	_check(first.frozen and second.frozen, "slick rink: aliens are frozen during the intro")
	game.skip_intro()
	await _frames(5)
	_check(not first.frozen and game.phase == Minigame.Phase.PLAYING, "slick rink: the game goes live after the intro")
	_check(first.friction_scale < 0.5, "slick rink: the ice is slippery")

	second.global_position = first.global_position + Vector3(0.0, 0.0, -1.0)
	first.set_facing(Vector3.FORWARD)
	await _frames(2)
	first.shove()
	await get_tree().process_frame
	_check(second.is_stunned(), "slick rink: shove stuns the alien in front")
	_check(second.velocity.z < -4.0, "slick rink: shove pushes it away from the shover")
	var hit_at: Vector3 = second.global_position
	await _frames(90)
	_check(not second.is_stunned(), "slick rink: stunned alien gets back up")
	var slid: float = hit_at.distance_to(second.global_position)
	_check(slid > 2.0 and slid < 5.0, "slick rink: one shove slides an alien 2 to 5 m (%.1f m of a %.0f m rink)" % [slid, game.start_radius * 2.0])
	first.global_position = Vector3(0.0, 0.1, 0.0)
	second.global_position = Vector3(0.0, 0.1, 4.8)
	first.velocity = Vector3.ZERO
	first.set_facing(Vector3.FORWARD)
	var ball: SlickRink.Boulder = game._spawn_boulder(Vector3(0.0, 0.8, -1.8), Vector3.BACK)
	first.shove()
	await _frames(20)
	_check(ball.position.z < -3.0, "slick rink: a snowball can be shoved back")
	game._boulders.clear()
	first.velocity = Vector3.ZERO
	first.global_position = Vector3(0.0, 0.1, 0.0)
	second.velocity = Vector3.ZERO
	game._spawn_boulder(second.global_position + Vector3(0.0, 0.8, -2.0), Vector3.BACK)
	await _frames(15)
	_check(second.is_stunned() and game._boulders.is_empty(), "slick rink: a snowball bursts on whoever it hits")
	second.global_position = Vector3(0.0, 0.1, 4.8)
	second.velocity = Vector3.ZERO
	await _frames(60)
	first.set_facing(Vector3.FORWARD)
	first.velocity = Vector3.ZERO
	first.global_position = Vector3(0.0, 0.1, 0.0)
	game.round_time = 0.0  # level ice
	game.tilt = Vector2.ZERO
	first.lunge()
	for frame: int in 90:
		game._boulders.clear()  # this is about the dive, not about being hit by a snowball on the way
		await _frames(1)
	var dived: float = Vector2(first.global_position.x, first.global_position.z).length()
	_check(dived > 1.0 and dived < 4.0, "slick rink: a dive does not carry you off the ice (%.1f m)" % dived)

	second.global_position = Vector3(30.0, 0.1, 0.0)
	await _frames(60)
	_check(second.is_ghost(), "slick rink: an alien that falls off becomes a ghost")
	_check(game.rest == Rounds.Rest.WINNER and game.standing[0] == 4 and game.standing[1] == 1 and first.frozen, "slick rink: a round ends when one player is left")
	await _frames(int((game.winner_seconds + game.ready_seconds) * 60.0) + 10)
	_check(game.round_now == 2 and game.rest == Rounds.Rest.NONE and not second.is_ghost() and second.is_on_floor() and not first.frozen, "slick rink: everybody plays the second round")
	_check(game.radius > game.start_radius * 0.95 and game._boulders.is_empty(), "slick rink: on the whole island again")
	var wide: float = game.start_radius
	first.global_position = Vector3(30.0, 0.1, 0.0)
	await _frames(int((game.winner_seconds + game.ready_seconds) * 60.0) + 80)
	_check(game.is_final() and game.finalists.size() == 2 and game.start_radius < wide * 0.8, "slick rink: the final is on a smaller island (%.1f m instead of %.1f m)" % [game.start_radius, wide])
	second.global_position = Vector3(30.0, 0.1, 0.0)
	await _frames(70)
	_check(game.phase == Minigame.Phase.FINISHED, "slick rink: the game ends with the final")
	_check(game.results.size() == 2 and game.results[0][0] == 0, "slick rink: whoever wins the final is ranked first")
	_check(Session.points[0] == 4 and Session.points[1] == 1, "slick rink: points are awarded by placing")
	game.queue_free()
	await _frames(2)


func _test_battery_thieves() -> void:
	Session.reset_points()
	var game := BATTERY_SCENE.instantiate() as BatteryThieves
	game.auto_leave = false
	get_tree().root.add_child(game)
	await _frames(30)
	game.skip_intro()
	await _frames(5)
	var thief: Alien = game.alien_of(0)
	var victim: Alien = game.alien_of(1)
	_check(game.batteries_in_base(0) == 0 and game.batteries_in_base(1) == 0 and game._batteries.size() == 9, "batteries: the goals start empty, a duel has nine to fetch")
	var closest: float = INF
	for one: BatteryThieves.Battery in game._batteries:
		for two: BatteryThieves.Battery in game._batteries:
			if one != two:
				closest = minf(closest, one.position.distance_to(two.position))
	_check(closest > 1.7, "batteries: they lie spread out, never in a heap (%.1f m apart at least)" % closest)
	for extra: BatteryThieves.Battery in game._batteries.slice(6):
		extra.body.queue_free()
		extra.node.queue_free()
		game._batteries.erase(extra)
	for index: int in 6:  # from here on three in each goal
		game._batteries[index].body.global_position = game._slot_position(index / 3, index % 3)
		game._batteries[index].body.linear_velocity = Vector3.ZERO
	await _frames(4)
	_check(game.batteries_in_base(0) == 3 and game.batteries_in_base(1) == 3, "batteries: what lies in your goal counts")

	thief.global_position = game.base_of(0)
	await _frames(3)
	thief.queue_action("grab")
	await _frames(3)
	_check(not game.is_carrying(0), "batteries: you cannot grab from your own base")

	thief.global_position = game.base_of(1) + Vector3(0.0, 0.1, 0.0)
	await _frames(3)
	thief.queue_action("grab")
	await _frames(3)
	_check(game.is_carrying(0), "batteries: grabbing next to another base picks one up")
	_check(game.batteries_in_base(1) == 2, "batteries: the victim base lost one")
	_check(thief.speed_scale < 1.0, "batteries: carrying makes you slower")
	_check(victim._lunge_cooldown == 0.0 and (game._siren_left.get(1, 0.0) as float) > 0.0, "batteries: the robbed player gets a dash at once")

	thief.global_position = game.base_of(0)
	await _frames(60)
	_check(not game.is_carrying(0) and game.batteries_in_base(0) == 4, "batteries: carrying one home drops it in the circle")
	_check(is_equal_approx(thief.speed_scale, 1.0), "batteries: speed returns to normal at home")

	victim.global_position = Vector3(0.0, 0.1, -3.6)
	await _frames(5)
	thief.global_position = game.base_of(1) + Vector3(0.0, 0.1, 0.0)
	await _frames(3)
	_check(game.carried_by(0) == 1, "batteries: just touching one picks it up")
	await _frames(60)
	_check(game.carried_by(0) == BatteryThieves.MAX_CARRY, "batteries: staying there picks up a second, and no more")

	thief.global_position = Vector3(0.4, 0.1, 0.0)
	thief.set_facing(Vector3.LEFT)
	await _frames(3)
	thief.queue_action("grab")
	await _frames(60)
	_check(game.carried_by(0) == 1 and game.batteries_in_base(0) == 5, "batteries: a throw toward home lands in the circle")

	for action: String in ["lunge", "shove"]:
		_check(game.is_carrying(0), "batteries: carrying one before the %s" % action)
		thief.queue_action(action)
		await _frames(4)
		_check(not game.is_carrying(0) and is_equal_approx(thief.speed_scale, 1.0), "batteries: a %s with your hands full drops it" % action)
		await _frames(130)
		var dropped: Array[BatteryThieves.Battery] = game._batteries.filter(func(battery: BatteryThieves.Battery) -> bool: return battery.base < 0 and battery.holder < 0)
		_check(dropped.size() >= 1 or game.is_carrying(0), "batteries: it lies on the floor, for anybody to pick up")
		if not dropped.is_empty():
			thief.velocity = Vector3.ZERO
			thief.global_position = dropped[0].position * Vector3(1.0, 0.0, 1.0) + Vector3(0.0, 0.1, 0.0)
		await _frames(8)
	var loose: BatteryThieves.Battery = null
	for battery: BatteryThieves.Battery in game._batteries:
		if battery.holder == 0:
			loose = battery
	thief.receive_shove(Vector3(3.0, 0.0, 0.0))
	await _frames(2)
	var spin_before: float = thief._stun_left
	await _frames(3)
	thief.receive_shove(Vector3(3.0, 0.0, 0.0))
	_check(thief._stun_left < spin_before, "batteries: nobody can be knocked over again and again")
	_check(not game.is_carrying(0) and is_equal_approx(thief.speed_scale, 1.0), "batteries: getting shoved spills what you carry")
	thief.global_position = game.base_of(0)
	await _frames(70)
	for wait: int in 23:  # they can roll for a while
		if loose != null and loose.body.linear_velocity.length() < 0.3:
			break
		await _frames(10)
	_check(loose != null and loose.holder < 0 and loose.position.y > 0.2 and loose.position.y < 1.4 and loose.body.linear_velocity.length() < 0.5, "batteries: the spilled one comes to rest, on the floor or on another (%s)" % (loose.position if loose != null else Vector3.ZERO))
	if loose != null:
		# From a fixed spot: a spilled battery can lie anywhere, also against a wall.
		loose.body.linear_velocity = Vector3.ZERO
		loose.body.angular_velocity = Vector3.ZERO
		loose.body.global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.0))
		await _frames(2)
		victim.global_position = Vector3(0.0, 0.1, 1.7)
		victim.set_facing(Vector3.FORWARD)
		thief.global_position = game.base_of(0)
		game._pickup_wait[1] = 1.0
		await _frames(2)
		var kicked_from: Vector3 = loose.position
		victim.queue_action("shove")
		await _frames(30)
		_check(kicked_from.z - loose.position.z > 1.2, "batteries: a shove kicks a loose one away (%.1f m)" % (kicked_from.z - loose.position.z))

	# One dropped on top of another still counts, and does not leave its owner chasing it.
	if loose != null:
		thief.global_position = Vector3(0.0, 0.1, 3.0)  # not standing where it has to land
		var under := Vector3(99.0, 0.0, 0.0)  # the one closest to the middle
		for battery: BatteryThieves.Battery in game._batteries:
			if battery != loose and battery.holder < 0 and battery.position.distance_to(game.base_of(0)) < under.distance_to(game.base_of(0)):
				under = battery.position
		game._release(loose, Vector3.ZERO)
		loose.body.global_transform = Transform3D(Basis.IDENTITY, under + Vector3(0.0, 0.85, 0.0))
		await _frames(60)
		_check(loose.base == 0, "batteries: one stacked on another counts too")

	# The bench joins in: tape rolls over you, sparks hit you even while you are safe, the magnet pulls batteries.
	game.alien_of(1).global_position = game.base_of(1)
	var tape := BenchTrouble.Tape.new()
	tape.age = game.warning_seconds + game._trouble.tape_seconds() * 0.5
	game._trouble.tapes.append(tape)
	_put(thief, Vector3(0.4, 0.05, 0.0), Vector3.BACK)
	thief._world_safe = 0.0
	thief._safe_left = 5.0
	await _frames(4)
	_check(thief.is_stunned(), "batteries: the roll of tape knocks you over, safe or not")
	if loose != null:  # one in its way
		loose.body.linear_velocity = Vector3.ZERO
		loose.body.global_transform = Transform3D(Basis.IDENTITY, Vector3(game._trouble.tape_x(tape) + tape.way * 1.4, 0.42, 0.0))
		await _frames(2)
		var lay: Vector3 = loose.position
		await _frames(24)
		_check(loose.position.distance_to(lay) < 0.15, "batteries: but it moves no batteries (%.2f m)" % loose.position.distance_to(lay))
	game._trouble.tapes.clear()
	await _frames(70)
	var spark := BenchTrouble.Spark.new()
	spark.at = thief.global_position * Vector3(1.0, 0.0, 1.0)
	spark.age = game.warning_seconds - 0.1
	game._trouble.sparks.append(spark)
	await _frames(2)
	_check(not thief.is_stunned(), "batteries: sparks give a warning first")
	await _frames(8)
	_check(thief.is_stunned(), "batteries: and then they sting")
	if loose != null:
		game._release(loose, Vector3.ZERO)
		loose.body.global_transform = Transform3D(Basis.IDENTITY, Vector3(2.5, 0.42, 0.0))
		game._trouble.magnet_at = Vector3.ZERO
		game._trouble.magnet_age = game.warning_seconds + 0.1
		await _frames(45)
		_check(Vector2(loose.position.x, loose.position.z).length() < 1.6, "batteries: the magnet pulls loose ones to itself (%.1f m away)" % Vector2(loose.position.x, loose.position.z).length())
		loose.body.global_transform = Transform3D(Basis.IDENTITY, game.base_of(0) + Vector3(1.2, 0.42, 0.0))
		loose.body.linear_velocity = Vector3.ZERO
		game._trouble.magnet_at = game.base_of(0) + Vector3(2.8, 0.0, 0.0)
		game._trouble.magnet_age = game.warning_seconds + 0.1
		await _frames(2)
		var lies: Vector3 = loose.position
		await _frames(40)
		_check(loose.position.distance_to(lies) < 0.4 and loose.base == 0, "batteries: but never one out of a goal (%.2f m)" % loose.position.distance_to(lies))
		game._trouble.magnet_age = -1.0
		loose.body.global_transform = Transform3D(Basis.IDENTITY, game.base_of(0) + Vector3(0.0, 0.42, 0.0))
		loose.body.linear_velocity = Vector3.ZERO
	var told: PackedFloat32Array = game._trouble.collect()
	game._trouble.apply(told)
	_check(game._trouble.collect() == told, "batteries: friends see the same trouble")
	await _frames(30)

	game.time_left = 0.1
	await _frames(15)
	_check(game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 0, "batteries: the player with most batteries ranks first")
	game.queue_free()
	await _frames(2)


func _test_trace_race() -> void:
	Session.reset_points()
	var game := TRACE_SCENE.instantiate() as TraceRace
	game.auto_leave = false
	get_tree().root.add_child(game)
	await _frames(30)
	game.skip_intro()
	await _frames(5)
	var runner: Alien = game.alien_of(0)
	var rival: Alien = game.alien_of(1)
	game.owners.fill(TraceRace.NOBODY)
	_put(rival, game.place_of(8), Vector3.BACK)
	var ring: Array[Vector2i] = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(4, 3), Vector2i(4, 4), Vector2i(3, 4), Vector2i(2, 4)]
	for cell: Vector2i in ring:
		_put(runner, game.place_of(game._index(cell)), Vector3.BACK)
		await _frames(3)
	_check(game.count_of(0) == 7, "trace: running over cubes paints them (%d)" % game.count_of(0))
	_put(rival, game.place_of(game._index(Vector2i(3, 3))), Vector3.BACK)
	_put(runner, game.place_of(game._index(Vector2i(2, 3))), Vector3.BACK)
	await _frames(20)
	_check(game.count_of(0) == 8 and game.owners[game._index(Vector2i(3, 3))] == 1, "trace: a rival inside keeps the ring from filling")
	_put(rival, game.place_of(8), Vector3.BACK)
	await _frames(20)
	_check(game.count_of(0) == 9, "trace: the ring fills when the rival has left, and takes the rival's cube")
	_put(rival, game.place_of(game._index(Vector2i(2, 2))), Vector3.BACK)
	await _frames(3)
	_check(game.owners[game._index(Vector2i(2, 2))] == 1 and game.count_of(0) == 8, "trace: a rival steals a cube by running over it")
	_put(rival, game.place_of(8), Vector3.BACK)
	game.bucket = game._index(Vector2i(6, 3))
	_put(runner, game.place_of(game.bucket), Vector3.BACK)
	await _frames(3)
	_check(game.bucket < 0 and game.count_of(0) >= 18, "trace: a paint bucket splashes a patch (%d cubes)" % game.count_of(0))
	game._elapsed = TraceRace.GAME_SECONDS
	await _frames(2)
	_check(is_equal_approx(runner.speed_scale, TraceRace.START_PACE * game.speed_at_end), "trace: at the end everybody runs half as fast again")
	game.time_left = 0.02
	await _frames(5)
	_check(game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 0 and game.results[1][0] == 1, "trace: most cubes wins when the time is up")
	game.queue_free()
	await _frames(2)


## One human (seat 0, idle) against one computer player (seat 1) in every scene.
## All four aliens share one skeleton, play the same, and act out what the network tells them.
func _test_characters() -> void:
	var bones: Array[PackedStringArray] = []
	for kind: int in AlienRig.KINDS.size():
		var rig := AlienRig.new()
		add_child(rig)
		rig.set_kind(kind)
		var skeleton := rig.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		var names := PackedStringArray()
		for index: int in skeleton.get_bone_count():
			names.append(skeleton.get_bone_name(index))
		bones.append(names)
		_check(names.has("mouth") and rig.find_child("eye_L", true, false) != null, "characters: %s has a mouth and eyes" % AlienRig.TITLES[kind])
		rig.queue_free()
	await _frames(3)
	_check(range(AlienRig.KINDS.size()).all(func(kind: int) -> bool: return ResourceLoader.has_cached("res://assets/characters/%s_paint.png" % AlienRig.KINDS[kind])),
		"characters: their skins stay in memory when a scene ends, or every game starts late")
	var cpu_hats: Dictionary = {}
	for seat: int in PlayerInput.MAX_PLAYERS:
		cpu_hats[AlienHat.for_cpu(seat)] = true
	_check(cpu_hats.size() == PlayerInput.MAX_PLAYERS and not cpu_hats.has(0), "hats: every computer player has one of its own")
	_check(AlienHat.TITLES.size() == AlienHat.FILES.size() and Array(AlienRig.KINDS).all(func(alien: String) -> bool: return load("res://assets/characters/fit/%s.tres" % alien) is AlienFit), "hats: each has a name, and every alien its own fit")
	_check(AlienGlasses.TITLES.size() == AlienGlasses.FILES.size(), "glasses: each has a name")
	var model := AlienRig.new()
	add_child(model)
	for kind: int in AlienRig.KINDS.size():
		model.set_kind(kind)
		for hat: int in AlienHat.FILES.size():
			model.set_hat(hat)
			model.tick(1.0 / 60.0, Vector3.ZERO, 0.0, Alien.State.NORMAL, true, false)
			_check((model._worn != null) == (hat > 0), "hats: %s wears %s" % [AlienRig.TITLES[kind], AlienHat.TITLES[hat]])
		model.set_kind((kind + 1) % AlienRig.KINDS.size())
		_check(model._worn != null, "hats: it stays on when the alien changes (%s)" % AlienRig.TITLES[kind])
		for pair: int in AlienGlasses.FILES.size():
			model.set_kind(kind)
			model.set_glasses(pair)
			model.tick(1.0 / 60.0, Vector3.ZERO, 0.0, Alien.State.NORMAL, true, false)
			var parts: Array = model._seen_through._parts if model._seen_through != null else []
			var expected: int = 0 if pair == 0 else 1 if AlienGlasses.FILES[pair] == "monocle" else 3
			_check(parts.size() == expected and parts.all(func(part: Node3D) -> bool: return part.is_inside_tree() and part.global_position.is_finite() and part.global_basis.determinant() != 0.0),
					"glasses: %s wears %s" % [AlienRig.TITLES[kind], AlienGlasses.TITLES[pair]])
		model.set_kind((kind + 1) % AlienRig.KINDS.size())
		_check(model._seen_through != null, "glasses: they stay on when the alien changes (%s)" % AlienRig.TITLES[kind])
	model.tick(1.0 / 60.0, Vector3.ZERO, 0.0, Alien.State.STUNNED, true, false)
	var highest: float = 0.0
	for frame: int in 70:
		model.tick(1.0 / 60.0, Vector3.ZERO, 0.0, Alien.State.STUNNED if frame < 40 else Alien.State.NORMAL, true, false)
		highest = maxf(highest, model._worn._up)
	_check(highest > 0.5 and model._worn._up == 0.0, "hats: a hard shove sends it flying, and it comes back down (%.1f m)" % highest)
	model.queue_free()
	_check(bones.size() == 8 and bones.all(func(names: PackedStringArray) -> bool: return names == bones[0]), "characters: all eight share one skeleton")

	var host := Alien.new()
	var friend := Alien.new()
	for alien: Alien in [host, friend]:
		var visual := Node3D.new()
		visual.name = "Visual"
		alien.add_child(visual)
	friend.controller = Alien.Controller.PUPPET
	add_child(host)
	add_child(friend)
	friend.apply_snapshot(Vector3.ZERO, 0.0, host.pack_state())
	host.carrying = true
	host.shove()
	friend.apply_snapshot(Vector3.ZERO, 0.0, host.pack_state())
	_check(friend.carrying and friend.pack_state() >> 4 == host.pack_state() >> 4, "characters: a friend's screen sees carrying and shoves")
	host.receive_shove(Vector3.RIGHT)
	friend.apply_snapshot(Vector3.ZERO, 0.0, host.pack_state())
	_check(friend.is_stunned(), "characters: a friend's screen sees the tumble")
	host.queue_free()
	friend.queue_free()

	var before: int = Session.character_indices[0]
	for step: int in AlienRig.KINDS.size():
		Session.cycle_character(0)
	_check(Session.character_indices[0] == before, "characters: picking goes round and back to the start")
	await _frames(2)


func _test_bots() -> void:
	Session.set_bots(1)
	Session.reset_points()
	_check(Session.is_bot(1) and not Session.is_bot(0), "bots: the last seat is the computer's")
	_check(Session.seat_name(0) == "You" and Session.seat_name(1) == "CPU", "bots: names read You and CPU")
	Options.nick = "Sam"
	_check(Session.seat_name(0) == "Sam" and Session.seat_name(1) == "CPU", "names: alone you are called what you typed")
	Options.nick = ""
	_check(Session.clean_name("  Captain   Sock the Third ") == "Captain Sock", "names: no more than %d letters, single spaces" % Session.NAME_LENGTH)
	_check(Session.clean_name("[b]Zoë[/b]\n\t") == "bZoë/b" and Session.clean_name("you") == "", "names: nothing that means something else in our texts")
	_check(Session.clean_name("\u4f60\u597d\u202eSam") == "Sam", "names: only letters we can draw")
	for funny: String in NameBox.FUNNY:
		_check(Session.clean_name(funny) == funny, "names: the funny name %s fits" % funny)
	var box: NameBox = NameBox.make()
	add_child(box)
	box.field.edit()
	await _frames(2)
	_check(PlayerInput.is_typing(), "names: while you type, the keys are not for the alien")
	box.field.text = "Zoe"
	box.field.unedit()
	box.field.text_submitted.emit("Zoe")
	_check(not PlayerInput.is_typing() and Options.nick == "Zoe", "names: Enter and you are called that (%s, %s)" % [Options.nick, PlayerInput.is_typing()])
	box.field.text = "Mia"
	box.free()
	_check(Options.nick == "Mia" and not PlayerInput.is_typing(), "names: closing the menu halfway keeps what you typed")
	Options.nick = ""

	var lobby := LOBBY_SCENE.instantiate() as Lobby
	lobby.auto_change_scene = false
	get_tree().root.add_child(lobby)
	await _frames(30)
	var lobby_aliens: Array[Alien] = lobby.get_aliens()
	_check(lobby_aliens[1].has_node("Bot") and not lobby_aliens[0].has_node("Bot"), "bots: only the CPU alien has a brain")
	await _frames(120)
	_check(not lobby.is_counting_down(), "bots: the CPU waits while the human is not on a pad")
	lobby_aliens[0].global_position = Lobby.spot(Lobby.Pad.MIX) + Vector3(0.0, 0.1, 0.0)
	await _frames(20)
	_check(lobby.is_counting_down(), "bots: the start does not wait for a CPU")
	for frame: int in 900:
		lobby._countdown_left = lobby.countdown_seconds
		await get_tree().physics_frame
	_check(lobby_aliens[1].global_position.distance_to(Lobby.spot(Lobby.Pad.MIX)) < lobby._pads[Lobby.Pad.MIX].radius + 0.3, "bots: the CPU walks through the door to the button the human stands on")
	lobby.queue_free()
	await _frames(2)

	Session.set_bots(7)
	for board: bool in [true, false]:
		Lobby.come_back_to = LobbyRooms.Room.BOARD if board else LobbyRooms.Room.GAMES
		lobby = LOBBY_SCENE.instantiate() as Lobby
		lobby.auto_change_scene = false
		get_tree().root.add_child(lobby)
		await _frames(10)
		var me: Alien = lobby.get_aliens()[0]
		var spot: Vector3 = Lobby.spot(Lobby.Pad.TREK if board else Lobby.Pad.MIX) + Vector3(0.9, 0.0, 0.9)  # in everybody's way
		me.global_position = spot + Vector3(0.0, 0.1, 0.0)
		var hit: bool = false
		for frame: int in 480:
			lobby._countdown_left = lobby.countdown_seconds
			await get_tree().physics_frame
			hit = hit or me.state_id() == Alien.State.STUNNED
		var away: float = Vector2(me.global_position.x - spot.x, me.global_position.z - spot.z).length()
		_check(not hit and away < 0.4, "bots: seven CPUs come to the pad and nobody pushes you off it (%.1f m, %s)" % [away, "board" if board else "minigames"])
		lobby.queue_free()
		await _frames(2)
	Session.set_bots(1)

	var slick := SLICK_SCENE.instantiate() as SlickRink
	slick.auto_leave = false
	get_tree().root.add_child(slick)
	await _frames(20)
	slick.skip_intro()
	await _frames(600)
	var cpu: Alien = slick.alien_of(1)
	_check(not cpu.is_ghost() or slick.phase == Minigame.Phase.FINISHED, "bots: slick rink CPU survives ten seconds on its own")
	slick.queue_free()
	await _frames(2)

	var battery := BATTERY_SCENE.instantiate() as BatteryThieves
	battery.auto_leave = false
	get_tree().root.add_child(battery)
	await _frames(20)
	battery.skip_intro()
	await _frames(60 * 20)
	_check(battery.batteries_in_base(1) > 3 or battery.is_carrying(1), "bots: battery CPU steals a battery within 20 seconds")
	battery.queue_free()
	await _frames(2)

	var trace := TRACE_SCENE.instantiate() as TraceRace
	trace.auto_leave = false
	get_tree().root.add_child(trace)
	await _frames(20)
	trace.skip_intro()
	await _frames(60 * 10)
	_check(trace.count_of(1) > 14, "bots: trace race CPU paints cubes and closes rings (%d after 10 s)" % trace.count_of(1))
	trace.queue_free()
	await _frames(2)
	Session.bot_count = 0
	Session.player_count = 2


## The gold pad: every minigame once, one after the other, then back to the lobby.
func _press_pad(device: int, button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _test_controller() -> void:
	Session.player_count = 2
	Session.bot_count = 1
	PlayerInput.register_all()
	for pair: Array in [["jump", JOY_BUTTON_A], ["lunge", JOY_BUTTON_B], ["shove", JOY_BUTTON_X], ["grab", JOY_BUTTON_Y]]:
		_press_pad(3, pair[1] as JoyButton, true)
		await _frames(2)
		_check(Input.is_action_pressed(PlayerInput.action_name(0, pair[0] as String)), "controller: %s works from any controller when alone" % pair[0])
		_press_pad(3, pair[1] as JoyButton, false)
		await _frames(2)
	for pair: Array in [["grab", JOY_AXIS_TRIGGER_RIGHT], ["block", JOY_AXIS_TRIGGER_LEFT]]:
		for pull: float in [1.0, 0.0] as Array[float]:
			var trigger := InputEventJoypadMotion.new()
			trigger.device = 3
			trigger.axis = pair[1] as JoyAxis
			trigger.axis_value = pull
			Input.parse_input_event(trigger)
			await _frames(2)
			_check(Input.is_action_pressed(PlayerInput.action_name(0, pair[0] as String)) == (pull > 0.5), "controller: the trigger for %s, %s" % [pair[0], "pulled" if pull > 0.5 else "let go"])
	Session.bot_count = 0
	PlayerInput.register_all()
	_press_pad(1, JOY_BUTTON_X, true)
	await _frames(2)
	_check(Input.is_action_pressed("p1_shove") and not Input.is_action_pressed("p0_shove"), "controller: with two people, controller 2 only moves player 2")
	_press_pad(1, JOY_BUTTON_X, false)
	await _frames(2)


func _test_pause() -> void:
	var pause := PauseMenu.new()
	add_child(pause)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_press_pad(0, JOY_BUTTON_START, true)
	await _frames(3)
	_check(get_tree().paused, "pause: the Options button stops the game")
	_check(PlayerInput.is_typing(), "pause: while a menu is open your alien stands still")
	_press_pad(0, JOY_BUTTON_START, false)
	_press_pad(0, JOY_BUTTON_B, true)
	await _frames(3)
	_check(not get_tree().paused, "pause: circle goes back to the game")
	_check(not PlayerInput.is_typing() and not PlayerInput.can_press(), "pause: and the press that closed the menu is not a jump")
	_press_pad(0, JOY_BUTTON_B, false)
	pause.queue_free()
	process_mode = Node.PROCESS_MODE_INHERIT
	await _frames(2)


func _test_mix() -> void:
	Session.points = [5, 5, 0, 0, 0, 0, 0, 0]
	var lobby := LOBBY_SCENE.instantiate() as Lobby
	lobby.auto_change_scene = false
	lobby.start_requested.connect(func(path: String) -> void: _start_path = path)
	get_tree().root.add_child(lobby)
	await _frames(10)
	for alien: Alien in lobby.get_aliens():
		alien.global_position = Lobby.spot(Lobby.Pad.MIX) + Vector3(0.6 * alien.player_index, 0.1, 0.0)
	await _frames(int(lobby.countdown_seconds) * 60 + 40)
	var played: Array[String] = [_start_path]
	_check(Session.points[0] == 0, "mix: points start from zero")
	lobby.queue_free()
	await _frames(2)
	var game := TRACE_SCENE.instantiate() as TraceRace
	game.auto_leave = false
	get_tree().root.add_child(game)
	await _frames(5)
	_check(game._mix_text().begins_with("Next: "), "mix: the results say what comes next")
	for turn: int in Lobby.GAME_PATHS.size() - 1:
		played.append(game._next_scene())
	var sorted_games: PackedStringArray = Lobby.GAME_PATHS.duplicate()
	var sorted_played := PackedStringArray(played)
	sorted_games.sort()
	sorted_played.sort()
	_check(sorted_played == sorted_games and PackedStringArray(played) != Lobby.GAME_PATHS, "mix: every minigame is played once, not in the order of the list")
	var openers: Dictionary[String, bool] = {}
	var before: String = played[0]
	var twice: bool = false
	for turn: int in 40:
		var opener: String = Session.start_mix(Lobby.GAME_PATHS)
		twice = twice or opener == before
		before = opener
		openers[opener] = true
	_check(openers.size() > 8 and not twice, "mix: another game opens it every time (%d different ones in 40)" % openers.size())
	Session.start_mix(PackedStringArray(["one"]))
	Session.points = [3, 7, 0, 0, 0, 0, 0, 0]
	_check(game._mix_text() == "Player 2 wins the party mix!", "mix: the last results name the overall winner")
	_check(game._next_scene() == Minigame.home() and not Session.mix_running, "mix: after the last one you go home")
	game.queue_free()
	await _frames(2)


## Every minigame with 2 to 8 players: the map fits, nobody starts in thin air, CPUs can play it.
func _test_every_crowd(totals: Array) -> void:
	Session.demo = true
	for path: String in Lobby.GAME_PATHS:
		var name_of: String = path.get_file().get_basename()
		for total: int in totals:
			Session.player_count = total
			var game := (load(path) as PackedScene).instantiate() as Minigame
			game.auto_leave = false
			get_tree().root.add_child(game)
			await _frames(25)
			var spots: Array[Vector3] = []
			var grounded: bool = true
			for alien: Alien in game.net_world.alien_list():
				spots.append(alien.global_position)
				grounded = grounded and alien.is_on_ground()
			var closest: float = INF
			for first: int in spots.size():
				for second: int in first:
					closest = minf(closest, spots[first].distance_to(spots[second]))
			game.skip_intro()
			await _frames(240)
			game.time_left = minf(game.time_left, 0.05)
			await _frames(5)
			_check(game.crowd == total and spots.size() == total and grounded and closest > 1.2 and game.phase == Minigame.Phase.FINISHED and game.results.size() == total,
					"crowd: %s with %d players (nearest start %.1f m apart, on the floor: %s, %d ranked)" % [name_of, total, closest, grounded, game.results.size()])
			game.queue_free()
			await _frames(2)
	Session.demo = false
	Session.player_count = 2


func _test_invite() -> void:
	Net.password = "SOCK123"
	var found: PackedStringArray = Net.read_invite("hey! Join my lobby!  Address: 100.64.1.2  Password: SOCK123")
	_check(found[0] == "100.64.1.2" and found[1] == "SOCK123", "invite: address and password are read from a pasted message")
	_check(Net.read_invite(Net.invite_text())[1] == "SOCK123", "invite: our own invite can be pasted back")
	var question := PackedByteArray([1, 2, 3])
	_check(Net._fingerprint(question, "Sock 123") == Net._fingerprint(question, "sock123") and Net._fingerprint(question, "sock124") != Net._fingerprint(question, "sock123"), "invite: capitals and spaces do not matter, letters do")
	Net.password = ""
	_test_letters()
	await _test_join_help()
	await _test_front_door()


## A router that lives in this file, so no test ever touches the real one.
class ToyDoor extends FrontDoor:
	var log: PackedStringArray = []
	var says_no: bool = false

	func _ask_router(port: int) -> Array:
		OS.delay_msec(30)
		log.append("open %d" % port)
		return [null, "", "Your router said no (1)."] if says_no else [UPNP.new(), "203.0.113.7", ""]

	func _tell_router_to_close(_router: UPNP, port: int) -> void:
		log.append("close %d" % port)


func _wait_for_door(door: FrontDoor, wanted: FrontDoor.State) -> bool:
	for frame: int in 600:
		if door.state == wanted and door._opener == null:
			return true
		OS.delay_msec(1)
		await get_tree().process_frame
	return false


func _test_front_door() -> void:
	_check(FrontDoor.is_public("134.20.3.4") and not FrontDoor.is_public("100.99.1.7") and not FrontDoor.is_public("192.168.1.4") and not FrontDoor.is_public("172.20.0.1") and not FrontDoor.is_public(""), "door: knows a real outside address from a home one")
	var real: FrontDoor = Net.door
	_check(real.state == FrontDoor.State.CLOSED, "door: nothing in the tests has opened the real one")
	_check(real._ask_router(24997)[0] == null, "door: and nothing in a test can")
	var toy := ToyDoor.new()
	Net.add_child(toy)
	Net.door = toy
	toy.open(24998)
	_check(toy.state == FrontDoor.State.OPENING, "door: asking does not make the game wait")
	_check(await _wait_for_door(toy, FrontDoor.State.OPEN) and Net.share_addresses()[0] == "203.0.113.7", "door: once open, the outside address comes first")
	_check(Net.invite_text().contains("203.0.113.7"), "door: and it is in the invite")
	Net.mode = Net.Mode.HOST
	var lobby := (load(Net.MENU_PATH.replace("menu", "lobby/lobby")) as PackedScene).instantiate() as Lobby
	Net.mode = Net.Mode.LOCAL
	var layer := CanvasLayer.new()
	add_child(layer)
	lobby._build_invite(layer)
	_check(lobby._invite_address.text.contains("203.0.113.7") and lobby._invite_reach.text.contains("anywhere"), "door: the lobby card shows it")
	Net.leave()
	_check(toy.state == FrontDoor.State.CLOSED and not lobby._invite_address.text.contains("203.0.113.7"), "door: leaving closes it")
	toy.open(24998)
	toy.close()  # changed our mind while the router was still thinking
	_check(await _wait_for_door(toy, FrontDoor.State.CLOSED), "door: closing while it opens is fine")
	toy.says_no = true
	toy.open(24998)
	_check(await _wait_for_door(toy, FrontDoor.State.FAILED) and lobby._invite_reach.text.contains("said no"), "door: a router that refuses is explained on the card")
	Net.door = real
	Net.remove_child(toy)  # quitting waits for the threads
	_check(toy.log == PackedStringArray(["open 24998", "close 24998", "open 24998", "close 24998", "open 24998"]), "door: whatever was opened was closed again %s" % str(toy.log))
	toy.free()
	lobby.free()
	layer.queue_free()
	await _frames(2)


## A browser cannot borrow letters from another font: everything we write has to be in ours or in symbols.ttf.
func _test_letters() -> void:
	var letters := load("res://assets/fonts/Fredoka.ttf") as FontFile
	var symbols := load("res://assets/fonts/symbols.ttf") as FontFile
	var known: String = letters.get_supported_chars() + symbols.get_supported_chars()
	var missing: Dictionary = {}
	for folder: String in ["res://scripts/", "res://scripts/board/", "res://scripts/trek/", "res://scripts/trek/events/", "res://scripts/minigames/"]:
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			for line: String in FileAccess.get_file_as_string(folder + file).split("\n"):
				if line.strip_edges().begins_with("#"):
					continue
				for index: int in line.length():
					if line.unicode_at(index) > 126 and not known.contains(line[index]):
						missing[line[index]] = file
	_check(missing.is_empty(), "letters: everything we write can be shown in a browser %s" % missing)
	Perf._bring_symbols()
	var table := RichTextLabel.new()
	get_tree().root.add_child(table)
	var bare: PackedStringArray = []
	for called: String in ["normal_font", "bold_font"]:
		if not table.get_theme_font(called).has_char("●".unicode_at(0)):
			bare.append(called)
	_check(bare.is_empty(), "letters: bold words in a table have the symbols too %s" % bare)
	table.queue_free()


## A friend who cannot reach the host must read why, instead of "Connecting" for ever.
func _test_join_help() -> void:
	_check(Net.no_answer_text("192.168.1.5").contains("Wi-Fi") and Net.no_answer_text("8.8.4.4").contains("newest invite"), "join: a home address and an outside address get their own advice")
	for address: String in Net.share_addresses():
		_check(Net.is_home_address(address) and not address.begins_with("100."), "invite: only addresses a friend can use without other programs")
	var tags: Dictionary = {NetWorld.tag_of(Minigame.LOBBY_PATH): true}
	for path: String in Lobby.GAME_PATHS:
		tags[NetWorld.tag_of(path)] = true
	_check(tags.size() == Lobby.GAME_PATHS.size() + 1, "online: every scene has a tag of its own")
	var old_port: int = Net.port
	Net.port = 24998  # nobody listens there, and never the port of a real lobby
	_check(Net.join_game("127.0.0.1") == OK, "join: starts calling an empty address")
	Net.last_message = ""
	Net.give_up()
	_check(Net.mode == Net.Mode.LOCAL and Net.last_message.begins_with("No answer from 127.0.0.1"), "join: gives up and says that nobody answered")
	Net.last_message = Net.no_answer_text("208.127.255.255")  # the longest text we show
	Net.port = old_port
	var menu := (load(Net.MENU_PATH) as PackedScene).instantiate() as Menu
	get_tree().root.add_child(menu)
	await _frames(3)
	menu._show_page(menu._home_page)
	await _frames(3)
	var ends: float = menu._status.get_global_rect().end.y - menu._holder.get_global_rect().position.y
	_check(menu._status.text.contains("newest invite") and ends + (menu._logo.size.y if menu._logo.visible else 0.0) <= 700.0, "join: the help fits on a screen of 720 (%d)" % ends)
	Net.last_message = ""
	menu.queue_free()
	await _frames(2)


## Opens a minigame for two players without CPUs and skips the countdown.
func _open(file: String) -> Minigame:
	Session.reset_points()
	Session.player_count = 2
	var game := (load("res://scenes/minigames/%s.tscn" % file) as PackedScene).instantiate() as Minigame
	game.auto_leave = false
	get_tree().root.add_child(game)
	await _frames(20)
	game.skip_intro()
	await _frames(3)
	return game


func _put(alien: Alien, at: Vector3, look: Vector3) -> void:
	alien.global_position = at
	alien.velocity = Vector3.ZERO
	alien.set_facing(look)


func _test_tilt() -> void:
	var game := await _open("slick_rink") as SlickRink
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	game.round_time = 30.0
	game._boulder_clock = 99.0
	_put(first, Vector3(2.0, 0.1, 1.0), Vector3.BACK)
	_put(second, Vector3(2.0, 0.1, -1.0), Vector3.BACK)
	await _frames(50)
	_check(game.tilt.x > 0.03 and game.height_at(Vector3(4.0, 0.0, 0.0)) < -0.1, "tilt: the ice leans to the side they stand on (%.1f degrees)" % rad_to_deg(game.tilt.x))
	_check(first.global_position.x > 2.2, "tilt: standing still, you slide downhill (%.1f m)" % (first.global_position.x - 2.0))
	_check(first.is_on_floor() and absf(first.global_position.y - game.height_at(first.global_position)) < 0.2, "tilt: your feet stay on the ice")
	game.queue_free()
	await _frames(2)


func _test_sock_bop() -> void:
	var game := await _open("sock_bop") as SockBop
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	_put(first, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(1.2, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	first.queue_action("shove")
	await _frames(4)
	_check(first.is_winding() and not second.is_stunned(), "sock bop: a punch winds up first, so it can be seen coming")
	await _frames(22)
	_check(game.hearts[1] == 3, "sock bop: a punch takes a heart")
	await _frames(120)
	_put(first, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(1.2, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	first.queue_action("shove")
	await _frames(12)
	second.queue_action("lunge")
	await _frames(14)
	_check(game.hearts[1] == 3 and (game.gold_left[1] as float) > 0.0, "sock bop: a dodge at the last moment gives a golden glove")
	_check(first.is_stunned(), "sock bop: whoever missed falls over")
	await _frames(100)
	_put(second, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	_put(first, Vector3(1.2, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	second.queue_action("shove")
	await _frames(26)
	_check(game.hearts[0] == 2, "sock bop: a golden punch counts double")
	await _frames(120)
	game.hearts[0] = 1
	_put(second, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	_put(first, Vector3(1.2, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	second.queue_action("shove")
	await _frames(26)
	_check(first.is_ghost() and game.rest == Rounds.Rest.WINNER and game.standing[1] == 4, "sock bop: no hearts left is out, and the round is over")
	await _frames(int((game.winner_seconds + game.ready_seconds) * 60.0) + 10)
	_check(game.round_now == 2 and not first.is_ghost() and game.hearts[0] == game.hearts_each, "sock bop: the next round starts with all hearts")
	# A block stops it: the heart stays, and the puncher staggers.
	_put(first, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(1.2, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	first.queue_action("shove")
	await _frames(8)
	second.queue_action("block")
	await _frames(18)
	_check(game.hearts[1] == game.hearts_each and game._blocks[1] == 1 and first._shove_cooldown > 0.3, "sock bop: a block stops the punch, and the puncher has to wait")
	await _frames(100)
	# A quarter bigger than they are: a glove that brushes past still hits.
	_put(first, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(1.0, 0.05, 0.66), Vector3.BACK)
	await _frames(3)
	first.queue_action("shove")
	await _frames(26)
	_check(game.hearts[1] == game.hearts_each - 1, "sock bop: a near hit is a hit")
	game.hearts[1] = game.hearts_each
	await _frames(100)
	# Beside the glove is beside it.
	_put(first, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(0.9, 0.05, 0.85), Vector3.BACK)
	await _frames(3)
	first.queue_action("shove")
	await _frames(26)
	_check(game.hearts[1] == game.hearts_each, "sock bop: a punch past somebody misses")
	await _frames(100)
	game.hearts[0] = 1
	_put(first, Vector3(1.2, 0.05, 0.0), Vector3.BACK)
	await _frames(2)
	_put(second, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	await _frames(3)
	second.queue_action("shove")
	await _frames(26)
	_check(game.wins[1] == 2, "sock bop: a round won gives a star")
	await _frames(int(game.winner_seconds * 60.0) + 10)
	_check(game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 1, "sock bop: two rounds won is the win, no third round")
	game.queue_free()
	await _frames(2)


## A dash hurts nobody and shoves go through it; a hit makes you safe for a second; ghosts can do nothing; names.
func _test_safe_moves() -> void:
	var game := await _open("trace_race")
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	first.controller = Alien.Controller.REMOTE
	second.controller = Alien.Controller.REMOTE
	_put(first, Vector3(-1.6, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(0.0, 0.05, 0.0), Vector3.LEFT)
	first.queue_action("lunge")
	var pressed_at: int = Engine.get_physics_frames()
	await _frames(20)
	_check(not second.is_stunned(), "dash: running into somebody does not hurt them")
	await _frames(60)
	first.queue_action("lunge")
	await _frames(3)
	_check(first.state_id() != Alien.State.LUNGING, "dash: not again after one second")
	await _frames(maxi(int(first.dash_cooldown * 60.0) + 4 - (Engine.get_physics_frames() - pressed_at), 0))
	first.queue_action("lunge")
	await _frames(2)
	_check(first.state_id() == Alien.State.LUNGING, "dash: ready again after %.1f s" % first.dash_cooldown)
	first.receive_shove(Vector3(8.0, 0.0, 0.0))
	_check(not first.is_stunned(), "dash: a shove goes right through it")
	await _frames(60)
	second.receive_shove(Vector3(4.0, 0.0, 0.0))
	_check(second.is_safe() and (second.pack_state() >> 11) & 1 == 1, "hit: safe afterwards, and friends see it")
	await _frames(int(second.hit_immunity * 60.0) - 8)
	second.receive_shove(Vector3(-9.0, 0.0, 0.0))
	_check(not second.is_stunned(), "hit: nobody can hit you again within %.1f s" % second.hit_immunity)
	await _frames(12)
	_check(not second.is_safe(), "hit: and then it is over")
	await _frames(20)
	_check(first._name != null and first._name.visible and first._name.text == "%s %s" % [Marks.of_seat(0), Session.seat_name(0)], "names: over the head, with the shape of the seat")
	Options.show_names = false
	await _frames(20)
	_check(not first._name.visible, "names: the setting hides them")
	Options.show_names = true
	first.enter_ghost()
	second.global_position = first.global_position * Vector3(1.0, 0.0, 1.0) + Vector3(0.6, 0.05, 0.0)
	second.velocity = Vector3.ZERO
	var stood: Vector3 = second.global_position
	for action: String in ["shove", "lunge", "jump", "grab", "throw", "block"]:
		first.queue_action(action)
		await _frames(6)
	await _frames(40)
	_check(second.global_position.distance_to(stood) < 0.1 and not second.is_stunned(), "ghost: cannot touch anybody")
	_check(first.rig.scale.x < 0.6, "ghost: is small")
	await _close(game)


## Jump over somebody, block, pick up, throw, wriggle free.
func _test_moves() -> void:
	var game := await _open("trace_race")
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	_put(first, Vector3(-2.0, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(0.0, 0.05, 0.0), Vector3.LEFT)
	first.controller = Alien.Controller.REMOTE
	second.controller = Alien.Controller.REMOTE
	await _frames(4)
	# Hop over: run at them, jump, and come down behind them. Nobody falls over.
	var highest: float = 0.0
	first.set_remote_move(Vector2.RIGHT)
	for frame: int in 60:
		if frame == 6:
			first.queue_action("jump")
		await _frames(1)
		highest = maxf(highest, first.global_position.y)
	first.set_remote_move(Vector2.ZERO)
	_check(highest > 1.65 and highest < 1.95 and first.global_position.x > 0.8 and absf(second.global_position.x) < 0.5, "moves: a jump clears somebody (%.2f m high)" % highest)
	# A shove goes under a jumper.
	_put(first, Vector3(-0.7, 1.2, 0.0), Vector3.RIGHT)
	_put(second, Vector3(0.7, 0.05, 0.0), Vector3.LEFT)
	second.queue_action("shove")
	await _frames(3)
	_check(not first.is_stunned(), "moves: a shove goes under your feet while you jump")
	await _frames(60)
	# Block.
	_put(first, Vector3(-0.7, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(0.7, 0.05, 0.0), Vector3.LEFT)
	await _frames(3)
	second.queue_action("block")
	await _frames(2)
	_check(second.is_blocking() and (second.pack_state() >> 14) & 1 == 1, "moves: block makes a bubble that friends see too")
	first.queue_action("shove")
	await _frames(8)
	_check(not second.is_stunned() and not first.is_stunned() and first.global_position.x < -0.75, "moves: a shove bounces off the bubble, back to whoever shoved")
	await _frames(45)
	_check(not second.is_blocking(), "moves: the bubble is gone after half a second")
	# Just hit: you walk as always, no player can hit you again, but the world can.
	_put(first, Vector3(-0.7, 0.05, 0.0), Vector3.RIGHT)
	first._stun_left = 0.0
	first._safe_left = 0.0
	first.receive_shove(Vector3.ZERO)
	await _frames(int(first.stun_seconds * 60.0) + 10)
	_check(first.is_safe() and not first.is_stunned(), "moves: after a hit you are up again before you can be hit again")
	var walked_from: float = first.global_position.x
	first.set_remote_move(Vector2.LEFT)
	await _frames(12)
	_check(walked_from - first.global_position.x > 0.6, "moves: and walk at full speed meanwhile (%.2f m)" % (walked_from - first.global_position.x))
	first.set_remote_move(Vector2.ZERO)
	first.receive_shove(Vector3.RIGHT * 5.0)
	_check(not first.is_stunned(), "moves: another player cannot hit you then")
	_check(first.hit_by_world(Vector3.RIGHT * 5.0) and first.is_stunned(), "moves: a hazard of the world can")
	await _frames(90)
	# Pick up, through the bubble, and throw.
	_put(first, Vector3(-0.5, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(0.5, 0.05, 0.0), Vector3.LEFT)
	await _frames(40)
	second.queue_action("block")
	await _frames(2)
	first.queue_action("grab")
	await _frames(4)
	_check(second.is_held() and first.carrying and second.global_position.y > 1.0, "moves: grab lifts somebody, even out of a bubble")
	first.queue_action("shove")
	await _frames(4)
	_check(not second.is_held() and second.is_stunned() and second.velocity.x > 2.0 and not first.carrying, "moves: and throws them where you look")
	await _frames(20)
	_check(not second.can_be_caught(), "moves: nobody is picked up twice in a row")
	# Wriggle free, and time runs out by itself.
	for way: String in ["wriggle", "wait", "leave"]:
		first._catch_wait = 0.0
		second._catch_safe = 0.0
		await _frames(50)
		_put(first, Vector3(-0.5, 0.05, 0.0), Vector3.RIGHT)
		_put(second, Vector3(0.5, 0.05, 0.0), Vector3.LEFT)
		await _frames(3)
		first.queue_action("grab")
		await _frames(3)
		var held: bool = second.is_held()
		if way == "leave":
			game.net_world.aliens.erase(0)  # what NetWorld does when a friend leaves
			first.queue_free()
			await _frames(3)
			_check(held and not second.is_held(), "moves: if the one who holds you leaves the game, you are free")
			break
		for press: int in Alien.WRIGGLES if way == "wriggle" else 0:
			second.queue_action("jump")
			await _frames(3)
		await _frames(2 if way == "wriggle" else 62)
		_check(held and not second.is_held() and not second.is_stunned() and not first.carrying, "moves: you get free, standing (%s)" % way)
	game.queue_free()
	await _frames(2)


func _test_lava_carpet() -> void:
	var game := await _open("lava_carpet") as LavaCarpet
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	_check(game.order.size() == LavaCarpet.Part.size() and first.is_on_floor(), "lava: a course of all six parts, and you start on the carpet")
	var loose: LavaCarpet.Tile = game._tiles.filter(func(tile: LavaCarpet.Tile) -> bool: return tile.period > 0.0)[0]
	var falls: float = loose.period - loose.down - loose.offset + loose.period * 4.0  # some moment it falls
	loose.gone_at = INF
	_check(game.depth(loose, falls - 0.1) < 0.0 and game.depth(loose, falls + 0.4) > 1.0 and game.depth(loose, falls - game.warning - 0.05) == 0.0, "lava: a tile shakes before it falls")
	var back: LavaCarpet.Tile = game._tiles[0]
	_check(game.depth(back, back.gone_at + 60.0) > 1.0 and game._tiles[-1].gone_at == INF, "lava: the carpet behind you falls for good, the finish stays")
	_put(first, Vector3(game.place(12, 0).x, 0.1, game.half_z() + 1.0), Vector3.BACK)
	await _frames(3)
	_check((game._burns[0] as int) == 1 and first.velocity.y > 3.0, "lava: it throws you back up")
	await _frames(100)
	_check(not first.is_ghost() and first.global_position.y > LavaCarpet.TOP - 0.2, "lava: and you land on the carpet")
	_put(second, Vector3(game.finish_x + 1.0, LavaCarpet.TOP + 0.1, 0.0), Vector3.RIGHT)
	await _frames(3)
	_check(game._finish_at.has(1) and game._call_left > 10.0, "lava: the first one home starts the last call")
	game._call_left = 0.0
	await _frames(3)
	_check(game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 1, "lava: whoever finished wins")
	await _close(game)


func _test_shelf_scramble() -> void:
	# The shelf is different every time: open new ones until one has two plain books above each other.
	var game: ShelfScramble = null
	var lower: ShelfScramble.Board = null
	var upper: ShelfScramble.Board = null
	for attempt: int in 30:
		game = await _open("shelf_scramble") as ShelfScramble
		for board: ShelfScramble.Board in game._boards:
			for above: ShelfScramble.Board in game._boards:
				var plain: bool = board.kind == ShelfScramble.Kind.BOOK and above.kind == ShelfScramble.Kind.BOOK
				var over: bool = absf(above.home.x - board.home.x) < board.half + above.half - 0.8
				if plain and over and board.home.y > 1.0 and board.home.y < 6.0 and absf(above.home.y - board.home.y - ShelfScramble.ROW) < 0.3:
					lower = board
					upper = above
		if lower != null:
			break
		game.queue_free()
		await _frames(2)
	_check(lower != null, "shelf: there are boards to climb")
	if lower == null:
		return
	var through: int = 0  # boards that would go through each other, or through the side of the bookcase
	for board: ShelfScramble.Board in game._boards:
		var room: float = ShelfScramble.SLIDE_WIDTH if board.kind == ShelfScramble.Kind.RULER else 0.0
		through += int(absf(board.home.x) + board.half + room > 9.15)
		for other: ShelfScramble.Board in game._boards:
			if other != board and absf(other.home.y - board.home.y) < 0.5:
				through += int(absf(other.home.x - board.home.x) < board.half + other.half + room)
	_check(through == 0, "shelf: no board ever slides through another one (%d)" % through)
	_check(ShelfScramble.ROW - ShelfScramble.THICK > 1.4, "shelf: you fit under the next board, hat and all")
	var climber: Alien = game.alien_of(0)
	var faller: Alien = game.alien_of(1)
	var x: float = clampf(upper.home.x, lower.home.x - lower.half + 0.3, lower.home.x + lower.half - 0.3)
	game.view = 4.5
	# The other one hangs in the air beside the shelf: on the floor below, the view would leave them behind.
	_put(faller, Vector3(7.5, lower.home.y + 1.0, 0.0), Vector3.BACK)
	faller.set_physics_process(false)
	_put(climber, Vector3(x, lower.home.y + 0.05, 0.0), Vector3.BACK)
	await _frames(4)
	climber.queue_action("jump")
	await _frames(70)
	_check(climber.is_on_floor() and absf(climber.global_position.y - upper.home.y) < 0.2, "shelf: you jump up through a board and land on it (%.1f m, board at %.1f m)" % [climber.global_position.y, upper.home.y])
	game._rise = 0.0
	game.view = upper.home.y + 1.0  # nobody high up: nobody pulls
	var calm: float = game.view
	game._elapsed = 10.0
	await _frames(30)
	calm = game.view - calm
	climber.global_position.y = upper.home.y
	game.view = upper.home.y - 3.0
	var pulled: float = game.view
	await _frames(30)
	pulled = game.view - pulled
	_check(pulled > calm * 1.8, "shelf: the view climbs faster when you are high up (%.2f m against %.2f m in half a second)" % [pulled, calm])
	_check(ShelfScramble.base_rise(69.0) > ShelfScramble.base_rise(45.0) * 1.8, "shelf: the end is a sprint")
	faller.set_physics_process(true)
	_put(faller, Vector3(0.0, game.view - ShelfScramble.OUT_BELOW - 0.3, 0.0), Vector3.BACK)
	await _frames(4)
	_check(faller.is_ghost(), "shelf: too far below the view is out")
	_check(game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 0, "shelf: the last one on the shelf wins")
	game.queue_free()
	await _frames(2)


func _test_slipper_derby() -> void:
	Session.reset_points()
	Session.player_count = 2
	var game := (load("res://scenes/minigames/slipper_derby.tscn") as PackedScene).instantiate() as SlipperDerby
	game.auto_leave = false
	get_tree().root.add_child(game)
	await _frames(60)
	var racer: Alien = game.alien_of(0)
	_check(racer.riding and racer.global_position.distance_to(racer.spawn_position) < 0.3, "derby: everybody sits on a ride and waits for GO")
	game.skip_intro()
	await _frames(70)
	var start: float = game._racers[0].progress
	_check(start > 3.0, "derby: the ride goes by itself (%.1f m in a second)" % (start - game._grid_of(0).x))
	var level: float = game.length * 0.20
	_put(racer, game.spot_at(level, 0.0, 0.05), Vector3(game.way_at(level).x, 0.0, game.way_at(level).y))
	game._racers[0].index = roundi(level / SlipperDerby.SPACING)
	game._racers[0].progress = level
	racer.controller = Alien.Controller.REMOTE  # no stick here
	racer.set_remote_move(Vector2.RIGHT)
	var nose: Vector3 = racer.facing()
	await _frames(20)
	_check(nose.signed_angle_to(racer.facing(), Vector3.UP) < -0.3, "derby: stick to the right turns to the right")
	await _frames(120)
	_check(racer.facing().angle_to(racer.ride_way) < racer.ride_limit + 0.25 and absf(game._racers[0].side) < game.half_width, "derby: nobody ends up driving back, or off the road")
	racer.set_remote_move(Vector2.ZERO)
	# Up the ramp, and off it.
	var before_ramp: float = game.ramps[0] * game.length - 7.0
	_put(racer, game.spot_at(before_ramp, 0.0, 0.05), Vector3(game.way_at(before_ramp).x, 0.0, game.way_at(before_ramp).y))
	racer.velocity = racer.facing() * game.top_speed
	game._racers[0].index = roundi(before_ramp / SlipperDerby.SPACING)
	game._racers[0].progress = before_ramp
	var top: float = 0.0
	var in_air: int = 0
	for tick: int in 110:
		await _frames(1)
		top = maxf(top, racer.global_position.y)
		in_air += int(not racer.is_on_floor() and game._racers[0].along > game.ramps[0] * game.length)
	_check(top > game.ramp_high + 0.5 and in_air > 18, "derby: the ramp is a real jump (%.1f m high, %.1f s in the air)" % [top, float(in_air) / 60.0])
	_check(racer.is_on_floor() and racer.global_position.y < 1.4, "derby: and you land on the road again")
	var tightest: float = INF
	for index: int in game._line.size():
		var turn: float = absf(game._way_of(index).angle_to(game._way_of((index + 6) % game._line.size())))
		tightest = minf(tightest, 3.0 / maxf(turn, 0.001))
	_check(tightest > 5.5, "derby: no bend is tighter than your speed allows (%.1f m)" % tightest)
	_check(game.length > 205.0, "derby: the track is twice as long as it was (%.0f m)" % game.length)
	var before: float = game._racers[0].progress
	var far: Vector2 = game.point_at(before + game.length * 0.5)
	_put(racer, Vector3(far.x, 0.1, far.y), Vector3.BACK)
	await _frames(10)
	_check(absf(game._racers[0].progress - before) < 8.0, "derby: cutting across to the far side gains nothing (%.1f m)" % (game._racers[0].progress - before))
	await _frames(70)
	racer.set_remote_move(Vector2.ZERO)
	var back := Vector2(racer.global_position.x, racer.global_position.z)
	_check(back.distance_to(game._line[game._racers[0].index]) < 1.5, "derby: a lost racer is put back on the road")
	var here: float = game._racers[0].progress
	var edge: Vector2 = game.point_at(here, game.half_width + 0.3)
	_put(racer, Vector3(edge.x, game.height_at(here) + 0.05, edge.y), Vector3.BACK)
	var aside: Vector2 = game.way_at(here)
	racer.velocity = Vector3(-aside.y, 0.0, aside.x) * 6.0
	await _frames(3)
	_check(absf(game._racers[0].side) < game.half_width and racer.velocity.dot(Vector3(-aside.y, 0.0, aside.x)) < 0.0, "derby: the bumper throws you back onto the track")
	var ticks: int = 0
	while game._racers[0].finish < 0.0 and ticks < 1800:
		var next: Vector2 = game.point_at(game._racers[0].progress + 1.5)
		var way: Vector2 = game.way_at(game._racers[0].progress + 1.5)
		_put(racer, Vector3(next.x, game.height_at(game._racers[0].progress + 1.5) + 0.05, next.y), Vector3(way.x, 0.0, way.y))
		await _frames(1)
		ticks += 1
	_check(game._racers[0].finish > 0.0 and game._racers[0].progress >= game.length * 3.0, "derby: three laps and you are in")
	_check(game.layout == 2, "derby: every lap has its own strips and milk")
	_check(racer.ride_auto and not racer.frozen, "derby: after the finish it rolls on, out of the way")
	_check(game.phase == Minigame.Phase.PLAYING and game._last_call > 8.0, "derby: the others get ten more seconds")
	game._last_call = 0.02
	await _frames(5)
	_check(game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 0, "derby: the first one in wins")
	game.queue_free()
	await _frames(2)
	await _test_derby_boost()


## Whoever is last rolls exactly a tenth faster than the first, also when somebody behind them has left.
func _test_derby_boost() -> void:
	var bots_before: int = Session.bot_count
	Session.bot_count = 0
	var game := await _open_with("slipper_derby", 3) as SlipperDerby
	var speeds: Callable = func(seat: int, place: int) -> float:
		var racer: SlipperDerby.Racer = game._racers[seat]
		racer.place = place
		racer.pace = 1.0
		racer.milk = 0.0
		game._follow(game.alien_of(seat), racer, 0.0)
		return game.alien_of(seat).speed_scale
	for seat: int in 3:
		game._racers[seat].place = seat + 1
	var first: float = speeds.call(0, 1)
	var last: float = speeds.call(2, 3)
	_check(is_equal_approx(last, first * 1.1), "derby: the last one gets 10%% on the first (%.3f against %.3f)" % [last, first])
	_leave(game, 2)
	_check(is_equal_approx(speeds.call(1, 2) as float, speeds.call(0, 1) as float * 1.1), "derby: and still all of it when somebody behind has left")
	game.queue_free()
	await _frames(2)
	Session.bot_count = bots_before
	Session.player_count = 2


## Gone from the game, as when a friend closes it.
func _leave(game: Minigame, seat: int) -> void:
	game.net_world.aliens[seat].queue_free()
	game.net_world.aliens.erase(seat)


func _test_team_sizes() -> void:
	for many: int in [4, 6, 7, 8]:
		var fine: bool = true
		for go: int in 20:
			var people: Array[int] = []
			people.assign(range(many))
			Teams.draw(people)
			var sizes: Array = range(Teams.count()).map(func(side: int) -> int: return Teams.members(side).size())
			var total: int = sizes.reduce(func(sum: int, size: int) -> int: return sum + size, 0)
			fine = fine and Teams.sides.size() == many and total == many and Teams.count() == (3 if many in [6, 7] else 2) and sizes.max() - sizes.min() <= 1
			var score: Dictionary = {}
			for seat: int in people:  # one team well ahead
				score[seat] = float(seat) + (100.0 if Teams.sides[seat] == 0 else 0.0)
			for row: Array in Teams.share(Minigame.rank(score)):
				if Teams.sides[row[0]] == 0:
					fine = fine and row[2] == 1 and row[3] == Minigame.points_for(1, many)
		_check(fine, "teams: %d players, everybody in one team, as even as it goes, the best team all get first place" % many)
	Teams.clear()


## Somebody who was out and then left must not end it for the two who are still in.
func _test_leavers() -> void:
	var bots_before: int = Session.bot_count
	Session.bot_count = 0
	for file: String in ["laser_hop", "biscuit_tower", "brick_breach", "shelf_scramble"]:
		var game: Minigame = await _open_with(file, 3)
		game.skip_intro()
		await _frames(3)
		var out: Dictionary = game.get("_out_at")
		out[0] = 1.0
		game.alien_of(0).enter_ghost()
		_leave(game, 0)
		await _frames(3)
		_check(not game.is_over() and game.phase == Minigame.Phase.PLAYING, "leaver: %s goes on while two are still in" % file)
		out[1] = 2.0
		_check(game.is_over(), "leaver: %s is over when one is left" % file)
		await _close(game)
	var core := await _open_with("hot_core", 3) as HotCore
	core.skip_intro()
	await _frames(3)
	core._give(core.alien_of(0))
	core.fuse = 20.0
	_leave(core, 0)
	await _frames(3)
	_check(core.holder > 0 and core.alien_of(core.holder) != null, "leaver: somebody else holds the core at once")
	await _close(core)
	Session.bot_count = bots_before
	Session.player_count = 2


func _test_team_rules() -> void:
	var bots_before: int = Session.bot_count
	Session.bot_count = 0
	var two: Dictionary[int, int] = {0: 0, 1: 0, 2: 1, 3: 1}
	var trace := await _open_with("trace_race", 4) as TraceRace
	Teams.sides.assign(two)
	trace.owners[0] = 1
	trace.owners[1] = 2
	_check(not trace._take(0, 0) and trace.owners[0] == 1 and trace._take(1, 0), "teams: painting over your own team changes nothing")
	# A jump does not get you over the low fence.
	var jumper: Alien = trace.alien_of(0)
	trace.skip_intro()
	await _frames(3)
	_put(jumper, Vector3(trace.half().x - 0.6, 0.05, 0.0), Vector3.RIGHT)
	jumper.velocity = Vector3(12.0, 9.0, 0.0)
	await _frames(40)
	_check(jumper.global_position.x < trace.half().x + 0.1, "fence: nobody jumps over it (%.1f of %.1f)" % [jumper.global_position.x, trace.half().x])
	jumper.global_position = Vector3(trace.half().x + 3.0, 0.05, 0.0)
	await _frames(3)
	_check(jumper.global_position.x < trace.half().x, "fence: whoever still gets out is put back")
	await _close(trace)
	var maze := await _open_with("memory_maze", 4) as MemoryMaze
	Teams.sides.assign(two)
	maze._walked = {0: 1, 2: 4}
	_check(maze.knows(1, 0) and not maze.knows(1, 2) and maze.knows(3, 2) and not maze.knows(3, 0), "teams: a safe tile lights up for the whole team, and only for them")
	await _close(maze)
	var wall := await _open_with("brick_breach", 4) as BrickBreach
	Teams.sides.assign(two)
	var side: int = wall.side_of[0]
	_check(wall._harmless(1, side) and wall._harmless(0, side) and not wall._harmless(2, side), "teams: a ball from your team does not break your wall")
	await _close(wall)
	var cards := await _open_with("card_flip", 4) as CardFlip
	Teams.sides.assign(two)
	cards.skip_intro()
	await _frames(3)
	cards._elapsed = CardFlip.PEEK + 0.1
	for index: int in cards._cards.size():
		cards._cards[index].symbol = index / 2
	cards._cards[0].opened_by = 0
	cards._cards[0].close_in = 5.0
	_put(cards.alien_of(1), cards.place_of(cards._cards[1].slot) + Vector3(0.0, 0.1, 0.0), Vector3.BACK)
	await _frames(3)
	cards._on_flip(cards.alien_of(1))
	_check(cards._cards[0].owner == 1 and cards._cards[1].owner == 1 and cards._news.is_empty(), "teams: a pair completed together is nobody's theft, and the second one gets it")
	await _close(cards)
	Teams.clear()
	Session.bot_count = bots_before
	Session.player_count = 2


func _test_cpu_level() -> void:
	var before: int = Options.cpu_level
	var alien := Alien.new()
	alien.player_index = 1
	var bot := Bot.new()
	bot._alien = alien
	var got: Array[float] = []
	for level: int in 3:
		Options.cpu_level = level
		got.append(bot.by_level(1.0, 2.0, 3.0))
	_check(got == ([1.0, 2.0, 2.0 + alien.hard_edge] as Array[float]) and got[2] > 2.0, "cpu level: easy, normal and hard each get their own numbers, right away")
	Session.seat_levels = [2, 0]
	_check(Session.cpu_level(1) == 0 and Session.cpu_level(3) == 2, "cpu level: one seat can differ (for measuring)")
	Session.seat_levels = []
	bot.free()
	alien.free()
	Options.cpu_level = before


func _tap_pad(device: int, button: JoyButton) -> void:
	_press_pad(device, button, true)
	await _frames(3)
	_press_pad(device, button, false)
	await _frames(3)


## The whole menu can be used with a controller, whichever number it has.
func _test_menu_with_pad() -> void:
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as Control
	get_tree().root.add_child(menu)
	await _frames(5)
	for device: int in [0, 2]:
		var first: Control = get_viewport().gui_get_focus_owner()
		await _tap_pad(device, JOY_BUTTON_DPAD_DOWN)
		_check(first != null and get_viewport().gui_get_focus_owner() != first, "menu: the d-pad of controller %d moves to the next button" % (device + 1))
		for button: Node in menu.find_children("*", "Button", true, false):
			if (button as Button).text == "By address":  # not Multiplayer: that opens a real lobby
				(button as Button).grab_focus()
		await _tap_pad(device, JOY_BUTTON_A)
		_check(menu.find_children("*", "LineEdit", true, false).size() > 1, "menu: X on controller %d selects" % (device + 1))
		await _tap_pad(device, JOY_BUTTON_B)
		_check(menu.find_children("*", "LineEdit", true, false).size() <= 1, "menu: Circle on controller %d goes back" % (device + 1))
	await _test_picker(menu)
	_test_progress()
	await _test_menu_pages(menu as Menu)
	menu.queue_free()
	await _frames(2)
	var pause := PauseMenu.new()
	add_child(pause)
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _frames(2)
	await _tap_pad(2, JOY_BUTTON_START)
	var opened: bool = pause._root != null
	await _tap_pad(2, JOY_BUTTON_A)
	_check(opened and pause._root == null, "pause: Options opens it, X on Keep playing closes it")
	await _tap_pad(2, JOY_BUTTON_START)
	var tabs := pause.find_children("*", "TabContainer", true, false)[0] as Tabs
	var words := func() -> String: return " ".join((tabs.get_current_tab_control().find_children("*", "Button", true, false) + tabs.get_current_tab_control().find_children("*", "Label", true, false)).map(func(what: Node) -> String: return str(what.get("text"))))
	_check(tabs.get_tab_title(0) == "Menu" and not (words.call() as String).contains("Sound"), "pause: the settings are out of sight")
	await _tap_pad(2, JOY_BUTTON_RIGHT_SHOULDER)
	var page: Control = tabs.get_current_tab_control()
	_check(tabs.get_tab_title(tabs.current_tab) == "Sound" and (words.call() as String).contains("Sound") and page.is_ancestor_of(get_viewport().gui_get_focus_owner()), "pause: R1 turns to the sound, ready to use")
	_check((pause._root.get_child(0).get_child(0) as Control).size.y <= 700.0, "pause: it fits on a screen of 720")
	await _tap_pad(2, JOY_BUTTON_LEFT_SHOULDER)
	_check(tabs.current_tab == 0, "pause: L1 turns back")
	await _tap_pad(2, JOY_BUTTON_RIGHT_SHOULDER)
	await _tap_pad(2, JOY_BUTTON_RIGHT_SHOULDER)
	_check(tabs.get_tab_title(tabs.current_tab) == "Options" and (words.call() as String).contains("Shake"), "pause: and the options after that")
	await _tap_pad(2, JOY_BUTTON_START)
	pause.queue_free()
	get_tree().paused = false
	process_mode = Node.PROCESS_MODE_INHERIT
	await _frames(2)


## Two ways in, both lead to the lobby, and nothing about your alien or the games is asked here. Every page fits on the screen.
func _test_menu_pages(menu: Menu) -> void:
	menu._show_page(menu._home_page)
	await _frames(3)
	var texts: PackedStringArray = PackedStringArray(menu.find_children("*", "Label", true, false).map(func(label: Node) -> String: return (label as Label).text))
	_check(texts.has("Single Player") and texts.has("Multiplayer") and not texts.has("Board game") and not texts.has("Minigames"), "menu: only how you play is asked")
	_check(menu.find_children("*", "Stepper", true, false).is_empty() and menu.find_children("*", "NameBox", true, false).is_empty(), "menu: your alien is not dressed here")
	if not menu._has_rooms():  # the download: a pasted invite is enough
		menu._code.text = "hello"
		menu._on_join_invite()
		_check(Net.mode == Net.Mode.LOCAL and menu._status.text.contains("whole invite"), "menu: something that is no invite is not dialled")
		menu._status.text = ""
		_check(menu._kept_password().length() >= 4 and menu._kept_password() == Options.host_password, "menu: a lobby always gets a password")
	for page: Callable in [menu._home_page, menu._address_page, menu._options_page] as Array[Callable]:
		menu._show_page(page)
		await _frames(3)
		var tall: float = menu._holder.get_global_rect().end.y - menu._logo.get_global_rect().position.y
		_check(tall <= 700.0 and menu.get_viewport().gui_get_focus_owner() != null, "menu: %s fits on a screen of 720 (%d) and has a button to start from" % [page.get_method(), tall])


## The screen with all games, with a controller only.
func _test_picker(menu: Control) -> void:
	menu.call("_open_picker")
	await _frames(5)
	var picker := menu.get_child(-1) as GamePicker
	var asked: Array[PackedStringArray] = []
	picker.play_asked.disconnect(Callable(menu, "_play_games"))
	picker.play_asked.connect(func(paths: PackedStringArray) -> void: asked.append(paths))
	await _tap_pad(0, JOY_BUTTON_A)
	_check(Options.chosen_games().size() == Lobby.GAME_PATHS.size() - 1 and not Options.is_chosen(Lobby.GAME_PATHS[0]), "picker: X switches a game off")
	await _tap_pad(0, JOY_BUTTON_DPAD_RIGHT)
	await _tap_pad(0, JOY_BUTTON_X)
	_check(asked.size() == 1 and asked[0] == PackedStringArray([Lobby.GAME_PATHS[1]]), "picker: Square plays only the one you are on")
	picker._on_play()
	_check(asked[1].size() == Lobby.GAME_PATHS.size() - 1, "picker: Play plays the ones that are on")
	picker._set_all(false)
	_check(picker._play.disabled, "picker: with none on there is nothing to play")
	picker._set_all(true)
	await _tap_pad(0, JOY_BUTTON_B)
	await _frames(3)
	_check(not is_instance_valid(picker), "picker: Circle closes it")


## The file with your level: an old one is brought up to date, a broken one is replaced by its copy, a newer one loses nothing.
func _test_save_file() -> void:
	const PATH: String = "user://test_save.json"
	var clean := func() -> void:
		for tail: String in ["", ".bak", ".broken", ".new"]:
			if FileAccess.file_exists(PATH + tail):
				DirAccess.remove_absolute(PATH + tail)
	var put := func(text: String) -> void:
		var file := FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(text)
		file.close()
	clean.call()
	Progress.load_from(PATH)
	_check(SaveFile.last == "new" and Progress.points == 0, "save: no file yet, you begin at level 1")
	put.call('{"version": 1, "points": 777, "numbers": {"games": 12}, "games": {"trace_race": [2, 1]}, "badges": ["win", "first"]}')  # as 0.15.0 wrote it
	Progress.load_from(PATH)
	_check(Progress.points == 777 and Progress.much("games") == 12 and Progress.badges == ["win", "first"] and Progress.games["trace_race"] == [2, 1], "save: everything out of a file of 0.15.0 is still there")
	put.call('{"points": 50}')
	Progress.load_from(PATH)
	_check(Progress.points == 50 and Progress.badges.is_empty(), "save: also out of one without a version or half empty")
	put.call('{"version": 9, "points": 900, "badges": ["win", "moonwalk"], "pets": {"cat": 3}}')  # from a game that does not exist yet
	Progress.load_from(PATH)
	Progress.points += 1
	_check(Progress.save_to(PATH), "save: it writes")
	var after: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	_check(after["points"] == 901.0 and after["pets"] == {"cat": 3.0} and (after["unknown_badges"] as Array).has("moonwalk") and after["version"] == 9.0, "save: an older game keeps what a newer one wrote")
	Progress.points = 902
	Progress.save_to(PATH)
	put.call('{"version": 2, "points": 9')  # the power went out
	Progress.load_from(PATH)
	_check(SaveFile.last == "backup" and Progress.points == 901, "save: a broken file is replaced by the copy of last time (%d)" % Progress.points)
	Progress.save_to(PATH)
	_check(FileAccess.file_exists(PATH + ".broken") and SaveFile.read(PATH, 2)["points"] == 901.0, "save: the broken one is put aside, not thrown away")
	clean.call()
	Progress.forget()


## Levels and badges: they count right, never go down, and a broken file does no harm.
func _test_progress() -> void:
	Progress.forget()
	_check(Progress.level() == 1 and Progress.points == 0, "levels: everybody begins at 1")
	var news: Progress.News = Progress.game_over(Lobby.GAME_PATHS[0], 1, 4, 4, false, 0, false)
	_check(news.points > 0 and Progress.points == news.points, "levels: a game brings points")
	_check(news.badges.has("first") and news.badges.has("win") and not news.badges.has("friends"), "badges: first game and first win (%s)" % [news.badges])
	var last: Progress.News = Progress.game_over(Lobby.GAME_PATHS[1], 4, 4, 4, false, 0, true)
	_check(last.points > 0 and last.badges.has("friends") and not last.badges.has("win"), "levels: the last one gets points too, and no badge twice (%s)" % [last.badges])
	Progress.game_over(Lobby.GAME_PATHS[1], 1, 8, 8, true, 3, false)
	_check(Progress.badges.has("team") and Progress.badges.has("full") and Progress.badges.has("hard"), "badges: as a team, with eight, against hard CPUs (%s)" % [Progress.badges])
	var before: int = Progress.level()
	for index: int in 60:
		Progress.game_over(Lobby.GAME_PATHS[index % Lobby.GAME_PATHS.size()], 8, 8, 8, false, 0, false)
	_check(Progress.level() > before and Progress.badges.has("all_kinds") and Progress.badges.has("last"), "levels: they go up, also without winning")
	_check(Progress.board_over(1, 25, true).badges.has("board_win"), "badges: a board won")
	for at_level: int in range(1, 60):
		if Progress.title_of(at_level).is_empty() or Progress.step_of(at_level) <= 0:
			_check(false, "levels: level %d has a title and an end" % at_level)
	for badge: String in Progress.BADGES:
		_check(Progress.picture_of(badge) != null, "badges: %s has a picture" % badge)
	Progress.read_from({"points": "many", "numbers": [1], "games": {"x": 3, "trace_race": [2, 1]}, "badges": ["win", "win", "rubbish"]})
	_check(Progress.points == 0 and Progress.badges == ["win"] and Progress.games.size() == 1, "levels: a broken file does no harm")
	_test_save_file()
	Progress.forget()


func _close(game: Minigame) -> void:
	game.queue_free()
	await _frames(2)


func _test_laser_hop() -> void:
	var game := await _open("laser_hop") as LaserHop
	var first: Alien = game.alien_of(0)
	game._safe.clear()
	var beam: LaserHop.Beam = game._beams[0]
	var on_beam: Vector3 = Vector3(cos(beam.angle), 0.0, sin(beam.angle)) * 2.6
	_check(game.touches(beam, on_beam) and not game.touches(beam, on_beam + Vector3.UP * 0.6) and not game.touches(beam, -on_beam), "laser: the red beam hits your feet, a jump clears it")
	_put(first, on_beam + Vector3(0.0, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	_check(game.lives[0] == 2 and first.is_stunned(), "laser: touching it costs a life")
	_put(first, on_beam.rotated(Vector3.UP, 0.05) + Vector3(0.0, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	_check(game.lives[0] == 2, "laser: right after a hit you are safe")
	var second_beam: LaserHop.Beam = game._beams[1]
	game.elapsed = (LaserHop.JOINING[1][0] as float) - game.charge_seconds * 0.5
	_put(first, Vector3(0.0, 0.05, 3.0), Vector3.BACK)
	await _frames(2)
	_check(second_beam.charge > 0.3 and not second_beam.on, "laser: a new one charges up before it burns")
	var angle: float = second_beam.angle
	var charging: Dictionary = game.collect_state()
	second_beam.charge = 0.0
	second_beam.angle = 0.0
	game.apply_state(charging)
	_check(second_beam.charge > 0.3 and not second_beam.on and absf(second_beam.angle - angle) < 0.01, "laser: friends see it charging at the same place")
	game.lives[1] = 1
	game.hurt(game.alien_of(1), Vector3.ZERO)
	await _frames(3)
	_check(game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 0, "laser: the last one in wins")
	await _close(game)


func _test_bedroom_dash() -> void:
	var game := await _open("bedroom_dash") as BedroomDash
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	_put(first, Vector3(BedroomDash.START + BedroomDash.PART + 0.8, 0.1, 0.0), Vector3.RIGHT)
	await _frames(10)
	var flag: float = game._flags[0]
	_check(flag > BedroomDash.START + BedroomDash.PART, "dash: reaching a new part sets the checkpoint")
	_put(first, Vector3(flag + 5.0, -3.0, 0.0), Vector3.RIGHT)
	await _frames(3)
	_check(absf(first.global_position.x - flag) < 1.0 and first.global_position.y > 0.0, "dash: falling puts you back at the checkpoint")
	_put(second, Vector3(game.finish_x + 0.6, 0.1, 0.0), Vector3.RIGHT)
	await _frames(3)
	_check(game._finish_at.has(1) and game._call_left > 10.0 and (game.scores()[1] as float) > (game.scores()[0] as float), "dash: the first one in starts the last call")
	game._call_left = 0.02
	await _frames(4)
	_check(game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 1, "dash: then it ends, the first one in wins")
	await _close(game)


func _test_biscuit_tower() -> void:
	var game := await _open("biscuit_tower") as BiscuitTower
	game._star_clock = 99.0
	var first: Alien = game.alien_of(0)
	await _frames(6)
	var middle: BiscuitTower.Biscuit = game.biscuit_under(first.global_position)
	_put(first, middle.home + Vector3(0.0, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	var below: BiscuitTower.Biscuit = game.biscuit_under(first.global_position)
	_check(below != null and below.cracked and not below.gone, "biscuits: the first step only cracks one")
	await _frames(int((game.stand_seconds + game.crumble_seconds) * 60.0) + 75)
	_check(below.gone and BiscuitTower.storey_of(first.global_position) == 1 and not first.is_ghost(), "biscuits: stand too long and you drop one floor")
	_put(game.alien_of(1), Vector3(0.0, -BiscuitTower.DROP * float(BiscuitTower.FLOORS - 1) - 2.5, 0.0), Vector3.BACK)
	await _frames(4)
	_check(game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 0, "biscuits: below the last floor you are out")
	await _close(game)


func _test_snack_stack() -> void:
	Session.hats[0] = 3
	Session.glasses[0] = 2
	var game := await _open("snack_stack") as SnackStack
	_check(game.alien_of(0).rig.hat == 0, "snack stack: the hat makes room for the snacks")
	_check(game.alien_of(0).rig.glasses == 2, "snack stack: glasses stay on in a game")
	Session.hats[0] = 0
	Session.glasses[0] = 0
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	var stack: SnackStack.Stack = game._stacks[0]
	_check(game.recipe.size() == game.recipe_length and game.recipe[0] == SnackStack.Food.BREAD and game.recipe[-1] == SnackStack.Food.BREAD, "snack: a recipe with bread at both ends")
	game._bomb_clock = 999.0
	for piece: SnackStack.Piece in game._pieces:
		piece.away = 999.0
	var next: SnackStack.Piece = game._pieces[0]
	next.away = 0.0
	next.at = Vector2(0.0, 0.0)
	next.kind = game.recipe[1]
	_put(second, Vector3(-3.0, 0.05, 2.5), Vector3.RIGHT)
	_put(first, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	await _frames(3)
	_check(stack.count == 0, "snack: the wrong food stays where it is")
	next.kind = game.recipe[0]
	await _frames(3)
	_check(stack.count == 1 and next.away > 0.0, "snack: the next one of the recipe goes on your head")
	stack.count = 4
	_put(second, Vector3(-1.2, 0.05, 0.0), Vector3.RIGHT)
	await _frames(3)
	second.queue_action("shove")
	await _frames(12)
	_check(stack.count == 4 and not first.is_stunned(), "snack: nobody can shove")
	var bomb := SnackStack.Bomb.new()
	bomb.id = 900
	bomb.at = Vector2(first.global_position.x + 0.5, first.global_position.z)
	bomb.age = game.bomb_fall - 0.05
	game._bombs.append(bomb)
	_put(second, Vector3(-4.5, 0.05, 2.5), Vector3.RIGHT)
	await _frames(8)
	_check(stack.count == 4 - game.bomb_takes, "snack: a bomb blows the top off (%d left)" % stack.count)
	await _frames(90)
	stack.count = game.recipe.size()
	_put(first, game._plates[0] + Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	await _frames(6)
	_check((game.wins.get(0, 0) as int) == 1 and game.rest != Rounds.Rest.NONE, "snack: a whole sandwich on your own plate wins the round")
	await _close(game)


func _test_card_flip() -> void:
	var game := await _open("card_flip") as CardFlip
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	game._elapsed = CardFlip.PEEK + 0.1
	for index: int in game._cards.size():
		game._cards[index].symbol = index / 2
	var flip := func(alien: Alien, index: int) -> void: _put(alien, game.place_of(game._cards[index].slot) + Vector3(0.0, 0.1, 0.0), Vector3.BACK)
	flip.call(first, 0)
	await _frames(3)
	first.queue_action("grab")
	await _frames(3)
	flip.call(first, 1)
	await _frames(3)
	first.queue_action("grab")
	await _frames(3)
	_check(game.pairs[0] == 1 and game._cards[0].owner == 0, "cards: two of the same are yours")
	flip.call(first, 2)
	await _frames(3)
	first.queue_action("grab")
	await _frames(3)
	flip.call(first, 4)
	await _frames(3)
	first.queue_action("grab")
	await _frames(3)
	_check(game._cards[2].opened_by == 0 and game._cards[4].opened_by == 0, "cards: two different ones stay open for a moment")
	await _frames(65)
	_check(game._cards[2].opened_by < 0 and game._cards[4].opened_by < 0 and game.pairs[0] == 1, "cards: then they close again")
	flip.call(first, 6)
	await _frames(3)
	first.queue_action("grab")
	flip.call(second, 7)
	await _frames(3)
	second.queue_action("grab")
	await _frames(3)
	_check(game.pairs[1] == 1 and game.pairs[0] == 1 and game._cards[6].owner == 1 and game._cards[7].owner == 1, "cards: the twin of a rival's open card steals the pair")
	flip.call(first, 8)
	await _frames(3)
	first.queue_action("shove")
	await _frames(20)
	_check(game._cards[8].opened_by == 0, "cards: the shove button turns a card too")
	await _close(game)


func _test_hot_core() -> void:
	var game := await _open("hot_core") as HotCore
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	game._give(first)
	game.fuse = 20.0
	_put(first, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(1.2, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	first.queue_action("shove")
	await _frames(8)
	_check(game.holder == 1, "core: a shove passes it on")
	await _frames(90)
	_put(second, Vector3(-2.5, 0.05, 0.0), Vector3.RIGHT)
	_put(first, Vector3(1.0, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	second.queue_action("grab")
	await _frames(3)
	_check(game.loose and game.holder < 0, "core: you can throw it")
	await _frames(30)
	_check(game.holder == 0, "core: it sticks to whoever it hits")
	game.fuse = 0.01
	await _frames(3)
	_check(game.lives[0] == 2 and game.lives[1] == 3, "core: when it blows, the holder loses a life")
	game._rest = 60.0
	game._safe.clear()
	await _frames(60)
	# A throw a little off bends toward the one it was aimed at.
	_put(first, Vector3(-3.0, 0.05, 0.0), Vector3(1.0, 0.0, 0.12))
	_put(second, Vector3(3.2, 0.05, 1.6), Vector3.LEFT)
	game._give(first)
	game.fuse = 20.0
	await _frames(2)
	game._on_throw(first)
	_check(game._target == second, "core: a throw knows whom it was meant for")
	var straight: Vector3 = game._core_speed
	await _frames(12)
	_check(straight.signed_angle_to(game._core_speed, Vector3.UP) < -0.1, "core: and bends a little toward them")
	# A dive at the right moment sends it back.
	game._core_at = Vector3(1.9, 0.7, 1.6)
	game._core_speed = Vector3.RIGHT * HotCore.THROW
	second.queue_action("lunge")
	await _frames(6)
	_check(game._backs == 1 and game.loose and game._core_speed.x < -5.0, "core: a dive just in time sends it back")
	await _frames(45)
	_check(game.holder == 0, "core: straight to whoever threw it")
	# The wall: solid all round and too high to jump.
	game.fuse = 20.0
	_put(second, HotCore.out_of(1) * (game.half() - 0.8), HotCore.out_of(1))
	second.velocity = HotCore.out_of(1) * 12.0 + Vector3(0.0, 9.0, 0.0)
	await _frames(20)
	_check(second.global_position.dot(HotCore.out_of(1)) < game.half(), "core: nobody jumps over the wall")
	await _close(game)


func _test_toy_traffic() -> void:
	var game := await _open("toy_traffic") as ToyTraffic
	var first: Alien = game.alien_of(0)
	game._clocks.fill(99.0)
	game._cars.clear()
	game._box_clock = 99.0
	game._boxes.clear()
	game._big_clock = 99.0
	game._boxes[500] = Vector3(1.0, 0.0, game.lane_z(3))
	_put(first, Vector3(1.0, 0.05, game.lane_z(3)), Vector3.RIGHT)
	await _frames(3)
	_check(game.parcels[0] == 1 and game._boxes.is_empty(), "traffic: walking over a parcel takes it")
	var car := ToyTraffic.Car.new()
	car.id = 700
	car.lane = 3
	car.x = -4.0
	car.speed = 8.0
	game._cars.append(car)
	game._blame[0] = [1, game._elapsed + 0.4]
	await _frames(45)
	_check(game.parcels[0] == 0 and game.parcels[1] == 1, "traffic: run over, you lose it, and whoever shoved you gets one")
	game._cars.clear()
	var way: float = game.way
	game._turn_in = 0.05
	await _frames(6)
	_check(game.way == -way, "traffic: after the siren everything drives the other way")
	first.queue_action("jump")
	await _frames(6)
	_check(first.global_position.y < 0.3, "traffic: no jumping over the cars")
	_check(game.lane_count() == 6 and ToyTraffic.LANE_COUNTS[6] == 8, "traffic: six lanes, eight for eight players")
	_put(first, Vector3(0.0, 0.05, game.kerb()), Vector3.RIGHT)
	await _frames(70)  # back on its feet
	game._big_clock = 0.0
	await _frames(3)
	_check(game._big.is_finite() and game.big_worth() == game.big_from, "traffic: a big parcel lands in the middle of the road")
	game._big_age = game.big_grows * 2.0 + 0.1
	_check(game.big_worth() == game.big_from + 2, "traffic: the longer it lies there, the more it is worth")
	var had: int = game.parcels[0]
	first.velocity = Vector3.ZERO
	_put(first, game._big + Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	await _frames(3)
	_check(game.parcels[0] == had + game.big_from + 2 and not game._big.is_finite(), "traffic: and whoever gets there first has it")
	await _close(game)


func _test_brick_breach() -> void:
	var game := await _open("brick_breach") as BrickBreach
	var first: Alien = game.alien_of(0)
	var side: Vector3 = game.out_of(game.side_of[0] as int)
	var ball: BrickBreach.Ball = game._balls[0]
	_put(first, Vector3(0.0, 0.05, 4.5), Vector3.BACK)
	ball.at = side * 4.0 + Vector3(0.0, 0.42, 0.0)
	ball.speed = side * 8.0
	await _frames(20)
	_check((game.bricks[0] as PackedByteArray).count(1) == game.brick_count() - 1, "bricks: a ball at your wall breaks one")
	_put(first, Vector3(0.0, 0.05, 0.0), -side)
	ball.at = -side * 1.0 + Vector3(0.0, 0.42, 0.0)
	ball.speed = side * 0.5
	ball.quiet = 0.5
	first.queue_action("shove")
	await _frames(4)
	_check(ball.owner == 0 and ball.speed.dot(-side) > 9.0, "bricks: a shove smashes the ball away (%.1f m/s)" % ball.speed.length())
	var before: int = (game.bricks[0] as PackedByteArray).count(1)
	_put(first, Vector3(0.0, 0.05, 4.5), Vector3.BACK)
	ball.at = side * 4.0 + Vector3(0.0, 0.42, 0.0)
	ball.speed = side * 8.0
	ball.quiet = 1.0
	await _frames(20)
	_check((game.bricks[0] as PackedByteArray).count(1) == before and game._soft == 1 and ball.speed.dot(side) < 0.0, "bricks: a ball in your own colour just bounces off your wall")
	ball.at = -side * 1.0 + Vector3(0.0, 0.42, 0.0)
	ball.speed = -side * 8.0
	var last := PackedByteArray()
	last.resize(game.brick_count())
	last[0] = 1
	game.bricks[1] = last
	_put(game.alien_of(1), Vector3(0.0, 0.05, 4.5), Vector3.BACK)
	_put(first, Vector3(0.0, 0.05, -4.5), Vector3.BACK)
	await _frames(60)
	_check(game.alien_of(1).is_ghost() and game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 0, "bricks: no bricks left means out")
	await _close(game)


func _test_tumble_room() -> void:
	var game := await _open("tumble_room") as TumbleRoom
	var first: Alien = game.alien_of(0)
	var second: Alien = game.alien_of(1)
	for junk: TumbleRoom.Junk in game._junk:
		junk.at = Vector3(-5.0, 0.0, -5.0)
	game.side = 1
	game._pillars = [Vector3.ZERO] as Array[Vector3]
	await _frames(40)
	game.step = TumbleRoom.Step.PULL
	game._step_left = 5.0
	_put(first, Vector3(1.5, 0.05, 3.0), Vector3.BACK)
	_put(second, Vector3(-TumbleRoom.PILLAR - 0.5, 0.05, 0.0), Vector3.BACK)
	await _frames(100)
	_check(game.lives[0] == 2, "tumble: standing still, you slide into the pins")
	_check(game.lives[1] == 3 and second.global_position.x < 0.0, "tumble: behind the pillar you are safe")
	_check(absf(game.spin_seconds + game.aim_seconds + game.pull_seconds + game.calm_seconds - 5.0) < 0.01, "tumble: a round takes five seconds")
	var stood: Array[Vector3] = game._pillars.duplicate()
	var toys: Vector3 = game._junk[0].at
	game._step_left = 0.0
	await _frames(2)
	_check(game.step == TumbleRoom.Step.CALM and game._pillars != stood and game._pillars.size() == 1, "tumble: then the pillars stand somewhere else")
	_check(game._junk[0].at.distance_to(toys) > 0.01, "tumble: and the toys drop in new places")
	var clear: bool = true
	for attempt: int in 30:
		for spot: Vector3 in game._new_pillars():
			clear = clear and spot.length() > TumbleRoom.DIAL + 0.3 and maxf(absf(spot.x), absf(spot.z)) < game.half() - 1.5
	_check(clear, "tumble: a pillar never comes up on the dial or against a wall")
	game.step = TumbleRoom.Step.SPIN
	game._step_left = game.spin_seconds
	var last_turn: float = game._arrow.rotation.y
	var jump: float = 0.0
	for frame: int in int((game.spin_seconds + 0.3) * 60.0):
		await _frames(1)
		if frame > 0:
			jump = maxf(jump, absf(angle_difference(last_turn, game._arrow.rotation.y)))
		last_turn = game._arrow.rotation.y
	_check(jump < 0.7 and game.step == TumbleRoom.Step.AIM, "tumble: the arrow slows down and never jumps (%.2f rad at most)" % jump)
	_check(absf(angle_difference(game._arrow.rotation.y, atan2(-TumbleRoom.way_of(game.side).z, TumbleRoom.way_of(game.side).x))) < 0.05, "tumble: and lies still on the right wall before anything slides")
	await _close(game)


func _test_clone_audit() -> void:
	Session.hats[0] = 3
	Session.glasses[0] = 2
	var game := await _open("clone_audit") as CloneAudit
	var first: Alien = game.alien_of(0)
	game.net_world.sync_aliens()  # as when somebody leaves in the middle
	_check(first.rig.hat == 0 and first.rig.glasses == 0 and first.character == CloneAudit.KIND, "clone audit: no hat or glasses give you away, not even when somebody leaves")
	Session.hats[0] = 0
	Session.glasses[0] = 0
	var second: Alien = game.alien_of(1)
	game._bell_clock = 999.0
	var away := func() -> void:
		for clone: CloneAudit.Clone in game._clones:
			clone.at = Vector3(1.0 - game.half().x, 0.0, 1.0 - game.half().y)
			clone.goal = clone.at
			clone.wait = 30.0
	away.call()
	await _frames(3)
	_check(first.body_color == second.body_color and first.character == second.character, "clones: all players look the same")
	game.points[1] = 2
	_put(first, Vector3(2.0, 0.05, 0.0), Vector3.RIGHT)
	_put(second, Vector3(3.2, 0.05, 0.0), Vector3.BACK)
	await _frames(3)
	first.queue_action("shove")
	await _frames(8)
	_check((game.points[0] as int) == game.catch_points and (game.points[1] as int) == 2 - game.caught_costs, "clones: finding a rival gives points, being found costs one")
	_check((game.hidden[1] as float) > 0.0 and not second.picture().visible and first.body_color == second.body_color, "clones: whoever is found is out of sight, and nobody shows a colour")
	var many: int = game._clones.size()
	await _frames(int(game.hidden_seconds * 60.0) + 5)
	_check((game.hidden[1] as float) <= 0.0 and second.picture().visible and game._clones.size() == many - 1, "clones: and comes back in the place of a clone")
	away.call()
	var clone: CloneAudit.Clone = game._clones[0]
	clone.at = Vector3(3.2, 0.0, 2.0)
	clone.goal = clone.at
	_put(second, Vector3(-3.0, 0.05, 3.0), Vector3.RIGHT)
	_put(first, Vector3(2.0, 0.05, 2.0), Vector3.RIGHT)
	await _frames(3)
	first.queue_action("shove")
	await _frames(8)
	_check((game.points[0] as int) == game.catch_points - game.wrong_costs and clone.down > 0.0 and first.is_stunned(), "clones: a wrong one costs a point and stuns you")
	await _frames(int(game.wrong_stun * 60.0) + 6)
	_check(not first.is_stunned(), "clones: for half a second")
	game._ring()
	await _frames(80)
	_check(game._bells == 1 and game._clones.all(func(one: CloneAudit.Clone) -> bool: return one.hop_in < 0.0) and not (game._hopped.get(0, false) as bool), "clones: at the bell all of them hop, you have to do it yourself")
	await _close(game)


func _open_with(file: String, players: int) -> Minigame:
	Session.player_count = players
	var game := (load("res://scenes/minigames/%s.tscn" % file) as PackedScene).instantiate() as Minigame
	game.auto_leave = false
	get_tree().root.add_child(game)
	await _frames(20)
	return game


func _test_guide() -> void:
	var game: Minigame = await _open_with("trace_race", 2)
	_check(game.phase == Minigame.Phase.GUIDE and game._guide != null and game.alien_of(0).frozen, "guide: the how-to-play screen comes first")
	await _frames(20)
	game.alien_of(0).queue_action("jump")
	await _frames(60)
	_check(game.phase == Minigame.Phase.GUIDE and game._ready_seats.has(0), "guide: it waits until everybody is ready")
	game.alien_of(1).queue_action("jump")
	await _frames(45)
	_check(game.phase == Minigame.Phase.INTRO and game._guide == null, "guide: everybody ready, the countdown starts")
	await _frames(200)
	_check(game.phase == Minigame.Phase.PLAYING and not game.alien_of(0).frozen, "guide: and then the game")
	await _close(game)
	Options.guide = false
	game = await _open_with("trace_race", 2)
	_check(game.phase == Minigame.Phase.INTRO, "guide: it can be switched off")
	await _close(game)
	Options.guide = true
	var missing: PackedStringArray = []
	for path: String in Lobby.GAME_PATHS:
		if not ResourceLoader.exists(GameFilm.FILMS % path.get_file().get_basename()) or GamePicker.picture_of(path) == null:
			missing.append(path.get_file())
	_check(missing.is_empty(), "guide: every game has a film and a picture %s" % missing)


func _test_one_putt() -> void:
	var game := await _open_with("one_putt", 2) as OnePutt
	game.skip_intro()
	await _frames(3)
	var one: OnePutt.Ball = game._balls[0]
	var two: OnePutt.Ball = game._balls[1]
	_check(one.at == two.at and one.at == game.holes[0].tee, "putt: everybody starts from the same spot")
	game.alien_of(0).queue_action("jump")
	await _frames(3)
	_check(one.power >= 0.0 and two.power < 0.0, "putt: the button stops your power meter, not that of others")
	game.clock = game.aim_seconds
	await _frames(2)
	_check(game.step == OnePutt.Step.ROLL and one.speed.length() > 2.0 and two.speed.length() > 2.0, "putt: everybody putts at the same moment, chosen or not")
	one.at = game.holes[0].cup + Vector2(-2.0, 0.0)
	one.speed = Vector2(4.0, 0.0)
	two.at = game.holes[0].cup + Vector2(-1.4, 0.1)
	two.speed = Vector2.ZERO
	await _frames(1)
	two.at = game.holes[0].tee + Vector2(1.0, 0.0)
	two.speed = Vector2(7.0, 0.0)  # still rolling, or the hole would be over
	await _frames(40)
	_check(one.place == 1, "putt: a slow ball drops into the cup")
	two.at = game.holes[0].tee + Vector2(3.0, 0.0)
	two.speed = Vector2(0.4, 0.0)
	game.alien_of(1).queue_action("shove")
	await _frames(2)
	_check(two.nudged and two.speed.length() > 2.5, "putt: one nudge while you roll")
	var before: float = two.speed.length()
	game.alien_of(1).queue_action("shove")
	await _frames(2)
	_check(two.speed.length() < before, "putt: and only one")
	two.speed = Vector2.ZERO
	two.at = game.holes[0].tee + Vector2(3.0, 0.0)
	await _frames(60)
	_check(game.step == OnePutt.Step.LOOK and (game.points[0] as int) == 7 and (game.points[1] as int) == 3, "putt: 7 for the first one in, 3 for the nearest")
	await _frames(int(game.look_seconds * 60.0) + 10)
	_check(game.hole == 1 and game.step == OnePutt.Step.AIM, "putt: on to the next hole")
	var course: PuttCourse = game.holes[1].course
	var state := PackedVector2Array([Vector2(-4.4 + 1.2, 0.0), Vector2.ZERO])
	for step: int in 20:
		game._roll(state, 0.0, 1.0 / 60.0)
	_check(course.height(Vector2(-4.4, 0.0)) > 0.7 and state[1].x > 1.0, "putt: a hill pushes the ball down its side")
	state = PackedVector2Array([Vector2(-10.0, 1.5), Vector2(3.0, 12.0)])
	for step: int in 20:
		game._roll(state, 0.0, 1.0 / 60.0)
	_check(state[1].y < 0.0 and course.edge(state[0]) < 0.0, "putt: the edge sends it back")
	for hole: int in OnePutt.HOLES:
		game.hole = hole
		_check(game.imagine(game.holes[hole].hint) == 0.0, "putt: hole %d can be done in one" % (hole + 1))
	await _close(game)


func _test_big_catch() -> void:
	var game := await _open_with("big_catch", 3) as BigCatch
	game.skip_intro()
	await _frames(3)
	var rod: BigCatch.Rod = game._rods[0]
	for index: int in game._fish.size() - 1:  # all but the whale
		game._fish[index].away = 900.0
	var fish: BigCatch.Swimmer = game._fish[0]
	fish.away = 0.0
	fish.kind = BigCatch.Fish.MINNOW
	game._judge(0, clampf(rod.middle - 0.4, 0.0, 1.0))
	await _frames(40)
	_check(rod.fish == -1 and rod.wait > 0.0, "catch: the wrong strength and the line falls into empty water")
	rod.wait = 0.0
	game._new_cast(rod, 0.0)
	game.big_chance = 1.0
	game._judge(0, rod.middle)
	await _frames(40)
	_check(rod.fish == 0 and fish.kind == BigCatch.Fish.BIG and game._rods[1].shaken > 0.0, "catch: exactly right hooks a big one and shakes the lines next to you")
	_check(game.shake_strength < 0.03, "catch: but only a little")
	game._new_cast(rod, 0.0)
	fish.kind = BigCatch.Fish.MINNOW
	game.boot_chance = 0.0
	game._judge(0, rod.middle + game.cast_zone * 0.45)
	await _frames(40)
	_check(rod.fish == 0 and fish.kind == BigCatch.Fish.MINNOW, "catch: only just right hooks a small one")
	var zone: Vector2 = game.zone_of(0)
	game._judge(0, zone.y + 0.02)
	_check(rod.fish == -1, "catch: a miss at the start and it slips away")
	rod.wait = 0.0
	rod.fish = 0
	fish.kind = BigCatch.Fish.FISH
	game._new_bar(rod)
	game._judge(0, rod.middle)
	_check(rod.hits == 1 and rod.fish == 0, "catch: a bigger one needs more than one hit")
	fish.kind = BigCatch.Fish.MINNOW
	rod.wait = 0.0
	game.alien_of(0).answered.emit(game.alien_of(0), rod.middle)
	_check((game.points[0] as int) == 1 and rod.fish == -1, "catch: enough hits land the fish")
	rod.wait = 0.0
	fish.away = 0.0
	fish.kind = BigCatch.Fish.BOOT
	rod.fish = 0
	game._new_bar(rod)
	game._judge(0, rod.middle)
	_check((game.points[0] as int) == 1 and rod.fish == -1, "catch: a boot is worth nothing")
	game.time_left = BigCatch.WHALE_FROM - 0.1
	await _frames(3)
	var whale: BigCatch.Swimmer = game._fish[-1]
	_check(whale.away <= 0.0, "catch: the whale comes at the end")
	for pull: int in BigCatch.WHALE_HITS + 2:
		var seat: int = 1 if pull < 8 else 2
		game._rods[seat].fish = game._fish.size() - 1
		game._rods[seat].wait = 0.0
		game._judge(seat, game._rods[seat].middle)
	_check((game.points[1] as int) == 8 + BigCatch.WHALE_BONUS and (game.points[2] as int) == 4, "catch: a point for every pull, the bonus for who pulled most")
	await _close(game)


func _test_lights_out() -> void:
	var game := await _open_with("lights_out", 2) as LightsOut
	game.skip_intro()
	await _frames(3)
	var thief: Alien = game.alien_of(0)
	var other: Alien = game.alien_of(1)
	_check(game.order.size() == LightsOut.Part.size() and game.jar_of(0) != game.jar_of(1), "lights: a course of five parts, and a jar for everybody")
	game._step_left = 100.0
	_put(thief, Vector3(0.0, 0.1, game.plate_z() + 1.4), Vector3.FORWARD)
	await _frames(int(game.take_seconds * 60.0) * game.carry_most + 40)
	_check((game._carry[0] as int) == game.carry_most, "lights: you take cookies until your hands are full")
	_put(thief, game.jar_of(1) + Vector3(0.0, 0.1, -1.1), Vector3.FORWARD)
	await _frames(4)
	_check((game.points[0] as int) == 0 and (game.points[1] as int) == 0, "lights: the jar of somebody else does not count")
	_put(thief, game.jar_of(0) + Vector3(0.0, 0.1, -1.1), Vector3.FORWARD)
	await _frames(4)
	_check((game.points[0] as int) == game.carry_most and (game._carry[0] as int) == 0, "lights: your own jar does")
	# A place in the light, and one behind a big toy.
	var open := Vector3(0.0, 0.1, game.home_z() - LightsOut.PART * 2.0 - 0.4)
	for x: float in [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0]:
		open.x = x
		if not game.is_hidden(open):
			break
	var lamp: Vector3 = game.lamp_place()
	var toy: Array = game._hides[0]
	var behind: Vector3 = (toy[0] as Vector3) + ((toy[0] as Vector3) - Vector3(lamp.x, 0.0, lamp.z)).normalized() * ((toy[1] as float) + 0.5)
	_check(game.is_hidden(behind) and not game.is_hidden(open), "lights: a big toy hides you")
	game._carry[0] = 2
	_put(thief, open, Vector3.FORWARD)
	_put(other, game.jar_of(1) + Vector3(0.0, 0.1, -1.6), Vector3.FORWARD)
	await _frames(20)
	game.step = LightsOut.Step.TURN
	game._step_age = 0.0
	game._step_left = game.turn_seconds
	game._fake = false
	await _frames(20)
	_check(game.turned() > 0.0 and game.turned() < 0.5, "lights: the giant turns round slowly")
	await _frames(int(game.turn_seconds * 60.0))
	game._step_left = 5.0
	await _frames(20)
	_check(game.step == LightsOut.Step.LOOK and (game._caught[0] as int) == 0 and (game._carry[0] as int) == 2, "lights: standing still in the light is safe")
	thief.velocity = Vector3(5.0, 0.0, 0.0)
	await _frames(3)
	_check((game._caught[0] as int) == 1 and (game._carry[0] as int) == 0 and thief.global_position.z > open.z + 1.0 and not thief.is_ghost(), "lights: moving in the light puts you back a line, without the cookies")
	game.points[0] = game.jar_size
	await _frames(3)
	_check(game.phase == Minigame.Phase.FINISHED and game.results[0][0] == 0, "lights: the first full jar wins")
	await _close(game)


func _test_bath_crossing() -> void:
	var game := await _open_with("bath_crossing", 2) as BathCrossing
	game.skip_intro()
	await _frames(3)
	var bather: Alien = game.alien_of(0)
	bather.global_position = Vector3(0.0, BathCrossing.MAT_TOP + 0.2, -game.shore() - 1.0)
	await _frames(15)
	_check((game.points[0] as int) == 2 and game.shining == 1, "bath: the far mat counts double, then the other one shines")
	bather.global_position = Vector3(0.0, -0.6, 0.0)
	await _frames(3)
	_check((game._splashes[0] as int) == 1 and bather.global_position.z < -game.shore() and (game.points[0] as int) == 2, "bath: fall in and you start this crossing again")
	game.clock = 0.0
	await _frames(1)
	var ring: BathCrossing.Toy = null
	var sponge: BathCrossing.Toy = null
	var bubble: BathCrossing.Toy = null
	for toy: BathCrossing.Toy in game._toys:
		if absf(toy.body.position.x) < 4.0:
			match toy.kind:
				BathCrossing.Kind.RING: ring = toy
				BathCrossing.Kind.SPONGE: sponge = toy
				BathCrossing.Kind.BUBBLE: bubble = toy
	bather.global_position = ring.body.position + Vector3(0.0, 0.5, 0.0)
	await _frames(70)
	_check(bather.is_on_floor() and absf(bather.global_position.x - ring.body.position.x) < 0.5, "bath: a rubber ring carries you along")
	bather.global_position = sponge.body.position + Vector3(0.0, 0.5, 0.0)
	await _frames(40)
	_check(sponge.sunk > 0.15, "bath: a sponge sinks under you")
	bather.global_position = bubble.body.position + Vector3(0.0, 0.5, 0.0)
	await _frames(14)
	_check(bubble.popped > 0.0 and bather.velocity.y > 2.0, "bath: a bubble throws you up and pops")
	var calm: Vector3 = game.place_of(ring, BathCrossing.PLUG_FIRST - 0.1)
	var spun: Vector3 = game.place_of(ring, BathCrossing.PLUG_FIRST + BathCrossing.PLUG_TIME / 2.0)
	_check(game._whirl(BathCrossing.PLUG_FIRST + BathCrossing.PLUG_TIME / 2.0) > 0.95 and absf(calm.z - game.lane_z(ring.lane)) < 0.01 and spun.is_finite(), "bath: the plug swings everything round the drain")
	await _close(game)


func _test_paper_pilots() -> void:
	var game := await _open("paper_pilots") as PaperPilots
	var one: PaperPilots.Flyer = game.flyers[0]
	var two: PaperPilots.Flyer = game.flyers[1]
	for seat: int in 2:
		game.alien_of(seat).controller = Alien.Controller.REMOTE
	_check(is_equal_approx(game._world.scale.x, game.map_size) and game.map_size > 2.0, "paper pilots: a giant room")
	var ring: Vector3 = PaperPilots.RINGS[0]
	one.along = ring.x * game.length - 0.6
	one.side = ring.y
	one.high = ring.z
	two.along = ring.x * game.length - 0.6
	two.side = ring.y + 4.0
	two.high = ring.z
	await _frames(20)
	_check(one.rings == 1 and is_equal_approx(game._bonus(one), 1.01), "paper pilots: a ring makes you 1% faster")
	_check(two.rings == 0 and two.next_ring == 1, "paper pilots: next to the ring is no ring")
	one.rings = 60
	_check(is_equal_approx(game._bonus(one), 1.25), "paper pilots: 25% and no more")
	one.rings = 0
	# Down is fast, up is slow.
	for flyer: PaperPilots.Flyer in [one, two] as Array[PaperPilots.Flyer]:
		flyer.along = 0.02 * game.length
		flyer.high = 6.0
		flyer.speed = game.slowest_speed / game.map_size
	one.side = -2.5
	two.side = 2.5
	game.alien_of(0).set_remote_move(Vector2(0.0, 1.0))
	game.alien_of(1).set_remote_move(Vector2(0.0, -1.0))
	await _frames(30)
	_check(one.speed > two.speed + 0.8 and one.high < two.high, "paper pilots: diving is faster than climbing (%.1f and %.1f)" % [one.speed, two.speed])
	# Into the bed: a ball of paper, then on, past the front of it, and safe for a moment.
	one.along = game.bed.x * game.length - 1.0
	one.high = 2.0
	game.alien_of(0).set_remote_move(Vector2.ZERO)
	await _frames(25)
	_check(one.crash > 0.0, "paper pilots: the front of the bed crumples you")
	await _frames(70)
	_check(one.crash <= 0.0 and one.high > game.bed.z and one.safe > 0.0, "paper pilots: and then you fly on over it")
	# A swinging toy: a roll goes past it, without one you are a ball.
	for rolls: bool in [true, false]:
		var toy: Vector3 = game.hanging_at(0, game.elapsed)
		one.crash = 0.0
		one.safe = 0.0
		one.along = toy.x - 0.9
		one.side = toy.y
		one.high = toy.z
		one.roll = 0.0
		one.roll_wait = 0.0
		if rolls:
			game.alien_of(0).queue_action("shove")
			game._roll(one)
		await _frames(4)
		_check((one.crash > 0.0) != rolls, "paper pilots: a toy on a string %s" % ("misses you in a barrel roll" if rolls else "knocks you out of the air"))
	# A roll goes the way you steer, left or right.
	for steer: float in [-1.0, 1.0]:
		one.crash = 0.0
		one.along = 0.02 * game.length
		one.side = 0.0
		one.side_speed = 0.0
		one.high = 6.0
		one.roll = 0.0
		one.roll_wait = 0.0
		one.stick = Vector2(steer, 0.0)
		game.alien_of(0).set_remote_move(Vector2(steer, 0.0))
		game._roll(one)
		await _frames(8)
		_check(one.roll_way == steer and one.side * steer > 0.3, "paper pilots: a roll goes %s when you steer there" % ("left" if steer < 0.0 else "right"))
	game.alien_of(0).set_remote_move(Vector2.ZERO)
	# The outside of a bend is no slower than the middle.
	var bend: float = 0.0
	for step: int in 200:
		if absf(game.bend_at(game.length * float(step) / 200.0)) > absf(game.bend_at(bend)):
			bend = game.length * float(step) / 200.0
	one.along = bend
	one.side = -2.0 * signf(game.bend_at(bend))
	_check(game._along_speed(one) >= one.speed - 0.01, "paper pilots: nobody has to brake for a bend")
	one.along = 0.02 * game.length
	one.high = 6.0
	one.crash = 0.0
	one.dash_wait = 0.0
	game.alien_of(0).queue_action("lunge")
	await _frames(3)
	_check(one.dash > 0.0 and one.dash_wait > game.dash_every - 0.3, "paper pilots: dash, and then a wait")
	for flyer: PaperPilots.Flyer in [one, two] as Array[PaperPilots.Flyer]:
		flyer.along = game.length * PaperPilots.LAPS - (0.4 if flyer == one else 6.0)
		flyer.next_ring = PaperPilots.RINGS.size() * PaperPilots.LAPS
		flyer.high = 8.0
		flyer.crash = 0.0
	await _frames(20)
	_check(one.finish > 0.0 and two.finish < 0.0 and game._last_call > 0.0, "paper pilots: first over the line, and the clock starts for the others")
	await _frames(90)
	_check(two.finish > one.finish and (game.scores()[0] as float) > (game.scores()[1] as float), "paper pilots: the first one wins")
	# What the host sends, a friend's screen understands.
	one.finish = -1.0
	one.along = 123.4
	one.side = -2.5
	one.rings = 7
	var state: Dictionary = game.collect_state()
	one.along = 20.0
	one.rings = 0
	game.apply_state(state)
	_check(absf(one.along - 123.4) < 0.1 and one.rings == 7, "paper pilots: friends get the same places")
	await _close(game)


## Online, on a friend's own screen: the alien goes at once, and the host still decides.
func _test_own_steps() -> void:
	var game := await _open("trace_race")
	var alien: Alien = game.alien_of(0)
	alien.velocity = Vector3.ZERO
	_put(alien, Vector3(0.0, 0.05, 0.0), Vector3.RIGHT)
	var packed: int = 4  # on the floor, nothing going on
	var feel: PackedByteArray = OwnSteps.pack_feel(alien)
	_check(feel[0] == OwnSteps.Why.NOTHING and feel[1] == roundi(alien.speed_scale * 100.0), "own steps: the host tells how fast we may go")
	alien.controller = Alien.Controller.PUPPET
	Net.stats._trip = 100.0
	game.net_world.set_test_move(Vector2.RIGHT)
	alien.feel(feel)
	for frame: int in 8:
		alien.apply_snapshot(Vector3(0.0, 0.05, 0.0), 0.0, packed)
		await _frames(1)
	var went: float = alien.global_position.x
	_check(went > 0.25, "own steps: we go before the host has heard of it (%.2f m)" % went)
	feel[0] = OwnSteps.Why.WAITING
	alien.feel(feel)
	for frame: int in 30:
		alien.apply_snapshot(Vector3(0.0, 0.05, 0.0), 0.0, packed)
		await _frames(1)
	_check(absf(alien.global_position.x) < 0.05, "own steps: the host says no, so we are where the host has us")
	var said: String = alien.ahead_report()
	_check(said.contains("checks") and said.contains("waiting"), "own steps: the report says how it went and why it stopped (%s)" % said)
	feel[0] = 0
	alien.feel(feel)
	alien.apply_snapshot(Vector3(-3.0, 0.05, 1.0), 0.0, packed | int(Alien.State.STUNNED))
	await _frames(20)
	_check(alien.global_position.distance_to(Vector3(-3.0, 0.05, 1.0)) < 0.1, "own steps: knocked over, we follow the host")
	Net.stats._trip = -1.0
	await _close(game)
	var good: PackedInt32Array = [60, 30, 40, 60, 20, 40, 0, 0]
	_check(NetStats.trouble_of(good, [0, 30, 0, 60, 20, 40, 0, 0]).is_empty(), "connection: nothing to complain about")
	_check(NetStats.trouble_of([260, 30, 40, 60, 20, 40, 0, 0], [0, 180, 0, 60, 20, 40, 0, 0]) == "the host's internet", "connection: the host's internet is slow")
	_check(NetStats.trouble_of([300, 220, 40, 60, 20, 40, 0, 0], [0, 30, 0, 60, 20, 40, 0, 0]) == "the internet here", "connection: ours is slow")
	_check(NetStats.trouble_of([90, 30, 40, 60, 20, 40, 0, 0], [0, 30, 0, 14, 90, 40, 0, 0]).begins_with("the host's computer"), "connection: the host's computer is slow")
	_check(NetStats.trouble_of(good, [0, 30, 0, 30, 38, 40, 1, 0]).contains("another tab"), "connection: the host's game is covered")
	var stats: NetStats = Net.stats
	stats.begin()
	stats._remember(1, [90, 30, 480, 60, 20, 470, 0, 0])
	stats._remember(1, [95, 30, 40, 31, 140, 40, 0, 1])
	_check(stats._peaks[1] == PackedInt32Array([95, 30, 480, 31, 140, 470, 0, 1]), "connection: a row keeps the worst of its five seconds")
	stats._tell_about(0, [0, 30, 0, 60, 460, 40, 0, 0])
	stats._tell_about(0, [0, 30, 0, 60, 460, 40, 1, 0])
	stats._tell_about(0, [0, 30, 0, 60, 20, 40, 0, 0])
	_check(stats.events.size() == 3 and stats.events[0].contains("stood still for 460"), "connection: a friend's report tells what happened to the host, once")
	stats.begin()


func _test_memory_maze() -> void:
	var game := await _open_with("memory_maze", 2) as MemoryMaze
	game.skip_intro()
	await _frames(3)
	var walker: Alien = game.alien_of(0)
	walker.global_position.x = -game.half_x() - 0.6
	walker.velocity.x = 6.0
	await _frames(20)
	_check(game.step == MemoryMaze.Step.SHOW and walker.global_position.x < -game.half_x(), "maze: nobody walks while the path is shown")
	game._step_age = MemoryMaze.SHOW_SECONDS
	await _frames(3)
	var path: Array = game._paths[0]
	var good: bool = true
	for index: int in range(1, path.size()):
		var gap: Vector2i = ((path[index] as Vector2i) - (path[index - 1] as Vector2i)).abs()
		good = good and gap.x + gap.y == 1
	_check(good and (path[0] as Vector2i).x == 0 and (path[-1] as Vector2i).x == MemoryMaze.COLUMNS - 1, "maze: the path runs from shelf to shelf without a gap")
	walker.global_position = game.middle_of(path[2] as Vector2i) + Vector3(0.0, 0.1, 0.0)
	walker.velocity = Vector3.ZERO
	await _frames(40)
	_check(walker.global_position.y > -0.1 and game.knows(0, game._index_of(path[2] as Vector2i)), "maze: a right tile holds and you remember it")
	_check(not game.knows(1, game._index_of(path[2] as Vector2i)), "maze: nobody else sees what you found")
	var doubles: int = 0
	var seed_was: int = game._seed
	for attempt: int in 60:
		game.round_now = attempt % 3
		game._seed = 1000 + attempt
		game._lay_paths()
		doubles += int(game.doubled())
	game.round_now = 0
	game._seed = seed_was
	game._lay_paths()
	_check(doubles == 0 and MemoryMaze.COLUMNS == 9, "maze: four right tiles never lie in a square (%d of 60)" % doubles)
	var from: int = 2  # in some mazes every tile next to this one is a right one
	while game._wrong_tile(path, from) == path[from]:
		from += 1
	walker.global_position = game.middle_of(game._wrong_tile(path, from)) + Vector3(0.0, 0.1, 0.0)
	await _frames(75)
	_check((game._falls[0] as int) == 1 and walker.global_position.x < -game.half_x(), "maze: a wrong one drops you back to the start")
	walker.global_position = Vector3(game.half_x() + 1.0, 0.1, 0.0)
	await _frames(5)
	_check((game.points[0] as int) == 5 and game._call > 0.0, "maze: the first one across gets 5, the others a last call")
	game._call = 0.0
	await _frames(int(game.rest_seconds * 60.0) + 8)
	_check(game.round_now == 1 and walker.global_position.x < -game.half_x() and game.step == MemoryMaze.Step.SHOW, "maze: next round, everybody back at the start")
	await _close(game)


func _open_board(players: int, fresh: bool = true) -> BoardGame:
	if fresh:
		BoardMatch.stop()
	Session.player_count = players
	Session.reset_points()
	var game := (load("res://scenes/board/big_little_house.tscn") as PackedScene).instantiate() as BoardGame
	game.auto_leave = false
	game.with_minigames = false
	get_tree().root.add_child(game)
	await _frames(5)
	game.skip_intro()
	await _frames(5)
	return game


## The board: walking costs steps, a shove does not, tiles, rent, parts, and the end.
func _test_board() -> void:
	for players: int in range(2, 9):
		var asked := BoardGame.new()
		asked.crowd = players
		var loop := BoardPath.new(asked.board_size().x, asked.board_size().y)
		asked.free()
		var fine: bool = loop.size() == [20, 20, 20, 26, 26, 32, 32][players - 2]
		for tile: int in loop.size():
			fine = fine and is_equal_approx(loop.middle(tile).distance_to(loop.middle(tile + 1)), BoardPath.PITCH) and loop.colors[tile] != loop.colors[loop.on_loop(tile + 1)]
		_check(fine, "board: %d players walk a closed loop of %d tiles, never two the same in a row" % [players, loop.size()])
	var game: BoardGame = await _open_board(2)
	var one: Alien = game.alien_of(0)
	var two: Alien = game.alien_of(1)
	_check(game.stage == BoardGame.Stage.ROLL and one.frozen and game.stands.size() == 1, "board: it begins with the dice")
	one.queue_action("jump")
	await _frames(20)
	_check(game.dice[0].x > 0 and game.dice[0].y == 0, "board: jumping into a die stops that one")
	await _frames(40)
	one.queue_action("jump")
	await _frames(20)
	_check(game.steps[0] == game.dice[0].x + game.dice[0].y and game.steps[0] >= 2, "board: both dice together are your steps")
	game._enter(BoardGame.Stage.RUN)
	game.steps[0] = 2
	game.steps[1] = 0
	game.stands[0] = 9
	Input.action_press("p0_right")
	await _frames(90)
	Input.action_release("p0_right")
	_check(game.steps[0] == 0 and game.tile_of[0] == 2 and one.global_position.x < game.path.middle(2).x + 1.0, "board: two steps are two tiles, and there it ends")
	var from: int = game.tile_of[1]
	_put(two, game.path.middle(from) + Vector3.UP * 0.05, Vector3.RIGHT)
	two.receive_shove(Vector3(5.0, 0.0, 0.0))
	await _frames(45)
	_check(game.tile_of[1] == game.path.on_loop(from + 1) and game.steps[1] == 0, "board: a shove moves you one tile and costs no steps")
	game.marbles[0] = 25
	game.stands[0] = game.tile_of[0]
	await _frames(3)
	_check(game.parts[0] == 1 and game.marbles[0] == 5, "board: over the stand with 20 marbles and you have a part")
	await _frames(30)
	_check(game.parts[0] == 1, "board: one part a round")
	# Tile 3 is red, tile 5 green.
	game._put(0, 3)
	game._put(1, 5)
	game.marbles[0] = 7
	game.marbles[1] = 0
	game.flags[3] = 1
	game.stage_left = 0.0
	await _frames(int((BoardGame.SECONDS[BoardGame.Stage.STOP] - 1.3) * 60.0))
	_check(game.marbles[1] == BoardGame.GREEN + 2, "board: green pays 6, and who ends on your flag pays you what they have left (%d)" % game.marbles[1])
	_check(game.marbles[0] == 0 and game.loose.size() == 5, "board: red spills five marbles that lie on the floor")
	_check(game.flags[3] == 0 and game.flags[5] == 1, "board: the tile you end on is yours")
	await _close(game)
	for players: int in [2, 5, 8]:
		game = await _open_board(players)
		game.round_number = game.rounds
		for seat: int in game.seats():
			game.marbles[seat] = 20 if seat == 1 else 3
		game._enter(BoardGame.Stage.SALE)
		await _frames(int(BoardGame.SECONDS[BoardGame.Stage.SALE] * 60.0) + 10)
		_check(game.stage == BoardGame.Stage.LAUNCH and game.launched == 1, "board: %d players, then everybody stands by their rocket" % players)
		await _frames(int(BoardGame.SECONDS[BoardGame.Stage.LAUNCH] * 60.0) + 10)
		_check(game.phase == Minigame.Phase.FINISHED and game.results.size() == players and (game.results[0][0] as int) == 1 and game.alien_of(1).global_position.y > 2.5,
				"board: %d players, the closing sale decides who flies home" % players)
		await _close(game)

	await _test_board_tricks()
	await _test_board_memory()
	BoardMatch.stop()


## Gadgets, the cat, the robot vacuum and the four surprises.
func _test_board_tricks() -> void:
	var game: BoardGame = await _open_board(3)
	game._enter(BoardGame.Stage.RUN)
	for seat: int in 3:
		game.steps[seat] = 6
		game.marbles[seat] = 15
		game.stands[0] = 15
	game._put(0, 4)
	game._put(1, 6)
	game._put(2, 12)
	await _frames(3)
	game.gadgets[0] = BoardGame.Gadget.MAGNET
	game.alien_of(0).queue_action("grab")
	await _frames(3)
	_check(game.marbles[0] == 21 and game.marbles[1] == 9 and game.gadgets[0] == BoardGame.Gadget.NONE, "board: the magnet pulls 6 marbles from whoever is closest, and is gone")
	game.gadgets[1] = BoardGame.Gadget.CLOUD
	game.use_gadget(1)
	_check(game.marbles[0] == 15 and game.loose.size() >= 6, "board: the rain cloud empties the pockets of the leader")
	game.gadgets[2] = BoardGame.Gadget.SWAP
	game.gadgets[1] = BoardGame.Gadget.UMBRELLA
	game.use_gadget(2)
	_check(game.tile_of[2] == 12 and game.gadgets[1] == BoardGame.Gadget.NONE and game.gadgets[2] == BoardGame.Gadget.NONE, "board: an umbrella stops one bad thing")
	game.gadgets[2] = BoardGame.Gadget.SWAP
	game.use_gadget(2)
	_check(game.tile_of[2] == 6 and game.tile_of[1] == 12, "board: swap changes places")
	game.loose.clear()
	game.gadgets[2] = BoardGame.Gadget.BANANA
	game.use_gadget(2)
	game._put(2, 16)
	game._put(0, 5)
	await _frames(2)
	_check(game.bananas.has(6), "board: the peel lies where you stood")
	_push(game, 0, game.path.toward(5, 1))
	await _frames(60)
	_stop_pushing()
	_check(not game.bananas.has(6) and game.tile_of[0] >= 8 and game.steps[0] == 5, "board: whoever steps on it slides two tiles and pays no steps for it (tile %d)" % game.tile_of[0])
	# The robot vacuum.
	var dock: int = game.path.docks[0]
	game._put(0, dock)
	game.marbles[0] = 12
	game.steps[0] = 4
	game.stage_left = 15.0
	_push(game, 0, -game.path.outward(dock))
	await _frames(150)
	_stop_pushing()
	_check(game.tile_of[0] == game.path.docks[1] and game.marbles[0] == 12 - BoardGame.FARE and game.steps[0] == 3 and not game.alien_of(0).steered, "board: the robot vacuum takes you through the house for 5 marbles and a step")
	# The cat looks for whoever is winning; a jump saves you.
	for jumps: bool in [false, true]:
		game._enter(BoardGame.Stage.RUN)
		game._put(0, 4)
		game._put(1, 14)
		game._put(2, 16)
		game.parts[0] = 3
		game.marbles[0] = 12
		game.gadgets = {0: 0, 1: 0, 2: 0}
		game.loose.clear()
		game.bananas.clear()
		game.cat_awake = true
		game._cat_swipes = 0
		game._cat_rest = 0.0
		game.stage_left = BoardGame.CAT_TIMES[0]
		await _frames(3)
		_check(game.cat_left > 0.0, "board: the cat aims")
		await _frames(int(BoardGame.CAT_WARNS * 60.0) - 14)
		if jumps:
			game.alien_of(0).queue_action("jump")
		await _frames(40)
		if jumps:
			_check(game.marbles[0] == 12 and game.tile_of[0] == 4, "board: jump, and the paw hits nothing")
		else:
			_check(game.marbles[0] == 12 - BoardGame.CAT_SPILL and game.tile_of[0] != 4, "board: her paw costs 8 marbles and moves you a tile (tile %d)" % game.tile_of[0])
	# What a yellow tile brings.
	game.twist = BoardGame.Twist.HALF_PRICE
	_check(game.price() == BoardGame.PART_PRICE / 2, "board: half price")
	game.twist = BoardGame.Twist.DOUBLE
	game._enter(BoardGame.Stage.ROLL)
	game.stage_left = 0.0
	await _frames(3)
	_check(game.steps.values().all(func(left: int) -> bool: return left >= 4 and left % 2 == 0), "board: double steps")
	await _close(game)


## A minigame is another scene: the board remembers everything, pays by place and settles the duels.
func _test_board_memory() -> void:
	var game: BoardGame = await _open_board(3)
	game.with_minigames = true
	game._put(0, 7)
	game.marbles = {0: 11, 1: 30, 2: 0}
	game.parts = {0: 1, 1: 2, 2: 0}
	game.flags[7] = 0
	game.bananas[3] = 1
	game.gadgets[2] = BoardGame.Gadget.CLOUD
	game.twist_next = BoardGame.Twist.RAIN
	BoardMatch.duels.append(Vector2i(0, 1))
	game.save_match()
	await _close(game)
	_check(BoardMatch.running and not BoardMatch.double_pay, "board: the match goes on without its board")
	var first := BoardMatch.pick_game()
	var seen: Dictionary = {first: true}
	for count: int in Options.chosen_games().size() - 1:
		seen[BoardMatch.pick_game()] = true
	_check(seen.size() == Options.chosen_games().size(), "board: no minigame twice before all had their turn")
	var rink := SLICK_SCENE.instantiate() as Minigame
	rink.auto_leave = false
	get_tree().root.add_child(rink)
	await _frames(5)
	_check(rink._next_scene() == BoardMatch.board, "board: after a minigame you go back to the board")
	rink.queue_free()
	await _frames(2)
	var rows: Array = [[0, 9.0, 1, 3], [2, 5.0, 2, 2], [1, 1.0, 3, 1]]
	BoardMatch.settle(rows)
	_check(rows[0][3] == 10 and rows[1][3] == 8 and rows[2][3] == 6, "board: the first gets 10 marbles, the last 6")
	game = await _open_board(3, false)
	_check(game.round_number == 2 and game.tile_of[0] == 7 and game.parts == {0: 1, 1: 2, 2: 0} and game.flags[7] == 0 and game.bananas == {3: 1}
			and game.twist == BoardGame.Twist.RAIN, "board: everything is where it was, one round later")
	_check(game.marbles == {0: 11 + 10 + 8, 1: 30 + 6 - 8, 2: 8}, "board: pay and duel are in the purses (%s)" % game.marbles)
	_check(Vector2(game.alien_of(0).global_position.x, game.alien_of(0).global_position.z).distance_to(Vector2(game.path.middle(7).x, game.path.middle(7).z)) < 0.5, "board: and so are you")
	await _close(game)


func _push(game: BoardGame, seat: int, way: Vector3) -> void:
	for pair: Array in [["right", way.x], ["left", -way.x], ["down", way.z], ["up", -way.z]]:
		if (pair[1] as float) > 0.5:
			Input.action_press("p%d_%s" % [seat, pair[0]])


func _stop_pushing() -> void:
	for side: String in ["right", "left", "down", "up"]:
		Input.action_release("p0_" + side)


func _test_high_tide() -> void:
	Session.reset_points()
	var game := await _open("high_tide") as HighTide
	var one: HighTide.Boat = game.boats[0]
	var two: HighTide.Boat = game.boats[1]
	for seat: int in 2:
		game.alien_of(seat).controller = Alien.Controller.REMOTE
	_check(game.length > 309.75 * 1.4, "high tide: a longer lap than Paper Pilots (%.0f m)" % game.length)
	var lost: float = 0.0
	for step: int in 100:
		var along: float = game.length * float(step) / 100.0
		lost = maxf(lost, absf(game.course.main.find(game.course.main.point_at(along, 2.0), along).y - 2.0))
	_check(lost < 0.1, "high tide: every place on the course finds itself again")
	# Water: a boat lies on the waves you see.
	game.put_on(one, 70.0, 0.0, 10.0)
	game.put_on(two, 400.0, -4.0, 0.0)
	await _frames(20)
	_check(absf(one.high - game.water_at(0, one.along, one.at)) < 0.35 and one.wet, "high tide: a boat floats on the waves")
	# It slides on for a moment when it turns: momentum.
	game.alien_of(0).set_remote_move(Vector2(1.0, 0.0))
	await _frames(14)
	_check(absf(Vector2.from_angle(one.yaw).angle_to(one.go)) > 0.05, "high tide: in a bend it slides sideways")
	game.alien_of(0).set_remote_move(Vector2.ZERO)
	# A ring, and next to a ring.
	var ring: Vector4 = (game.course.plan["rings"] as Array)[2]
	game.put_on(one, ring.x - 1.0, ring.y, 14.0)
	game.put_on(two, ring.x - 1.0, ring.y + 5.0, 14.0)
	one.rings = 0
	two.rings = 0
	await _frames(10)
	_check(one.rings == 1 and two.rings == 0 and one.push > 0.0, "high tide: a ring gives a push")
	_check(is_equal_approx(game._bonus(one), 1.0 + game.ring_bonus), "high tide: and 1% for the whole race")
	one.rings = 200
	_check(is_equal_approx(game._bonus(one), 1.0 + game.ring_bonus_most), "high tide: but never more than the most")
	one.rings = 0
	# The same ramp without a dash, and with one in its last metres.
	var flights: Array[float] = []
	for dashes: bool in [false, true]:
		var ramp: Dictionary = game.course.ramps[0]
		game.put_on(two, 200.0, 0.0, 0.0)
		game.put_on(one, (ramp["lip"] as float) - 11.0, ramp["side"] as float, 14.0)
		var landed: float = 0.0
		var flew: bool = false
		for frame: int in 240:
			if dashes and one.dash_wait <= 0.0 and one.progress > (ramp["lip"] as float) - game.perfect_metres + 0.3:
				game.alien_of(0).queue_action("lunge")
			await _frames(1)
			if one.progress > (ramp["lip"] as float) + 2.0 and not one.wet:
				flew = true
			if flew and one.wet:
				landed = one.progress - (ramp["lip"] as float)
				break
		flights.append(landed)
		if dashes:
			_check(one.push > 0.5 and one.lost <= 0.0, "high tide: a perfect landing is fast, and on the course")
	_check(flights[0] > 5.0 and flights[1] > flights[0] * 1.7, "high tide: a dash on the ramp flies much further (%.0f m, without it %.0f m)" % [flights[1], flights[0]])
	# The short cut opens only for whoever dashes.
	for dashes: bool in [false, true]:
		var ramp: Dictionary = game.course.ramps[2]
		game.put_on(one, (ramp["lip"] as float) - 11.0, ramp["side"] as float, 17.0)
		var cut: bool = false
		for frame: int in 200:
			if dashes and one.dash_wait <= 0.0 and one.progress > (ramp["lip"] as float) - game.perfect_metres + 0.3:
				game.alien_of(0).queue_action("lunge")
			await _frames(1)
			cut = cut or one.line == 1 and one.along > (game.course.cuts[0].shelf.x + 1.0) and one.wet
		_check(cut == dashes, "high tide: the drawer %s" % ("is a short cut for a good dash" if dashes else "is out of reach without one"))
	# A dash anywhere else, and the wait after it.
	game.put_on(one, 75.0, 0.0, 14.0)
	game.alien_of(0).queue_action("lunge")
	await _frames(12)
	_check(one.dash > 0.0 and one.dash_wait > game.dash_every - 0.4 and one.go.length() > 15.0, "high tide: a dash on the water is a short burst")
	# The canal carries you.
	game.put_on(one, 165.0, 0.0, 0.0)
	await _frames(30)
	_check(one.progress > 166.5 and one.water > 1.0, "high tide: the canal carries you up")
	# The waterfall.
	game.put_on(one, 233.0, 0.0, 12.0)
	await _frames(110)
	_check(one.progress > 245.0 and one.water < 1.0 and one.lost <= 0.0, "high tide: over the edge of the tub and on")
	# Shove, but not your own team.
	for teams: bool in [false, true]:
		game.put_on(one, 75.0, -1.0, 10.0)
		game.put_on(two, 75.0, 1.0, 10.0)
		Teams.sides.assign({0: 0, 1: 0} if teams else {})
		game.alien_of(0).queue_action("shove")
		await _frames(4)
		var aside: float = absf(two.go.dot(Vector2.from_angle(two.yaw).orthogonal()))
		_check(aside < 2.0 if teams else aside > 3.0, "high tide: a shove %s (%.1f)" % ["leaves your team alone" if teams else "pushes the boat next to you aside", aside])
	Teams.sides.clear()
	# Beyond the ropes: a second later you are back.
	game.put_on(one, 75.0, 0.0, 5.0)
	one.at = game.course.main.point_at(75.0, 11.5)
	one.side = 11.5
	await _frames(4)
	_check(one.lost > 0.0, "high tide: off the course")
	await _frames(70)
	_check(one.lost <= 0.0 and absf(one.side) < 4.0 and one.safe > 0.0, "high tide: and back on it a second later")
	# What the host sends, a friend's screen understands.
	game.put_on(one, 323.4, -2.5, 11.0)
	one.rings = 7
	one.bumps = 3
	var state: Dictionary = game.collect_state()
	var place: Vector2 = one.at
	_check((state["b"] as PackedByteArray).size() == 2 * HighTide.STRIDE, "high tide: %d bytes a boat" % HighTide.STRIDE)
	game.put_on(one, 20.0, 0.0, 0.0)
	one.rings = 0
	one.past.clear()
	game.apply_state(state)
	_check(one.at.distance_to(place) < 0.1 and absf(one.progress - 323.4) < 0.3 and one.rings == 7, "high tide: friends get the same places")
	# Over the line.
	game.put_on(one, game.length * HighTide.LAPS - 1.0, 0.0, 14.0)
	game.put_on(two, game.length * HighTide.LAPS - 20.0, 0.0, 14.0)
	await _frames(20)
	_check(one.finish > 0.0 and two.finish < 0.0 and game._last_call > game.last_call_seconds - 1.0, "high tide: first over the line, and the clock starts for the others")
	await _frames(100)
	_check(two.finish > one.finish and (game.scores()[0] as float) > (game.scores()[1] as float), "high tide: the first one wins")
	await _close(game)


func _test_rollaway() -> void:
	var game := await _open("rollaway") as Rollaway
	var one: Rollaway.Ball = game.balls[0]
	var two: Rollaway.Ball = game.balls[1]
	var course: RollCourse = game.course
	for seat: int in 2:
		game.alien_of(seat).controller = Alien.Controller.REMOTE
	var set_ball := func(ball: Rollaway.Ball, way: float, side: float, speed: float) -> void:
		ball.road = 0
		ball.along = way
		ball.way = way
		ball.side = side
		ball.at = course.spot_at(0, way, side, Rollaway.BALL)
		ball.speed = course.main.ahead * speed
		ball.grounded = true
		ball.lost = 0.0
		ball.still = 0.0
		ball.still_at = way
		ball.dash_wait = 0.0
	# The course: long, down all the way, three ramps, one big spiral, and nothing hangs too low over anything.
	_check(course.main.long > 400.0 and course.main.at[0].y - course.main.at[-1].y > 30.0, "rollaway: a long way down")
	var turned: float = 0.0
	for index: int in range(int(course.starts["spiral 1"] / RollCourse.STEP), int(course.starts["way out"] / RollCourse.STEP)):
		turned += course.main.bend[index] * RollCourse.STEP
	_check(turned > TAU * 2.0, "rollaway: the spiral goes round more than twice (%.1f)" % (turned / TAU))
	var lowest: float = INF
	for upper: int in range(0, course.main.at.size(), 2):
		for lower: int in range(upper + 60, course.main.at.size(), 2):
			var off: Vector3 = course.main.at[upper] - course.main.at[lower]
			if Vector2(off.x, off.z).length() < course.main.half[lower] + 1.0:
				lowest = minf(lowest, off.y)
	_check(lowest > 5.0, "rollaway: room for ball and camera under every bridge (%.1f m)" % lowest)
	# The slope pulls, also without a stick; braking is slower.
	set_ball.call(one, course.starts["chute"] + 2.0, -1.5, 3.0)
	set_ball.call(two, course.starts["chute"] + 2.0, 1.5, 3.0)
	game.alien_of(1).set_remote_move(Vector2(0.0, 1.0))
	await _frames(40)
	_check(one.speed.length() > 3.5 and one.way > two.way + 0.5, "rollaway: the slope pulls, and you can brake")
	game.alien_of(1).set_remote_move(Vector2.ZERO)
	# Right through each other.
	set_ball.call(one, course.starts["chute"] + 1.0, 0.0, 9.0)
	set_ball.call(two, course.starts["chute"] + 3.0, 0.0, 3.0)
	await _frames(60)
	_check(one.way > two.way + 0.5 and absf(one.side) < 0.3 and absf(two.side) < 0.3, "rollaway: balls roll through each other (%.1f m ahead)" % (one.way - two.way))
	# Dash and hop.
	set_ball.call(one, course.starts["landing 1"] + 1.0, 0.0, 6.0)
	set_ball.call(two, course.starts["landing 1"] + 1.0, 1.0, 6.0)
	game.alien_of(0).queue_action("lunge")
	game.alien_of(1).queue_action("jump")
	await _frames(12)
	_check(one.speed.length() > 9.0 and one.dash_wait > 0.0, "rollaway: a dash is a burst of speed")
	_check(not two.grounded, "rollaway: a hop leaves the road")
	# Every ramp carries you over its gap, even when you roll up slowly.
	for ramp: int in [1, 2, 3] as Array[int]:
		set_ball.call(one, course.starts["ramp %d" % ramp] - 1.0, 0.0, 3.0)
		var backs: int = one.backs
		game.alien_of(0).set_remote_move(Vector2(0.0, -1.0))
		var landed: bool = false
		for frame: int in 260:
			await _frames(1)
			landed = landed or one.grounded and one.way > course.starts["landing %d" % ramp]
			if landed:
				break
		_check(landed and one.backs == backs, "rollaway: ramp %d gets you across" % ramp)
	# Both short cuts lead somewhere, and are shorter.
	for index: int in [1, 2] as Array[int]:
		var cut: RollCourse.Road = course.roads[index]
		_check(cut.long < cut.to - cut.from - 5.0, "rollaway: short cut %d is short (%.0f instead of %.0f m)" % [index, cut.long, cut.to - cut.from])
		set_ball.call(one, cut.from - 1.0, Rollaway.CUTS[index - 1]["side"] as float, 9.0)
		var backs: int = one.backs
		var used: bool = false
		for frame: int in 420:
			course.roads[one.road].aim(one.along)
			var off: float = one.side if one.road == index else 0.0
			game.alien_of(0).set_remote_move(Vector2(clampf(-off * 2.0, -1.0, 1.0), -1.0))
			await _frames(1)
			used = used or one.road == index and one.along > cut.long / 2.0
			if one.road == 0 and one.way > cut.to + 1.0:
				break
		_check(used and one.way > cut.to and one.backs == backs, "rollaway: short cut %d can be done" % index)
	game.alien_of(0).set_remote_move(Vector2.ZERO)
	# Over the open edge of the spiral: down, and back at the last flag, rolling on.
	var drop: float = course.starts["spiral 5"]
	set_ball.call(one, drop, -2.6, 6.0)
	one.flag = 0
	game.alien_of(0).set_remote_move(Vector2(-1.0, 0.0))
	var before: int = one.backs
	for frame: int in 180:
		await _frames(1)
		if one.backs != before:
			break
	_check(one.backs == before + 1 and one.way < drop + 8.0 and one.way > drop - 45.0 and one.speed.length() > 2.0, "rollaway: over the edge and back at the last flag")
	game.alien_of(0).set_remote_move(Vector2.ZERO)
	# The yo-yo knocks you away.
	var yoyo: Rollaway.Thing = game.things[0]
	set_ball.call(two, yoyo.way - 2.2, game.thing_at(yoyo, game.elapsed + 0.05), 6.0)
	two.hits = 0
	await _frames(10)
	_check(two.hits > 0, "rollaway: a yo-yo knocks you away")
	# Nobody lies still for ever.
	set_ball.call(two, course.main.long - 60.0, 0.0, 0.0)
	game.stuck_seconds = 0.4
	before = two.backs
	for frame: int in 60:
		two.speed = Vector3.ZERO
		await _frames(1)
	_check(two.backs > before, "rollaway: who is stuck goes back to the flag")
	game.stuck_seconds = 4.5
	# A friend's screen: a ball a little off glides back, one far off jumps, and a fall it saw first is not undone.
	set_ball.call(two, 60.0, 0.0, 6.0)
	two.past_when = [Time.get_ticks_msec()]
	two.past_at = [two.at]
	two.past_speed = [two.speed]
	two.past_backs = [two.backs]
	var here: Vector3 = two.at
	game._heard(two, here + course.main.aside, two.speed, 0, 60.0, two.backs, 0.25, 0.0)
	_check(two.at.distance_to(here) > 0.1 and two.at.distance_to(here) < 0.4, "rollaway: a friend's ball is put right softly")
	game._heard(two, here + course.main.ahead * 9.0, two.speed, 0, 69.0, two.backs, 0.25, 0.0)
	_check(two.at.distance_to(here) > 8.0, "rollaway: and at once when it is far off")
	game._put_back(two)
	here = two.at
	game._heard(two, here + Vector3.UP * 9.0, Vector3.ZERO, 0, 80.0, two.backs - 1, 0.25, 0.1)
	_check(two.at.is_equal_approx(here), "rollaway: a friend who is back at the flag stays there")
	var state: Dictionary = game.collect_state()
	_check((state["b"] as PackedByteArray).size() == 46, "rollaway: 23 bytes a ball")
	one.finish = -1.0
	var spot: Vector3 = one.at
	game.apply_state(state)
	_check(one.at.distance_to(spot) < 1.0 and one.finish < 0.0, "rollaway: what goes out comes in again")
	# The finish: the first one is timed, the others get a last call, then it is over.
	set_ball.call(one, game.goal - 1.0, 0.0, 9.0)
	set_ball.call(two, 100.0, 0.0, 0.0)
	await _frames(20)
	_check(one.finish > 0.0 and game._last_call > 13.0 and not game.is_over(), "rollaway: the first one is in, the others get a last call")
	_check(one.place == 1 and two.place == 2 and game.clock_text().begins_with("1st"), "rollaway: places")
	game._last_call = 0.05
	await _frames(20)
	_check(game.phase == Minigame.Phase.FINISHED and (game.scores()[0] as float) > (game.scores()[1] as float), "rollaway: over, and whoever got further is ahead")
	await _close(game)


func _test_blaster_coaster() -> void:
	var game := await _open_with("blaster_coaster", 4) as BlasterCoaster
	game.skip_intro()
	await _frames(3)
	var ride: CoasterRide = game.ride
	_check(ride.seconds > 65.0 and ride.seconds < 85.0 and is_equal_approx(game.duration(), ride.seconds), "coaster: a ride of %.0f seconds" % ride.seconds)
	var most: float = 0.0
	var quickest: float = 0.0
	for step: int in int(ride.seconds * 10.0) - 2:
		var time: float = float(step) / 10.0
		most = maxf(most, absf(ride._value(ride.banks, ride.along_at(time))))
		var one: Vector3 = ride.eye(ride.along_at(time), 0.0).basis.z
		quickest = maxf(quickest, rad_to_deg(one.angle_to(ride.eye(ride.along_at(time + 0.1), 0.0).basis.z)) * 10.0)
	_check(rad_to_deg(most) < 40.0 and quickest < 70.0, "coaster: nobody gets sick (the view turns %.0f degrees a second at most)" % quickest)
	var lost: int = ride.targets.filter(func(target: CoasterRide.Target) -> bool: return target.till - target.from < 0.4).size()
	_check(lost <= ride.targets.size() / 12, "coaster: nearly every target can be seen (%d of %d cannot)" % [lost, ride.targets.size()])
	_check(game.eye_of(game.riders[0], 20.0).origin.distance_to(game.eye_of(game.riders[2], 20.0).origin) < 0.01, "coaster: the first and the last car see the same")
	# A dart.
	var rider: BlasterCoaster.Rider = game.riders[0]
	var index: int = _coaster_target(game, CoasterRide.Kind.BOARD)
	_coaster_aim(game, rider, index)
	_check(game.aimed_at(rider) == index, "coaster: the crosshair knows what it is on")
	game._shoot(0, rider)
	_check(rider.points == game.worth[0] and rider.chain == 1 and game.dead[index] >= 0.0, "coaster: a hit pays and the target is gone")
	rider.chain = game.chain_triple - 1
	index = _coaster_target(game, CoasterRide.Kind.CLOCK)
	_coaster_aim(game, rider, index)
	game._shoot(0, rider)
	_check(rider.points == game.worth[0] + 3 * game.worth[3] and game.dead[index] < 0.0, "coaster: a long chain counts triple, and an alarm clock takes three darts")
	rider.aim = Vector2(0.0, -5.0)
	game._shoot(0, rider)
	_check(rider.chain == 0, "coaster: a miss breaks the chain")
	rider.darts = 1.0
	game._shoot(0, rider)
	_check(rider.reload > 0.5, "coaster: shot empty, it has to reload")
	# What a friend's screen says is only believed when it can be true.
	var friend: BlasterCoaster.Rider = game.riders[1]
	index = _coaster_target(game, CoasterRide.Kind.BUNNY)
	_coaster_aim(game, friend, index)
	_check(game._can_have_hit(friend, game.elapsed, index, friend.aim) and not game._can_have_hit(friend, game.elapsed, index, friend.aim + Vector2(0.4, 0.0))
			and not game._can_have_hit(friend, ride.targets[index].till + 2.0, index, friend.aim), "coaster: the host believes a good aim, not a bad one and not a target that has gone")
	game.alien_of(1).controller = Alien.Controller.REMOTE
	var claim := PackedByteArray()
	claim.resize(9)
	claim.encode_u8(0, BlasterCoaster.CLAIM_SHOT)
	claim.encode_u16(1, roundi(game.elapsed * BlasterCoaster.CLOCKWORK))
	claim.encode_u16(3, index)
	claim.encode_s16(5, roundi(friend.aim.x * BlasterCoaster.AIM_STEPS))
	claim.encode_s16(7, roundi(friend.aim.y * BlasterCoaster.AIM_STEPS))
	game._on_claimed(game.alien_of(1), claim)
	var once: int = friend.points
	game._on_claimed(game.alien_of(1), claim)
	for size: int in [0, 1, 3, 9, 16]:
		var rubbish := PackedByteArray()
		rubbish.resize(size)
		rubbish.fill(255)
		game._on_claimed(game.alien_of(1), rubbish)
	_check(once > 0 and friend.points == once, "coaster: a friend's hit counts once, rubbish never")
	game.alien_of(1).controller = Alien.Controller.LOCAL
	# The bar.
	for ducks: bool in [false, true]:
		var bar: int = 2 if ducks else 1
		for one: BlasterCoaster.Rider in game.riders.values():
			one.next_bar = bar
		game.elapsed = game.bar_time(bar) - 0.3
		rider.points = 100
		rider.chain = 7
		rider.duck_from = -9.0
		if ducks:
			game.alien_of(0).queue_action("lunge")
		await _frames(30)
		if ducks:
			_check(rider.points == 100 and rider.chain == 7, "coaster: duck in time and nothing happens")
		else:
			_check(rider.points == 100 - game.bonk_points and rider.chain == 0, "coaster: the bar costs points and the chain")
	# The sock monster pays everybody for every dart, and twice at the end.
	game.elapsed = ride.boss_from + 3.0
	for one: BlasterCoaster.Rider in game.riders.values():
		one.next_bar = ride.bridges.size()
		one.chain = 0
	var before: Vector2i = Vector2i(game.riders[2].points, game.riders[3].points)
	game._settle(game.riders[2], game.elapsed, ride.boss)
	game._settle(game.riders[3], game.elapsed, ride.boss)
	_check(game.riders[2].points == before.x + 2 * game.worth[6] and game.riders[3].points == before.y + 2 * game.worth[6], "coaster: the sock monster pays everybody for every dart, double")
	game.boss_left = 1
	game._settle(game.riders[2], game.elapsed, ride.boss)
	_check(not game.alive(ride.boss, game.elapsed), "coaster: and at last it falls apart")
	# A picture of it for a friend.
	var state: Dictionary = game.collect_state()
	_check(var_to_bytes(state).size() < 260, "coaster: what goes to a friend is small (%d bytes)" % var_to_bytes(state).size())
	await _close(game)


func _coaster_aim(game: BlasterCoaster, rider: BlasterCoaster.Rider, index: int) -> void:
	rider.aim = CoasterRide.aim_at(game.eye_of(rider, game.elapsed), game.ride.place_of(index, game.elapsed))


func _coaster_target(game: BlasterCoaster, kind: CoasterRide.Kind) -> int:
	for index: int in game.ride.targets.size():
		var target: CoasterRide.Target = game.ride.targets[index]
		if target.kind == kind and target.till - target.from > 1.5 and game.dead[index] < 0.0:
			game.elapsed = (target.from + target.till) / 2.0
			game._look_what_is_open()
			return index
	return -1
