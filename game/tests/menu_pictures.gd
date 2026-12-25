extends Node
## Saves a picture of every page of the menu and of both kinds of lobby:
##   godot --path game res://tests/menu_pictures.tscn -- --quiet --into=D:/ProjectParty/pictures
## One window at a time.

var _into: String = "user://"


func _ready() -> void:
	Options.use_file = false
	Options.hat = 5
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--into="):
			_into = arg.substr(7)
	Options.nick = ""
	_run.call_deferred()


func _run() -> void:
	var menu := (load("res://scenes/menu.tscn") as PackedScene).instantiate() as Menu
	get_tree().root.add_child(menu)
	await get_tree().create_timer(1.0).timeout
	await _shoot("home")
	for page: Array in [["solo", menu._solo_page], ["online", menu._online_page], ["address", menu._address_page], ["settings", menu._settings_page]]:
		menu._show_page(page[1] as Callable)
		await get_tree().create_timer(0.3).timeout
		await _shoot(page[0] as String)
	menu._open_picker()
	await get_tree().create_timer(0.3).timeout
	await _shoot("games")
	menu.queue_free()
	for board: bool in [false, true]:
		Net.port = 25190
		Net.password = "TEST1"
		Net.host_game()
		Lobby.board_mode = board
		Net.stats.rows.append("a row")  # so the button for the report is there
		var lobby := (load("res://scenes/lobby/lobby.tscn") as PackedScene).instantiate() as Lobby
		lobby.auto_change_scene = false
		get_tree().root.add_child(lobby)
		for friend: int in 6 if board else 0:  # the longest menu there is
			Net.players[100 + friend] = [friend + 1, friend + 1, friend % 4, friend + 2, ["Sam", "Captain Sock", "", "Mister Goo", "WWWWWWWWWWWW", "Zoe"][friend]]
			Net.stats.table[friend + 1] = [[62, 28, 41, 60, 19], [84, 31, 60, 60, 24], [240, 190, 220, 59, 21], [150, 40, 90, 22, 140], [71, 30, 44, 84, 14], [58, 25, 35, 60, 18]][friend]
		for cpu: int in 1 if board else 2:
			Net.add_cpu()
		await get_tree().create_timer(1.2).timeout
		await _shoot("lobby_question")
		for card: Node in lobby.get_children().filter(func(child: Node) -> bool: return child is CanvasLayer and (child as CanvasLayer).layer == 40):
			card.queue_free()
		await get_tree().create_timer(0.1).timeout
		await _shoot("lobby_board" if board else "lobby_games")
		var menu_of: PauseMenu = lobby.find_children("*", "PauseMenu", true, false)[0]
		menu_of.open()
		await get_tree().create_timer(0.3).timeout
		await _shoot("lobby_menu_board" if board else "lobby_menu_games")
		menu_of.close()
		lobby.queue_free()
		await get_tree().process_frame
		Net.leave()
	get_tree().quit()


func _shoot(called: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/menu_%s.jpg" % [_into, called], 0.9)
