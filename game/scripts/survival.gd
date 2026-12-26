class_name Survival
extends Minigame
## Shared by the minigames where everybody has a few lives and the last one in wins.
## It keeps the lives and shows them over the heads. Ghosts only watch.

var lives: Dictionary = {}
var elapsed: float = 0.0
var _out_at: Dictionary = {}
var _seen_lives: Dictionary = {}
var _safe: Dictionary = {}


# ---- Override these ---------------------------------------------------------------------

func start_lives() -> int:
	return 3


## The word that pops up over whoever loses a life.
func hurt_word() -> String:
	return "OUCH!"


# ---- For the games ----------------------------------------------------------------------

func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		lives[alien.player_index] = start_lives()
		_seen_lives[alien.player_index] = start_lives()
		alien.respawn_on_fall = false
		alien.knocked_out.connect(func(_who: Alien) -> void: add_shake(0.6))


func tick_host(delta: float) -> void:
	elapsed += delta
	for seat: int in _safe:
		_safe[seat] = maxf((_safe[seat] as float) - delta, 0.0)


func alive() -> Array[Alien]:
	return net_world.alien_list().filter(func(alien: Alien) -> bool: return not alien.is_ghost())


func is_safe(alien: Alien) -> bool:
	return alien.is_ghost() or (_safe.get(alien.player_index, 0.0) as float) > 0.0


## Host only. Takes a life and knocks the alien over. False when nothing happened or it is out.
func hurt(alien: Alien, push: Vector3, safe_seconds: float = 1.6) -> bool:
	if is_safe(alien):
		return false
	var seat: int = alien.player_index
	lives[seat] = (lives[seat] as int) - 1
	_safe[seat] = safe_seconds
	if (lives[seat] as int) <= 0:
		_out_at[seat] = elapsed
		alien.enter_ghost()
		return false
	alien.drop_guard()
	alien.receive_shove(push)
	alien.protect(safe_seconds)
	return true


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = _out_at[seat] if _out_at.has(seat) else duration() + 10.0 * float(lives.get(seat, 0) as int)
	return result


func is_over() -> bool:
	return seats().size() > 1 and _out_at.size() >= seats().size() - 1 or Teams.settled(seats().filter(func(seat: int) -> bool: return not _out_at.has(seat)))


func collect_state() -> Dictionary:
	var left := PackedInt32Array()
	for seat: int in seats():
		left.append_array([seat, lives.get(seat, 0) as int])
	return {"l": left, "t": elapsed}


func apply_state(game_state: Dictionary) -> void:
	elapsed = game_state.get("t", elapsed) as float
	var left: PackedInt32Array = game_state.get("l", PackedInt32Array())
	for at: int in range(0, left.size() - 1, 2):
		lives[left[at]] = left[at + 1]


func controls() -> Array:
	var mine: Alien = my_alien()
	if mine != null and mine.is_ghost():
		return [["move", "Fly"]]
	return moves()


## The buttons while you are still in.
func moves() -> Array:
	return [["move", "Move"], ["jump", "Jump"], ["shove", "Shove"], ["lunge", "Dive"]]


func _process(_delta: float) -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var left: int = lives.get(seat, 0)
		if left < (_seen_lives.get(seat, left) as int):
			var at: Vector3 = alien.picture_position()
			Fx.burst(self, at + Vector3(0.0, 0.6, 0.0), seat_color(seat), 20, 7.0)
			if left > 0:
				Fx.popup(self, at + Vector3(0.0, 1.5, 0.0), hurt_word(), Color("ffd07a"), 90)
			Sfx.play("smash", -5.0, 1.25)
			add_shake(0.4)
			alien.rumble(0.6, 0.9, 0.22)
		_seen_lives[seat] = left
		alien.set_tag("" if alien.is_ghost() else "●".repeat(left), seat_color(seat).lightened(0.35))
