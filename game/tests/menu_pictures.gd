extends Node
## Saves a picture of every page of the menu and of both kinds of lobby:
##   godot --path game res://tests/menu_pictures.tscn -- --into=D:/ProjectParty/pictures
## One window at a time.

var _into: String = "user://"


func _ready() -> void:
	Options.use_file = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--into="):
			_into = arg.substr(7)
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
		var lobby := (load("res://scenes/lobby/lobby.tscn") as PackedScene).instantiate() as Lobby
		lobby.auto_change_scene = false
		get_tree().root.add_child(lobby)
		await get_tree().create_timer(1.2).timeout
		await _shoot("lobby_board" if board else "lobby_games")
		lobby.queue_free()
		await get_tree().process_frame
		Net.leave()
	get_tree().quit()


func _shoot(called: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/menu_%s.jpg" % [_into, called], 0.9)
