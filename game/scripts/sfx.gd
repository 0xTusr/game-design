extends Node
## Autoload "Sfx": plays the short sounds made by tools/audio/sfx.py, and turns the music down for the important ones.
## Sfx.play("hit") from anywhere. Pitch and loudness vary a little so repeats do not sound like a machine.
## How it all fits together: docs/knowledge/sound.md.

const VOICES: int = 16
## The same sound twice within this many milliseconds is one louder mess, so skip it.
const REPEAT_GAP: int = 45
## How far a sound strays from its own pitch and loudness. A tuned one would be out of tune.
const PITCH_SPREAD: float = 0.04
const TUNED_SPREAD: float = 0.005
const DB_SPREAD: float = 1.2
## How fast the music gets out of the way.
const DUCK_ATTACK: float = 0.04

## Every sound: [bus, priority (higher stays), how many at once].
const TABLE: Dictionary[String, Array] = {
	"select": ["UI", 2, 2],
	"tick": ["SFX", 1, 3], "clack": ["SFX", 1, 3], "land": ["SFX", 1, 3], "bump": ["SFX", 1, 3], "jump": ["SFX", 1, 3],
	"whoosh": ["SFX", 2, 3], "dive": ["SFX", 2, 3], "throw": ["SFX", 2, 3], "pick": ["SFX", 2, 3], "pop": ["SFX", 2, 4],
	"dice": ["SFX", 2, 3], "splash": ["SFX", 2, 3], "portal": ["SFX", 2, 2], "coin": ["SFX", 2, 3], "block": ["SFX", 2, 3],
	"smash": ["SFX", 2, 3],
	"hit": ["SFX", 3, 4], "stun": ["SFX", 3, 2], "score": ["SFX", 3, 3], "steal": ["SFX", 3, 3], "cheer": ["SFX", 3, 1],
	"count": ["SFX", 4, 2], "go": ["SFX", 4, 1], "win": ["SFX", 4, 2], "trophy": ["SFX", 4, 1], "turn": ["SFX", 4, 1],
	"warn": ["SFX", 4, 2],
}
const NAMES: PackedStringArray = [
	"whoosh", "dive", "hit", "bump", "land", "jump", "pick", "throw", "clack", "score",
	"steal", "pop", "smash", "tick", "count", "go", "win", "select",
	"block", "stun", "splash", "coin", "trophy", "turn", "dice", "cheer", "portal", "warn",
]
## Sounds with more than one take (name_1.wav, name_2.wav ...), never the same one twice in a row.
const VARIANTS: Dictionary[String, int] = {"hit": 3, "bump": 3, "land": 2}
const TUNED: PackedStringArray = ["count", "go", "win", "score", "trophy", "turn", "coin"]
## Sounds nobody may miss: [how far the music goes down in dB, how long it stays down].
const CRITICAL: Dictionary[String, Array] = {
	"count": [-5.0, 1.1], "go": [-6.0, 0.6], "win": [-8.0, 1.3], "trophy": [-9.0, 1.5], "turn": [-7.0, 0.8], "warn": [-7.0, 0.8],
}
## What you hear when you move a slider of this bus.
const SAMPLES: Dictionary[String, String] = {"Master": "coin", "Music": "turn", "SFX": "pop", "UI": "select", "Ambience": "tick"}

var _sounds: Dictionary[String, Array] = {}
var _voices: Array[AudioStreamPlayer] = []
## Per voice: what it plays, until when (ms), and which came first.
var _playing: PackedStringArray = []
var _until: PackedInt64Array = []
var _order: PackedInt64Array = []
var _count: int = 0
var _last: Dictionary[String, int] = {}
var _take: Dictionary[String, int] = {}
var _cues: Dictionary[String, int] = {}
var _duck_depth: float = 0.0
var _duck_left: float = 0.0
var _duck_release: float = 0.6


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Options.load_once()
	Options.apply_buses()
	for sound: String in NAMES:
		var takes: Array = []
		if VARIANTS.has(sound):
			for index: int in VARIANTS[sound]:
				takes.append(load("res://assets/sfx/%s_%d.wav" % [sound, index + 1]))
		else:
			takes.append(load("res://assets/sfx/%s.wav" % sound))
		_sounds[sound] = takes
	for index: int in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_playing.resize(VOICES)
	_until.resize(VOICES)
	_order.resize(VOICES)


func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var now: int = Time.get_ticks_msec()
	if Options.volume <= 0.0 or now - (_last.get(sound, -1000) as int) < REPEAT_GAP:
		return
	_last[sound] = now
	var info: Array = TABLE[sound]
	if CRITICAL.has(sound):
		duck(CRITICAL[sound][0] as float, CRITICAL[sound][1] as float)
	var tuned: bool = TUNED.has(sound)
	_start(sound, info[0] as String, volume_db + (0.0 if tuned else randf_range(-DB_SPREAD, DB_SPREAD)),
			pitch * (1.0 + (TUNED_SPREAD if tuned else PITCH_SPREAD) * randf_range(-1.0, 1.0)), now)


## A short test sound on one bus, for the sliders.
func sample(bus: String) -> void:
	var sound: String = SAMPLES[bus]
	_start(sound, bus, -4.0, 1.0, Time.get_ticks_msec())


## Plays `sound` once when `wanted` becomes true for this `key`, however often it is asked. For "it is your turn".
func cue(sound: String, key: int, wanted: bool) -> void:
	if not wanted:
		_cues.erase(sound)
	elif _cues.get(sound, -1) != key:
		_cues[sound] = key
		play(sound, -4.0)


## The music and the room go down by `db` and come back over `release` seconds. Asking again only makes it last longer.
func duck(db: float, hold: float, release: float = 0.6) -> void:
	_duck_depth = minf(_duck_depth, -absf(db))
	_duck_left = maxf(_duck_left, hold)
	_duck_release = release


func _process(delta: float) -> void:
	if _duck_depth == 0.0:
		return
	_duck_left = maxf(_duck_left - delta, 0.0)
	var goal: float = _duck_depth if _duck_left > 0.0 else 0.0
	var seconds: float = DUCK_ATTACK if goal < Options.duck_db else _duck_release
	Options.duck_db = move_toward(Options.duck_db, goal, absf(_duck_depth) * delta / seconds)
	if _duck_left <= 0.0 and Options.duck_db == 0.0:
		_duck_depth = 0.0
	Options.apply_buses()


func _start(sound: String, bus: String, volume_db: float, pitch: float, now: int) -> void:
	var info: Array = TABLE[sound]
	var index: int = _voice_for(sound, info[1] as int, info[2] as int, now)
	if index < 0:
		return
	var takes: Array = _sounds[sound]
	var voice: AudioStreamPlayer = _voices[index]
	voice.stream = takes[_next_take(sound, takes.size())]
	voice.bus = bus
	voice.volume_db = volume_db
	voice.pitch_scale = maxf(pitch, 0.05)
	voice.play()
	_count += 1
	_playing[index] = sound
	_order[index] = _count
	_until[index] = now + int(voice.stream.get_length() * 1000.0 / voice.pitch_scale)


## A voice for this sound: its own oldest when it has enough of them, else a free one, else the least important oldest one
## gives way. -1 when everything that plays matters more.
func _voice_for(sound: String, priority: int, at_once: int, now: int) -> int:
	var free: int = -1
	var mine: int = 0
	var my_oldest: int = -1
	var weakest: int = -1
	var weakest_priority: int = priority + 1
	for index: int in VOICES:
		if _until[index] <= now:
			if free < 0:
				free = index
			continue
		if _playing[index] == sound:
			mine += 1
			if my_oldest < 0 or _order[index] < _order[my_oldest]:
				my_oldest = index
		var other: int = TABLE[_playing[index]][1]
		if other < weakest_priority or other == weakest_priority and weakest >= 0 and _order[index] < _order[weakest]:
			weakest = index
			weakest_priority = other
	if mine >= at_once:
		return my_oldest
	return free if free >= 0 else weakest


func _next_take(sound: String, many: int) -> int:
	if many < 2:
		return 0
	var last: int = _take.get(sound, -1)
	var next: int = randi() % many if last < 0 else (last + 1 + randi() % (many - 1)) % many
	_take[sound] = next
	return next
