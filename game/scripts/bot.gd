class_name Bot
extends Node
## A computer player. It is a child of an alien that the host simulates (REMOTE controller),
## and it "presses buttons" for it: a move direction every tick and queued actions.
##
## It knows nothing about any game. Every tick it asks the scene the alien lives in
## (the lobby or a minigame) to run `bot_think(bot, alien, delta)`, and that scene
## uses the helpers below (steer_to, steer, press) to decide what to do.

## Easy CPUs wait longer between shoves, hard ones less. They never move faster than a person can.
const SHOVE_WAIT: Array[float] = [2.0, 1.0, 0.75]

## Share of full speed the bot uses (lower = a slower, easier opponent).
var effort: float = 0.9
## In the lobby: never shoves somebody aside, people stand there waiting for the start.
var polite: bool = false

var _alien: Alien
var _move: Vector2 = Vector2.ZERO
var _wobble_time: float = 0.0
var _wobble_seed: float = 0.0
var _cooldowns: Dictionary[String, float] = {}
var _stuck_time: float = 0.0
var _held_for: float = 0.0


func _ready() -> void:
	_alien = get_parent() as Alien
	_wobble_seed = randf() * 100.0


func _physics_process(delta: float) -> void:
	if _alien == null:
		return
	_wobble_time += delta
	for action: String in _cooldowns.keys():
		_cooldowns[action] = maxf(_cooldowns[action] - delta, 0.0)
	_move = Vector2.ZERO
	var scene: Node = _alien.get_parent()
	if scene != null and scene.has_method("bot_think"):
		scene.call("bot_think", self, _alien, delta)
	_fight_back(delta)
	_alien.set_remote_move(_move)
	_shove_what_blocks_us(delta)


## The moves every game shares: block what is coming, pick up who hides in a bubble, throw, wriggle.
func _fight_back(delta: float) -> void:
	if _alien.frozen or _alien.is_ghost():
		return
	if _alien.is_held():
		if randf() < by_level(2.5, 4.5, 7.0) * delta:
			_alien.queue_action("jump")
		return
	if _alien.is_holding():
		_held_for += delta
		if _held_for > 0.45:
			_alien.queue_action("shove")
		return
	_held_for = 0.0
	if not _alien.can_block and not _alien.can_catch or _alien.state_id() != Alien.State.NORMAL:
		return
	for node: Node in get_tree().get_nodes_in_group("aliens"):
		var other := node as Alien
		if other == _alien or other.is_ghost() or other.is_held():
			continue
		var gap: Vector3 = _alien.global_position - other.global_position
		if absf(gap.y) > 1.0 or gap.length() > 2.2:
			continue
		var comes_at_us: bool = other.facing().dot(gap.normalized()) > 0.6 and other.velocity.dot(gap.normalized()) > 1.5
		if comes_at_us and _alien.can_block and randf() < by_level(0.3, 1.2, 2.6) * delta:
			press("block", 2.0)
		elif _alien.can_catch and gap.length() < 1.2 and randf() < (by_level(0.4, 2.0, 5.0) if other.is_blocking() else by_level(0.05, 0.15, 0.3)) * delta:
			_alien.set_facing(-gap)
			press("grab", 3.0)


## Pushing but going nowhere for a moment (someone is standing in the way): shove them aside.
func _shove_what_blocks_us(delta: float) -> void:
	var trying: bool = not polite and _move.length() > 0.3 and not _alien.frozen and not _alien.steered and _alien.state_id() == Alien.State.NORMAL
	if trying and _alien.velocity.length() < 0.5:
		_stuck_time += delta
	else:
		_stuck_time = 0.0
	if _stuck_time > 0.7:
		_stuck_time = 0.0
		press("shove", 1.0)


## Walk toward a point on the floor; stop once closer than `stop_distance`.
func steer_to(target: Vector3, stop_distance: float = 0.35) -> void:
	var offset: Vector3 = target - _alien.global_position
	offset.y = 0.0
	if offset.length() <= stop_distance:
		_move = Vector2.ZERO
		return
	steer(Vector2(offset.x, offset.z))


## The way there, bent round big round things. Each of `things` is [middle, radius].
func around(way: Vector3, things: Array[Array]) -> Vector3:
	for thing: Array in things:
		var off: Vector3 = (_alien.global_position - (thing[0] as Vector3)) * Vector3(1.0, 0.0, 1.0)
		var near: float = off.length() - (thing[1] as float)
		if near < 1.3 and off.normalized().dot(way) < 0.2:
			var turn := Vector3(-off.z, 0.0, off.x).normalized()
			way += turn * signf(turn.dot(way) + 0.01) * (1.3 - near) * 1.4 + off.normalized() * 0.4
	return way.normalized()


## Walk in a direction (x = world x, y = world z). The length of `direction`
## (capped at 1) is how hard to push. A tiny sway keeps bots from moving like rails.
func steer(direction: Vector2) -> void:
	if direction.length() < 0.001:
		_move = Vector2.ZERO
		return
	var sway: float = sin(_wobble_time * 1.7 + _wobble_seed) * 0.1
	_move = direction.limit_length(1.0).rotated(sway) * minf(effort, 1.0)


## One number for easy, one for normal, one for hard. `hard` is as good as the game allows; how much of the way
## from normal to there a Hard computer player really goes is Alien.hard_edge (scenes/shared/alien.tscn).
func by_level(easy: float, normal: float, hard: float) -> float:
	return [easy, normal, lerpf(normal, hard, _alien.hard_edge)][Session.cpu_level(_alien.player_index)]


func is_ready(action: String) -> bool:
	return _cooldowns.get(action, 0.0) <= 0.0


## Press an action (jump, shove, lunge, grab) unless it is still cooling down.
## The cooldown is stretched a little at random so bots are not perfectly regular.
func press(action: String, cooldown: float = 0.5) -> bool:
	if not is_ready(action):
		return false
	var wait: float = by_level(SHOVE_WAIT[0], SHOVE_WAIT[1], SHOVE_WAIT[2]) if action == "shove" else 1.0
	_cooldowns[action] = cooldown * wait * randf_range(1.0, 1.5)
	_alien.queue_action(action)
	return true
