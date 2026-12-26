class_name WebReport
extends Node
## For the automatic browser test (web/browser_test.mjs): tells the page what is going on, as `window.party`.
## Only with `--report`, and the page only passes options on when it runs on this PC (web/shell.html).
## Outside the browser `--report=FILE` writes the same into FILE and takes taps and letters from FILE.do (web/app_test.mjs).

const EVERY: float = 0.1

var _clock: float = 0.0
var _frames: int = 0
var _spent: float = 0.0
var _shown_in: Node
var _next_show: float = 0.0
static var _file: String = ""


static func wanted() -> bool:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):
			_file = arg.substr(9)
			Options.use_file = false  # nobody's own settings or badges
	return OS.has_feature("web") and OS.get_cmdline_user_args().has("--report") or not _file.is_empty()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless":  # it has no window: pretend it is a wide phone
		get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_tree().root.set_deferred("size", Vector2i(1560, 720))
	if OS.get_cmdline_user_args().has("--fast"):  # a whole evening in a quarter of the time
		Engine.time_scale = 4.0


func _process(delta: float) -> void:
	_frames += 1
	_spent += delta
	_clock += delta
	if _clock < EVERY:
		return
	_clock = 0.0
	var game := get_tree().current_scene as Minigame
	if game != null and game.phase == Minigame.Phase.INTRO and OS.get_cmdline_user_args().has("--hurry"):
		game.skip_intro()
	if (OS.get_cmdline_user_args().has("--everything")
			and (game == null or game.phase == Minigame.Phase.PLAYING) and _spent > _next_show):
		_next_show = _spent + 1.0
		_show_everything(get_tree().current_scene)
	if _file.is_empty():
		JavaScriptBridge.eval("window.party = %s" % JSON.stringify(_state()), true)
		return
	_do_as_told()
	var out := FileAccess.open(_file + ".new", FileAccess.WRITE)
	if out != null:
		out.store_string(JSON.stringify(_state()))
		out.close()
		DirAccess.rename_absolute(_file + ".new", _file)


func _do_as_told() -> void:
	if not FileAccess.file_exists(_file + ".do"):
		return
	var order: Variant = JSON.parse_string(FileAccess.get_file_as_string(_file + ".do"))
	if not order is Dictionary:
		return
	DirAccess.remove_absolute(_file + ".do")
	var told: Dictionary = order
	var at := Vector2(told.get("x", 0.0) as float, told.get("y", 0.0) as float)
	match told.get("kind", ""):
		"down", "up":
			var touch := InputEventScreenTouch.new()
			touch.pressed = told["kind"] == "down"
			touch.position = get_tree().root.get_final_transform() * at
			Input.parse_input_event(touch)
		"move":
			var drag := InputEventScreenDrag.new()
			drag.position = get_tree().root.get_final_transform() * at
			Input.parse_input_event(drag)
		"back":
			Touch.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		"letters":
			for letter: String in str(told.get("text", "")):
				var key := InputEventKey.new()
				key.device = InputEvent.DEVICE_ID_EMULATION
				key.unicode = letter.unicode_at(0)
				key.pressed = true
				Input.parse_input_event(key)


## What you only see when somebody falls or blocks, so that web/shaders.mjs has it on its list for every game.
func _show_everything(scene: Node) -> void:
	var lobby := scene as Lobby
	if lobby != null:
		lobby.show_rooms_in_turn()
	if scene == null or Net.world == null or not is_instance_valid(Net.world) or Net.world.aliens.is_empty():
		return
	var alien: Alien = Net.world.aliens.values()[0]
	if not is_instance_valid(alien) or not alien.is_inside_tree():
		return
	var at: Vector3 = alien.global_position + Vector3(0.0, 1.5, 0.0)
	Fx.burst(scene, at, Color.WHITE)
	Fx.dust(scene, at)
	Fx.ring(scene, at, Color.WHITE)
	Fx.popup(scene, at, "+1", Color.WHITE)
	if _shown_in == scene:
		return
	_shown_in = scene
	for shader: String in ["ghost_skin", "block_bubble"]:
		for seat: int in Net.world.aliens:
			var skin := ShaderMaterial.new()
			skin.shader = load("res://shaders/%s.gdshader" % shader)
			var ball := MeshInstance3D.new()
			ball.mesh = SphereMesh.new()
			ball.material_override = skin
			ball.position = Vector3(0.0, 1.5, 0.0)
			(Net.world.aliens[seat] as Alien).add_child(ball)


func _state() -> Dictionary:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return {"scene": ""}
	var phase: Variant = scene.get("phase")
	var texts: Array = []
	_collect(scene, texts)
	return {
		"scene": scene.scene_file_path.get_file().get_basename(),
		"phase": -1 if phase == null else phase as int,
		"paused": get_tree().paused,
		"code": Net.room.code if Net.room != null else "",
		"players": Net.players.size(),
		"seat": Net.local_seat(),
		"aliens": _aliens(),
		"texts": texts,
		"window": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
		"straight": Net.room.lines.keys().filter(func(id: int) -> bool: return Net.room.line_works(id)).size() if Net.room != null else 0,
		"trip": Net.stats.trip_ms(),
		"thumbs": Touch.spots(),
		"built": scene.get("built") != false,
		"frames": _frames,
		"seconds": _spent,
		"version": ProjectSettings.get_setting("application/config/version"),
	}


func _aliens() -> Dictionary:
	var spots: Dictionary = {}
	if Net.world != null and is_instance_valid(Net.world):
		for seat: int in Net.world.aliens:
			var alien: Alien = Net.world.aliens[seat]
			if is_instance_valid(alien) and alien.is_inside_tree():
				spots[str(seat)] = [snappedf(alien.global_position.x, 0.01), snappedf(alien.global_position.z, 0.01), alien.hat]
	return spots


## Every visible button and label with its middle, so the test clicks where a person would.
func _collect(node: Node, into: Array) -> void:
	var control := node as Control
	if control != null and control.is_visible_in_tree() and (control is Button or control is Label):
		var middle: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
		var says: String = control.get("text")
		if says.is_empty() and control is Button:  # the big ones have their words inside
			var words: Array = control.find_children("*", "Label", true, false).map(func(one: Node) -> String: return (one as Label).text)
			says = ": ".join(words.slice(0, 2).filter(func(word: String) -> bool: return not word.is_empty()))  # "Sound: Full"
		into.append([says, roundi(middle.x), roundi(middle.y), control is Button])
	var tabs := node as TabBar
	if tabs != null and tabs.is_visible_in_tree():
		for index: int in tabs.tab_count:
			var spot: Vector2 = tabs.get_global_transform_with_canvas() * tabs.get_tab_rect(index).get_center()
			into.append([tabs.get_tab_title(index), roundi(spot.x), roundi(spot.y), true])
	for child: Node in node.get_children(node is TabContainer):  # its row of tabs is hidden inside
		_collect(child, into)
