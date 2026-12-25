class_name GreatBedroom
extends TrekBoard
## The second board: a bedroom as big as a landscape. Over the bed and down the slide, past the monsters that live under it,
## round the desk, or past the cat. Only furniture here; the map stands in boards/great_bedroom.tres.

const WOOD := Color("9a6a4c")
const PALE := Color("ece2d4")
const SHEET := Color("5b7fd0")


func overview() -> Vector3:
	return Vector3(0.0, 0.0, -0.6)


func launch_offset() -> Vector3:
	return Vector3(13.0, 0.0, 4.2)  # the free floor in front of the cat


func build_place() -> void:
	var room: Node3D = RoomKit.corner(self, -0.07, -15.5, [Color("6f86b8"), Color("7b93c4"), Color("f2d9a0")], [])
	RoomKit.light_strip(room, -14.6, 9.0, 34.0)
	_bed()
	_monsters()
	_desk()
	_cat()
	# The rug everybody starts on, and the carpet along the front.
	RoomKit.rug(self, Vector3(-13.4, -0.06, 3.9), 2.5, Color("6a55b8"), Color("8f7ad8"))
	RoomKit.rug(self, Vector3(5.2, -0.06, 2.6), 2.1, Color("3f9b8a"), Color("6fc6b2"))
	RoomKit.prop(self, "guitar", Vector3(-14.6, 0.0, 3.2), 24.0, 1.25)
	RoomKit.prop(self, "speaker", Vector3(-11.4, 0.0, 2.6), -14.0, 1.25)
	RoomKit.prop(self, "headphones", Vector3(-15.6, 0.0, 5.6), 30.0, 1.0)
	RoomKit.prop(self, "gamepad", Vector3(4.8, 0.0, 2.6), 18.0, 1.3)
	RoomKit.prop(self, "soda", Vector3(6.6, 0.0, 3.4), 0.0, 0.9)
	RoomKit.prop(self, "backpack", Vector3(4.2, 0.0, -5.4), -20.0, 1.5)
	RoomKit.prop(self, "sneaker", Vector3(3.4, 0.0, 6.0), 34.0, 1.2)
	RoomKit.prop(self, "sneaker", Vector3(5.6, 0.0, 6.4), 12.0, 1.2)
	RoomKit.prop(self, "basketball", Vector3(-22.6, 0.0, 4.8), 0.0, 1.5)
	RoomKit.prop(self, "plant", Vector3(23.0, 0.0, 4.6), 0.0, 2.2)
	RoomKit.prop(self, "plant", Vector3(4.6, 0.0, -13.0), 40.0, 1.9)
	RoomKit.prop(self, "crate", Vector3(23.4, 0.0, -8.0), 14.0, 1.9)
	RoomKit.prop(self, "books", Vector3(-3.4, 0.0, -12.6), 10.0, 1.8)
	RoomKit.prop(self, "robot", Vector3(20.6, 0.0, -13.0), -24.0, 1.7)
	RoomKit.prop(self, "skateboard", Vector3(-22.6, 0.0, 9.6), 60.0, 1.5)


## A mattress to walk over, a ramp of books up and a slide down.
func _bed() -> void:
	Look.add_box(self, Vector3(12.8, 0.55, 6.4), Vector3(-13.1, 0.28, -10.4), WOOD, false)
	Look.add_box(self, Vector3(12.4, 0.9, 6.0), Vector3(-13.1, 0.98, -10.4), PALE, false)
	Look.add_box(self, Vector3(8.6, 0.14, 6.3), Vector3(-11.3, 1.38, -10.4), SHEET, false)
	Look.add_box(self, Vector3(0.9, 0.18, 6.35), Vector3(-15.4, 1.39, -10.4), Color("f4c152"), false)
	Look.add_box(self, Vector3(0.6, 4.2, 6.8), Vector3(-19.9, 2.1, -10.4), WOOD, false)
	RoomKit.prop(self, "pillow", Vector3(-17.6, 1.4, -12.4), 90.0, 1.5)
	var heights: Array[float] = [0.45, 0.95]
	for step: int in 2:  # two big books are the stairs
		Look.add_box(self, Vector3(1.9, heights[step], 2.5), Vector3(-5.5 - 1.75 * float(step) + 0.2, heights[step] / 2.0 - 0.03, -9.75), [Color("e8574f"), Color("3f9b8a")][step] as Color, false)
	# The slide goes from the edge of the bed to the floor.
	var from := Vector3(-18.4, 1.38, -7.45)
	var to := Vector3(-18.4, 0.0, -3.75)
	var slide: Node3D = Look.add_box(self, Vector3(2.3, 0.14, from.distance_to(to)), (from + to) / 2.0, Color("ffb347"), false)
	slide.look_at_from_position(slide.position, slide.position + (to - from), Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var edge: Node3D = Look.add_box(self, Vector3(0.16, 0.42, from.distance_to(to)), (from + to) / 2.0 + Vector3(1.15 * side, 0.12, 0.0), Color("ff8a5c"), false)
		edge.look_at_from_position(edge.position, edge.position + (to - from), Vector3.UP)


## In front of the bed it is dark, and something looks out from under it.
func _monsters() -> void:
	Look.add_box(self, Vector3(10.2, 0.05, 4.2), Vector3(-11.0, -0.06, -5.1), Color("3b3560"), false)
	var ball := SphereMesh.new()
	ball.radius = 0.17
	ball.height = 0.34
	for pair: Vector2 in [Vector2(-8.6, 0.42), Vector2(-11.4, 0.3), Vector2(-14.4, 0.45)] as Array[Vector2]:
		for side: float in [-1.0, 1.0]:
			var eye := MeshInstance3D.new()
			eye.mesh = ball
			eye.material_override = Look.glow_material(Color("ffe14a"), 1.3)
			eye.position = Vector3(pair.x + 0.26 * side, pair.y, -7.12)
			add_child(eye)


## The desk is a gate you walk round. Low enough that nobody disappears behind it.
func _desk() -> void:
	var top := Vector3(14.2, 2.0, -3.4)
	Look.add_box(self, Vector3(6.4, 0.3, 4.0), top, WOOD, false)
	for x: float in [-2.9, 2.9]:
		for z: float in [-1.7, 1.7]:
			Look.add_box(self, Vector3(0.36, 1.9, 0.36), Vector3(top.x + x, 0.92, top.z + z), WOOD.darkened(0.15), false)
	RoomKit.prop(self, "monitor", top + Vector3(-0.8, 0.15, -0.9), 6.0, 1.25)
	RoomKit.prop(self, "mug", top + Vector3(1.9, 0.15, 0.6), 0.0, 0.9)
	RoomKit.prop(self, "pencil", top + Vector3(0.4, 0.2, 1.1), 74.0, 0.9)
	RoomKit.prop(self, "books", top + Vector3(2.1, 0.15, -1.0), -20.0, 0.9)
	RoomKit.prop(self, "chair", Vector3(14.0, 0.0, 2.0), 180.0, 1.6)


## She sleeps next to the short cut.
func _cat() -> void:
	var basket := TorusMesh.new()
	basket.inner_radius = 1.5
	basket.outer_radius = 2.2
	basket.rings = 40
	basket.ring_segments = 12
	var rim := MeshInstance3D.new()
	rim.mesh = basket
	rim.material_override = RoomKit.cloth(Color("c9805a"))
	rim.position = Vector3(-4.0, 0.25, 0.8)
	add_child(rim)
	RoomKit.prop(self, "cat_sleep", Vector3(-4.0, 0.1, 0.8), 10.0, 1.0)
