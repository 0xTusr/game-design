class_name Rounds
extends Minigame
## Shared by the knockout games (Slick Rink Brawl, Sock Bop): some rounds that everybody plays, then a final for the best.
## A round ends when one is left or its time is up. A better place gives more points, the best half (at least two)
## plays the final, and the final decides who wins. The others watch it as small ghosts.
##
## A game says what happens in a round (begin_round, tick_round) and calls knock_out(). All the rest is here.

enum Rest { NONE, WINNER, READY }

@export_group("Rounds")
## Best of three instead of a final: everybody plays every round, and whoever wins two of them wins. Nobody did after
## three? Then the points of all rounds count.
@export var best_of_three: bool = false
## How many rounds everybody plays before the final.
@export_range(1, 5) var rounds_before_final: int = 2
@export_range(10.0, 90.0, 1.0) var round_seconds: float = 35.0
@export_range(10.0, 90.0, 1.0) var final_seconds: float = 30.0
## Share of the players who reach the final (never fewer than two).
@export_range(0.25, 1.0, 0.05) var finalists_share: float = 0.5
## Seconds to see who won, and then to get ready.
@export_range(0.5, 5.0, 0.1) var winner_seconds: float = 1.8
@export_range(0.5, 5.0, 0.1) var ready_seconds: float = 2.6
@export_group("")

var round_now: int = 1
## Seconds since this round went live.
var round_time: float = 0.0
var rest: Rest = Rest.NONE
var rest_left: float = 0.0
## Points from the rounds before the final.
var standing: Dictionary = {}
var finalists: Array[int] = []
## Best of three: rounds won so far.
var wins: Dictionary = {}
var _alive: Array[int] = []
var _out_at: Dictionary = {}  # this round only
var _held: Dictionary = {}  # all rounds: breaks a tie for the final
var _winners := PackedInt32Array()
var _final_score: Dictionary = {}
var _over: bool = false
var _beeped: String = ""


# ---- Override these ---------------------------------------------------------------------

## Host only: put the map back as it was. Not called for the first round.
func begin_round() -> void:
	pass


## Host only: the rules, while a round is live.
func tick_round(_delta: float) -> void:
	pass


## How far from the middle they start.
func start_ring() -> float:
	return 4.0


## Below 1. Who is better off when the time is up with several still in.
func edge_of(_seat: int) -> float:
	return 0.0


# ---- For the games ----------------------------------------------------------------------

func is_final() -> bool:
	return not best_of_three and round_now > rounds_before_final


func round_length() -> float:
	return final_seconds if is_final() else round_seconds


func is_in(seat: int) -> bool:
	return _alive.has(seat)


## Host only: this one is out until the next round.
func knock_out(alien: Alien) -> void:
	_mark_out(alien.player_index)
	alien.enter_ghost()


func _mark_out(seat: int) -> void:
	if _alive.has(seat) and rest == Rest.NONE:
		_alive.erase(seat)
		_out_at[seat] = round_time


func on_aliens_ready() -> void:
	_alive = seats()
	for seat: int in _alive:
		standing[seat] = 0
		_held[seat] = 0.0
		wins[seat] = 0


## More than it can ever take: the rounds have clocks of their own.
func duration() -> float:
	if best_of_three:
		return 3.0 * (round_seconds + winner_seconds + ready_seconds) + 3.0
	return float(rounds_before_final) * (round_seconds + winner_seconds + ready_seconds) + final_seconds + 3.0


func tick_host(delta: float) -> void:
	for seat: int in _alive.duplicate():
		if alien_of(seat) == null:
			_mark_out(seat)
	match rest:
		Rest.NONE:
			round_time += delta
			tick_round(delta)
			if (_alive.size() <= 1 and seats().size() > 1) or Teams.settled(_alive) or round_time >= round_length():
				_end_round()
		Rest.WINNER:
			rest_left -= delta
			if rest_left <= 0.0:
				if best_of_three and (round_now >= 3 or wins.values().max() >= 2):
					_over = true
				else:
					_next_round()
		Rest.READY:
			rest_left -= delta
			if rest_left <= 0.0:
				rest = Rest.NONE
				_set_all_frozen(false)


func _end_round() -> void:
	var score: Dictionary = {}
	for seat: int in seats():
		if is_final() and not finalists.has(seat):
			continue
		score[seat] = _out_at[seat] if _out_at.has(seat) else 1000.0 + edge_of(seat)
		if is_final():
			score[seat] = (score[seat] as float) + 0.001 * float(standing.get(seat, 0) as int)
	if is_final():
		_final_score = score
		_over = true
		return
	_winners.clear()
	for row: Array in Minigame.rank(score):
		var seat: int = row[0]
		standing[seat] = (standing.get(seat, 0) as int) + (row[3] as int)
		_held[seat] = (_held.get(seat, 0.0) as float) + minf(row[1] as float, round_length())
		if (row[2] as int) == 1:
			_winners.append(seat)
	for seat: int in seats():  # a team wins a round together
		if _winners.has(seat) or Array(_winners).any(func(winner: int) -> bool: return Teams.together(seat, winner)):
			wins[seat] = (wins.get(seat, 0) as int) + 1
	rest = Rest.WINNER
	rest_left = winner_seconds
	_set_all_frozen(true)


func _next_round() -> void:
	round_now += 1
	round_time = 0.0
	_out_at.clear()
	var playing: Array[int] = seats()
	if is_final() and Teams.are_on():
		finalists = playing.duplicate()  # both teams, all of them
	elif is_final():
		playing.sort_custom(func(a: int, b: int) -> bool: return _rating(a) > _rating(b))
		playing = playing.slice(0, clampi(ceili(float(playing.size()) * finalists_share), 2, maxi(playing.size(), 2)))
		playing.sort()
		finalists = playing.duplicate()
	_alive = playing
	begin_round()
	for alien: Alien in net_world.alien_list():
		var at: int = playing.find(alien.player_index)
		if at < 0:
			if not alien.is_ghost():
				alien.enter_ghost()
			continue
		var turn: float = PI / 2.0 + PI / float(playing.size()) - TAU * float(at) / float(playing.size())
		alien.leave_ghost(Vector3(cos(turn), 0.0, sin(turn)) * start_ring() + Vector3.UP * 0.1)
		alien.set_facing(-alien.global_position)
	_set_all_frozen(true)
	rest = Rest.READY
	rest_left = ready_seconds


func _rating(seat: int) -> float:
	return float(standing.get(seat, 0) as int) + (_held.get(seat, 0.0) as float) * 0.001


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		if best_of_three:
			result[seat] = 1000.0 * float(wins.get(seat, 0) as int) + _rating(seat)
			continue
		result[seat] = 5000.0 + (_final_score[seat] as float) if _final_score.has(seat) else _rating(seat)
	return result


func is_over() -> bool:
	return _over


func collect_state() -> Dictionary:
	var rows := PackedInt32Array()
	for seat: int in seats():
		rows.append_array([seat, standing.get(seat, 0) as int, int(_alive.has(seat)) + 2 * int(finalists.has(seat)) + 4 * (wins.get(seat, 0) as int)])
	return {"rn": round_now, "rt": round_time, "rr": rest, "rl": rest_left, "rs": rows, "rw": _winners}


func apply_state(game_state: Dictionary) -> void:
	round_now = game_state.get("rn", round_now) as int
	round_time = game_state.get("rt", round_time) as float
	rest = clampi(game_state.get("rr", rest) as int, 0, Rest.size() - 1) as Rest
	rest_left = game_state.get("rl", rest_left) as float
	_winners = game_state.get("rw", _winners) as PackedInt32Array
	var rows: PackedInt32Array = game_state.get("rs", PackedInt32Array())
	_alive.clear()
	finalists.clear()
	for at: int in range(0, rows.size() - 2, 3):
		standing[rows[at]] = rows[at + 1]
		if rows[at + 2] & 1 == 1:
			_alive.append(rows[at])
		if rows[at + 2] & 2 == 2:
			finalists.append(rows[at])
		wins[rows[at]] = rows[at + 2] >> 2


## A star for every round won, to put over a head.
func stars_of(seat: int) -> String:
	return "★".repeat(wins.get(seat, 0) as int) if best_of_three else ""


func round_name() -> String:
	return "FINAL" if is_final() else "ROUND %d" % round_now


func clock_text() -> String:
	return "%s   %d" % [round_name(), maxi(ceili(round_length() - round_time), 0)]


func shout() -> String:
	match rest:
		Rest.WINNER:
			if Teams.are_on() and not _winners.is_empty():
				return "%s wins %s!" % ["%s %s" % [Teams.sign_of(_winners[0]), Teams.NAMES[Teams.sides.get(_winners[0], 0) as int]], round_name().to_lower()]
			if _winners.size() != 1:
				return "Nobody wins %s!" % round_name().to_lower() if _winners.is_empty() else "It's a tie!"
			var who: String = Session.seat_name(_winners[0])
			if best_of_three and (wins.get(_winners[0], 0) as int) >= 2:
				return "%s %s two rounds!" % [who, "win" if who == "You" else "wins"]
			return "%s %s %s!" % [who, "win" if who == "You" else "wins", round_name().to_lower()]
		Rest.READY:
			return round_name()
	return "GO!" if round_now > 1 and round_time < 0.8 else ""


## The same beeps as at the start, for every round.
func _physics_process(delta: float) -> void:
	super(delta)
	if not is_inside_tree() or phase != Phase.PLAYING:
		return
	var now: String = ""
	if rest == Rest.READY:
		now = "ready %d" % ceili(rest_left)
	elif rest == Rest.NONE and round_now > 1 and round_time < 0.8:
		now = "go %d" % round_now
	elif rest == Rest.NONE and round_length() - round_time <= 5.0:
		now = "last %d" % ceili(round_length() - round_time)
	elif rest == Rest.WINNER:
		now = "winner %d" % round_now
	if now == _beeped:
		return
	_beeped = now
	if now.begins_with("go"):
		Sfx.play("go", -5.0)
	elif now.begins_with("winner"):
		Sfx.play("win", -8.0, 1.2)
	elif not now.is_empty():
		Sfx.play("count", -7.0, 1.3 if now.begins_with("last") else 1.0)
