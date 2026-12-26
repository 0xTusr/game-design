class_name TurnManager
extends RefCounted
## Whose turn it is, what is going on, and how long that may take. It knows no rules: those are TrekBoard's.

enum State { ROUND, READY, CHOOSE, SPIN, WALK, FORK, SHOP, BUY, LAND, DRAW, EVENT, BATTLE, DUEL, USED, DONE, NEXT, AWARDS, SALE, LAUNCH }
## What the menu on the screen is about.
enum Menu { NONE, READY, NUMBER, TARGET, FORK, SHOP }

signal entered(state: State)

var state: State = State.ROUND
var left: float = 0.0
## How long this state takes in all (the clock on the screen).
var length: float = 1.0
var order: Array[int] = []
var index: int = -1
## 1 = normal, 2 = twice as fast. Never for the time somebody has to think.
var pace: float = 1.0


func whose() -> int:
	return order[index] if index >= 0 and index < order.size() else -1


func go(next: State, seconds: float, to_think: bool = false) -> void:
	state = next
	length = seconds if to_think else seconds / pace
	left = length
	entered.emit(next)


## Counts down. True in the tick the time is up.
func tick(delta: float) -> bool:
	var was: float = left
	left -= delta
	return was > 0.0 and left <= 0.0 or was <= 0.0


## The next one in line who is still here. False = the round is over.
func advance(here: Array[int]) -> bool:
	index += 1
	while index < order.size() and not here.has(order[index]):
		index += 1
	return index < order.size()


## Does somebody have to choose something now?
func is_menu() -> bool:
	return state in [State.READY, State.CHOOSE, State.FORK, State.SHOP]
