class_name WebReport
extends Node
## For the automatic browser test (web/browser_test.mjs): tells the page what is going on, as `window.party`.
## Only with `--report`, and the page only passes options on when it runs on this PC (web/shell.html).

const EVERY: float = 0.1

var _clock: float = 0.0
var _frames: int = 0
var _spent: float = 0.0


static func wanted() -> bool:
	return OS.has_feature("web") and OS.get_cmdline_user_args().has("--report")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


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
	JavaScriptBridge.eval("window.party = %s" % JSON.stringify(_state()), true)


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
				spots[str(seat)] = [snappedf(alien.global_position.x, 0.01), snappedf(alien.global_position.z, 0.01)]
	return spots


## Every visible button and label with its middle, so the test clicks where a person would.
func _collect(node: Node, into: Array) -> void:
	var control := node as Control
	if control != null and control.is_visible_in_tree() and (control is Button or control is Label):
		var middle: Vector2 = control.get_global_transform_with_canvas() * (control.size * 0.5)
		into.append([control.get("text"), roundi(middle.x), roundi(middle.y), control is Button])
	for child: Node in node.get_children():
		_collect(child, into)
