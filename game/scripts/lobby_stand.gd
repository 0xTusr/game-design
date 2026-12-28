class_name LobbyStand
extends Node3D
## One choice in a room of the lobby: a toy or a picture on a pedestal, an upright sign above it with a symbol and a word, and a
## painted ring in front to stand in. Walk into the ring and press the jump button, or click or tap the whole thing.
## The ones that start something for everybody start when everybody stands in the ring. What happens is up to the Lobby.
## Why it looks like this: docs/design/14-choosing.md.

const SCREEN: Shader = preload("res://shaders/screen.gdshader")
const RING: Shader = preload("res://shaders/stand_ring.gdshader")
## The sign leans back a little, towards the camera that looks down.
const LEAN: float = -16.0

## The ring; its middle is where this node is.
var radius: float = 2.0

var _size: float = 1.0
var _color: Color
var _top: Node3D  # the sign, grows when somebody is here
var _toy: Node3D  # turns
var _title: Label3D
var _line: Label3D
var _ring: ShaderMaterial
var _rim: StandardMaterial3D
var _awake: float = 0.0
var _fill: float = 0.0
var _hop: float = 0.0
var _count: int = 0
var _spin: bool = true


## `kind`: which toy stands on it (_put_toy), `sign`: the symbol, `size`: 1 = the one the room is about.
static func make(at: Vector3, wide: float, color: Color, sign: String, title: String, kind: String, size: float, back: float) -> LobbyStand:
	var made := LobbyStand.new()
	made.position = at
	made.radius = wide
	made._size = size
	made._color = color
	made._build(sign, title, kind, back)
	return made


## The small line under the name.
func say(text: String) -> void:
	if _line.text != text:
		_line.text = text


## Out of the picture, while somebody dresses in front of it.
func hush(on: bool) -> void:
	visible = not on


func has_on_it(alien: Alien) -> bool:
	var off: Vector3 = alien.global_position - global_position
	return Vector2(off.x, off.z).length() < radius and off.y < 2.5


## The middle of what you see, for the mouse, a finger and the little prompt.
func middle() -> Vector3:
	return _top.global_position + Vector3(0.0, -0.75 * _size, 0.0)


func reach() -> float:
	return 1.75 * _size


## It was chosen: a jump of joy and some sparks.
func cheer() -> void:
	_hop = 1.0
	Fx.burst(self, _toy.position + Vector3(0.0, 0.7 * _size, 0.4), _color.lightened(0.3), 14, 4.0)


## Every screen for itself, from where the aliens stand. `part`: how many of those who have to be here are (0 to 1).
func press(count: int, part: float, delta: float) -> void:
	if count != _count:
		Sfx.play("clack", -14.0 if count > _count else -20.0, 1.0 if count > _count else 1.35)
		_count = count
	var soft: float = 1.0 - exp(-10.0 * delta)
	_awake = lerpf(_awake, 1.0 if count > 0 else 0.0, soft)
	_fill = lerpf(_fill, part, soft) if part < 1.0 else minf(_fill + delta * 4.0, 1.0)
	_ring.set_shader_parameter("awake", _awake)
	_ring.set_shader_parameter("fill", _fill)
	_rim.emission_energy_multiplier = 0.15 + 0.85 * _awake
	_hop = move_toward(_hop, 0.0, delta * 2.2)
	var up: float = sin(_hop * PI) * 0.35
	_top.scale = Vector3.ONE * (1.0 + 0.07 * _awake + 0.10 * up)
	_toy.position.y = (_toy.get_meta("home") as float) + up + 0.05 * _awake * sin(Time.get_ticks_msec() * 0.004)
	if _spin:
		_toy.rotate_y(delta * (0.5 + 0.9 * _awake + 6.0 * _hop))


# ---- building -------------------------------------------------------------------------------

func _build(sign: String, title: String, kind: String, back: float) -> void:
	var floor_ring := PlaneMesh.new()
	floor_ring.size = Vector2.ONE * radius * 2.0
	_ring = ShaderMaterial.new()
	_ring.shader = RING
	_ring.set_shader_parameter("color", _color)
	_ring.set_shader_parameter("wide", radius)
	_part(self, floor_ring, _ring, Vector3(0.0, 0.03, 0.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new()
	holder.position = Vector3(0.0, 0.0, -back)
	add_child(holder)
	var shade: MeshInstance3D = RoomKit.shade_spot(Vector2.ONE * 3.3 * _size)
	shade.position.y = 0.02
	holder.add_child(shade)
	_rim = Look.glow_material(_color, 0.15)
	_rim.roughness = 0.4
	var deep: StandardMaterial3D = Look.toy_material(Brand.shade(_color, 0.45), 0.5)
	var plain: StandardMaterial3D = Look.toy_material(_color, 0.45)
	var picture: bool = kind == "board" or kind == "games"
	var wide: float = 0.92 * _size
	if kind == "look":  # the one in the wardrobe comes from the studio, posts and all
		Studio.prop(holder, "pedestal", Vector3.ZERO)
	else:
		for layer: Array in [[wide + 0.24, wide + 0.32, 0.16, 0.08, deep], [wide, wide + 0.06, 0.42, 0.37, plain], [wide + 0.07, wide + 0.02, 0.07, 0.6, _rim]]:
			_part(holder, _disc(layer[0] as float, layer[1] as float, layer[2] as float), layer[4] as Material, Vector3(0.0, layer[3] as float, 0.0))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tube := CylinderShape3D.new()
	tube.radius = wide + 0.3
	tube.height = 3.0
	shape.shape = tube
	shape.position.y = 1.5
	body.add_child(shape)
	holder.add_child(body)
	_toy = Node3D.new()
	_toy.position.y = 0.64
	_toy.set_meta("home", 0.64)
	_toy.scale = Vector3.ONE * _size
	_toy.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	holder.add_child(_toy)
	_put_toy(kind)
	var high: float = {"board": 4.5, "games": 3.2, "shuffle": 3.05}.get(kind, 2.75) as float * _size + 0.5
	_top = Node3D.new()
	_top.position = Vector3(0.0, high, -0.35)
	_top.rotation_degrees.x = LEAN
	_top.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	holder.add_child(_top)
	if not picture and kind != "look":
		for x: float in [-0.9, 0.9]:  # it hangs on two posts behind the toy
			var post := CylinderMesh.new()
			post.top_radius = 0.06
			post.bottom_radius = 0.06
			post.height = high - 0.5
			_part(holder, post, deep, Vector3(x * _size, 0.5 + (high - 0.5) / 2.0, -0.5))
	_build_sign(sign, title)


## A dark board with a coloured edge, the symbol on the left, the name and the small line right of it.
func _build_sign(sign: String, title: String) -> void:
	const LETTERS: float = 0.0052
	var font: Font = load("res://assets/fonts/fredoka_bold.tres")
	var letters: float = LETTERS * (0.55 + 0.45 * _size)
	var words: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x * letters
	var icon: float = 0.80 * (0.55 + 0.45 * _size)
	var wide: float = maxf(words, 2.35 * _size) + icon + 0.62
	var high: float = 1.12 * (0.55 + 0.45 * _size)
	_part(_top, Look.rounded_box(Vector3(wide + 0.16, high + 0.16, 0.14), 0.07), Look.toy_material(_color, 0.45), Vector3(0.0, 0.0, -0.05))
	_part(_top, Look.rounded_box(Vector3(wide, high, 0.14), 0.06), Look.toy_material(Brand.INK, 0.7), Vector3.ZERO)
	var left: float = -wide / 2.0
	var picture := Sprite3D.new()
	picture.texture = load(Marks.SIGNS % sign)
	picture.pixel_size = icon / 128.0
	picture.modulate = _color.lightened(0.15)
	picture.shaded = false
	picture.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	picture.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	picture.position = Vector3(left + 0.24 + icon / 2.0, 0.0, 0.085)
	_top.add_child(picture)
	_title = _letters(title, 100, letters, Color.WHITE)
	_title.position = Vector3(left + 0.38 + icon, 0.16 * (0.55 + 0.45 * _size), 0.085)
	_line = _letters("", 66, letters, Brand.TITLE)
	_line.position = Vector3(left + 0.38 + icon, -0.27 * (0.55 + 0.45 * _size), 0.085)


func _letters(text: String, size: int, pixel: float, color: Color) -> Label3D:
	var made: Label3D = LobbyRooms.sign_text(text, pixel)
	made.font_size = size
	made.outline_size = 0
	made.modulate = color
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_top.add_child(made)
	return made


func _put_toy(kind: String) -> void:
	match kind:
		"board":  # the box of the game, as big as a picture on an easel
			_spin = false
			_framed(_toy, GamePicker.picture_of(Lobby.BOARD_PATHS[1]), 4.7, Vector3(0.0, 1.75, -0.35), 0.0)
			for piece: Array in [["pawn", Vector3(-1.45, 0.0, 0.35), 0.0, 0.50], ["die", Vector3(1.4, 0.0, 0.40), 24.0, 0.6], ["pawn", Vector3(-0.95, 0.0, 0.62), 0.0, 0.36]]:
				RoomKit.prop(_toy, piece[0] as String, piece[1] as Vector3, piece[2] as float, piece[3] as float)
		"games":  # a wall of four: this is where you pick
			_spin = false
			for index: int in 4:
				_framed(_toy, GamePicker.picture_of(Lobby.GAME_PATHS[[23, 6, 24, 1][index]]), 1.72, Vector3(-0.92 if index % 2 == 0 else 0.92, 1.72 - 1.12 * float(index / 2), -0.3), 0.0)
		"shuffle":  # a merry-go-round of games
			for index: int in 6:
				var turn: float = TAU * float(index) / 6.0
				_framed(_toy, GamePicker.picture_of(Lobby.GAME_PATHS[(index * 4 + 1) % Lobby.GAME_PATHS.size()]), 1.45, Vector3(sin(turn) * 1.28, 1.12, cos(turn) * 1.28), turn)
			RoomKit.prop(_toy, "gamepad", Vector3(0.0, 0.0, 0.0), 0.0, 0.8)
		"experiment":
			RoomKit.prop(_toy, "house_board", Vector3.ZERO, 0.0, 0.22)
		"look":
			var cushion := MeshInstance3D.new()
			cushion.mesh = Studio.mesh_of("pedestal_cushion")
			cushion.material_override = Studio.paint_of("pedestal")
			_toy.add_child(cushion)
			AlienHat.on_shelf(AlienHat.FILES.find("crown"), _toy, Vector3(0.0, 0.80, 0.0))
		"stats":
			RoomKit.prop(_toy, "trophy", Vector3.ZERO, 0.0, 0.95)
		"more", "less":
			RoomKit.prop(_toy, "robot", Vector3.ZERO, 0.0, 0.62 if kind == "more" else 0.50)
		"level":
			for index: int in 3:
				var bar: Color = [Brand.GREEN, Brand.GOLD, Brand.RED][index]
				Look.add_box(_toy, Vector3(0.38, 0.45 + 0.45 * float(index), 0.38), Vector3(-0.5 + 0.5 * float(index), 0.22 + 0.225 * float(index), 0.0), bar, false)
		"gear":
			RoomKit.prop(_toy, "gear", Vector3(0.0, 0.75, 0.0), 0.0, 1.0, 0.0, Vector3(90.0, 0.0, 0.0))
		"call":
			_horn()


## Pictures in a cream frame, printed on both sides.
func _framed(parent: Node3D, picture: Texture2D, wide: float, at: Vector3, yaw: float) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.rotation.y = yaw
	holder.rotation.x = deg_to_rad(LEAN * 0.6) if yaw == 0.0 and wide > 1.5 else 0.0
	parent.add_child(holder)
	var high: float = wide * 9.0 / 16.0
	var edge: float = 0.05 + 0.02 * wide
	_part(holder, Look.rounded_box(Vector3(wide + edge * 2.0, high + edge * 2.0, 0.12), 0.05), Look.toy_material(Brand.CREAM, 0.6), Vector3.ZERO)
	var plane := QuadMesh.new()
	plane.size = Vector2(wide, high)
	var paint := ShaderMaterial.new()
	paint.shader = SCREEN
	paint.set_shader_parameter("picture", picture)
	paint.set_shader_parameter("glass", 0.0)
	paint.set_shader_parameter("power", 0.42)
	paint.set_shader_parameter("round_corner", 0.03)
	for side: float in [1.0, -1.0]:
		if side < 0.0 and yaw == 0.0 and wide > 1.5:
			continue
		var face: MeshInstance3D = _part(holder, plane, paint, Vector3(0.0, 0.0, 0.066 * side))
		face.rotation.y = 0.0 if side > 0.0 else PI
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A megaphone: come here, everybody.
func _horn() -> void:
	var tilt := Node3D.new()
	tilt.position = Vector3(0.0, 0.85, 0.0)
	tilt.rotation_degrees = Vector3(0.0, 0.0, 78.0)
	_toy.add_child(tilt)
	for piece: Array in [[0.62, 0.20, 0.95, 0.30, Brand.CREAM], [0.70, 0.66, 0.12, 0.80, _color], [0.24, 0.24, 0.42, -0.36, _color]]:
		_part(tilt, _disc(piece[0] as float, piece[1] as float, piece[2] as float), Look.toy_material(piece[4] as Color, 0.4), Vector3(0.0, piece[3] as float, 0.0))
	_part(_toy, Look.rounded_box(Vector3(0.2, 0.62, 0.24), 0.07), Look.toy_material(Brand.INK, 0.5), Vector3(0.18, 0.36, 0.0))


static func _part(parent: Node3D, mesh: Mesh, paint: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.position = at
	parent.add_child(node)
	return node


static func _disc(top: float, bottom: float, height: float) -> CylinderMesh:
	var disc := CylinderMesh.new()
	disc.top_radius = top
	disc.bottom_radius = bottom
	disc.height = height
	disc.radial_segments = 40
	disc.rings = 1
	return disc
