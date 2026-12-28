extends Node
## Autoload "Tunes": the music and the sound of the room, made by tools/audio/music.py. It looks twice a second which scene
## is up and fades to what belongs there. Silent without a window, with --bench or --quiet, and while a film is recorded.

const FADE: float = 0.8
const LOOK_EVERY: float = 0.5
const TRACKS: Dictionary[String, String] = {
	"home": "res://assets/music/home.ogg", "play": "res://assets/music/play.ogg", "board": "res://assets/music/board.ogg",
}
const ROOM: String = "res://assets/music/ambience.ogg"
## The room is heard in these, not under a minigame.
const ROOMY: PackedStringArray = ["home", "board"]

## Tests set this, to hear (with no speakers) what would play.
var always: bool = false
var track: String = ""

var _players: Array[AudioStreamPlayer] = []
var _room: AudioStreamPlayer
var _front: int = 0
var _wait: float = 0.0
var _room_level: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for index: int in 2:
		var player := AudioStreamPlayer.new()
		player.bus = "Music"
		player.volume_linear = 0.0
		add_child(player)
		_players.append(player)
	_room = AudioStreamPlayer.new()
	_room.bus = "Ambience"
	_room.volume_linear = 0.0
	add_child(_room)


## Which track belongs to a scene. "" = leave it as it is.
static func track_for(path: String) -> String:
	if path.begins_with("res://scenes/minigames/"):
		return "play"
	if path.begins_with("res://scenes/board/"):
		return "board"
	if path.begins_with("res://scenes/lobby/") or path == "res://scenes/menu.tscn":
		return "home"
	return ""


static func is_silent() -> bool:
	return DisplayServer.get_name() == "headless" or OS.has_feature("movie") or OS.get_cmdline_user_args().has("--bench") or OS.get_cmdline_user_args().has("--quiet")


func _process(delta: float) -> void:
	if is_silent() and not always:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK_EVERY
		_look()
	# Fade: the new one in, the old one out, together as loud as one.
	for index: int in 2:
		var player: AudioStreamPlayer = _players[index]
		if not player.playing:
			continue
		var share: float = player.get_meta("share", 0.0)
		share = move_toward(share, 1.0 if index == _front else 0.0, delta / FADE)
		player.set_meta("share", share)
		player.volume_linear = sin(share * PI * 0.5)
		if share <= 0.0 and index != _front:
			player.stop()
	if _room.playing:
		_room_level = move_toward(_room_level, 1.0 if ROOMY.has(track) else 0.0, delta / FADE)
		_room.volume_linear = _room_level
		if _room_level <= 0.0:
			_room.stop()


func _look() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return  # on the way to the next one
	var game := scene as Minigame
	if game != null and game.phase == Minigame.Phase.FINISHED:
		Sfx.duck(-5.0, LOOK_EVERY + 0.1)  # the results: the music steps back
	change_to(track_for(scene.scene_file_path))


func change_to(next: String) -> void:
	if next.is_empty():
		return
	if next != track:
		track = next
		_front = 1 - _front
		var player: AudioStreamPlayer = _players[_front]
		player.stream = load(TRACKS[next])
		player.set_meta("share", 0.0)
		player.volume_linear = 0.0
		player.play()
	if ROOMY.has(track) and not _room.playing:
		_room.stream = load(ROOM)
		_room.play()
