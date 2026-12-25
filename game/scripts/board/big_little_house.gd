class_name BigLittleHouse
extends BoardGame
## The first board: a house without a roof, like an open doll's house (docs/design/06-board-maps.md).
## Its trick is the cat in the middle, its short cut the robot vacuum; both are drawn by BoardShow.

const FLOORS: Array[Color] = [Color("c9b6f2"), Color("ffc9c4"), Color("d7e8b4"), Color("a9e0ec"), Color("ffd9a0")]


func title() -> String:
	return "BIG LITTLE HOUSE"


func build_place() -> void:
	build_house(self, path)


## Everything but the tiles. Paper Pilots builds the same house and flies into its bedroom (which then brings its own bed).
static func build_house(parent: Node3D, path: BoardPath, with_toys: bool = true) -> void:
	var x: float = path.half_x() + BoardPath.HALF
	var z: float = path.half_z() + BoardPath.HALF
	RoomKit.corner(parent, -0.4, RoomKit.WALL_Z, [Color("7f9dc6"), Color("8aa8d0"), Color("fbe6ae")], [
			["bunny", Vector3(9.6, 0.0, -11.4), -18.0, 1.2, 0.2], ["mushroom_lamp", Vector3(-9.4, 0.0, -11.0), 0.0, 1.4, 0.0],
			["books", Vector3(-3.4, 0.0, -12.4), 12.0, 1.3, 0.25], ["toy_box", Vector3(3.8, 0.0, -12.6), -10.0, 1.2, 0.25],
			["ball", Vector3(13.4, 0.0, -4.0), 0.0, 1.1, 0.2], ["block_star", Vector3(-13.8, 0.0, -3.0), 20.0, 1.0, 0.2]])
	Look.add_box(parent, Vector3(x * 2.0 + 0.5, 0.4, z * 2.0 + 0.5), Vector3(0.0, -0.29, 0.0), Color("efdcb6"), false)
	_rooms(parent, path, with_toys)
	_walls(parent, x + 0.25, z + 0.25)


## The floors inside the loop, the bedroom first.
static func rooms_of(path: BoardPath) -> Array[Rect2]:
	var x: float = path.half_x() - BoardPath.HALF
	var z: float = path.half_z() - BoardPath.HALF
	var count: int = (path.columns - 1) / 2
	var across: int = 2 if count <= 4 else 3
	var spots: Array[Rect2] = []
	for index: int in across:  # at the back
		spots.append(Rect2(-x + 2.0 * x / float(across) * float(index), -z, 2.0 * x / float(across), z))
	for index: int in count - across:
		spots.append(Rect2(-x + 2.0 * x / float(count - across) * float(index), 0.0, 2.0 * x / float(count - across), z))
	return spots


## Inside the loop: the rooms, each with its own floor and one or two things you know it by.
static func _rooms(parent: Node3D, path: BoardPath, with_toys: bool) -> void:
	var spots: Array[Rect2] = rooms_of(path)
	for index: int in spots.size():
		var room: Rect2 = spots[index]
		var middle := Vector3(room.get_center().x, 0.0, room.get_center().y)
		Look.add_box(parent, Vector3(room.size.x - 0.22, 0.1, room.size.y - 0.22), middle + Vector3(0.0, -0.09, 0.0), FLOORS[index], false)
	if not with_toys:
		return
	var toys: Array = [["bed", 0, -0.5, 0.42], ["button", 1, 1.0, 0.8], ["rings", 1, -1.0, 0.7]]
	if spots.size() > 4:  # the cat sleeps in the middle one
		toys = [["bed", 0, -0.5, 0.42], ["rings", 2, 0.4, 0.7], ["button", 2, -1.6, 0.8]]
	var small: float = [0.6, 0.85, 1.0][(path.columns - 7) / 2]  # or the bed hides the tiles behind it
	for toy: Array in toys:
		if (toy[1] as int) < spots.size():
			var at: Vector2 = spots[toy[1]].get_center()
			RoomKit.deco(parent, toy[0] as String, Vector3(at.x + (toy[2] as float) * small, -0.04, at.y + 0.25), 12.0 * (toy[2] as float), (toy[3] as float) * small, 0.1)


## Low walls all round, a doll's house with its front open. They stand on the bedroom floor.
static func _walls(parent: Node3D, x: float, z: float) -> void:
	var paint := Color("f7efe0")
	var wall: Callable = func(size: Vector3, at: Vector3, top: float) -> void:
		var tall: float = top - Look.BEDROOM_FLOOR + 0.1
		Look.add_box(parent, Vector3(size.x, tall, size.z), Vector3(at.x, top - tall / 2.0, at.z), paint, false)
	wall.call(Vector3(x * 2.0 + 0.6, 0.0, 0.3), Vector3(0.0, 0.0, -z - 0.15), 1.2)
	for side: float in [-1.0, 1.0]:
		wall.call(Vector3(0.3, 0.0, z * 2.0), Vector3((x + 0.15) * side, 0.0, 0.0), 0.7)
	wall.call(Vector3(x * 2.0 + 0.6, 0.0, 0.3), Vector3(0.0, 0.0, z + 0.15), 0.12)
