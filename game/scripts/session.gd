class_name Session
extends RefCounted
## State that survives scene changes (lobby to arena): how many local players and their colours.
## Local only for now. Online, this becomes the host's player list.

const PALETTE: Array[Color] = [
	# The first four differ in brightness as well as hue, so they stay apart for colour-blind players.
	Color("f0483e"), Color("3fb4f2"), Color("ffbe2e"), Color("8a5be0"), Color("58c46a"), Color("ff86bd"),
	# Players 7 and 8 are the lightest and the darkest. Two spare ones, so there is something to swap to.
	Color("fbf7ef"), Color("34457f"), Color("ff7a1f"), Color("16b3a3"),
]
const SPAWNS: Array[Vector3] = [
	Vector3(-3.0, 0.1, 3.0), Vector3(3.0, 0.1, 3.0), Vector3(-3.0, 0.1, -1.0), Vector3(3.0, 0.1, -1.0),
	Vector3(-1.0, 0.1, 3.0), Vector3(1.0, 0.1, 3.0), Vector3(-1.0, 0.1, -1.0), Vector3(1.0, 0.1, -1.0),
]

## The longest name a player can have.
const NAME_LENGTH: int = 12

static var player_count: int = 2
## How many of the local players are computer-controlled. They always take the LAST seats. Online: Net.add_cpu().
static var bot_count: int = 0
## `-- --demo`: computer players on every seat, to watch or measure a game.
static var demo: bool = false
## `-- --levels=0,2,0,2`: a CPU level per seat, to measure them against each other.
static var seat_levels: Array[int] = []
static var color_indices: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7]
## Which character each local seat plays (index into AlienRig.KINDS).
static var character_indices: Array[int] = AlienRig.BY_SEAT.duplicate()
## The hat of each local seat (AlienHat.FILES, 0 = none).
static var hats: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
## The glasses of each local seat (AlienGlasses.FILES, 0 = none).
static var glasses: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
## Points each seat has won from minigames so far this session.
static var points: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
## Party mix: the minigames still to come, played one after another (empty = no mix running).
static var mix: Array[String] = []
static var mix_running: bool = false
static var _last_opener: String = ""


## Reads "--players=N" from the command line (after the `--` separator).
## Also reads "--bots=N": N computer players, plus one human (unless --players says otherwise).
static func load_cmdline() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--players="):
			player_count = clampi(int(arg.substr(10)), 1, PlayerInput.MAX_PLAYERS)
		elif arg.begins_with("--name="):  # for this run only
			Options.nick = clean_name(arg.substr(7))
		elif arg == "--demo":
			demo = true
		elif arg.begins_with("--levels="):
			seat_levels.clear()
			for piece: String in arg.substr(9).split(","):
				seat_levels.append(clampi(int(piece), 0, 2))
		elif arg.begins_with("--bots="):
			set_bots(int(arg.substr(7)))


## Play with `count` computer players and one human (0 = everyone is human).
static func set_bots(count: int) -> void:
	bot_count = clampi(count, 0, PlayerInput.MAX_PLAYERS - 1)
	if bot_count > 0:
		player_count = bot_count + 1


## `people` at this PC plus `cpus` computer players. Together 2 to 8.
static func set_players(people: int, cpus: int) -> void:
	people = clampi(people, 1, PlayerInput.MAX_PLAYERS)
	bot_count = clampi(cpus, 1 if people == 1 else 0, PlayerInput.MAX_PLAYERS - people)
	player_count = people + bot_count


static func human_count() -> int:
	return maxi(player_count - bot_count, 1)


## True for a seat the computer plays. Online the host may add some, and then this is true on every screen.
static func is_bot(seat: int) -> bool:
	if Net.mode != Net.Mode.LOCAL:
		return Net.is_cpu(seat)
	if demo:
		return true
	return bot_count > 0 and seat >= human_count() and seat < player_count


## 0 easy, 1 normal, 2 hard. Can change in the middle of a game (pause menu).
static func cpu_level(seat: int) -> int:
	return seat_levels[seat] if seat < seat_levels.size() else Options.cpu_level


## Only letters our font has, and no [ or ]: a name also stands in texts where those mean colour and size.
static func usable_letters(text: String) -> String:
	var font: Font = load("res://assets/fonts/fredoka_bold.tres")
	var fine: String = ""
	for letter: String in text.left(64):
		var code: int = letter.unicode_at(0)
		if code >= 32 and code != 127 and letter != "[" and letter != "]" and font.has_char(code):
			fine += letter
	return fine


## What somebody typed (or sent us) as a name we can show. "" = no name.
static func clean_name(text: String) -> String:
	var fine: String = usable_letters(text).strip_edges()
	while fine.contains("  "):
		fine = fine.replace("  ", " ")
	fine = fine.left(NAME_LENGTH).strip_edges()
	return "" if fine.to_lower() == "you" else fine  # "You" is what we call you ourselves: "You win!"


## The name you typed; else "You", "Player 2", "CPU" ... or the short forms "P2" / "CPU" for tight spots.
static func seat_name(seat: int, short: bool = false) -> String:
	if is_bot(seat) and Net.mode != Net.Mode.LOCAL:
		var cpus: Array[int] = Net.cpu_seats()
		return "CPU" if cpus.size() == 1 else "CPU %d" % (cpus.size() - cpus.find(seat))
	if is_bot(seat):
		return "CPU" if bot_count == 1 else "CPU %d" % (seat - human_count() + 1)
	if bot_count > 0 and human_count() == 1 and Net.mode == Net.Mode.LOCAL:
		return Options.nick if not Options.nick.is_empty() else "You"
	var typed: String = Net.name_of(seat)
	if not typed.is_empty():
		return typed
	return ("P%d" if short else "Player %d") % (seat + 1)


## Seat 0 looks the way its player chose in the menu; the others get what is left.
static func wear_own_look() -> void:
	if Options.alien >= 0:
		character_indices[0] = Options.alien
	hats[0] = Options.hat
	glasses[0] = Options.glasses
	if Options.color >= 0 and color_indices[0] != Options.color:
		var other: int = color_indices.find(Options.color)
		if other > 0:
			color_indices[other] = color_indices[0]
		color_indices[0] = Options.color


static func color_of(player: int) -> Color:
	return PALETTE[color_indices[player]]


## Moves a player to the next palette colour that nobody else is using.
static func cycle_color(player: int) -> void:
	var taken: Array[int] = []
	for other: int in player_count:
		if other != player:
			taken.append(color_indices[other])
	var next: int = color_indices[player]
	for step: int in PALETTE.size():
		next = (next + 1) % PALETTE.size()
		if not taken.has(next):
			break
	color_indices[player] = next


## Next character. Two players may share one: colour tells them apart.
static func cycle_character(player: int) -> void:
	character_indices[player] = (character_indices[player] + 1) % AlienRig.KINDS.size()


## Computer players come with a hat of their own.
static func hat_of(seat: int) -> int:
	return AlienHat.for_cpu(seat) if is_bot(seat) else hats[seat]


static func glasses_of(seat: int) -> int:
	return AlienGlasses.for_cpu(seat) if is_bot(seat) else glasses[seat]


## Adds a finished minigame's points to each seat's running total.
## `results` rows are [seat, score, rank, points].
static func add_points(results: Array) -> void:
	for row: Array in results:
		var seat: int = row[0]
		points[seat] += row[3] as int


static func reset_points() -> void:
	points = [0, 0, 0, 0, 0, 0, 0, 0]


## Start a party mix with fresh points: every game once, in a new order each time. Returns the first minigame's scene.
static func start_mix(paths: PackedStringArray) -> String:
	stop_mix()
	reset_points()
	mix.assign(shuffled(paths))
	mix_running = true
	_last_opener = mix[0]
	return mix.pop_front()


## Thrown through each other like cards, and never the same opener twice running.
static func shuffled(paths: PackedStringArray) -> Array[String]:
	var order: Array[String] = []
	order.assign(paths)
	order.shuffle()  # Fisher-Yates, from a new seed every time the game starts
	if order.size() > 1 and order[0] == _last_opener:
		order.push_back(order.pop_front() as String)
	return order


static func stop_mix() -> void:
	mix.clear()
	mix_running = false


## The seats with the most points (more than one means a tie).
static func leaders(from_seats: Array[int]) -> Array[int]:
	var best: Array[int] = []
	for seat: int in from_seats:
		if best.is_empty() or points[seat] > points[best[0]]:
			best = [seat]
		elif points[seat] == points[best[0]]:
			best.append(seat)
	return best
