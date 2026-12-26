class_name EventTeams
extends EventDefinition
## The next minigames are played in two teams, and everybody of the winning one gets paid as the first.


func able(board: TrekBoard, _seat: int) -> bool:
	return board.here().size() >= Teams.FEWEST and BoardMatch.team_games == 0


func run(_board: TrekBoard, _seat: int) -> void:
	BoardMatch.team_games = power
