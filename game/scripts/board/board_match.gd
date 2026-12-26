class_name BoardMatch
extends RefCounted
## A board game while its board is not on the screen: between two rounds everybody is in a minigame,
## and that is another scene. The board leaves its numbers here (only the host has them) and picks them up again.
## Clients only know that a match is going on.

const FIRST_PAY: int = 10
const LAST_PAY: int = 6
const DUEL: int = 8

## Is a board game going on, on this machine?
static var running: bool = false
static var board: String = ""
## Columns and rows, kept when somebody leaves halfway.
static var size: Vector2i = Vector2i.ZERO
## Host: everything the board needs to go on (see BoardGame.save_match). Empty = the match has not begun.
static var saved: Dictionary = {}
static var played: Array[String] = []
## Host: who challenged whom, settled by the next minigame.
static var duels: Array[Vector2i] = []
## Host: what came of it, [seat, marbles]; the board shows it when everybody is back.
static var settled: Array[Array] = []
static var double_pay: bool = false
## What a duel is about (a board may change it), and who won how many minigames.
static var duel_stake: int = DUEL
static var wins: Dictionary[int, int] = {}
## What the places of a minigame bring: first, second, ... and everybody after that the last number. Empty = from FIRST_PAY to LAST_PAY.
static var places: PackedInt32Array = []
## So many of the coming minigames are played in two teams.
static var team_games: int = 0
static var _next_text: String = ""


static func start(path: String, loop: Vector2i) -> void:
	stop()
	running = true
	board = path
	size = loop


static func stop() -> void:
	running = false
	board = ""
	size = Vector2i.ZERO
	saved = {}
	played.clear()
	duels.clear()
	settled.clear()
	double_pay = false
	duel_stake = DUEL
	wins.clear()
	places = []
	team_games = 0
	Teams.clear()
	_next_text = ""


## One of the games that are switched on, none twice before all of them had their turn. `in_teams`: only what suits two teams.
static func pick_game(in_teams: bool = false) -> String:
	var fresh: Array[String] = []
	for path: String in Options.chosen_games():
		if not played.has(path):
			fresh.append(path)
	if fresh.is_empty():
		played.clear()
		fresh.assign(Array(Options.chosen_games()))
	if in_teams:
		var suited: Array[String] = fresh.filter(func(one: String) -> bool: return Teams.suits(one))
		fresh = suited if not suited.is_empty() else fresh
	var path: String = fresh.pick_random()
	played.append(path)
	return path


## What a place in a minigame brings. Twice that before the last sale.
static func pay(place: int, players: int) -> int:
	if not places.is_empty():
		return places[clampi(place - 1, 0, places.size() - 1)] * (2 if double_pay else 1)
	var share: float = float(place - 1) / float(maxi(players - 1, 1))
	return roundi(lerpf(FIRST_PAY, LAST_PAY, share)) * (2 if double_pay else 1)


## Host: a minigame is over. Its rows [seat, score, place, points] get marbles instead of points.
static func settle(rows: Array) -> void:
	settled.clear()
	var purse: Dictionary = saved.get("marbles", {})
	var place: Dictionary = {}
	for row: Array in rows:
		place[row[0]] = row[2]
		row[3] = pay(row[2] as int, rows.size())
		if (row[2] as int) == 1:
			wins[row[0] as int] = (wins.get(row[0] as int, 0) as int) + 1
		purse[row[0]] = (purse.get(row[0], 0) as int) + (row[3] as int)
		_note("earned", row[0] as int, row[3] as int)
	var lines: PackedStringArray = []
	for duel: Vector2i in duels:
		if not place.has(duel.x) or not place.has(duel.y):
			continue
		if place[duel.x] == place[duel.y]:
			lines.append("Duel %s and %s: a draw" % [Session.seat_name(duel.x, true), Session.seat_name(duel.y, true)])
			continue
		var winner: int = duel.x if (place[duel.x] as int) < (place[duel.y] as int) else duel.y
		var loser: int = duel.y if winner == duel.x else duel.x
		var taken: int = mini(duel_stake, purse.get(loser, 0) as int)
		purse[loser] = (purse[loser] as int) - taken
		purse[winner] = (purse[winner] as int) + taken
		_note("earned", winner, taken)
		_note("lost", loser, taken)
		settled.append([winner, taken])
		settled.append([loser, -taken])
		lines.append("Duel: %s takes %d from %s" % [Session.seat_name(winner, true), taken, Session.seat_name(loser, true)])
	duels.clear()
	saved["marbles"] = purse
	_next_text = "\n".join(lines.slice(0, 3)) if not lines.is_empty() else "Back to the board"


## For the trophies at the end, on a board that counts such things.
static func _note(what: String, seat: int, much: int) -> void:
	var tally: Dictionary = (saved.get("count", {}) as Dictionary).get(what, {})
	tally[seat] = (tally.get(seat, 0) as int) + much


## Host: skipped in the pause menu. Everybody gets the same.
static func settle_skipped() -> void:
	settled.clear()
	var purse: Dictionary = saved.get("marbles", {})
	for seat: Variant in purse:
		purse[seat] = (purse[seat] as int) + pay(2, 3)
	duels.clear()


static func after_text() -> String:
	return _next_text if not _next_text.is_empty() else "Back to the board"  # clients are only told on the board
