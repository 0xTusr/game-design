class_name ShopDefinition
extends Resource
## One stall on a big board: where it stands, what it looks like and what it sells.

@export var title: String = "Shop"
## What the keeper says.
@export var line: String = "Anything you like?"
## The tile (of the kind SHOP) it belongs to.
@export var tile: int = 0
## Where the stall stands, seen from that tile, and which way it looks (degrees, 0 = to the camera).
@export var offset: Vector3 = Vector3(0.0, 0.0, -2.4)
@export var yaw: float = 0.0
## The model (RoomKit). The counter of ours is 0.92 high, the goods lie on it.
@export var model: String = "crate"
@export var color: Color = Color("ff8f3a")
## Items it can have (numbers in BoardData.items). Empty = all of them.
@export var stock: PackedInt32Array = PackedInt32Array()
