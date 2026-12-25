class_name OwnSteps
extends RefCounted
## Online, on a friend's own screen: your alien answers your keys at once, instead of after the trip to the host and back.
##
## It walks, jumps and dashes here with the same numbers the host uses (NetWorld sends them, see `feel`). The host still
## decides: every message from it says where we were one trip ago. We remember that moment (`_past`), and whatever we had
## wrong is put right a little every step, so you do not see it. Knocked over, held or out: we just follow the host.

const RIGHT_AWAY: float = 2.5  # this far off (put somewhere else by the game): go there at once
const SHARE: float = 0.1  # of a mistake, put right with every message
const SILENT_MS: int = 400  # nothing from the host for this long: wait for it
const DRIFT_STEP: float = 0.08

enum Air { NO, UP, LANDED }
## Why we follow the host instead of going ahead. The first ones come from the host, SILENT and UNKNOWN are ours.
enum Why { NOTHING, RIDING, STEERED, WAITING, HELD, DOWN, SILENT, UNKNOWN }

const WHY_WORDS: PackedStringArray = ["", "riding", "the game moves us", "waiting", "held", "knocked over or out", "nothing heard", "trip not known"]

## What the host allows and which numbers the game uses for us right now.
var allowed: bool = false
## Tests can switch it off, to measure what it is good for.
static var wanted: bool = true
var pace: float = 1.0
var friction: float = 1.0
var accel: float = 1.0
var jump: float = 1.0
var drift: Vector2 = Vector2.ZERO

var on: bool = false
var dashing: float = 0.0
## Metres we had to be put right since somebody last asked, for the connection report.
var corrected: float = 0.0

# For the report: 0.0 metres put right can mean that all was well, or that nobody looked. So count the looking too.
var _host_why: Why = Why.UNKNOWN
var _ticks: int = 0
var _ticks_not: Dictionary[int, int] = {}  # Why -> steps we did not go ahead
var _checks: int = 0
var _off_sum: float = 0.0
var _off_most: float = 0.0
var _put_right: float = 0.0
var _jumps: int = 0

var _alien: Alien
var _speed: Vector2 = Vector2.ZERO
var _up: float = 0.0
var _air: Air = Air.NO
var _air_since: int = 0
var _landed: int = 0
var _past: Array[Vector4] = []  # x, y, z, and when (ms)
var _past_yaw: PackedFloat32Array = []  # on a ride, where the nose pointed
var _fix: Vector3 = Vector3.ZERO
var _heard: int = -10000
var _dash_ready: int = 0
var _shove_ready: int = 0
var _dash_known: int = 0  # until then the host may not have heard of our dash yet
var _shove_known: int = 0
var _before: Vector3 = Vector3.ZERO


func _init(alien: Alien) -> void:
	_alien = alien


## Host: the numbers of this alien, 7 bytes.
static func pack_feel(alien: Alien) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(7)
	data.encode_u8(0, int(alien.why_not_ahead()))
	var numbers: Array[float] = [alien.pace_now(), alien.friction_scale, alien.accel_scale, alien.jump_scale]
	for index: int in 4:
		data.encode_u8(1 + index, clampi(roundi(numbers[index] * 100.0), 0, 255))
	data.encode_s8(5, clampi(roundi(alien.drift.x / DRIFT_STEP), -127, 127))
	data.encode_s8(6, clampi(roundi(alien.drift.z / DRIFT_STEP), -127, 127))
	return data


func feel(data: PackedByteArray) -> void:
	if data.size() != 7:
		return
	_host_why = mini(data.decode_u8(0), Why.UNKNOWN) as Why
	allowed = _host_why == Why.NOTHING
	pace = float(data.decode_u8(1)) / 100.0
	friction = float(data.decode_u8(2)) / 100.0
	accel = float(data.decode_u8(3)) / 100.0
	jump = float(data.decode_u8(4)) / 100.0
	drift = Vector2(float(data.decode_s8(5)), float(data.decode_s8(6))) * DRIFT_STEP


## Our own button went down (the host hears about it as well).
func press(action: String) -> void:
	if not on:
		return
	if _alien.riding:
		_alien.press_on_ride(action, jump)
		if action != "shove":
			return
	var now: int = Time.get_ticks_msec()
	var trip: int = Net.stats.trip_ms()
	match action:
		"jump":
			if _air != Air.UP and jump > 0.0 and dashing <= 0.0 and (_alien.heard_grounded() or _air == Air.LANDED):
				_rise(_alien.jump_speed * jump)
		"jump_end":
			if _air == Air.UP and _up > 0.0:
				_up *= 0.5
		"lunge":
			if now >= _dash_ready and _alien.heard_free():
				_dash_ready = now + int(_alien.dash_cooldown * 1000.0)
				_dash_known = now + trip + int(Alien.LUNGE_TIME * 1000.0) + 120
				dashing = Alien.LUNGE_TIME
				_rise(2.0)
		"shove":
			if now >= _shove_ready and _alien.windup <= 0.0 and _alien.can_shove and _alien.heard_free():
				_shove_ready = now + int(Alien.SHOVE_COOLDOWN * 1000.0)
				_shove_known = now + trip + 200
				_alien.show_own_shove()


func waits_for_dash() -> bool:
	return Time.get_ticks_msec() < _dash_known


func waits_for_shove() -> bool:
	return Time.get_ticks_msec() < _shove_known


func grounded() -> bool:
	if _alien.riding:
		return _alien.is_on_floor()
	return _alien.heard_grounded() if _air == Air.NO else _air == Air.LANDED


## The game throws us up (a pillow), or holds us for a moment at the edge of a shelf (0).
func launch(speed: float) -> void:
	if not on or _alien.riding or _alien.state_id() != Alien.State.NORMAL:
		return
	if speed > 0.0:
		_rise(speed)
	elif _air == Air.UP:
		_up = speed


func _rise(speed: float) -> void:
	_air = Air.UP
	_air_since = Time.get_ticks_msec()
	_up = speed


## The host said where we were, about one trip ago.
func heard(place: Vector3, yaw: float = 0.0) -> void:
	var now: int = Time.get_ticks_msec()
	_heard = now
	if not on or _past.is_empty():
		return
	var then: float = float(now - Net.stats.trip_ms())
	if then < _past[0].w:
		return  # from before we started
	while _past.size() > 2 and _past[1].w <= then:
		_past.pop_front()
		_past_yaw.remove_at(0)
	var from: Vector4 = _past[0]
	var to: Vector4 = _past[1] if _past.size() > 1 else from
	var part: float = clampf((then - from.w) / maxf(to.w - from.w, 1.0), 0.0, 1.0)
	var off: Vector3 = place - Vector3(from.x, from.y, from.z).lerp(Vector3(to.x, to.y, to.z), part)
	if _alien.riding:
		_fix_yaw(angle_difference(lerp_angle(_past_yaw[0], _past_yaw[mini(1, _past_yaw.size() - 1)], part), yaw))
	elif _air == Air.NO:
		off.y = 0.0  # the height is the host's anyway
	_checks += 1
	_off_sum += off.length()
	_off_most = maxf(_off_most, off.length())
	if off.length() > RIGHT_AWAY:
		_jumps += 1
		_put_right += off.length()
		_stop()
		_alien.global_position = place
		_alien.reset_physics_interpolation()
		corrected += off.length()
		return
	var fine: float = 0.04 + 0.03 * _speed.length()  # no trip takes exactly as long as the last one
	if off.length() <= fine:
		return
	var fix: Vector3 = off * ((off.length() - fine) / off.length() * SHARE)
	corrected += fix.length()
	_put_right += fix.length()
	_fix += fix
	var moved := Vector4(fix.x, fix.y, fix.z, 0.0)
	for index: int in _past.size():
		_past[index] += moved


## The nose was somewhere else than on the host: turn a little that way.
func _fix_yaw(off: float) -> void:
	if absf(off) < 0.05:
		return
	var fix: float = (off - signf(off) * 0.05) * SHARE
	_alien.set_facing(_alien.facing().rotated(Vector3.UP, fix))
	for index: int in _past_yaw.size():
		_past_yaw[index] += fix


func _remember(now: int) -> void:
	var place: Vector3 = _alien.global_position
	_past.append(Vector4(place.x, place.y, place.z, float(now)))
	_past_yaw.append(_alien.facing_yaw())
	if _past.size() > 120:
		_past.pop_front()
		_past_yaw.remove_at(0)
	_before = place


func _ride_step(delta: float, stick: Vector2, now: int) -> bool:
	if not on:
		on = true
		_alien.velocity = (_alien.global_position - _before) / delta
		_alien.set_facing(_alien.heard_way())
	_alien.speed_scale = pace
	_alien.global_position += _fix
	_fix = Vector3.ZERO
	_alien.ride_ahead(delta, stick.x)
	_speed = Vector2(_alien.velocity.x, _alien.velocity.z)
	_remember(now)
	return true


func _stop() -> void:
	on = false
	dashing = 0.0
	_air = Air.NO
	_past.clear()
	_past_yaw.clear()
	_fix = Vector3.ZERO


func _why_not(now: int) -> Why:
	if now - _heard > SILENT_MS:
		return Why.SILENT
	if not allowed:
		return _host_why
	if not _alien.heard_free():
		return Why.DOWN
	return Why.NOTHING if wanted and Net.stats.trip_ms() > 0 else Why.UNKNOWN


## In words, how the going ahead went since the last time.
func take_report() -> String:
	var words: String = "not ahead"
	var ahead: int = _ticks
	for why: int in _ticks_not:
		ahead -= _ticks_not[why]
	if ahead > 0:
		words = "ahead %d%%, %d checks, off %.2f m usually, %.2f m at most, put right %.2f m, %d jumps" % [
				roundi(100.0 * float(ahead) / float(_ticks)), _checks, _off_sum / float(maxi(_checks, 1)), _off_most, _put_right, _jumps]
	var most: int = 0
	var reason: String = ""
	for why: int in _ticks_not:
		if _ticks_not[why] > most:
			most = _ticks_not[why]
			reason = WHY_WORDS[why]
	_ticks = 0
	_ticks_not.clear()
	_checks = 0
	_off_sum = 0.0
	_off_most = 0.0
	_put_right = 0.0
	_jumps = 0
	return words + (" (%s)" % reason if not reason.is_empty() else "")


## One physics step. False: not now, follow the host.
func step(delta: float, stick: Vector2, height: float) -> bool:
	var now: int = Time.get_ticks_msec()
	var why: Why = _why_not(now)
	_ticks += 1
	if why != Why.NOTHING:
		_ticks_not[why] = (_ticks_not.get(why, 0) as int) + 1
		_stop()
		_before = _alien.global_position
		return false
	if _alien.riding:
		return _ride_step(delta, stick, now)
	if not on:
		on = true
		var was: Vector3 = (_alien.global_position - _before) / delta
		_speed = Vector2(was.x, was.z).limit_length(Alien.MOVE_SPEED)
	if stick.length() > 0.0:
		_alien.set_facing(Vector3(stick.x, 0.0, stick.y))
	if dashing > 0.0:
		dashing -= delta
		var way: Vector3 = _alien.facing()
		_speed = Vector2(way.x, way.z) * Alien.LUNGE_SPEED
		if dashing <= 0.0:
			_speed = _speed.limit_length(Alien.MOVE_SPEED * 0.6)
	elif stick.length() > 0.0:
		_speed = _speed.move_toward(stick.limit_length(1.0) * Alien.MOVE_SPEED * pace + drift, Alien.ACCEL * accel * delta)
	else:
		_speed = _speed.move_toward(drift, Alien.FRICTION * friction * delta)
	if _air == Air.UP:
		_up -= Alien.GRAVITY * delta
	_alien.global_position += _fix
	_fix = Vector3.ZERO
	_alien.velocity = Vector3(_speed.x, _up if _air == Air.UP else 0.0, _speed.y)
	_alien.move_and_slide()
	_speed = Vector2(_alien.velocity.x, _alien.velocity.z)
	match _air:
		Air.UP:
			if _up <= 0.0 and _alien.is_on_floor():
				_air = Air.LANDED
				_landed = now
			elif absf(_alien.global_position.y - height) > 3.0 or now - _air_since > 1600 + Net.stats.trip_ms():
				_air = Air.NO
		Air.LANDED:  # the host still sees us in the air for one trip
			if now - _landed > Net.stats.trip_ms() + 60:
				_air = Air.NO
	if _air == Air.NO:
		_alien.global_position.y = lerpf(_alien.global_position.y, height, clampf(Alien.PUPPET_SMOOTHING * delta, 0.0, 1.0))
	_remember(now)
	return true
