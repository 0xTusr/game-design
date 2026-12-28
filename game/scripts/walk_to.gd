class_name WalkTo
extends RefCounted
## Your own alien walks somewhere by itself, after a click or a tap. It holds the same four directions a thumb or a key would,
## so it works online and offline alike, and any key, stick or thumb takes over at once.

const CLOSE: float = 0.4
const MOST_SECONDS: float = 7.0
const WAYS: Array[String] = ["left", "right", "up", "down"]

var _points: Array[Vector3] = []
var _age: float = 0.0


func go(points: Array[Vector3]) -> void:
	_points = points.duplicate()
	_age = 0.0


func is_going() -> bool:
	return not _points.is_empty()


func stop() -> void:
	if _points.is_empty():
		return
	_points.clear()
	_hold(Vector2.ZERO)


func step(from: Vector3, delta: float) -> void:
	if _points.is_empty():
		return
	_age += delta
	var way := Vector2(_points[0].x - from.x, _points[0].z - from.z)
	if way.length() < CLOSE:
		_points.remove_at(0)
		if _points.is_empty():
			_hold(Vector2.ZERO)
			return
		way = Vector2(_points[0].x - from.x, _points[0].z - from.z)
	if _age > MOST_SECONDS or way.length() > 40.0:  # somebody is in the way, or we were put into another room
		stop()
		return
	_hold(way.normalized() * clampf(way.length(), 0.45, 1.0))


## Somebody steers for themselves.
static func is_steering(event: InputEvent) -> bool:
	for way: String in WAYS:
		if event.is_action_pressed(PlayerInput.action_name(0, way)) and not event is InputEventAction:
			return true
	return false


static func _hold(move: Vector2) -> void:
	var much: Array[float] = [-move.x, move.x, -move.y, move.y]
	for index: int in 4:
		if much[index] > 0.02:
			Input.action_press(PlayerInput.action_name(0, WAYS[index]), much[index])
		else:
			Input.action_release(PlayerInput.action_name(0, WAYS[index]))
