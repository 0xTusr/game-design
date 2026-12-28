class_name SaveFile
extends RefCounted
## Keeps something of the player in a file so that nothing can wipe it: not a new version, not a crash half way through writing,
## not somebody who goes back to an older version.
##   - Written next to the old file first, read back, and only then put in its place. The old one stays as "<file>.bak".
##   - Unreadable? Then the .bak is used, and the broken file is kept as "<file>.broken" instead of being overwritten.
##   - A "version" number stands in it. `steps` bring an older file up to today, one version at a time.
##   - Things we do not know (from a newer version) come back in `strangers` and are written again.

## What the last read() found: "new", "ok", "backup" or "lost".
static var last: String = "new"


## `steps`: version -> func(data: Dictionary) -> Dictionary that makes the next version of it.
static func read(path: String, version: int, steps: Dictionary[int, Callable] = {}) -> Dictionary:
	last = "new"
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"):
		return {}
	var data: Dictionary = _parse(path)
	last = "ok"
	if data.is_empty():
		if FileAccess.file_exists(path):
			DirAccess.rename_absolute(path, path + ".broken")
		data = _parse(path + ".bak")
		last = "backup" if not data.is_empty() else "lost"
	return bring_up(data, version, steps)


static func bring_up(data: Dictionary, version: int, steps: Dictionary[int, Callable]) -> Dictionary:
	if data.is_empty():
		return data
	var from: int = version_of(data)
	while from < version:
		if steps.has(from):
			data = steps[from].call(data)
		from += 1
		data["version"] = from
	return data  # a file from a newer game keeps its own, higher number


static func version_of(data: Dictionary) -> int:
	var said: Variant = data.get("version", 1)
	return maxi(int(said as float), 1) if said is float or said is int else 1


static func write(path: String, data: Dictionary) -> bool:
	var text: String = JSON.stringify(data, "\t")
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(path + ".new") != text:  # the disk is full
		DirAccess.remove_absolute(path + ".new")
		return false
	if not _parse(path).is_empty():  # a broken file never takes the place of the good copy
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".new", path) == OK


## Everything in `data` that `known` does not name.
static func strangers(data: Dictionary, known: PackedStringArray) -> Dictionary:
	var kept: Dictionary = {}
	for key: Variant in data:
		if not known.has(str(key)):
			kept[key] = data[key]
	return kept


static func _parse(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var reader := JSON.new()  # not JSON.parse_string: that one writes an error in the log for a broken file
	if reader.parse(FileAccess.get_file_as_string(path)) != OK or not reader.data is Dictionary:
		return {}
	return reader.data as Dictionary
