class_name RoomLink
extends RefCounted
## Lets the online tests run through the room server instead of straight from copy to copy:
##   --room-server=ws://127.0.0.1:8787 --rooms=FOLDER
## The host writes its room code into FOLDER, the friends read it there. Without those options nothing changes.


static func _folder() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--rooms="):
			return arg.substr(8)
	return ""


static func _file() -> String:
	return _folder().path_join("room-%d.txt" % (Net.port % 100))


static func host() -> Error:
	if _folder().is_empty():
		return Net.host_game()
	var secret: String = Net.password
	var error: Error = Net.host_room()
	Net.password = secret
	var until: int = Time.get_ticks_msec() + 15000
	while error == OK and Net.room.code.is_empty() and Time.get_ticks_msec() < until:
		Net.multiplayer.poll()
		if Net.room == null:
			return ERR_CANT_CONNECT
		OS.delay_msec(5)
	if error != OK or Net.room.code.is_empty():
		return ERR_TIMEOUT
	var file := FileAccess.open(_file(), FileAccess.WRITE)
	file.store_string(Net.room.code)
	return OK


static func join(address: String) -> Error:
	if _folder().is_empty():
		return Net.join_game(address)
	var until: int = Time.get_ticks_msec() + 10000
	while not FileAccess.file_exists(_file()) and Time.get_ticks_msec() < until:
		OS.delay_msec(50)
	return Net.join_room(FileAccess.get_file_as_string(_file()).strip_edges())
