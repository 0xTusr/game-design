class_name GameFilm
extends TextureRect
## The picture of a minigame, and as soon as it can a short film of it, in a loop without sound.
## In the Windows game the films come along; in the browser each is a file of its own, so the game starts without them.

const FILMS: String = "res://assets/clips/%s.ogv"

var _path: String = ""
var _film: VideoStreamPlayer
var _wait: float = -1.0


## `after`: seconds the picture stands still first (whoever only passes by needs no film).
static func make(big: Vector2) -> GameFilm:
	var made := GameFilm.new()
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	made.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	made.custom_minimum_size = big
	made.clip_contents = true
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made


func show_game(scene_path: String, after: float = 0.0) -> void:
	if scene_path == _path:
		return
	_path = scene_path
	texture = GamePicker.picture_of(scene_path)
	if _film != null:
		_film.queue_free()
		_film = null
	_wait = after


func _process(delta: float) -> void:
	if _wait < 0.0 or DisplayServer.get_name() == "headless":
		return
	_wait -= delta
	if _wait < 0.0:
		_start(_path)


func _start(path: String) -> void:
	var word: String = path.get_file().get_basename()
	var file: String = FILMS % word
	if ResourceLoader.exists(file):
		_play(load(file) as VideoStream)
		return
	if not OS.has_feature("web"):
		return
	file = "/tmp/%s.ogv" % word  # in memory only, gone with the tab
	if not FileAccess.file_exists(file) and not await _fetch(word, file):
		return
	if path == _path:  # nobody went on to another game meanwhile
		var stream := VideoStreamTheora.new()
		stream.file = file
		_play(stream)


func _play(stream: VideoStream) -> void:
	_film = VideoStreamPlayer.new()
	_film.stream = stream
	_film.expand = true
	_film.loop = true
	_film.autoplay = true
	_film.volume_db = -80.0
	_film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_film)


## The page usually has this film already (game/web/boot.js). Until it is here the picture stands in for it, and stays when it never comes.
func _fetch(word: String, file: String) -> bool:
	var address: String = str(JavaScriptBridge.eval("window.partyFilm ? partyFilm('%s') : ''" % word, true))
	if address.is_empty():
		return false
	var request := HTTPRequest.new()
	add_child(request)
	if request.request(address) != OK:
		return false
	var answer: Array = await request.request_completed
	request.queue_free()
	if (answer[0] as int) != HTTPRequest.RESULT_SUCCESS or (answer[1] as int) != 200:
		return false
	var out := FileAccess.open(file, FileAccess.WRITE)
	if out == null:
		return false
	out.store_buffer(answer[3] as PackedByteArray)
	out.close()
	return true
