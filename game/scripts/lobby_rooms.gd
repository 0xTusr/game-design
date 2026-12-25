class_name LobbyRooms
extends RefCounted
## The lobby and the four rooms behind its doors: where they are, what stands in them, where you come out.
## All rooms are in the same world, SPACE metres apart. A screen shows only the room its own player is in, so four of
## the five cost nothing, and walking through a door is nothing more than being put somewhere else.

enum Room { HALL, BOARD, GAMES, LOOKS, SETUP }

const NAMES: PackedStringArray = ["Lobby", "Board games", "Minigames", "Wardrobe", "Settings"]
## Positions travel over the network up to 163 m from the middle.
const SPACE: float = 60.0
const PLACES: Array[Vector3] = [
	Vector3.ZERO, Vector3(-SPACE, 0.0, 0.0), Vector3(SPACE, 0.0, 0.0), Vector3(-2.0 * SPACE, 0.0, 0.0), Vector3(2.0 * SPACE, 0.0, 0.0)]
const MOODS: PackedStringArray = ["day", "bench", "night", "day", "race"]
const COLORS: Array[Color] = [Color("ffe08a"), Color("9068e6"), Color("f0a21f"), Color("35a874"), Color("3f9be0")]

## Half the width and depth of the floors.
const HALL_HALF: float = 17.0
const HALL_DEEP: float = 9.0
const ROOM_HALF: float = 9.0
const ROOM_DEEP: float = 7.2
## The buildings in the hall: place, turn (degrees), size, model. The door is in the middle of the front.
const HOUSES: Dictionary[Room, Array] = {
	Room.BOARD: [Vector3(0.0, 0.0, -5.6), 0.0, 1.0, "house_board"],
	Room.GAMES: [Vector3(-8.7, 0.0, -5.2), 12.0, 0.94, "house_games"],
	Room.LOOKS: [Vector3(8.7, 0.0, -5.4), -10.0, 0.86, "house_looks"],
	Room.SETUP: [Vector3(14.6, 0.0, -3.4), -26.0, 0.84, "house_setup"],
}
## Half the width of a door, before the building's size.
const DOOR_HALF: float = 1.2
## The mat you leave a room by, at its front edge.
const EXIT_AT := Vector3(0.0, 0.0, 6.2)
const EXIT_HALF := Vector2(2.7, 0.85)
const MIRROR_Z: float = -5.2


static func room_of(at: Vector3) -> Room:
	for room: int in PLACES.size():
		if absf(at.x - PLACES[room].x) < SPACE / 2.0:
			return room as Room
	return Room.HALL


static func house_transform(room: Room) -> Transform3D:
	var house: Array = HOUSES[room]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(house[1] as float)).scaled(Vector3.ONE * (house[2] as float)), house[0] as Vector3)


## Which door is somebody standing in? HALL = none.
static func door_at(at: Vector3) -> Room:
	for room: Room in HOUSES:
		var inside: Vector3 = house_transform(room).affine_inverse() * at
		if absf(inside.x) < DOOR_HALF and inside.z > -0.4 and inside.z < 1.15 and inside.y < 2.4:
			return room
	return Room.HALL


static func on_exit(at: Vector3) -> bool:
	var room: Room = room_of(at)
	var off: Vector3 = at - PLACES[room] - EXIT_AT
	return room != Room.HALL and absf(off.x) < EXIT_HALF.x and absf(off.z) < EXIT_HALF.y and at.y < 1.0


## Where you stand when you come into a room; each seat has its own place.
static func way_in(room: Room, seat: int) -> Vector3:
	var x: float = (float(seat % 4) - 1.5) * 1.5
	var row: float = float(seat / 4) * 1.3
	return PLACES[room] + Vector3(x, 0.1, 3.9 - row)


## Where you stand in the hall when you come out of a building again.
static func way_out(room: Room, seat: int) -> Vector3:
	var out: Vector3 = house_transform(room) * Vector3((float(seat % 4) - 1.5) * 1.35, 0.0, 3.4 + float(seat / 4) * 1.4)
	return Vector3(out.x, 0.1, out.z)


## A point on the floor in front of a door, to walk up to it.
static func before_door(room: Room) -> Vector3:
	return house_transform(room) * Vector3(0.0, 0.0, 2.8)


static func build(room: Room, parent: Node3D) -> void:
	match room:
		Room.HALL: _hall(parent)
		Room.BOARD: _board_room(parent)
		Room.GAMES: _games_room(parent)
		Room.LOOKS: _looks_room(parent)
		Room.SETUP: _setup_room(parent)


# ---- the lobby -------------------------------------------------------------------------

static func _hall(room: Node3D) -> void:
	Look.add_mat(room, HALL_HALF, Color("cdbb9c"), Color("bda787"), 0, Color.TRANSPARENT, HALL_DEEP)
	RoomKit.fence(room, HALL_HALF, "blocks", [Color("5d5490"), Color("c9685a"), Color("d8a94e"), Color("4f9a86"), Color("4f83b8")] as Array[Color], HALL_DEEP)
	RoomKit.lobby(room, HALL_HALF)
	for house: Room in HOUSES:
		_house(room, house)
	# The big screen on the left shows what there is to play.
	RoomKit.prop(room, "monitor", Vector3(-14.4, 0.0, -4.6), 24.0, 1.15)
	_wall_box(room, Vector3(-14.4, 0.0, -4.6), 24.0, Vector3(5.8, 4.0, 1.4))
	_slides(room, Transform3D(Basis(Vector3.UP, deg_to_rad(24.0)), Vector3(-14.4, 0.0, -4.6)) * Transform3D(Basis.from_scale(Vector3.ONE * 1.15), Vector3.ZERO), Vector3(0.0, 2.2, 0.155), Vector2(4.5, 2.3))
	# Something to climb on while you wait.
	_solid(room, "speaker", Vector3(-15.4, 0.0, 3.4), 20.0, 1.0, Vector3(1.6, 1.6, 1.56))
	_solid(room, "crate", Vector3(-13.5, 0.0, 4.6), -14.0, 0.72, Vector3(1.15, 0.9, 1.15))
	_solid(room, "speaker", Vector3(15.4, 0.0, 4.2), -24.0, 1.0, Vector3(1.6, 1.6, 1.56))


static func _house(parent: Node3D, room: Room) -> void:
	var house: Array = HOUSES[room]
	var holder := Node3D.new()
	holder.transform = house_transform(room)
	parent.add_child(holder)
	RoomKit.prop(holder, house[3] as String, Vector3.ZERO)
	# Walls to the left and right of the door, one behind it and one above it. half width, back, front, height
	var size: Array = {Room.BOARD: [4.4, -1.5, 1.35, 6.4], Room.GAMES: [2.8, -1.75, 1.4, 6.9], Room.LOOKS: [2.6, -1.5, 1.2, 6.2], Room.SETUP: [2.1, -1.8, 1.6, 6.0]}[room]
	var half: float = size[0]
	var back: float = size[1]
	var front: float = size[2]
	var high: float = size[3]
	for side: float in [-1.0, 1.0]:
		_block(holder, Vector3(side * (DOOR_HALF + half) / 2.0, high / 2.0, (back + front) / 2.0), Vector3(half - DOOR_HALF, high, front - back))
	_block(holder, Vector3(0.0, high / 2.0, (back - 0.5) / 2.0), Vector3(half * 2.0, high, -back - 0.5))
	_block(holder, Vector3(0.0, (high + 2.6) / 2.0, (back + front) / 2.0), Vector3(half * 2.0, high - 2.6, front - back))
	var glow := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(2.4, 2.7)
	glow.mesh = plane
	glow.material_override = Look.glow_material(COLORS[room].lightened(0.25), 0.9)
	glow.position = Vector3(0.0, 1.3, {Room.BOARD: 0.06, Room.GAMES: 0.16, Room.LOOKS: -0.62, Room.SETUP: 0.66}[room] as float)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(glow)
	if room == Room.LOOKS:
		glow.scale = Vector3(1.0, 1.0, 1.0)
	var lamp := OmniLight3D.new()
	lamp.light_color = COLORS[room].lightened(0.2)
	lamp.light_energy = 2.2
	lamp.omni_range = 5.0
	lamp.light_specular = 0.2
	lamp.position = Vector3(0.0, 1.5, 2.2)
	holder.add_child(lamp)
	var plate: Array = {Room.BOARD: ["BOARD GAMES", Vector3(0.0, 4.02, 1.76), 0.0062], Room.GAMES: ["MINIGAMES", Vector3(0.0, 6.35, 1.38), 0.0058],
		Room.LOOKS: ["WARDROBE", Vector3(0.0, 6.12, 1.42), 0.0058], Room.SETUP: ["SETTINGS", Vector3(0.0, 3.32, 1.82), 0.0046]}[room]
	var text: Label3D = sign_text(plate[0] as String, plate[2] as float)
	text.position = plate[1] as Vector3
	holder.add_child(text)
	match room:
		Room.GAMES:
			_slides(holder, Transform3D.IDENTITY, Vector3(0.0, 4.75, 0.66), Vector2(3.9, 2.2))
		Room.SETUP:
			for x: float in [-0.95, 0.95]:
				_light_ring(holder, Vector3(x, 4.65, 1.74), 0.82, Color("5cc3ea") if x < 0.0 else Color("ff6f8f"))


# ---- the rooms behind the doors ----------------------------------------------------------

static func _board_room(room: Node3D) -> void:
	_floor(room, Color("6a5a9c"), Color("5d4f8c"), Room.BOARD)
	RoomKit.board_corner(room)
	# A path of tiles all round the floor, like the edge of a board.
	var colors: Array[Color] = [Color("f4c152"), Color("5cc3ea"), Color("f6e7cf"), Color("ff6f61"), Color("6fd3b5")]
	for index: int in 11:
		for side: int in 2:
			_tile(room, Vector3(-7.5 + 1.5 * float(index), 0.0, -6.3 if side == 0 else 6.3), colors[(index + side * 2) % 5], side == 1 and absf(-7.5 + 1.5 * float(index)) < 3.4)
	for index: int in 7:
		for side: int in 2:
			_tile(room, Vector3(-8.1 if side == 0 else 8.1, 0.0, -4.65 + 1.55 * float(index)), colors[(index + 3 + side) % 5], false)


static func _games_room(room: Node3D) -> void:
	_floor(room, Color("3a3466"), Color("332d5c"), Room.GAMES)
	RoomKit.games_corner(room)
	for index: int in 4:
		var at := Vector3(-9.3 + 6.2 * float(index), 0.0, -10.4)
		var holder := Node3D.new()
		holder.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(9.0 - 6.0 * float(index))).scaled(Vector3.ONE * 0.8), at)
		room.add_child(holder)
		RoomKit.prop(holder, "house_games", Vector3.ZERO)
		_slides(holder, Transform3D.IDENTITY, Vector3(0.0, 4.75, 0.66), Vector2(3.9, 2.2), index * 5 + 2)
		var text: Label3D = sign_text(["PLAY", "1 MORE", "GO GO", "AGAIN"][index], 0.0058)
		text.position = Vector3(0.0, 6.35, 1.38)
		holder.add_child(text)


static func _looks_room(room: Node3D) -> void:
	_floor(room, Color("cfe3d2"), Color("bdd6c4"), Room.LOOKS)
	RoomKit.looks_corner(room)
	# The mirror: a frame, and behind it a silver sheet. Who stands in between is up to the lobby (_look_in_mirror).
	for part: Array in [[Vector3(-3.3, 2.3, 0.0), Vector3(0.4, 4.9, 0.4)], [Vector3(3.3, 2.3, 0.0), Vector3(0.4, 4.9, 0.4)], [Vector3(0.0, 4.75, 0.0), Vector3(7.0, 0.4, 0.4)]]:
		var bar := MeshInstance3D.new()
		bar.mesh = Look.rounded_box(part[1] as Vector3, 0.14)
		bar.material_override = Look.toy_material(Color("f4c152"), 0.3)
		bar.position = (part[0] as Vector3) + Vector3(0.0, 0.0, MIRROR_Z)
		room.add_child(bar)
	var bulbs := SphereMesh.new()
	bulbs.radius = 0.13
	bulbs.height = 0.26
	for index: int in 12:
		var bulb := MeshInstance3D.new()
		bulb.mesh = bulbs
		bulb.material_override = Look.glow_material(Color("ffe9b8"), 1.7)
		bulb.position = Vector3(-3.3 if index < 4 else 3.3 if index > 7 else -2.2 + 1.45 * float(index - 4), 0.9 + 1.05 * float(index % 4) if index < 4 or index > 7 else 4.75, MIRROR_Z + 0.24)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		room.add_child(bulb)
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color("9fc6d8")
	silver.roughness = 0.15
	silver.metallic = 0.35
	var glass := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(6.6, 4.7)
	glass.mesh = sheet
	glass.material_override = silver
	glass.position = Vector3(0.0, 2.35, MIRROR_Z - 1.75)
	room.add_child(glass)
	_block(room, Vector3(0.0, 2.4, MIRROR_Z), Vector3(7.0, 4.8, 0.3))
	# Hats on shelves left and right.
	for index: int in AlienHat.FILES.size() - 1:
		var side: float = -1.0 if index < 6 else 1.0
		var place := Vector3(side * (5.0 + 1.25 * float(index % 3)), 1.55 + 1.5 * float((index % 6) / 3), -6.4)
		if index % 3 == 1:
			Look.add_box(room, Vector3(3.9, 0.16, 0.9), place + Vector3(0.0, -0.12, 0.0), Color("a8744a"), false)
		AlienHat.on_shelf(index + 1, room, place)
	# And the glasses on the shelf above.
	var pairs: int = AlienGlasses.FILES.size() - 1
	for index: int in pairs:
		var left: int = pairs / 2
		var side: float = -1.0 if index < left else 1.0
		var row: int = left if index < left else pairs - left
		var step: float = float(index if index < left else index - left) - float(row - 1) * 0.5
		if step == -float(row - 1) * 0.5:
			Look.add_box(room, Vector3(5.0, 0.16, 0.9), Vector3(side * 6.25, 4.43, -6.4), Color("a8744a"), false)
		AlienGlasses.on_shelf(index + 1, room, Vector3(side * 6.25 + step * (4.6 / float(row)), 4.68, -6.35), 0.145)


static func _setup_room(room: Node3D) -> void:
	_floor(room, Color("8fa6bf"), Color("8098b3"), Room.SETUP)
	RoomKit.setup_corner(room)
	_slides(room, Transform3D(Basis.from_scale(Vector3.ONE * 1.7), Vector3(-1.2, 0.0, -10.2)), Vector3(0.0, 2.2, 0.155), Vector2(4.5, 2.3), 7)


static func _floor(room: Node3D, light: Color, dark: Color, which: Room) -> void:
	Look.add_mat(room, ROOM_HALF, light, dark, 0, Color.TRANSPARENT, ROOM_DEEP)
	var color: Color = COLORS[which]
	RoomKit.fence(room, ROOM_HALF, "blocks", [color.darkened(0.1), color.darkened(0.35), color.lightened(0.2)] as Array[Color], ROOM_DEEP)
	var mat := MeshInstance3D.new()
	mat.mesh = Look.rounded_box(Vector3(EXIT_HALF.x * 2.0, 0.08, EXIT_HALF.y * 2.0), 0.04)
	mat.material_override = Look.glow_material(Color("3f9e6b"), 0.25)
	mat.position = EXIT_AT + Vector3(0.0, 0.02, 0.0)
	room.add_child(mat)
	var text: Label3D = sign_text("BACK TO THE LOBBY", 0.0032)
	text.rotation_degrees.x = -90.0
	text.scale = Vector3(1.0, 1.35, 1.0)
	text.position = EXIT_AT + Vector3(0.0, 0.075, 0.0)
	room.add_child(text)


# ---- pieces --------------------------------------------------------------------------------

static func sign_text(text: String, size: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.pixel_size = size
	label.font_size = 128
	label.outline_size = 34
	label.outline_modulate = Color(0.13, 0.09, 0.27)
	label.line_spacing = -26.0
	label.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS  # solid letters: fog and glow do not wash them out
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.font = load("res://assets/fonts/fredoka_bold.tres")
	label.modulate = Color.WHITE
	return label


## A picture printed on something.
static func print_of(picture: Texture2D) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.roughness = 0.9
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paint.albedo_texture = picture
	return paint


## A screen that shows our games, one after another.
static func _slides(parent: Node3D, where: Transform3D, at: Vector3, size: Vector2, first: int = 0) -> void:
	var plane := QuadMesh.new()
	plane.size = size
	var screen := MeshInstance3D.new()
	screen.mesh = plane
	screen.transform = where * Transform3D(Basis.IDENTITY, at)
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color(0.92, 0.92, 0.98)
	light.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	screen.material_override = light
	parent.add_child(screen)
	var turn: Array[int] = [first]
	var next := func() -> void:
		light.albedo_texture = GamePicker.picture_of(Lobby.GAME_PATHS[turn[0] % Lobby.GAME_PATHS.size()])
		turn[0] += 1
	next.call()
	var clock := Timer.new()
	clock.wait_time = 2.6 + 0.35 * float(first % 4)
	clock.autostart = true
	clock.timeout.connect(next)
	screen.add_child(clock)


static func _light_ring(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - 0.07
	ring.outer_radius = radius + 0.07
	ring.rings = 40
	ring.ring_segments = 10
	var node := MeshInstance3D.new()
	node.mesh = ring
	node.material_override = Look.glow_material(color, 1.6)
	node.rotation_degrees.x = 90.0
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _tile(room: Node3D, at: Vector3, color: Color, skip: bool) -> void:
	if skip:
		return
	var node := MeshInstance3D.new()
	node.mesh = Look.rounded_box(Vector3(1.32, 0.06, 1.32), 0.03)
	node.material_override = Look.toy_material(color, 0.6)
	node.position = at + Vector3(0.0, 0.01, 0.0)
	room.add_child(node)


static func _solid(parent: Node3D, toy: String, at: Vector3, yaw: float, size: float, box: Vector3) -> void:
	RoomKit.prop(parent, toy, at, yaw, size)
	_wall_box(parent, at, yaw, box)


static func _wall_box(parent: Node3D, at: Vector3, yaw: float, size: Vector3) -> void:
	var body: StaticBody3D = _block(parent, at + Vector3(0.0, size.y / 2.0, 0.0), size)
	body.rotation_degrees.y = yaw


static func _block(parent: Node3D, middle: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = middle
	parent.add_child(body)
	return body
