class_name AlienHat
extends Node3D
## What an alien wears on its head: things it found in the bedroom. For show only, every hat plays the same.
## The rig (AlienRig) puts it on and calls `tick`. Models: tools/characters/hats.py.

## Hat 0 is no hat. The order is what the network and the settings remember: new ones go at the end.
const FILES: PackedStringArray = ["", "party", "crown", "cap", "flower", "sock", "cone", "cupcake", "duck", "plunger", "egg", "cup", "bow"]
const TITLES: PackedStringArray = ["No hat", "Party hat", "Paper crown", "Propeller cap", "Flower pot", "Old sock", "Traffic cone", "Cupcake", "Rubber duck", "Plunger", "Egg shell", "Tea cup", "Gift bow"]
## Per alien (AlienRig.KINDS): how far from the "hat" mark of the model, how it leans (degrees), how big.
const SEATS: Array[Array] = [
	[Vector3(0.0, 0.0, -0.10), Vector3(-7.0, 0.0, 0.0), 0.76],  # Gloop: between the eyes on stalks, which make room (EYES_APART)
	[Vector3(0.0, 0.03, -0.02), Vector3(-4.0, 0.0, -7.0), 0.92],  # Sprout: the curl is tucked away under it
	[Vector3(0.0, -0.02, -0.03), Vector3(-4.0, 0.0, 6.0), 0.82],  # Chomp: between the horns
	[Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.0, -9.0), 0.86],  # Bubble: on the glass
	[Vector3(0.0, 0.0, 0.0), Vector3(-6.0, 0.0, -6.0), 0.86],  # Archer: instead of the crown and the feather
	[Vector3(0.0, -0.04, 0.0), Vector3(-4.0, 0.0, 6.0), 0.86],  # Knight: on the helmet, instead of the plume
	[Vector3(0.0, 0.0, 0.0), Vector3(-6.0, 0.0, 5.0), 0.86],  # Mage: on the brim, instead of the point
	[Vector3(0.0, -0.04, 0.0), Vector3(-6.0, 0.0, -6.0), 0.86],  # Thief: on the hood
]
const SHADER: Shader = preload("res://shaders/toy_prop.gdshader")
const GRAVITY: float = 15.0
const PROPELLER_AT := Vector3(0.0, 0.335, 0.0)

static var _paint: ShaderMaterial

var _toy: Node3D
var _propeller: Node3D
var _home: Vector3 = Vector3.ZERO
var _up: float = 0.0  # metres above the head
var _speed: float = 0.0
var _turned: float = 0.0
var _flat := Spring.new(1.0)
var _tilt_x := Spring.new()
var _tilt_z := Spring.new()


## A new hat for this kind of alien. Give it to the model's "hat" mark.
static func make(index: int, kind: int) -> AlienHat:
	var hat := AlienHat.new()
	var seat: Array = SEATS[kind]
	hat._home = seat[0]
	hat.position = hat._home
	hat.rotation_degrees = seat[1]
	hat.scale = Vector3.ONE * (seat[2] as float)
	hat._toy = Node3D.new()
	hat.add_child(hat._toy)
	hat._toy.add_child(_part(FILES[index]))
	if FILES[index] == "cap":
		hat._propeller = _part("cap_top")
		hat._propeller.position = PROPELLER_AT
		hat._toy.add_child(hat._propeller)
	return hat


static func next(index: int, way: int = 1) -> int:
	return posmod(index + way, FILES.size())


## Every computer player wears something, and no two of them the same.
static func for_cpu(seat: int) -> int:
	return 1 + (seat * 5 + 2) % (FILES.size() - 1)


## Just to look at, on a shelf in the wardrobe.
static func on_shelf(index: int, parent: Node3D, at: Vector3) -> void:
	var toy: MeshInstance3D = _part(FILES[index])
	toy.position = at
	toy.rotation_degrees.y = 24.0 * sin(float(index) * 2.0)
	toy.scale = Vector3.ONE * 1.5
	parent.add_child(toy)


static func _part(file: String) -> MeshInstance3D:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = SHADER
	var scene := (load("res://assets/hats/hat_%s.glb" % file) as PackedScene).instantiate()
	var found: MeshInstance3D = scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var node := MeshInstance3D.new()
	node.mesh = found.mesh
	node.material_override = _paint
	scene.free()
	return node


## Up it goes, turning over, and back onto the head.
func pop(speed: float) -> void:
	_speed = maxf(_speed, speed)


## `push` is the change of speed the head feels, `falling` how fast it goes down, `run` 0 to 1.
func tick(delta: float, push: Vector3, falling: float, run: float, loaded: bool) -> void:
	if _up > 0.0 or _speed > 0.0:
		_speed -= GRAVITY * delta
		_up += _speed * delta
		if _up <= 0.0:
			_up = 0.0
			_speed = 0.0
			_flat.v -= 7.0  # squashed for a moment when it lands
	var float_up: float = clampf(falling * 0.022, 0.0, 0.16)  # the air lifts it on the way down
	var above: float = maxf(_up, float_up)
	var mark := get_parent() as Node3D
	position = _home + mark.global_basis.inverse() * Vector3(0.0, above, 0.0)
	_turned = _turned + delta * 13.0 if _up > 0.0 else 0.0
	_tilt_x.wobble(clampf(-push.z * 0.010, -0.3, 0.3), 3.4, 0.28, delta)
	_tilt_z.wobble(clampf(push.x * 0.010, -0.3, 0.3), 3.4, 0.28, delta)
	_toy.rotation = Vector3(_tilt_x.x - _turned, 0.0, _tilt_z.x)
	var tall: float = clampf(_flat.wobble(0.42 if loaded else 1.0, 4.5, 0.3, delta), 0.3, 1.4)  # something lies on it
	_toy.scale = Vector3(1.0 / sqrt(tall), tall, 1.0 / sqrt(tall))
	if _propeller != null:
		_propeller.rotation.y += delta * (3.0 + 22.0 * run + 60.0 * float_up + (26.0 if _up > 0.0 else 0.0))
