class_name AlienGlasses
extends RefCounted
## What an alien wears in front of its eyes. For show only. The rig (AlienRig) puts them on.
## Each lens hangs on its own eye and the bridge is stretched between the two, so one model fits every face, also eyes on
## wobbly stalks. Models: tools/studio/glasses.py. How they sit: AlienFit, one file per alien.

## 0 is none. The order is what the network and the settings remember: new ones go at the end.
const FILES: PackedStringArray = ["", "round", "shades", "stars", "hearts", "cinema", "goggles", "cat", "monocle", "sticks"]
const TITLES: PackedStringArray = ["No glasses", "Round glasses", "Sunglasses", "Star glasses", "Heart glasses", "3D glasses", "Swim goggles", "Cat glasses", "Monocle", "Stick shades"]
## How far the frame reaches towards the nose, and how high the bridge sits (sizes of an eye).
const INNER: Dictionary[String, Vector2] = {
	"round": Vector2(1.10, 0.15), "shades": Vector2(1.12, 0.45), "stars": Vector2(1.10, 0.42), "hearts": Vector2(1.10, 0.45), "cinema": Vector2(1.26, 0.0),
	"goggles": Vector2(1.28, 0.05), "cat": Vector2(1.10, 0.20), "sticks": Vector2(1.18, 0.35),
}
const FOLDER: String = "res://assets/glasses/"
const GLASS: Shader = preload("res://shaders/lens_glass.gdshader")
## The glass: its colour at the top and at the bottom (the last two letters: how much it hides). No line = no glass.
const TINTS: Dictionary[String, PackedStringArray] = {
	"round": ["d6f0ff0e", "d6f0ff06"], "shades": ["1c1730ee", "54407ac8"], "stars": ["ff5f86b0", "ffb0626e"], "hearts": ["ff4f78a8", "ff9db868"], "cinema": ["f0382cd0", "f0382cd0"],
	"goggles": ["37c7f054", "8fe8ff1c"], "cat": ["e0c4ff1c", "ffd6ec0a"], "monocle": ["d6f0ff0e", "d6f0ff06"],
}
const OTHER_SIDE: Dictionary[String, PackedStringArray] = {"cinema": ["2a72f0d0", "2a72f0d0"]}  # where the alien's right eye looks through something else
const HIDDEN: float = 0.06  # how far each end of the bridge sticks into the frame (sizes of an eye)

static var _panes: Dictionary[String, ShaderMaterial] = {}

var _parts: Array[Node3D] = []
var _skeleton: Skeleton3D
var _bones: Array[int] = []
var _on_bone: Array[Transform3D] = []  # each lens, seen from the bone its eye hangs on
var _bridge: MeshInstance3D
var _reach: float = 1.0
var _high: float = 0.0
var _thick: float = 1.0


static func make(index: int, skeleton: Skeleton3D, fit: AlienFit) -> AlienGlasses:
	var made := AlienGlasses.new()
	var file: String = FILES[index]
	made._skeleton = skeleton
	for side: int in 2:
		var eye := skeleton.find_child("eye_L" if side == 0 else "eye_R", true, false) as Node3D
		var out: float = 1.0 if side == 0 else -1.0
		var size: Vector3 = eye.scale * fit.glasses_scale
		var turned: Vector3 = fit.glasses_rotation * Vector3(1.0, out, -out) * (PI / 180.0)
		var place := Transform3D(Basis(eye.quaternion) * Basis.from_euler(turned) * Basis.from_scale(size),
				eye.position + fit.glasses_position * Vector3(out, 1.0, 1.0))
		made._bones.append(skeleton.find_bone((eye.get_parent() as BoneAttachment3D).bone_name))
		made._on_bone.append(place)
		made._thick = (size.x + size.y) * 0.5
		if side == 1 and file == "monocle":
			break
		var lens: MeshInstance3D = _lens(file, side)
		lens.transform = place * (Transform3D.IDENTITY if side == 0 else Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), Vector3.ZERO))
		eye.get_parent().add_child(lens)
		made._parts.append(lens)
	if INNER.has(file):
		made._reach = INNER[file].x - HIDDEN
		made._high = INNER[file].y
		made._bridge = _part(file + "_bridge")
		made._parts.append(made._bridge)
		if made._bones[0] == made._bones[1]:  # both eyes in one head: it never moves
			var head := skeleton.find_child("eye_L", true, false).get_parent() as Node3D
			made._bridge.transform = made._between(made._on_bone[0], made._on_bone[1], fit.bridge_height)
			head.add_child(made._bridge)
			made._bridge = null
		else:
			skeleton.add_child(made._bridge)
			made.tick()
	return made


static func next(index: int, way: int = 1) -> int:
	return posmod(index + way, FILES.size())


## Every other computer player wears some.
static func for_cpu(seat: int) -> int:
	return 0 if seat % 2 == 0 else 1 + (seat * 2 + 1) % (FILES.size() - 1)


## Just to look at, on a shelf in the wardrobe.
static func on_shelf(index: int, parent: Node3D, at: Vector3, size: float = 0.3) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation_degrees.y = 16.0 * sin(float(index) * 2.0)
	holder.scale = Vector3.ONE * size
	parent.add_child(holder)
	var file: String = FILES[index]
	var one: bool = file == "monocle"
	for side: int in 1 if one else 2:
		var out: float = 0.0 if one else 1.0 if side == 0 else -1.0
		var lens: MeshInstance3D = _lens(file, side)
		lens.position.x = out * 1.4
		if side == 1:
			lens.scale.x = -1.0
		holder.add_child(lens)
	if INNER.has(file):
		var middle: MeshInstance3D = _part(file + "_bridge")
		middle.position.y = INNER[file].y
		middle.scale.x = maxf(2.0 * (1.4 - INNER[file].x + HIDDEN), 0.1)
		holder.add_child(middle)


## A frame with its glass.
static func _lens(file: String, side: int) -> MeshInstance3D:
	var frame: MeshInstance3D = _part(file)
	if TINTS.has(file):
		var tints: PackedStringArray = OTHER_SIDE.get(file, TINTS[file]) if side == 1 else TINTS[file]
		if not _panes.has(tints[0] + tints[1]):
			var made := ShaderMaterial.new()
			made.shader = GLASS
			made.set_shader_parameter("tint", Color(tints[0]))
			made.set_shader_parameter("low_tint", Color(tints[1]))
			made.set_shader_parameter("mirror", lerpf(0.16, 0.55, Color(tints[0]).a))  # clear glass mirrors little: the eyes stay black and bright
			_panes[tints[0] + tints[1]] = made
		var pane := MeshInstance3D.new()
		pane.mesh = Studio.mesh_of("glasses_%s_lens" % file, FOLDER)
		pane.material_override = _panes[tints[0] + tints[1]]
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		frame.add_child(pane)
	return frame


static func _part(file: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = Studio.mesh_of("glasses_" + file, FOLDER)
	node.material_override = Studio.paint_of("glasses", {}, FOLDER)  # one set of pictures for all of them
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func take_off() -> void:
	for part: Node3D in _parts:
		if is_instance_valid(part):
			part.queue_free()
	_parts.clear()
	_bridge = null


## Only eyes on stalks need this: the bridge follows both.
func tick() -> void:
	if _bridge != null:
		_bridge.transform = _between(_skeleton.get_bone_global_pose(_bones[0]) * _on_bone[0], _skeleton.get_bone_global_pose(_bones[1]) * _on_bone[1], 0.0)


## From the inner edge of one frame to the inner edge of the other.
func _between(left: Transform3D, right: Transform3D, higher: float) -> Transform3D:
	var from: Vector3 = right * Vector3(_reach, _high, 0.0) + Vector3(0.0, higher, 0.0)
	var to: Vector3 = left * Vector3(-_reach, _high, 0.0) + Vector3(0.0, higher, 0.0)
	var along: Vector3 = to - from
	if along.x < _thick * 0.12:  # the frames touch: a short piece over the nose
		along = Vector3(_thick * 0.12, 0.0, 0.0)
	var x: Vector3 = along.normalized()
	var z: Vector3 = x.cross((left.basis.y + right.basis.y).normalized()).normalized()
	return Transform3D(Basis(along, z.cross(x) * _thick, z * _thick), (from + to) * 0.5)
