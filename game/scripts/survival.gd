class_name Survival
extends Minigame
## Shared by the minigames where everybody has a few lives and the last one in wins.
## It keeps the lives, shows them over the heads, and gives ghosts a puff of air.

const PUFF_REACH: float = 2.6
const PUFF_PUSH: float = 6.5

var lives: Dictionary = {}
var elapsed: float = 0.0
var _out_at: Dictionary = {}
var _seen_lives: Dictionary = {}
var _safe: Dictionary = {}
var _puffs: int = 0
var _puff_at: Vector3 = Vector3.ZERO
var _seen_puffs: int = 0


# ---- Override these ---------------------------------------------------------------------

func start_lives() -> int:
	return 3


## The word that pops up over whoever loses a life.
func hurt_word() -> String:
	return "OUCH!"


## Host only: a ghost blew here. The base pushes the living; a game can push its own things too.
func on_puff(_at: Vector3) -> void:
	pass


# ---- For the games ----------------------------------------------------------------------

func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		lives[alien.player_index] = start_lives()
		_seen_lives[alien.player_index] = start_lives()
		alien.respawn_on_fall = false
		alien.ghost_action.connect(_on_ghost_action)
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
	alien._safe_left = 0.0
	alien._dodge_left = 0.0
	alien.receive_shove(push)
	return true


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = _out_at[seat] if _out_at.has(seat) else duration() + 10.0 * float(lives.get(seat, 0) as int)
	return result


func is_over() -> bool:
	return seats().size() > 1 and _out_at.size() >= seats().size() - 1


func collect_state() -> Dictionary:
	var left := PackedInt32Array()
	for seat: int in seats():
		left.append_array([seat, lives.get(seat, 0) as int])
	return {"l": left, "t": elapsed, "p": _puffs, "q": _puff_at}


func apply_state(game_state: Dictionary) -> void:
	elapsed = game_state.get("t", elapsed) as float
	_puffs = game_state.get("p", _puffs) as int
	_puff_at = game_state.get("q", _puff_at) as Vector3
	var left: PackedInt32Array = game_state.get("l", PackedInt32Array())
	for at: int in range(0, left.size() - 1, 2):
		lives[left[at]] = left[at + 1]


func controls() -> Array:
	var mine: Alien = my_alien()
	if mine != null and mine.is_ghost():
		return [["move", "Fly"], ["shove", "Blow"]]
	return moves()


## The buttons while you are still in.
func moves() -> Array:
	return [["move", "Move"], ["jump", "Jump"], ["shove", "Shove"], ["lunge", "Dive"]]


func _on_ghost_action(ghost: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING:
		return
	_puffs += 1
	_puff_at = Vector3(ghost.global_position.x, 0.3, ghost.global_position.z)
	for alien: Alien in alive():
		var offset: Vector3 = (alien.global_position - _puff_at) * Vector3(1.0, 0.0, 1.0)
		if offset.length() < PUFF_REACH:
			alien.bump(offset.normalized() * PUFF_PUSH)
	on_puff(_puff_at)


## For CPU ghosts: hover over whoever is still in and blow now and then.
func bot_haunt(bot: Bot, alien: Alien) -> void:
	var prey: Array[Alien] = alive()
	if prey.is_empty():
		return
	bot.effort = 0.7
	var goal: Alien = prey[(alien.player_index + int(elapsed / 5.0)) % prey.size()]
	bot.steer_to(goal.global_position, 0.8)
	if ((goal.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)).length() < 1.6:
		bot.press("shove", 4.0)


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
	if _puffs != _seen_puffs:
		_seen_puffs = _puffs
		Fx.ring(self, _puff_at, Color(0.85, 0.95, 1.0, 0.8), PUFF_REACH, 0.45)
		Fx.dust(self, _puff_at, Color(0.9, 0.96, 1.0, 0.6), 14)
		Sfx.play("whoosh", -3.0, 0.6)
