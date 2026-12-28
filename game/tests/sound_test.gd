extends Node
## Sound without ears: the buses and their sliders, old settings files, ducking, takes, who gives way when all voices are busy,
## and which music belongs where. Run: godot --headless --path game --fixed-fps 60 res://tests/sound_test.tscn

const BUSES: PackedStringArray = ["Master", "Music", "SFX", "UI", "Ambience"]

var _failures: int = 0


func _ready() -> void:
	Options.use_file = false
	_run.call_deferred()


func _run() -> void:
	_buses()
	_old_settings()
	_takes()
	await _sliders()
	await _ducking()
	_voices()
	await _tunes()
	print("RESULT: %s" % ("ALL PASSED" if _failures == 0 else "%d FAILED" % _failures))
	get_tree().quit(_failures)


func _db(bus: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _buses() -> void:
	for bus: String in BUSES:
		var index: int = AudioServer.get_bus_index(bus)
		_check(index >= 0, "bus %s exists" % bus)
		if index > 0:
			_check(AudioServer.get_bus_send(index) == &"Master" and AudioServer.get_bus_effect_count(index) == 0, "%s goes to Master, without effects" % bus)
	for sound: String in Sfx.NAMES:
		var takes: Array = Sfx._sounds.get(sound, [])
		_check(Sfx.TABLE.has(sound) and takes.size() == int(Sfx.VARIANTS.get(sound, 1)) and takes.all(func(one: Variant) -> bool: return one is AudioStreamWAV),
				"sound %s loads and has its place" % sound)


## A file written by 0.15 knows one volume: the others start at what they are meant to be.
func _old_settings() -> void:
	var file := ConfigFile.new()
	file.set_value("play", "volume", 0.35)
	_check(is_equal_approx(Options._level_of(file, "volume", 0.7), 0.35), "an old file keeps its volume")
	_check(is_equal_approx(Options._level_of(file, "music", 0.55), 0.55) and is_equal_approx(Options._level_of(file, "effects", 1.0), 1.0),
			"and the new ones are at their start")
	file.set_value("play", "music", 7.0)
	file.set_value("play", "ambience", -3)
	_check(Options._level_of(file, "music", 0.55) == 1.0 and Options._level_of(file, "ambience", 0.6) == 0.0, "nonsense is clamped")
	_check(is_equal_approx(Options.music, 0.55) and is_equal_approx(Options.effects, 1.0) and is_equal_approx(Options.ui_sounds, 0.8)
			and is_equal_approx(Options.ambience, 0.6), "without a file: music 55, effects 100, clicks 80, room 60")


func _takes() -> void:
	for sound: String in Sfx.VARIANTS:
		var last: int = -1
		var twice: bool = false
		var heard: Dictionary = {}
		for turn: int in 200:
			var take: int = Sfx._next_take(sound, Sfx.VARIANTS[sound])
			twice = twice or take == last
			last = take
			heard[take] = true
		_check(not twice and heard.size() == int(Sfx.VARIANTS[sound]), "%s: every take, never the same twice in a row" % sound)


func _sliders() -> void:
	var rows: VBoxContainer = UiKit.sound_rows()
	rows.size = Vector2(470.0, 240.0)
	add_child(rows)
	await _wait(3)
	_check(rows.get_child_count() == 5, "five sliders")
	for index: int in rows.get_child_count():
		var row := rows.get_child(index) as SliderRow
		var before: Array = BUSES.duplicate()
		for place: int in BUSES.size():
			before[place] = _db(BUSES[place])
		row.set_level(0.3)
		var others: bool = true
		for place: int in BUSES.size():
			others = others and (place == index or is_equal_approx(_db(BUSES[place]), before[place] as float))
		_check(is_equal_approx(_db(BUSES[index]), linear_to_db(0.3)) and others, "slider %d moves %s and nothing else" % [index, BUSES[index]])
	var music := rows.get_child(1) as SliderRow
	music.grab_focus()
	_key(KEY_RIGHT)
	await _wait(2)
	_check(is_equal_approx(Options.music, 0.4), "right: 10 %% more (%.2f)" % Options.music)
	_key(KEY_LEFT)
	await _wait(2)
	_check(is_equal_approx(Options.music, 0.3), "left: 10 %% less (%.2f)" % Options.music)
	var blocks: Rect2 = music._blocks()
	_click(music, blocks.position.x + blocks.size.x * 0.75, true)
	_click(music, blocks.position.x + blocks.size.x * 0.75, false)
	_check(is_equal_approx(Options.music, 0.8), "a click on the eighth block: 80 %% (%.2f)" % Options.music)
	_click(music, blocks.position.x - 10.0, true)
	_click(music, blocks.position.x - 10.0, false)
	_check(Options.music == 0.0 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "before the first block: silent")
	var words: Array = music.find_children("*", "Label", true, false).map(func(one: Node) -> String: return (one as Label).text)
	_check(words == ["Music", "0 %"], "it says its name and number %s" % [words])
	rows.queue_free()
	Options.volume = 0.7
	Options.music = 0.55
	Options.effects = 1.0
	Options.ui_sounds = 0.8
	Options.ambience = 0.6
	Options.apply_buses()


func _ducking() -> void:
	var music: float = _db("Music")
	var room: float = _db("Ambience")
	var effects: float = _db("SFX")
	Sfx._last.clear()
	Sfx.play("trophy")
	await _wait(4)
	_check(is_equal_approx(_db("Music"), music - 9.0) and is_equal_approx(_db("Ambience"), room - 9.0) and is_equal_approx(_db("SFX"), effects),
			"a trophy: music and room 9 dB down within 4 frames (%.1f)" % (_db("Music") - music))
	await _wait(40)
	Sfx.duck(-5.0, 1.0)
	await _wait(2)
	_check(is_equal_approx(_db("Music"), music - 9.0), "asking again during a duck does not pump")
	await _wait(120)
	_check(is_equal_approx(_db("Music"), music) and is_equal_approx(_db("Ambience"), room), "and it comes back (%.1f)" % (_db("Music") - music))


func _voices() -> void:
	for index: int in Sfx.VOICES:
		Sfx._until[index] = 0
	var now: int = Time.get_ticks_msec()
	for sound: String in ["win", "win", "trophy", "turn", "go", "count", "count", "warn", "warn", "cheer", "hit", "hit", "hit", "hit", "stun", "stun"]:
		Sfx._start(sound, "SFX", 0.0, 1.0, now)
	var important: int = _playing_now("trophy") + _playing_now("turn") + _playing_now("win")
	Sfx._start("tick", "SFX", 0.0, 1.0, now)
	_check(_playing_now("tick") == 0, "all voices busy with bigger things: a tick is dropped")
	Sfx._start("score", "SFX", 0.0, 1.0, now)
	_check(_playing_now("score") == 1 and _playing_now("cheer") == 0 and _playing_now("stun") == 2 and important == _playing_now("trophy") + _playing_now("turn") + _playing_now("win"),
			"a score takes the oldest of the least important")
	for turn: int in 6:
		Sfx._start("hit", "SFX", 0.0, 1.0, now)
	_check(_playing_now("hit") == 4, "never more than four hits at once")


func _playing_now(sound: String) -> int:
	var many: int = 0
	for index: int in Sfx.VOICES:
		many += int(Sfx._until[index] > Time.get_ticks_msec() and Sfx._playing[index] == sound)
	return many


func _tunes() -> void:
	_check(Tunes.is_silent(), "no window: no music")
	_check(Tunes.track_for("res://scenes/menu.tscn") == "home" and Tunes.track_for("res://scenes/lobby/lobby.tscn") == "home", "menu and lobby: home")
	for path: String in Lobby.GAME_PATHS:
		if Tunes.track_for(path) != "play":
			_check(false, "%s should play" % path)
	for path: String in Lobby.BOARD_PATHS:
		_check(Tunes.track_for(path) == "board", "%s: the board's music" % path.get_file())
	_check(Tunes.track_for("res://tests/sound_test.tscn") == "", "anything else: leave it")
	for name_of: String in ["home", "play", "board"]:
		var stream := load(Tunes.TRACKS[name_of]) as AudioStreamOggVorbis
		_check(stream != null and stream.loop, "%s loops" % name_of)
	_check((load(Tunes.ROOM) as AudioStreamOggVorbis).loop, "the room loops")
	Tunes.always = true
	Tunes.change_to("home")
	await _wait(60)
	Tunes.change_to("play")
	await _wait(24)
	var both: int = Tunes._players.filter(func(one: AudioStreamPlayer) -> bool: return one.volume_linear > 0.05 and one.volume_linear < 0.99).size()
	_check(Tunes.track == "play" and both == 2, "half way through a fade both are heard")
	await _wait(60)
	var on: Array = Tunes._players.filter(func(one: AudioStreamPlayer) -> bool: return one.playing)
	_check(on.size() == 1 and (on[0] as AudioStreamPlayer).volume_linear > 0.99, "then only the new one")
	Tunes.always = false


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		get_viewport().push_input(event)


func _click(on: Control, x: float, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = Vector2(x, on.size.y * 0.5)
	on._gui_input(event)


func _wait(ticks: int) -> void:
	for tick: int in ticks:
		await get_tree().process_frame


func _check(good: bool, label: String) -> void:
	print("%s  %s" % ["PASS" if good else "FAIL", label])
	if not good:
		_failures += 1
