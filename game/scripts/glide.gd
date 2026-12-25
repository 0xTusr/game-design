class_name Glide
extends RefCounted
## A point that glides after a goal without ever jerking: for cameras. Critically damped (it never swings past the
## goal) and exact, so it looks the same at 40 and at 120 pictures a second. The same sum as Spring.smooth, in 3D.
## Use one per camera point, call `to` once per drawn frame, and `jump` for a cut.

var at: Vector3 = Vector3.ZERO
var speed: Vector3 = Vector3.ZERO
var fresh: bool = true


## `halflife` is the seconds to get about halfway. The first call goes there at once.
func to(goal: Vector3, halflife: float, delta: float) -> Vector3:
	if fresh:
		return jump(goal)
	var y: float = 2.0 * log(2.0) / maxf(halflife, 0.0001)
	var off: Vector3 = at - goal
	var pull: Vector3 = speed + off * y
	var fade: float = exp(-y * delta)
	at = goal + (off + pull * delta) * fade
	speed = (speed - pull * y * delta) * fade
	return at


func jump(goal: Vector3) -> Vector3:
	fresh = false
	at = goal
	speed = Vector3.ZERO
	return at


## Glides, but a goal further off than `far` is a cut.
func follow(goal: Vector3, halflife: float, delta: float, far: float) -> Vector3:
	return jump(goal) if at.distance_to(goal) > far else to(goal, halflife, delta)
