class_name Options
extends RefCounted
## The player's own settings, remembered between sessions on this PC.

const FILE: String = "user://settings.cfg"
const LEVELS: Array[float] = [0.0, 0.35, 0.7, 1.0]
const CPU_NAMES: PackedStringArray = ["Easy", "Normal", "Hard"]
const LEVEL_NAMES: PackedStringArray = ["Off", "Low", "Medium", "Full"]

## Everything together, then one for each kind of sound (the buses of default_bus_layout.tres). 0 to 1.
static var volume: float = 0.7
static var music: float = 0.55
static var effects: float = 1.0
static var ui_sounds: float = 0.8
static var ambience: float = 0.6
## Sfx.duck(): how far the music and the room are turned down right now.
static var duck_db: float = 0.0
static var shake: float = 1.0
static var rumble: float = 0.7
## Which symbols to show for a controller: PS5 shapes or Xbox letters.
static var ps5_buttons: bool = true
static var fullscreen: bool = false
## A small name over every head.
static var show_names: bool = true
## The small line about the connection (NetStats.Show).
static var connection: NetStats.Show = NetStats.Show.WHEN_SLOW
## Show how to play before every minigame (online the host decides).
static var guide: bool = true
## Last used online: the lobby password you host with, and the friend you joined.
static var host_password: String = ""
static var friend_address: String = ""
## Ask our router to let friends in from anywhere while our lobby is open.
static var open_door: bool = true
## Browser: go straight to the others where that works (StraightLine). They can then see your internet address, as in the Windows game.
static var straight: bool = true

## How good the computer players are: 0 easy, 1 normal, 2 hard.
static var cpu_level: int = 1
## Who plays alone: you and this many computer players. `people` is only ever more than 1 in tests and with `--players=N`.
static var people: int = 1
static var cpus: int = 3
## Your own alien: which one (AlienRig.KINDS) and its colour (Session.PALETTE). -1 = never chosen.
static var alien: int = -1
static var color: int = -1
## What you are called, "" = no name typed yet.
static var nick: String = ""
## Your hat (AlienHat.FILES), 0 = none.
static var hat: int = 0
## Your glasses (AlienGlasses.FILES), 0 = none.
static var glasses: int = 0
## How long a board game is.
const ROUNDS: Array[int] = [6, 10, 15, 25]
static var rounds: int = 25
## How fast the turns of the big board go.
const BOARD_SPEEDS: Array[float] = [1.0, 1.5, 2.0]
const BOARD_SPEED_NAMES: PackedStringArray = ["Normal", "Fast", "Fastest"]
static var board_speed: int = 0
## The minigames switched OFF for the party mix, by file name. So a new game is on by itself.
static var skipped: PackedStringArray = []

## The minigames that are played in two teams, by file name.
static var team_games: PackedStringArray = []

## Only in the browser and on phones: how fine the picture is. AUTO finds out by itself (WebPace) and remembers it in web_level.
enum Picture { AUTO, SHARP, FAST }
const PICTURE_NAMES: PackedStringArray = ["Automatic", "Sharpest", "Fastest"]
static var picture: Picture = Picture.AUTO
static var web_level: int = -1

## Tests switch this off, so they never touch the settings of whoever plays on this PC.
static var use_file: bool = true

static var _loaded: bool = false
static var _started: bool = false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	if _is_quiet():
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		Input.ignore_joypad_on_unfocused_application = true
	var file := ConfigFile.new()
	if file.load(FILE) == OK or file.load(FILE + ".bak") == OK:
		volume = _level_of(file, "volume", volume)
		music = _level_of(file, "music", music)
		effects = _level_of(file, "effects", effects)
		ui_sounds = _level_of(file, "ui_sounds", ui_sounds)
		ambience = _level_of(file, "ambience", ambience)
		shake = file.get_value("play", "shake", shake)
		rumble = file.get_value("play", "rumble", rumble)
		ps5_buttons = file.get_value("play", "ps5_buttons", ps5_buttons)
		fullscreen = file.get_value("play", "fullscreen", fullscreen)
		guide = file.get_value("play", "guide", guide)
		show_names = file.get_value("play", "show_names", show_names)
		connection = clampi(file.get_value("online", "connection", connection) as int, 0, 2) as NetStats.Show
		cpu_level = clampi(file.get_value("play", "cpu_level", cpu_level) as int, 0, 2)
		set_players(1, file.get_value("play", "cpus", cpus) as int)
		alien = clampi(file.get_value("play", "alien", alien) as int, -1, AlienRig.KINDS.size() - 1)
		color = clampi(file.get_value("play", "color", color) as int, -1, Session.PALETTE.size() - 1)
		hat = clampi(file.get_value("play", "hat", hat) as int, 0, AlienHat.FILES.size() - 1)
		glasses = clampi(file.get_value("play", "glasses", glasses) as int, 0, AlienGlasses.FILES.size() - 1)
		nick = Session.clean_name(str(file.get_value("play", "nick", nick)))
		rounds = file.get_value("play", "board_rounds", rounds) as int
		if not ROUNDS.has(rounds):
			rounds = 25
		board_speed = clampi(file.get_value("play", "board_speed", board_speed) as int, 0, BOARD_SPEEDS.size() - 1)
		skipped = file.get_value("play", "skipped", skipped)
		team_games = file.get_value("play", "team_games", team_games)
		picture = clampi(file.get_value("web", "picture", picture) as int, 0, 2) as Picture
		web_level = clampi(file.get_value("web", "level", web_level) as int, -1, Look.WEB_LEVELS.size() - 1)
		host_password = file.get_value("online", "host_password", host_password)
		friend_address = file.get_value("online", "friend_address", friend_address)
		open_door = file.get_value("online", "open_door", open_door)
		straight = file.get_value("online", "straight", straight)
	apply()


## `-- --quiet`, for tests that take pictures while somebody uses this PC: never fullscreen, never in front of the keyboard or controller.
static func _is_quiet() -> bool:
	return OS.get_cmdline_user_args().has("--quiet")


static func _level_of(file: ConfigFile, key: String, fallback: float) -> float:
	return clampf(float(file.get_value("play", key, fallback)), 0.0, 1.0)


## Only volumes, never an effect on a bus: the browser plays sounds as Web Audio samples, which have none.
static func apply_buses() -> void:
	for row: Array in [["Master", volume, 0.0], ["Music", music, duck_db], ["SFX", effects, 0.0], ["UI", ui_sounds, 0.0], ["Ambience", ambience, duck_db]]:
		var bus: int = AudioServer.get_bus_index(row[0] as String)
		if bus < 0:
			continue
		var level: float = row[1]
		AudioServer.set_bus_mute(bus, level <= 0.001)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(level, 0.0001)) + (row[2] as float))


static func apply() -> void:
	apply_buses()
	if DisplayServer.get_name() == "headless" or OS.has_feature("movie") or _is_quiet() or Phone.app:
		return
	# Borderless: switching to another program and back is instant.
	var is_full: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if OS.has_feature("web") and not _started:
		_started = true  # a page may only fill the screen after a click
		fullscreen = is_full
	if fullscreen != is_full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


## The window went in or out of fullscreen without us.
static func follow_window() -> void:
	fullscreen = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN


static func save() -> void:
	if not use_file:
		return
	var file := ConfigFile.new()
	if file.load(FILE) != OK:  # settings of a newer version that we do not know stay in the file
		file.clear()
	file.set_value("file", "version", 1)
	file.set_value("play", "volume", volume)
	file.set_value("play", "music", music)
	file.set_value("play", "effects", effects)
	file.set_value("play", "ui_sounds", ui_sounds)
	file.set_value("play", "ambience", ambience)
	file.set_value("play", "shake", shake)
	file.set_value("play", "rumble", rumble)
	file.set_value("play", "ps5_buttons", ps5_buttons)
	file.set_value("play", "fullscreen", fullscreen)
	file.set_value("play", "guide", guide)
	file.set_value("play", "show_names", show_names)
	file.set_value("play", "cpu_level", cpu_level)
	file.set_value("play", "cpus", cpus)
	file.set_value("play", "alien", alien)
	file.set_value("play", "color", color)
	file.set_value("play", "hat", hat)
	file.set_value("play", "glasses", glasses)
	file.set_value("play", "nick", nick)
	file.set_value("play", "board_rounds", rounds)
	file.set_value("play", "board_speed", board_speed)
	file.set_value("play", "skipped", skipped)
	file.set_value("play", "team_games", team_games)
	if OS.has_feature("web") or Phone.app:
		file.set_value("web", "picture", picture)
		file.set_value("web", "level", web_level)
	file.set_value("online", "host_password", host_password)
	file.set_value("online", "friend_address", friend_address)
	file.set_value("online", "open_door", open_door)
	file.set_value("online", "straight", straight)
	file.set_value("online", "connection", connection)
	# Next to it first, then in its place: a crash half way through never leaves half a file. The one before stays as a copy.
	if file.save(FILE + ".new") == OK:
		if FileAccess.file_exists(FILE):
			DirAccess.rename_absolute(FILE, FILE + ".bak")
		DirAccess.rename_absolute(FILE + ".new", FILE)
	apply()


static func set_players(here: int, computers: int) -> void:
	people = clampi(here, 1, PlayerInput.MAX_PLAYERS)
	cpus = clampi(computers, 1 if people == 1 else 0, PlayerInput.MAX_PLAYERS - people)


static func is_chosen(path: String) -> bool:
	return not skipped.has(path.get_file().get_basename())


static func set_chosen(path: String, on: bool) -> void:
	var name_of: String = path.get_file().get_basename()
	if on:
		while skipped.has(name_of):
			skipped.remove_at(skipped.find(name_of))
	elif not skipped.has(name_of):
		skipped.append(name_of)


## The minigames that are on. All of them when none is, so a mix always has something to play.
static func chosen_games() -> PackedStringArray:
	var paths: PackedStringArray = []
	for path: String in Lobby.GAME_PATHS:
		if is_chosen(path):
			paths.append(path)
	return paths if not paths.is_empty() else Lobby.GAME_PATHS


static func level_name(value: float) -> String:
	return LEVEL_NAMES[_level(value)]


static func next_level(value: float) -> float:
	return LEVELS[(_level(value) + 1) % LEVELS.size()]


static func _level(value: float) -> int:
	var best: int = 0
	for index: int in LEVELS.size():
		if absf(LEVELS[index] - value) < absf(LEVELS[best] - value):
			best = index
	return best
