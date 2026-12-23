class_name Spring
extends RefCounted
## A value that chases a goal like something real: smoothly, or with a bounce.
## Both forms are exact solutions, so they behave the same at any frame rate.
## (`smooth` follows Daniel Holden, theorangeduck.com/page/spring-roll-call.)

var x: float = 0.0
var v: float = 0.0


func _init(start: float = 0.0) -> void:
	x = start


## No overshoot. `halflife` is the seconds to get about halfway.
func smooth(goal: float, halflife: float, delta: float) -> float:
	var y: float = 2.0 * log(2.0) / maxf(halflife, 0.0001)
	var j0: float = x - goal
	var j1: float = v + j0 * y
	var e: float = exp(-y * delta)
	x = goal + e * (j0 + j1 * delta)
	v = e * (v - j1 * y * delta)
	return x


## Bouncy. `hertz` = wobbles per second, `damping` between 0 (forever) and 1 (none).
func wobble(goal: float, hertz: float, damping: float, delta: float) -> float:
	var w: float = TAU * hertz
	var wd: float = w * sqrt(1.0 - damping * damping)
	var j: float = x - goal
	var e: float = exp(-damping * w * delta)
	var c: float = cos(wd * delta)
	var s: float = sin(wd * delta)
	var b: float = (v + damping * w * j) / wd
	x = goal + e * (j * c + b * s)
	v = e * (v * c - (w * w * j + damping * w * v) / wd * s)
	return x
