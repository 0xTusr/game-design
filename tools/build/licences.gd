## Writes the licence texts that must travel with the game. Used by tools/build.sh.
extends SceneTree
func _init() -> void:
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string("Made with Godot Engine\n\n" + Engine.get_license_text() + "\n\nParts used inside the engine:\n")
	for part: Dictionary in Engine.get_copyright_info():
		for piece: Dictionary in part["parts"]:
			file.store_string("%s: %s (%s)\n" % [part["name"], ", ".join(piece["copyright"]), piece["license"]])
	var texts: Dictionary = Engine.get_license_info()
	for name_of: String in texts:
		file.store_string("\n\n---- %s ----\n%s" % [name_of, texts[name_of]])
	file.store_string("\n\n---- Font: Fredoka ----\n" + FileAccess.get_file_as_string("res://assets/fonts/OFL.txt"))
	file.store_string("\n\n---- Furniture models: KayKit ----\n" + FileAccess.get_file_as_string("res://assets/kaykit_furniture/LICENSE.txt"))
	quit()
