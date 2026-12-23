extends Node
## Autoload "Sfx": plays the short sounds made by tools/audio/sfx.py.
## Sfx.play("hit") from anywhere. Pitch varies a little so repeats do not sound like a machine.

const VOICES: int = 16
const NAMES: PackedStringArray = [
	"whoosh", "dive", "hit", "bump", "land", "jump", "pick", "throw", "clack", "score",
	"steal", "pop", "smash", "tick", "count", "go", "win", "select",
]
## The same sound twice within this many milliseconds is one louder mess, so skip it.
const REPEAT_GAP: int = 45

var _sounds: Dictionary[String, AudioStream] = {}
var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last: Dictionary[String, int] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Options.load_once()
	for sound: String in NAMES:
		_sounds[sound] = load("res://assets/sfx/%s.wav" % sound)
	for index: int in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)


func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var now: int = Time.get_ticks_msec()
	if Options.volume <= 0.0 or now - (_last.get(sound, -1000) as int) < REPEAT_GAP:
		return
	_last[sound] = now
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _sounds[sound]
	voice.volume_db = volume_db
	voice.pitch_scale = pitch * randf_range(0.94, 1.06)
	voice.play()
