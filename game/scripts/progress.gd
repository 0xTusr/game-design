class_name Progress
extends RefCounted
## What this player has done so far: level, numbers, badges. Kept on this device only (user://progress.json), never sent to anybody.
## A new badge is one line in BADGES and one in _earned(). How the file survives updates: SaveFile.

const FILE: String = "user://progress.json"
## Raise it when the file changes its shape, and add how to get there in STEPS (never remove an old step).
const VERSION: int = 2
const KNOWN: PackedStringArray = ["version", "points", "numbers", "games", "badges", "unknown_badges"]
const RULES: ProgressRules = preload("res://scripts/progress_rules.tres")
## Name -> title, what for, picture (assets/icons).
const BADGES: Dictionary[String, Array] = {
	"first": ["Hello, bedroom", "Play a minigame", "pillow"],
	"win": ["Top of the pile", "Win a minigame", "trophy"],
	"three": ["On a roll", "Win three minigames in a row", "skateboard"],
	"ten_kinds": ["Can do anything", "Win ten different minigames", "backpack"],
	"all_kinds": ["Explorer", "Play every minigame once", "sneaker"],
	"team": ["Better together", "Win as a team", "flags"],
	"full": ["Full house", "Play a minigame with eight players", "crate"],
	"hard": ["No mercy", "Win against three or more hard CPUs", "vacuum"],
	"friends": ["Not alone", "Play online with a friend", "face_bubble"],
	"second": ["So close", "Come second five times", "banana"],
	"last": ["Good sport", "Come last five times and keep smiling", "cat_awake"],
	"marathon": ["One more!", "Play ten minigames in one evening", "flashlight"],
	"board": ["Around the room", "Finish a board game", "die"],
	"board_win": ["Lift off", "Win a board game", "rocket"],
	"trophies": ["Cup collector", "Get three trophies at the end of board games", "marble"],
	"dressed": ["Best dressed", "Win with a hat and glasses on", "hat_crown"],
}
const NUMBERS: Array[Array] = [["Minigames played", "games"], ["Minigames won", "wins"], ["Most wins in a row", "best_row"], ["Second places", "second"], ["Team wins", "team_wins"],
		["Board games finished", "boards"], ["Board games won", "board_wins"], ["Trophies", "trophies"]]

static var points: int = 0
## Counted things (NUMBERS and a few more).
static var numbers: Dictionary = {}
## Minigame -> [played, won].
static var games: Dictionary = {}
## The badges somebody has, in the order they came.
static var badges: Array[String] = []
## Out of a newer version of the game: kept, so going back and forth between versions costs nothing.
static var _strangers: Dictionary = {}
static var _other_badges: Array[String] = []
static var _loaded: bool = false
static var _tonight: int = 0


## What one game brought.
class News:
	var points: int = 0
	var before: int = 0
	var badges: Array[String] = []


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	if Options.use_file:
		load_from(FILE)


static func load_from(path: String) -> void:
	read_from(SaveFile.read(path, VERSION, _steps()))


static func _steps() -> Dictionary[int, Callable]:
	return {1: _from_1}


## 0.12.0 to 0.15.0 threw away badges they did not know; from 0.16.0 on they have a place of their own.
static func _from_1(data: Dictionary) -> Dictionary:
	if not data.has("unknown_badges"):
		data["unknown_badges"] = []
	return data


## Takes what fits and leaves out the rest: somebody may have written in the file.
static func read_from(data: Dictionary) -> void:
	forget()
	points = maxi(_whole(data.get("points")), 0)
	for key: Variant in _table(data.get("numbers")):
		numbers[str(key)] = maxi(_whole(_table(data["numbers"])[key]), 0)
	for key: Variant in _table(data.get("games")):
		var pair: Variant = _table(data["games"])[key]
		if pair is Array and (pair as Array).size() == 2:
			games[str(key)] = [_whole((pair as Array)[0]), _whole((pair as Array)[1])]
	if data.get("badges") is Array:
		for badge: Variant in data["badges"] as Array:
			_take_badge(str(badge))
	if data.get("unknown_badges") is Array:
		for badge: Variant in data["unknown_badges"] as Array:
			_take_badge(str(badge))
	_strangers = SaveFile.strangers(data, KNOWN)
	_strangers["version"] = maxi(SaveFile.version_of(data), VERSION)


static func _take_badge(badge: String) -> void:
	var into: Array[String] = badges if BADGES.has(badge) else _other_badges
	if not into.has(badge):
		into.append(badge)


static func _whole(what: Variant) -> int:
	return int(what as float) if what is float or what is int else 0


static func _table(what: Variant) -> Dictionary:
	return what as Dictionary if what is Dictionary else {}


static func save() -> void:
	if not Options.use_file:
		return
	save_to(FILE)


static func save_to(path: String) -> bool:
	var data: Dictionary = {"version": VERSION, "points": points, "numbers": numbers, "games": games, "badges": badges, "unknown_badges": _other_badges}
	data.merge(_strangers, true)
	return SaveFile.write(path, data)


## For tests, and for whoever wants to begin again.
static func forget() -> void:
	points = 0
	numbers = {}
	games = {}
	badges = []
	_other_badges = []
	_strangers = {}
	_tonight = 0
	_loaded = true


static func much(what: String) -> int:
	load_once()
	return numbers.get(what, 0) as int


static func add(what: String, count: int = 1) -> void:
	numbers[what] = much(what) + count


# ---- Levels -----------------------------------------------------------------------------------

## Points from this level to the next.
static func step_of(at_level: int) -> int:
	return mini(RULES.first_level + RULES.more_each * (at_level - 1), RULES.at_most)


## Vector2i(level, points on the way to the next one).
static func level_at(with_points: int) -> Vector2i:
	var at_level: int = 1
	var left: int = with_points
	while left >= step_of(at_level):
		left -= step_of(at_level)
		at_level += 1
	return Vector2i(at_level, left)


static func level() -> int:
	load_once()
	return level_at(points).x


static func title_of(at_level: int) -> String:
	return RULES.titles[mini((at_level - 1) / RULES.levels_a_title, RULES.titles.size() - 1)]


# ---- After a game -----------------------------------------------------------------------------

## `place` from 1, `crowd` how many played, `hard` how many hard CPUs were against us.
static func game_over(path: String, place: int, crowd: int, last_place: int, in_teams: bool, hard: int, with_friends: bool) -> News:
	load_once()
	var word: String = path.get_file().get_basename()
	var won: bool = place == 1 and crowd > 1
	var tally: Array = games.get(word, [0, 0])
	games[word] = [(tally[0] as int) + 1, (tally[1] as int) + int(won)]
	add("games")
	add("wins", int(won))
	add("second", int(place == 2 and crowd > 2 and not in_teams))
	add("last", int(place == last_place and crowd > 2 and not won and not in_teams))
	add("team_wins", int(won and in_teams))
	add("hard_wins", int(won and hard >= 3))
	add("full", int(crowd >= 8))
	add("friends", int(with_friends))
	add("dressed", int(won and Options.hat > 0 and Options.glasses > 0))
	numbers["row"] = much("row") + 1 if won else 0
	numbers["best_row"] = maxi(much("best_row"), much("row"))
	_tonight += 1
	numbers["tonight"] = maxi(much("tonight"), _tonight)
	return _news(RULES.for_a_game + (RULES.for_a_place[clampi(place - 1, 0, RULES.for_a_place.size() - 1)] if crowd > 1 else 0))


static func board_over(place: int, rounds: int, with_friends: bool) -> News:
	load_once()
	add("boards")
	add("board_wins", int(place == 1))
	add("friends", int(with_friends))
	return _news(RULES.for_a_round * rounds + (RULES.for_a_board_win if place == 1 else 0))


static func _news(more: int) -> News:
	var news := News.new()
	news.before = points
	news.points = more
	points += more
	for badge: String in BADGES:
		if not badges.has(badge) and _earned(badge):
			badges.append(badge)
			news.badges.append(badge)
	save()
	return news


static func _earned(badge: String) -> bool:
	return how_far(badge).x >= how_far(badge).y


## Vector2i(how many so far, how many it takes).
static func how_far(badge: String) -> Vector2i:
	match badge:
		"first": return Vector2i(much("games"), 1)
		"win": return Vector2i(much("wins"), 1)
		"three": return Vector2i(much("best_row"), 3)
		"ten_kinds": return Vector2i(games.values().filter(func(pair: Array) -> bool: return (pair[1] as int) > 0).size(), 10)
		"all_kinds": return Vector2i(Array(Lobby.GAME_PATHS).filter(func(path: String) -> bool: return games.has(path.get_file().get_basename())).size(), Lobby.GAME_PATHS.size())
		"team": return Vector2i(much("team_wins"), 1)
		"full": return Vector2i(much("full"), 1)
		"hard": return Vector2i(much("hard_wins"), 1)
		"friends": return Vector2i(much("friends"), 1)
		"second": return Vector2i(much("second"), 5)
		"last": return Vector2i(much("last"), 5)
		"marathon": return Vector2i(much("tonight"), 10)
		"board": return Vector2i(much("boards"), 1)
		"board_win": return Vector2i(much("board_wins"), 1)
		"trophies": return Vector2i(much("trophies"), 3)
		"dressed": return Vector2i(much("dressed"), 1)
	return Vector2i(0, 1)


static func picture_of(badge: String) -> Texture2D:
	return load("res://assets/icons/%s.png" % BADGES[badge][2]) as Texture2D


## The minigame somebody plays most, "" = none yet.
static func favourite() -> String:
	var best: String = ""
	for word: String in games:
		if best.is_empty() or (games[word][0] as int) > (games[best][0] as int):
			best = word
	return best
