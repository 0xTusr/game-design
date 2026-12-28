extends Node
## Saves a picture of every page of the menu, of every room of the lobby and of its panels:
##   godot --path game res://tests/menu_pictures.tscn -- --quiet --into=D:/ProjectParty/pictures
## `--only=lobby` leaves the menu out, `--only=menu` the lobby. One window at a time.

var _into: String = "user://"


func _ready() -> void:
	Options.use_file = false
	Options.hat = 5
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--into="):
			_into = arg.substr(7)
		elif arg == "--touch":
			Touch.switch(true)
	Options.nick = ""
	Progress.forget()  # somebody who has played for a week or two
	for index: int in 40:
		Progress.game_over(Lobby.GAME_PATHS[index % 14], [1, 2, 1, 3, 4, 1][index % 6], 6, 6, index % 5 == 0, 0, index % 2 == 0)
	Progress.board_over(2, 15, true)
	_run.call_deferred()


func _run() -> void:
	if not OS.get_cmdline_user_args().has("--only=lobby"):
		await _menu()
	if OS.get_cmdline_user_args().has("--only=menu"):
		get_tree().quit()
		return
	Net.port = 25190
	Net.password = "TEST1"
	Net.host_game()
	Net.stats.rows.append("a row")  # so the button for the report is there
	var lobby := (load("res://scenes/lobby/lobby.tscn") as PackedScene).instantiate() as Lobby
	lobby.auto_change_scene = false
	get_tree().root.add_child(lobby)
	for friend: int in 4:
		Net.players[100 + friend] = [friend + 1, friend + 1, 4 + (friend + 1) % 4, 0, ["Sam", "Captain Sock", "", "Mister Goo"][friend], [5, 0, 2, 9][friend]]
		Net.stats.table[friend + 1] = [[62, 28, 41, 60, 19, 40, 0, 1], [84, 31, 60, 60, 24, 40, 0, 0], [240, 190, 220, 59, 21, 260, 0, 0], [150, 40, 90, 22, 140, 60, 0, 0]][friend]
	for cpu: int in 2:
		Net.add_cpu()
	await get_tree().create_timer(1.2).timeout
	await _shoot("lobby_question")
	for card: Node in lobby.get_children().filter(func(child: Node) -> bool: return child is CanvasLayer and (child as CanvasLayer).layer == 40):
		card.queue_free()
	await get_tree().create_timer(0.1).timeout
	await _shoot("lobby_0")
	# For the website: without texts, everybody at the buildings.
	var layers: Array[Node] = lobby.find_children("*", "CanvasLayer", true, false)
	for layer: Node in layers:
		(layer as CanvasLayer).visible = false
	for alien: Alien in lobby.get_aliens():
		alien.global_position = [Vector3(-1.4, 0.1, 0.6), Vector3(1.8, 0.1, 1.4), Vector3(-5.4, 0.1, 0.2), Vector3(5.2, 0.1, 0.4), Vector3(-3.4, 0.1, 3.0),
				Vector3(8.2, 0.1, 0.4), Vector3(-8.6, 0.1, 1.6), Vector3(4.0, 0.1, 3.4)][alien.player_index] as Vector3
		alien.reset_physics_interpolation()
	await get_tree().create_timer(0.35).timeout
	await _shoot("lobby_poster")
	for layer: Node in layers:
		(layer as CanvasLayer).visible = true
	for room: int in range(1, LobbyRooms.PLACES.size()):
		lobby.call_everybody(room as LobbyRooms.Room)
		await get_tree().create_timer(1.3).timeout
		await _shoot("lobby_%d" % room)
	lobby.open_stats()
	await get_tree().create_timer(0.6).timeout
	await _shoot("lobby_badges")
	(lobby._panel.find_children("*", "TabContainer", true, false)[0] as Tabs).turn(1)
	await get_tree().create_timer(0.3).timeout
	await _shoot("lobby_numbers")
	(lobby._panel.find_children("*", "TabContainer", true, false)[0] as Tabs).turn(1)
	await get_tree().create_timer(0.3).timeout
	await _shoot("lobby_games")
	lobby._panel.close()
	await get_tree().process_frame
	lobby.call_everybody(LobbyRooms.Room.LOOKS)
	lobby._mine().global_position = Lobby.spot(Lobby.Pad.LOOK) + Vector3(0.0, 0.2, 0.0)
	await get_tree().create_timer(0.6).timeout
	await _shoot("lobby_near")
	lobby.choose(Lobby.Pad.LOOK)
	await get_tree().create_timer(1.6).timeout
	await _shoot("lobby_look")
	for tab: String in ["colour", "hat", "glasses"]:
		(lobby._panel.find_children("*", "TabContainer", true, false)[0] as Tabs).turn(1)
		await get_tree().create_timer(0.4).timeout
		await _shoot("lobby_look_" + tab)
	lobby._panel.close()
	await get_tree().process_frame
	lobby.call_everybody(LobbyRooms.Room.SETUP)
	lobby.open_settings()
	await get_tree().create_timer(1.0).timeout
	await _shoot("lobby_settings")
	lobby._panel.close()
	await get_tree().process_frame
	var menu_of: PauseMenu = lobby.find_children("*", "PauseMenu", true, false)[0]
	menu_of.open()
	await get_tree().create_timer(0.3).timeout
	await _shoot("lobby_menu")
	for tab: String in ["sound", "options", "connection"]:
		(menu_of.find_children("*", "TabContainer", true, false)[0] as Tabs).turn(1)
		await get_tree().create_timer(0.2).timeout
		await _shoot("lobby_menu_" + tab)
	menu_of.close()
	lobby.open_picker()
	await get_tree().create_timer(0.5).timeout
	await _shoot("lobby_picker")
	var picker: GamePicker = lobby._picker
	picker._toggle_mix(2)
	picker._toggle_team(21)
	picker._tiles[21].grab_focus()
	await get_tree().create_timer(1.6).timeout
	await _shoot("lobby_picker_low")
	lobby.queue_free()
	await get_tree().process_frame
	Net.leave()
	get_tree().quit()


func _menu() -> void:
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as Menu
	get_tree().root.add_child(menu)
	await get_tree().create_timer(1.0).timeout
	await _shoot("home")
	for page: Array in [["address", menu._address_page], ["options", menu._options_page]]:
		menu._show_page(page[1] as Callable)
		await get_tree().create_timer(0.3).timeout
		await _shoot(page[0] as String)
	(menu.find_children("*", "TabContainer", true, false)[0] as Tabs).turn(1)
	await get_tree().create_timer(0.3).timeout
	await _shoot("options_sound")
	menu.queue_free()


func _shoot(called: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/menu_%s.jpg" % [_into, called], 0.9)
