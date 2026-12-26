class_name BoardGame
extends Minigame
## The rules every board shares (docs/design/02 and 03). A board itself is a small script on top of this:
## its size, its place and later its own trick (see big_little_house.gd).
##
## A round: roll the dice by jumping into them, look where the rocket parts are sold, everybody runs at the
## same time, STOP, the tile you stand on works, and then a minigame for marbles. That is another scene, so the
## board puts its numbers in BoardMatch and picks them up again. After the last minigame: the closing sale and the launch.
## The host decides everything; what others see comes out of collect_state() and is drawn by BoardShow on every machine.

enum Stage { ROLL, LOOK, RUN, STOP, NEXT, SALE, LAUNCH }
## What an event sounds and looks like (see BoardShow.play_event).
enum Kind { DIE, GOOD, BAD, PART, FLAG, INFO, PICK, SHIELD, CLOUD, SLAM, WAKE, DROP }
## What you can carry, one at a time. The umbrella works by itself.
enum Gadget { NONE, BANANA, MAGNET, CLOUD, SWAP, UMBRELLA }
## What the yellow tile does to the whole next round.
enum Twist { NONE, HALF_PRICE, RAIN, DOUBLE, CAT }

const GADGET_NAMES: PackedStringArray = ["", "Banana peel", "Magnet", "Rain cloud", "Swap", "Umbrella"]
const GADGET_HELP: PackedStringArray = ["", "drop it while you run, whoever steps on it slides two tiles", "6 marbles from whoever is closest", "rains 6 marbles out of the leader's pockets",
	"change places with whoever is closest", "it stops the next bad thing by itself"]
const TWIST_NAMES: PackedStringArray = ["", "Rocket parts at half price!", "It rains marbles!", "Double steps!", "The cat wakes up!"]
const START_MARBLES: int = 10
const PART_PRICE: int = 20
const GREEN: int = 6
const SPILL: int = 5
const RENT: int = 3
const FINDER: int = 4  # marbles for whoever stands on yellow, or on purple with their hands full
const MAGNET: int = 6
const CLOUD: int = 6
const CAT_SPILL: int = 8
const FARE: int = 5
## Without minigames (tests, measuring): everybody gets this instead, and duels are settled with a die.
const POCKET_MONEY: int = 8
const SECONDS: Dictionary[Stage, float] = {Stage.ROLL: 6.0, Stage.LOOK: 2.6, Stage.RUN: 15.0, Stage.STOP: 6.0, Stage.NEXT: 2.6, Stage.SALE: 6.5, Stage.LAUNCH: 7.0}
## Nobody has steps left: this is how long the shoving goes on.
const LAST_SHOVES: float = 5.0
const FLIGHT: float = 0.4  # a shove carries you one tile in this time
const SLIDE: float = 0.6  # a banana peel two
const RIDE: float = 1.3
const SAFE_AFTER_HIT: float = 1.0
const ROOM: float = 0.62  # how far from the middle of a tile you can stand
const SLACK: float = 0.15  # so nobody flickers between two tiles
const HOP: float = 7.6
const HOP_TO_DIE: float = 0.17
const MARBLES_AT_ONCE: int = 40
const INTRO_BETWEEN: float = 1.6  # back from a minigame
## The cat: her paw follows the leader, stands still for a moment and comes down.
const CAT_TIMES: Array[float] = [11.0, 5.2]  # seconds left in the run
const CAT_WARNS: float = 2.0
const CAT_HOLDS: float = 0.7
const CAT_REACH: float = 1.5
const CAT_RESTS: float = 0.9  # everybody sees the paw go up again
const LIFT: float = 3.6  # how high the winner hangs in the air

var path: BoardPath
var stage: Stage = Stage.ROLL
var stage_left: float = 0.0
var round_number: int = 1
var rounds: int = 6
var tile_of: Dictionary[int, int] = {}
var steps: Dictionary[int, int] = {}
var marbles: Dictionary[int, int] = {}
var parts: Dictionary[int, int] = {}
var dice: Dictionary[int, Vector2i] = {}  # 0 = still rolling
var flags: PackedInt32Array = []  # tile -> seat, -1 = nobody's
var stands: PackedInt32Array = []
var loose: Dictionary[int, PackedVector3Array] = {}  # marbles on the floor: [where they came from, where they lie]
var events: Array = []  # the last few things that happened: [number, seat, kind, words]

var gadgets: Dictionary[int, int] = {}
var bananas: Dictionary[int, int] = {}  # tile -> who dropped it
var twist: Twist = Twist.NONE
var twist_next: Twist = Twist.NONE
var cat_awake: bool = false
var cat_spot: Vector2 = Vector2.ZERO  # where the paw comes down
var cat_left: float = -1.0  # until it does; below 0 there is no paw
var riders: Dictionary[int, Vector2i] = {}  # in the robot vacuum: seat -> from this tile to that one
var next_game: String = ""  # its name, while everybody waits for it
var launched: int = -1  # who flies home
## Tests and measuring can do without minigames in between.
var with_minigames: bool = true

var _next_event: int = 1
var _next_marble: int = 1
var _resumed: bool = false  # back from a minigame
var _next_path: String = ""
var _rides: Dictionary[int, float] = {}  # seconds on the way
var _at_dock: Dictionary[int, float] = {}
var _cat_swipes: int = 0
var _cat_rest: float = 0.0
var _bought: Dictionary[int, bool] = {}
var _sold: Dictionary[int, bool] = {}  # tiles where somebody bought a part this round
var _came: Dictionary[int, float] = {}  # when somebody got to the tile they are on
var _flying: Dictionary[int, Vector2] = {}  # shoved: [to this tile, seconds left]
var _hop: Dictionary[int, float] = {}
var _clock: float = 0.0
var _done: int = 0  # how many parts of the STOP stage have happened
var _over: bool = false
var _show: BoardShow
var _plans: Dictionary[int, Dictionary] = {}
## Only for measuring with --demo.
var _count: Dictionary[String, int] = {"shoves": 0, "sold": 0, "rent": 0, "cat": 0, "gadgets": 0, "bananas": 0, "rides": 0, "duels": 0}


# ---- A board fills these in -------------------------------------------------------------------

## Columns (odd) and rows of tiles for this many players: 20, 26 or 32 tiles. Small enough that people meet.
func board_size() -> Vector2i:
	return size_for(crowd)


static func size_for(players: int) -> Vector2i:
	return Vector2i(7, 5) if players <= 4 else Vector2i(9, 6) if players <= 6 else Vector2i(11, 7)


## The place: rooms, furniture. The tiles are drawn already.
func build_place() -> void:
	pass


# ---- Minigame ---------------------------------------------------------------------------------

func duration() -> float:
	return NO_LIMIT


func rules() -> String:
	return "Roll, then run! 20 marbles buy a rocket part.\nWhen it says STOP, don't stand on red. Then a minigame for marbles. Most rocket parts wins."


func is_board() -> bool:
	return true


func intro_text() -> String:
	if not _resumed:
		return super()
	return "ROUND %d" % round_number if round_number <= rounds else "CLOSING SALE"


func wants_guide() -> bool:
	return super() and not _resumed


func pause_choices() -> Array:
	return [["End this board game", _to_lobby]] if home() == LOBBY_PATH else []


func controls() -> Array:
	return [["jump", "Roll the dice"], ["move", "Run"], ["shove", "Shove one tile"], ["lunge", "Dive"], ["grab", "Use your gadget"]]


## Only the buttons that do something now.
func _all_controls() -> Array:
	if phase != Phase.PLAYING:
		return super()
	match stage:
		Stage.ROLL:
			return [["jump", "Jump into the dice"]]
		Stage.RUN:
			var list: Array = [["move", "Run"], ["shove", "Shove one tile"], ["jump", "Jump"], ["lunge", "Dive"], ["block", "Block"]]
			var mine: int = gadgets.get(Net.local_seat(), Gadget.NONE)
			if mine != Gadget.NONE and mine != Gadget.UMBRELLA:
				list.append(["grab", GADGET_NAMES[mine] + "!"])
			return list
	return []


## The camera already needs to know how big the board is, so the path comes right after the players.
func _find_players() -> void:
	super()
	if OS.get_cmdline_user_args().has("--no-minigames"):
		with_minigames = false
	_resumed = BoardMatch.running and BoardMatch.board == scene_file_path and BoardMatch.size != Vector2i.ZERO
	if not _resumed:
		BoardMatch.start(scene_file_path, board_size())
	path = BoardPath.new(BoardMatch.size.x, BoardMatch.size.y)
	rounds = Options.rounds
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--rounds="):  # testing
			rounds = maxi(int(arg.substr(9)), 1)


## Everybody begins where they were, or side by side in the row nearest the camera.
func spawn_points() -> Array[Vector3]:
	var spots: Array[Vector3] = []
	var before: Dictionary = BoardMatch.saved.get("tile_of", {})
	for slot: int in crowd:
		var seat: int = _playing[slot] if slot < _playing.size() else -1
		spots.append(path.middle(before.get(seat, _start_tile(slot)) as int) + Vector3.UP * 0.1)
	return spots


## 0, 1, -1, 2, -2 ...
func _start_tile(slot: int) -> int:
	return start_tile(path, slot)


static func start_tile(loop: BoardPath, slot: int) -> int:
	return loop.on_loop((slot + 1) / 2 * (1 if slot % 2 == 1 else -1))


func room_size() -> float:
	return room_for(path.columns)


static func room_for(columns: int) -> float:
	return [1.0, 1.15, 1.4][(columns - 7) / 2]


func camera_target() -> Vector3:
	return view_of(path.columns)[1]


func camera_from() -> Vector3:
	return view_of(path.columns)[0]


## Where the camera of a board stands, and what it looks at.
static func view_of(columns: int) -> Array[Vector3]:
	var away: float = 5.0 + 1.1 * float(columns) * BoardPath.PITCH
	var target := Vector3(-0.045 * away, 0.0, 0.0)
	return [target + Vector3(0.0, 0.8, 0.6) * away, target]


func build_world() -> void:
	flags.resize(path.size())
	flags.fill(-1)
	_lay_floor()
	build_place()
	_show = BoardShow.new()
	_show.game = self
	add_child(_show)


## What everybody walks on. Its top is at 0; the tiles are drawn just below it (see BoardShow.TOP).
func _lay_floor() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(path.half_x() * 2.0 + 6.0, 1.0, path.half_z() * 2.0 + 6.0)
	shape.shape = box
	shape.position.y = -0.5
	body.add_child(shape)
	add_child(body)


func on_aliens_ready() -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		tile_of[seat] = _start_tile(slot_of(seat))
		steps[seat] = 0
		marbles[seat] = START_MARBLES
		parts[seat] = 0
		gadgets[seat] = Gadget.NONE
		dice[seat] = Vector2i.ZERO
		_came[seat] = 0.0
		alien.safe_after_hit = SAFE_AFTER_HIT
		alien.collision_mask = 1  # only the floor: the path is narrow, and whoever stands still must not be a wall
		if is_authority():
			alien.was_shoved.connect(_on_shoved)
			alien.pressed.connect(_on_pressed)
			alien.grab_pressed.connect(func(who: Alien) -> void: use_gadget(who.player_index))
	if _resumed and is_authority():
		_restore()
		time_left = INTRO_BETWEEN
	_show.setup()


func on_playing_started() -> void:
	if stands.is_empty():
		for index: int in (1 if crowd <= 4 else 2):
			stands.append(-1)
			_move_stand(index)
	_enter(Stage.ROLL if round_number <= rounds else Stage.SALE)
	if _resumed and is_authority():
		for duel: Array in BoardMatch.settled:
			if marbles.has(duel[0]):
				tell(duel[0] as int, Kind.GOOD if (duel[1] as int) > 0 else Kind.BAD, "Duel: %+d" % (duel[1] as int))
		BoardMatch.settled.clear()


## Off to a minigame: what has to be remembered goes into BoardMatch.
func save_match() -> void:
	BoardMatch.saved = {"round": round_number + 1, "rounds": rounds, "tile_of": tile_of.duplicate(), "marbles": marbles.duplicate(), "parts": parts.duplicate(),
			"gadgets": gadgets.duplicate(), "bananas": bananas.duplicate(), "flags": flags.duplicate(), "stands": stands.duplicate(),
			"loose": loose.duplicate(), "twist": twist_next, "count": _count.duplicate()}
	BoardMatch.double_pay = round_number >= rounds


## And back. Whoever left in the meantime is simply not there any more.
func _restore() -> void:
	var saved: Dictionary = BoardMatch.saved
	round_number = saved["round"]
	rounds = saved["rounds"]
	for seat: int in seats():
		for pair: Array in [[tile_of, "tile_of"], [marbles, "marbles"], [parts, "parts"], [gadgets, "gadgets"]]:
			var before: Dictionary = saved[pair[1]]
			if before.has(seat):
				(pair[0] as Dictionary)[seat] = before[seat]
	bananas.assign(saved["bananas"] as Dictionary)
	flags = saved["flags"]
	for tile: int in flags.size():
		if not marbles.has(flags[tile]):  # whoever planted it has gone home
			flags[tile] = -1
	stands = saved["stands"]
	loose.assign(saved["loose"] as Dictionary)
	for id: int in loose:
		_next_marble = maxi(_next_marble, id + 1)
	twist = saved["twist"]
	_count.assign(saved["count"] as Dictionary)


func rounds_played() -> int:
	return rounds


func scores() -> Dictionary:
	var result: Dictionary = {}
	for seat: int in seats():
		result[seat] = float(parts[seat] * 1000 + marbles[seat])
	if Session.demo:
		print("BOARD ", JSON.stringify({"parts": parts, "marbles": marbles, "count": _count, "gadgets": gadgets}))
	return result


func is_over() -> bool:
	return _over


func clock_text() -> String:
	return str(maxi(ceili(stage_left), 0)) if stage == Stage.RUN else ""


func shout() -> String:
	match stage:
		Stage.LOOK:
			return "LAST ROUND!" if round_number == rounds else ""
		Stage.RUN:
			if stage_left > SECONDS[Stage.RUN] - 0.8:
				return "RUN!"
			return str(ceili(stage_left)) if stage_left <= 3.0 else ""
		Stage.STOP:
			return "STOP!" if stage_left > SECONDS[Stage.STOP] - 0.9 else ""
		Stage.LAUNCH:
			return "LIFT-OFF!" if stage_left < 4.2 and stage_left > 2.6 else ""
	return ""


## The board game is over, or somebody ended it: home. (To a minigame it goes with _leave_for.)
func _next_scene() -> String:
	BoardMatch.stop()
	return home()


func _results_text() -> String:
	var text: String = "[table=%d]" % (ceili(float(results.size()) / 2.0) if results.size() > 4 else results.size())
	for row: Array in results:
		var seat: int = row[0]
		text += "[cell padding=24,2,24,2][center][b]%s  [color=#%s]●[/color] %s[/b]\n%s, %s[/center][/cell]" % [
				ORDINALS[clampi((row[2] as int) - 1, 0, ORDINALS.size() - 1)], seat_color(seat).lightened(0.15).to_html(false),
				Session.seat_name(seat), many(parts[seat], "part"), many(marbles[seat], "marble")]
	return text + "[/table]"


static func many(count: int, thing: String) -> String:
	return "%d %s%s" % [count, thing, "" if count == 1 else "s"]


# ---- The round (host) -------------------------------------------------------------------------

func tick_host(delta: float) -> void:
	if Net.mode == Net.Mode.HOST and seats().size() < 2 and stage != Stage.LAUNCH:
		_to_lobby()  # everybody else has gone
		return
	_clock += delta
	stage_left -= delta
	for alien: Alien in net_world.alien_list():
		if stage == Stage.LAUNCH:
			break
		if _rides.has(alien.player_index):
			_ride(alien, delta)
		elif _flying.has(alien.player_index):
			_fly(alien, delta)
		else:
			_keep_on_path(alien, delta)
	_make_room(delta)
	match stage:
		Stage.ROLL:
			_tick_roll(delta)
		Stage.LOOK:
			if stage_left <= 0.0:
				_enter(Stage.RUN)
		Stage.RUN:
			_tick_run(delta)
		Stage.STOP:
			_tick_stop()
		Stage.NEXT:
			if stage_left <= 0.0:
				_leave_for(_next_path)
		Stage.SALE:
			_tick_sale()
		Stage.LAUNCH:
			_tick_launch()


func _enter(next: Stage) -> void:
	stage = next
	stage_left = SECONDS[next]
	_done = 0
	_set_all_frozen(next != Stage.RUN)
	match next:
		Stage.ROLL:
			_hop.clear()
			_bought.clear()
			_sold.clear()
			for seat: int in seats():
				dice[seat] = Vector2i.ZERO
				steps[seat] = 0
			_help_the_last()
		Stage.LOOK:
			cat_awake = round_number % 2 == 0 or twist == Twist.CAT
			_cat_swipes = 0
			_cat_rest = 0.0
			cat_left = -1.0
			if cat_awake and not seats().is_empty():
				tell(hunted(), Kind.WAKE, "The cat smells your parts!")
		Stage.RUN:
			_plans.clear()
			_at_dock.clear()
			if twist == Twist.RAIN:
				for count: int in 10 + 2 * crowd:
					var tile: int = randi() % path.size()
					_drop_marble(path.middle(tile) + Vector3.UP * 6.0, tile)
		Stage.STOP:
			cat_left = -1.0
			cat_awake = false
		Stage.NEXT:
			_next_path = BoardMatch.pick_game()
			Net.prepare_everywhere(_next_path)
			next_game = Lobby.GAME_NAMES[Lobby.GAME_PATHS.find(_next_path)]
		Stage.LAUNCH:
			_line_up()


func _on_pressed(alien: Alien, action: String) -> void:
	if phase == Phase.PLAYING and stage == Stage.ROLL and action == "jump" and alien.is_on_ground() \
			and not _hop.has(alien.player_index) and dice[alien.player_index].y == 0:
		alien.launch(HOP)
		_hop[alien.player_index] = HOP_TO_DIE


func _tick_roll(delta: float) -> void:
	var all: bool = true
	for seat: int in seats():
		if _hop.has(seat):
			_hop[seat] -= delta
			if _hop[seat] <= 0.0 and _hop[seat] + delta > 0.0:
				_stop_die(seat)
			if _hop[seat] < -0.25:
				_hop.erase(seat)
		if stage_left <= 0.0:
			while dice[seat].y == 0:
				_stop_die(seat)
		all = all and dice[seat].y > 0
	if all:
		_enter(Stage.LOOK)


func _stop_die(seat: int) -> void:
	var number: int = randi_range(1, 6)
	if dice[seat].x == 0:
		dice[seat] = Vector2i(number, 0)
	elif dice[seat].y == 0:
		dice[seat].y = number
		steps[seat] = (dice[seat].x + number) * (2 if twist == Twist.DOUBLE else 1)
	tell(seat, Kind.DIE, "")


func _tick_run(delta: float) -> void:
	var walking: bool = false
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		walking = walking or steps[seat] > 0 and not _is_content(seat) or _flying.has(seat) or _rides.has(seat)
		if alien.is_stunned():
			continue
		if stands.has(tile_of[seat]) and marbles[seat] >= price() and not _bought.has(seat):
			_bought[seat] = true
			_sold[tile_of[seat]] = true
			_buy(seat)
		for id: int in loose.keys():
			if ((loose[id][1] - alien.global_position) * Vector3(1.0, 0.0, 1.0)).length() < 0.8:
				loose.erase(id)
				marbles[seat] += 1
				tell(seat, Kind.PICK, "+1")
	if not walking:
		stage_left = minf(stage_left, LAST_SHOVES)
	if cat_awake:
		_tick_cat(delta)
	if stage_left <= 0.0:
		for seat: int in _rides.keys():
			_arrive(seat)
		while not _flying.is_empty():  # a landing can end on a banana peel
			_land(_flying.keys()[0])
		_enter(Stage.STOP)


## A computer player who stands where it wants to stand. Nobody has to wait for that one.
func _is_content(seat: int) -> bool:
	return Session.is_bot(seat) and _plans.has(seat) and (_plans[seat]["route"] as Array).is_empty()


## What a rocket part costs this round.
func price() -> int:
	return PART_PRICE / 2 if twist == Twist.HALF_PRICE and stage != Stage.SALE else PART_PRICE


func _buy(seat: int) -> void:
	marbles[seat] -= price()
	parts[seat] += 1
	_count["sold"] += 1
	tell(seat, Kind.PART, "ROCKET PART!")


## The tiles work one kind after another, so everybody can follow what happens to whom.
func _tick_stop() -> void:
	var passed: float = SECONDS[Stage.STOP] - stage_left
	var beats: Array = [[1.0, _pay_greens], [1.7, _hurt_reds], [2.5, _purple_and_yellow], [3.4, _duels], [4.3, _plant_flags], [5.2, _end_round]]
	if _done < beats.size() and passed >= (beats[_done][0] as float):
		_done += 1
		(beats[_done - 1][1] as Callable).call()
	if stage_left > 0.0:
		return
	if with_minigames:
		_enter(Stage.NEXT)
		return
	round_number += 1
	twist = twist_next
	twist_next = Twist.NONE
	_enter(Stage.ROLL if round_number <= rounds else Stage.SALE)


func _leave_for(minigame: String) -> void:
	if _leaving:
		return
	_leaving = true
	save_match()
	Net.change_scene_everywhere(minigame)


func _on_color(color: String) -> Array[int]:
	var here: Array[int] = []
	for seat: int in seats():
		if path.colors[tile_of[seat]] == color:
			here.append(seat)
	return here


func _pay_greens() -> void:
	for seat: int in _on_color("g"):
		marbles[seat] += GREEN
		tell(seat, Kind.GOOD, "+%d" % GREEN)


func _hurt_reds() -> void:
	for seat: int in _on_color("r"):
		if _shielded(seat):
			continue
		_spill(seat, SPILL, "OUCH!")
		_tumble(alien_of(seat))


## Marbles you lose lie on the floor, for whoever runs over them.
func _spill(seat: int, most: int, words: String) -> void:
	var lost: int = mini(most, marbles[seat])
	marbles[seat] -= lost
	tell(seat, Kind.BAD, "%s -%d" % [words, lost])
	for index: int in lost:
		_drop_marble(alien_of(seat).global_position, tile_of[seat])


func _tumble(alien: Alien) -> void:
	alien._safe_left = 0.0
	alien.receive_shove(Vector3.ZERO)


## An umbrella stops one bad thing, then it is gone.
func _shielded(seat: int) -> bool:
	if gadgets.get(seat, Gadget.NONE) != Gadget.UMBRELLA:
		return false
	gadgets[seat] = Gadget.NONE
	tell(seat, Kind.SHIELD, "Umbrella!")
	return true


## Marbles you lose really roll over the floor, up to two tiles away.
func _drop_marble(from: Vector3, tile: int) -> void:
	if loose.size() >= MARBLES_AT_ONCE:
		return
	var way: int = [-2, -1, -1, 0, 1, 1, 2][randi() % 7]
	var lie: Vector3 = path.middle(tile + way) + Vector3(randf_range(-0.7, 0.7), 0.0, randf_range(-0.7, 0.7))
	loose[_next_marble] = PackedVector3Array([from + Vector3.UP, lie])
	_next_marble += 1


func _purple_and_yellow() -> void:
	for seat: int in _on_color("p"):
		if gadgets[seat] == Gadget.NONE:
			_give_gadget(seat)
		else:
			marbles[seat] += FINDER
			tell(seat, Kind.GOOD, "Hands full: +%d" % FINDER)
	for seat: int in _on_color("y"):
		marbles[seat] += FINDER
		if round_number >= rounds:
			tell(seat, Kind.GOOD, "+%d" % FINDER)
			continue
		twist_next = [Twist.HALF_PRICE, Twist.RAIN, Twist.DOUBLE, Twist.CAT if (round_number + 1) % 2 == 1 else Twist.RAIN].pick_random() as Twist
		tell(seat, Kind.INFO, "Next round:\n%s" % TWIST_NAMES[twist_next])


func _give_gadget(seat: int) -> void:
	gadgets[seat] = randi_range(Gadget.BANANA, Gadget.UMBRELLA)
	tell(seat, Kind.GOOD, GADGET_NAMES[gadgets[seat]] + "!")


## From the second round whoever is last gets a gadget, with five or more players the last two.
func _help_the_last() -> void:
	if round_number < 2 or crowd < 3:
		return
	var order: Array[int] = standing()
	order.reverse()
	for seat: int in order.slice(0, 1 if crowd <= 4 else 2):
		if gadgets[seat] == Gadget.NONE:
			_give_gadget(seat)


## The seats, whoever is winning first.
func standing() -> Array[int]:
	var order: Array[int] = seats()
	order.sort_custom(func(a: int, b: int) -> bool:
		return parts[a] * 1000 + marbles[a] > parts[b] * 1000 + marbles[b])
	return order


## Whoever is in first place, not counting `but`. -1 when there is nobody else.
func leader(but: int = -1) -> int:
	for seat: int in standing():
		if seat != but:
			return seat
	return -1


func hunted() -> int:
	return leader()


func _put(seat: int, tile: int) -> void:
	tile_of[seat] = tile
	_came[seat] = _clock
	_plans.erase(seat)
	var alien: Alien = alien_of(seat)
	alien.global_position = path.middle(tile) + Vector3.UP * 0.6
	alien.velocity = Vector3.ZERO
	alien.reset_physics_interpolation()


## Against whoever is winning. The next minigame decides: the better place takes 8 marbles from the other.
func _duels() -> void:
	for seat: int in _on_color("b"):
		var rival: int = leader(seat)
		if rival < 0 or BoardMatch.duels.has(Vector2i(rival, seat)):  # those two already have one
			continue
		_count["duels"] += 1
		if with_minigames:
			BoardMatch.duels.append(Vector2i(seat, rival))
			tell(seat, Kind.INFO, "Duel with %s!" % Session.seat_name(rival, true))
			tell(rival, Kind.INFO, "Duel with %s!" % Session.seat_name(seat, true))
			continue
		var winner: int = [seat, rival].pick_random()
		var loser: int = rival if winner == seat else seat
		var taken: int = mini(BoardMatch.DUEL, marbles[loser])
		marbles[loser] -= taken
		marbles[winner] += taken
		tell(winner, Kind.GOOD, "Duel: +%d" % taken)
		tell(loser, Kind.BAD, "Duel: -%d" % taken)


## The tile is yours. More than one on it? Whoever came last takes it. Everybody else pays its owner.
func _plant_flags() -> void:
	var newest: Dictionary[int, int] = {}
	for seat: int in seats():
		var tile: int = tile_of[seat]
		var owner_seat: int = flags[tile]
		if owner_seat >= 0 and owner_seat != seat and alien_of(owner_seat) != null and marbles[seat] > 0 and not _shielded(seat):
			var rent: int = mini(RENT, marbles[seat])
			marbles[seat] -= rent
			marbles[owner_seat] += rent
			_count["rent"] += 1
			tell(seat, Kind.BAD, "-%d rent" % rent)
			tell(owner_seat, Kind.GOOD, "+%d" % rent)
		if not newest.has(tile) or _came[seat] > _came[newest[tile]]:
			newest[tile] = seat
	for tile: int in newest:
		if flags[tile] != newest[tile]:
			flags[tile] = newest[tile]
			tell(newest[tile], Kind.FLAG, "")


func _end_round() -> void:
	for index: int in stands.size():
		if _sold.has(stands[index]):
			_move_stand(index)
	if with_minigames:
		return
	var pay: int = POCKET_MONEY * (2 if round_number == rounds else 1)
	for seat: int in seats():
		marbles[seat] += pay
		tell(seat, Kind.GOOD, "+%d" % pay)


## Somewhere nobody is close to, and not where it was.
func _move_stand(index: int) -> void:
	var free: Array[int] = []
	for far: int in [3, 2, 1, 0]:
		for tile: int in path.size():
			var near: bool = false
			for seat: int in tile_of:
				near = near or path.gap(tile, tile_of[seat]) < far
			for stand: int in stands:
				near = near or (stand >= 0 and path.gap(tile, stand) < 4)
			if not near:
				free.append(tile)
		if not free.is_empty():
			break
	stands[index] = free[randi() % free.size()] if not free.is_empty() else path.on_loop(stands[index] + path.size() / 2)


## One more part for everybody who can pay, then one for the most flags.
func _tick_sale() -> void:
	var passed: float = SECONDS[Stage.SALE] - stage_left
	if _done == 0 and passed > 1.2:
		_done = 1
		for seat: int in seats():
			if marbles[seat] >= PART_PRICE:
				_buy(seat)
	elif _done == 1 and passed > 3.6:
		_done = 2
		var most: int = 0
		for seat: int in seats():
			most = maxi(most, flags.count(seat))
		for seat: int in seats():
			if flags.count(seat) == most and most > 0:
				parts[seat] += 1
				tell(seat, Kind.PART, "Most flags: +1 part")
	elif stage_left <= 0.0:
		_enter(Stage.LAUNCH)


# ---- The end: everybody has a rocket, one of them flies (host) --------------------------------

func _line_up() -> void:
	launched = leader()
	var slot: int = 0
	for seat: int in seats():
		_put(seat, _start_tile(slot))
		alien_of(seat).set_facing(Vector3.BACK)
		slot += 1


func _tick_launch() -> void:
	_hold_winner()
	if stage_left <= 0.0:
		_over = true


## The winner sits on the nose of their rocket, also while the results are on the screen.
func _hold_winner() -> void:
	var alien: Alien = alien_of(launched)
	if alien == null:
		return
	alien.steered = true
	alien.global_position = path.middle(tile_of[launched]) + Vector3.UP * lift()


## How high the winning rocket is. The others only cough.
func lift() -> float:
	var flown: float = SECONDS[Stage.LAUNCH] - 2.8 - stage_left
	return LIFT * ease(clampf(flown / 2.4, 0.0, 1.0), -2.2) + (0.12 * sin(flown * 3.0) if flown > 2.4 else 0.0)


func _physics_process(delta: float) -> void:
	super(delta)
	if phase == Phase.FINISHED and stage == Stage.LAUNCH:
		stage_left -= delta
		if is_authority():
			_hold_winner()


# ---- Gadgets (host) ---------------------------------------------------------------------------

func use_gadget(seat: int) -> void:
	if phase != Phase.PLAYING or stage != Stage.RUN or _rides.has(seat) or _flying.has(seat):
		return
	var rival: int = nearest_rival(seat)
	match gadgets[seat]:
		Gadget.BANANA:
			bananas[tile_of[seat]] = seat
			tell(seat, Kind.DROP, "")
		Gadget.MAGNET:
			if rival < 0:
				return
			if not _shielded(rival):
				var pulled: int = mini(MAGNET, marbles[rival])
				marbles[rival] -= pulled
				marbles[seat] += pulled
				tell(rival, Kind.BAD, "Magnet! -%d" % pulled)
				tell(seat, Kind.GOOD, "+%d" % pulled)
		Gadget.CLOUD:
			var first: int = leader(seat)
			if first < 0:
				return
			tell(first, Kind.CLOUD, "")
			if not _shielded(first):
				_spill(first, CLOUD, "Rain!")
		Gadget.SWAP:
			if rival < 0 or _rides.has(rival) or _flying.has(rival):
				return
			if not _shielded(rival):
				var here: int = tile_of[seat]
				_put(seat, tile_of[rival])
				_put(rival, here)
				tell(seat, Kind.INFO, "Swap!")
				tell(rival, Kind.INFO, "Swap!")
		_:
			return
	gadgets[seat] = Gadget.NONE
	_count["gadgets"] += 1


## The closest other alien along the path.
func nearest_rival(seat: int) -> int:
	var best: int = -1
	for other: int in seats():
		if other != seat and (best < 0 or path.gap(tile_of[other], tile_of[seat]) < path.gap(tile_of[best], tile_of[seat])):
			best = other
	return best


## Somebody comes onto a tile with a peel on it: two tiles further, whether they want to or not. Yours lets you pass.
func _step_on(seat: int, way: int) -> void:
	var tile: int = tile_of[seat]
	var alien: Alien = alien_of(seat)
	if not bananas.has(tile) or bananas[tile] == seat or alien == null or alien.is_dodging() or alien.global_position.y > 0.5:
		return
	bananas.erase(tile)
	if _shielded(seat):
		return
	_tumble(alien)
	_count["bananas"] += 1
	tell(seat, Kind.BAD, "Whoops!")
	_flying[seat] = Vector2(float(path.on_loop(tile + 2 * way)), SLIDE)


# ---- The robot vacuum (host) ------------------------------------------------------------------

## Pushing against the inside of a dock for a moment gets you in.
func _try_ride(alien: Alien, at: Vector3, delta: float) -> void:
	var seat: int = alien.player_index
	var tile: int = tile_of[seat]
	var inward: Vector3 = -path.outward(tile)
	var stick := Vector3(alien.stick().x, 0.0, alien.stick().y)
	if not path.docks.has(tile) or at.dot(inward) < ROOM - 0.12 or stick.dot(inward) < 0.6 or steps[seat] < 1:
		_at_dock.erase(seat)
		return
	_at_dock[seat] = (_at_dock.get(seat, 0.0) as float) + delta
	if _at_dock[seat] < 0.18:
		return
	_at_dock[seat] = -1.0
	if marbles[seat] < FARE:
		tell(seat, Kind.INFO, "%d marbles, please" % FARE)
		return
	marbles[seat] -= FARE
	steps[seat] -= 1
	tell(seat, Kind.INFO, "-%d" % FARE)
	riders[seat] = Vector2i(tile, path.other_dock(tile))
	_rides[seat] = 0.0
	_count["rides"] += 1
	alien.steered = true
	alien._safe_left = RIDE + 0.1


func _ride(alien: Alien, delta: float) -> void:
	var seat: int = alien.player_index
	_rides[seat] += delta
	var way: Vector2i = riders[seat]
	var done: float = smoothstep(0.0, 1.0, _rides[seat] / RIDE)
	alien.global_position = path.middle(way.x).lerp(path.middle(way.y), done) + Vector3.UP * 0.5
	alien.set_facing(path.middle(way.y) - path.middle(way.x))
	if _rides[seat] >= RIDE:
		_arrive(seat)


func _arrive(seat: int) -> void:
	tile_of[seat] = riders[seat].y
	_came[seat] = _clock
	riders.erase(seat)
	_rides.erase(seat)
	_plans.erase(seat)
	var alien: Alien = alien_of(seat)
	if alien != null:
		alien.steered = false
		alien._safe_left = 0.0  # time stands still for whoever is steered
		alien.velocity = Vector3.ZERO
		alien.global_position = path.middle(tile_of[seat]) + Vector3.UP * 0.2


# ---- The cat (host) ---------------------------------------------------------------------------

## Twice in a run her paw looks for whoever is winning. Whoever stands close by has a problem as well.
func _tick_cat(delta: float) -> void:
	if cat_left < 0.0:
		_cat_rest -= delta
		if _cat_rest <= 0.0 and _cat_swipes < CAT_TIMES.size() and stage_left <= CAT_TIMES[_cat_swipes]:
			var prey: Alien = alien_of(hunted())
			if prey == null:
				return
			_cat_swipes += 1
			cat_left = CAT_WARNS
			cat_spot = Vector2(prey.global_position.x, prey.global_position.z)
		return
	cat_left -= delta
	if cat_left > CAT_HOLDS:
		var prey: Alien = alien_of(hunted())
		if prey != null:
			cat_spot = cat_spot.move_toward(Vector2(prey.global_position.x, prey.global_position.z), 6.0 * delta)
	elif cat_left <= 0.0:
		cat_left = -1.0
		_cat_rest = CAT_RESTS
		_slam()


func _slam() -> void:
	tell(hunted(), Kind.SLAM, "")
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		var away: Vector2 = Vector2(alien.global_position.x, alien.global_position.z) - cat_spot
		if away.length() > CAT_REACH or alien.global_position.y > 0.6 or alien.is_dodging() or alien.is_blocking() or _rides.has(seat):
			continue
		if _shielded(seat):
			continue
		_count["cat"] += 1
		_spill(seat, CAT_SPILL, "The cat!")
		var tile: int = tile_of[seat]
		var ahead: Vector3 = path.toward(tile, 1)
		var way: int = 1 if away.dot(Vector2(ahead.x, ahead.z)) >= 0.0 else -1
		_tumble(alien)
		_flying[seat] = Vector2(float(path.on_loop(tile + way)), FLIGHT)


## Something everybody should see over somebody's head. Every machine plays it once.
func tell(seat: int, kind: Kind, words: String) -> void:
	events.append([_next_event, seat, kind, words])
	_next_event += 1
	if events.size() > 24:
		events.pop_front()


# ---- Staying on the path (host) ---------------------------------------------------------------

## There are no real walls: you can step onto the next tile while you have steps, and no further.
func _keep_on_path(alien: Alien, delta: float) -> void:
	var seat: int = alien.player_index
	var tile: int = tile_of[seat]
	var middle: Vector3 = path.middle(tile)
	var at: Vector3 = alien.global_position - middle
	var low := Vector2(-ROOM, -ROOM)
	var high := Vector2(ROOM, ROOM)
	if stage == Stage.RUN and steps[seat] > 0:
		for way: int in [1, -1]:
			var toward: Vector3 = path.toward(tile, way)
			if at.dot(toward) > BoardPath.HALF + SLACK:
				steps[seat] -= 1
				tile_of[seat] = path.on_loop(tile + way)
				_came[seat] = _clock
				_step_on(seat, way)
				return
			var reach: Vector2 = Vector2(toward.x, toward.z) * (BoardPath.HALF + 0.4)
			low = low.min(reach)
			high = high.max(reach)
		if path.docks.has(tile):
			_try_ride(alien, at, delta)
			if _rides.has(seat):
				return
	var held := Vector3(clampf(at.x, low.x, high.x), at.y, clampf(at.z, low.y, high.y))
	if held.is_equal_approx(at):
		return
	if (at.x - held.x) * alien.velocity.x > 0.0:
		alien.velocity.x = 0.0
	if (at.z - held.z) * alien.velocity.z > 0.0:
		alien.velocity.z = 0.0
	alien.global_position = alien.global_position.move_toward(middle + held, 9.0 * delta)


## You can run past each other, but nobody stays standing inside somebody else.
func _make_room(delta: float) -> void:
	var list: Array[Alien] = net_world.alien_list()
	for a: int in list.size():
		for b: int in range(a + 1, list.size()):
			var gap: Vector3 = (list[b].global_position - list[a].global_position) * Vector3(1.0, 0.0, 1.0)
			var wide: float = gap.length()
			if wide > 0.86 or list[a].steered or list[b].steered:
				continue
			var way: Vector3 = gap / wide if wide > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, float(a + b))
			var push: Vector3 = way * minf(0.86 - wide, 2.2 * delta) * 0.5
			list[a].global_position -= push
			list[b].global_position += push


func _on_shoved(alien: Alien) -> void:
	if phase != Phase.PLAYING or stage != Stage.RUN:
		return
	var seat: int = alien.player_index
	var tile: int = tile_of[seat]
	var forward: bool = alien.velocity.dot(path.toward(tile, 1)) >= alien.velocity.dot(path.toward(tile, -1))
	_flying[seat] = Vector2(float(path.on_loop(tile + (1 if forward else -1))), FLIGHT)
	_plans.erase(seat)
	_count["shoves"] += 1


func _fly(alien: Alien, delta: float) -> void:
	var flight: Vector2 = _flying[alien.player_index]
	flight.y -= delta
	_flying[alien.player_index] = flight
	var offset: Vector3 = path.middle(int(flight.x)) - alien.global_position
	var speed: Vector3 = (offset * Vector3(1.0, 0.0, 1.0) / maxf(flight.y, 0.05)).limit_length(9.0)
	alien.velocity = Vector3(speed.x, alien.velocity.y, speed.z)
	if flight.y <= 0.0:
		_land(alien.player_index)


func _land(seat: int) -> void:
	var way: int = 1 if path.on_loop(int(_flying[seat].x) - tile_of[seat]) <= path.size() / 2 else -1
	tile_of[seat] = int(_flying[seat].x)
	_came[seat] = _clock
	_flying.erase(seat)
	_plans.erase(seat)
	_step_on(seat, way)


# ---- Computer players -------------------------------------------------------------------------

func bot_think(bot: Bot, alien: Alien, delta: float) -> void:
	if phase != Phase.PLAYING:
		return
	var seat: int = alien.player_index
	if stage == Stage.ROLL:
		if randf() < 1.3 * delta:
			alien.queue_action("jump")
		return
	if stage != Stage.RUN or not tile_of.has(seat):
		return
	bot.effort = bot.by_level(0.8, 0.92, 1.0)
	if not _plans.has(seat):
		_plans[seat] = _make_plan(bot, seat)
	var plan: Dictionary = _plans[seat]
	var route: Array[int] = plan["route"]
	plan["wait"] = (plan["wait"] as float) - delta
	if not route.is_empty() and tile_of[seat] == route[0]:
		route.remove_at(0)
	if (plan["wait"] as float) <= 0.0 and not route.is_empty() and steps[seat] > 0:
		if path.docks.has(tile_of[seat]) and route[0] == path.other_dock(tile_of[seat]):
			bot.steer_to(path.middle(tile_of[seat]) - path.outward(tile_of[seat]) * 1.6, 0.1)
		else:
			bot.steer_to(path.middle(route[0]), 0.1)
	else:
		bot.steer_to(path.middle(tile_of[seat]), 0.35)
	_mind_the_cat(bot, alien, delta)
	if gadgets[seat] != Gadget.NONE and randf() < _gadget_urge(bot, seat) * delta:
		bot.press("grab", 1.0)
	_bully(bot, alien, delta)


## Look at every tile within reach, both ways and through the house, and take the best one. Easy CPUs judge badly.
func _make_plan(bot: Bot, seat: int) -> Dictionary:
	var best: Dictionary = {"worth": -INF, "route": [] as Array[int]}
	var blur: float = bot.by_level(9.0, 3.5, 1.0)
	for way: int in [1, -1]:
		_explore(seat, tile_of[seat], way, steps[seat], [] as Array[int], 0.0, marbles[seat], not _bought.has(seat), false, blur, best)
	best["wait"] = randf_range(0.1, bot.by_level(2.5, 1.6, 1.0))
	return best


func _explore(seat: int, from: int, way: int, left: int, route: Array[int], gain: float, money: int, shopping: bool, rode: bool, blur: float, best: Dictionary) -> void:
	for count: int in range(0, left + 1):
		var tile: int = path.on_loop(from + way * count)
		if count > 0:
			route.append(tile)
			for id: int in loose:
				if loose[id][1].distance_to(path.middle(tile)) < BoardPath.HALF:
					gain += 0.8
			if bananas.has(tile) and bananas[tile] != seat:
				gain -= 3.0
		if stands.has(tile) and money >= price() and shopping:
			shopping = false
			money -= price()
			gain += 26.0
		var worth: float = gain + worth_of(tile, seat) + randf_range(-1.0, 1.0) * blur
		if shopping:  # be close to the stand next time
			for stand: int in stands:
				worth += maxf(4.0 - 0.5 * float(path.gap(tile, stand)), 0.0)
		if worth > (best["worth"] as float):
			best["worth"] = worth
			best["route"] = route.duplicate()
		if path.docks.has(tile) and not rode and money >= FARE + (price() if shopping else 0) and left - count >= 1:
			for next_way: int in [1, -1]:
				var there: Array[int] = route.duplicate()
				there.append(path.other_dock(tile))
				_explore(seat, path.other_dock(tile), next_way, left - count - 1, there, gain - float(FARE), money - FARE, shopping, true, blur, best)


## Jump just before the paw comes down.
func _mind_the_cat(bot: Bot, alien: Alien, _delta: float) -> void:
	if cat_left < 0.0 or cat_left > 0.3 or not bot.is_ready("jump"):
		return
	if Vector2(alien.global_position.x, alien.global_position.z).distance_to(cat_spot) < CAT_REACH + 0.3:
		if randf() < bot.by_level(0.25, 0.55, 0.85):
			bot.press("jump", 1.0)
		else:
			bot._cooldowns["jump"] = 1.0  # did not see it coming


## How much a CPU wants to use what it holds, in times a second.
func _gadget_urge(bot: Bot, seat: int) -> float:
	var rival: int = nearest_rival(seat)
	if rival < 0:
		return 0.0
	match gadgets[seat]:
		Gadget.BANANA:
			return 0.35 if not stands.has(tile_of[seat]) else 1.2
		Gadget.MAGNET:
			return 0.8 if marbles[rival] >= MAGNET else 0.0
		Gadget.CLOUD:
			return 0.5 if marbles[leader(seat)] >= CLOUD else 0.0
		Gadget.SWAP:
			return bot.by_level(0.6, 1.5, 4.0) if stage_left < 2.0 and worth_of(tile_of[rival], seat) > worth_of(tile_of[seat], seat) + 4.0 else 0.0
	return 0.0


## What it is worth to stand on a tile when it says STOP, in marbles.
func worth_of(tile: int, seat: int) -> float:
	var worth: float = {"g": 6.0, "p": 5.0 if gadgets.get(seat, 0) == Gadget.NONE else 4.0, "y": 5.0, "b": 1.0, "r": -5.0 if gadgets.get(seat, 0) != Gadget.UMBRELLA else -1.0}[path.colors[tile]]
	if flags[tile] < 0:
		worth += 2.0
	elif flags[tile] != seat:
		worth -= 1.0
	return worth


## Push whoever is close, a good CPU only onto something worse for them or from something it wants.
func _bully(bot: Bot, alien: Alien, delta: float) -> void:
	for other: Alien in net_world.alien_list():
		var offset: Vector3 = (other.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
		if other == alien or offset.length() > 1.6 or other.is_stunned() or not other.can_be_hit():
			continue
		var tile: int = tile_of[other.player_index]
		var way: int = 1 if offset.dot(path.toward(tile, 1)) >= offset.dot(path.toward(tile, -1)) else -1
		var harm: float = worth_of(tile, other.player_index) - worth_of(path.on_loop(tile + way), other.player_index)
		var eager: float = bot.by_level(0.35, 0.9, 1.6) * (1.0 if stage_left < 6.0 else 0.4)
		if harm < 0.0:
			eager *= bot.by_level(0.8, 0.3, 0.05)
		if randf() < eager * delta * 2.0 and bot.is_ready("shove"):
			alien.set_facing(offset)
			bot.press("shove", 1.2)
			return


# ---- What clients need ------------------------------------------------------------------------

func collect_state() -> Dictionary:
	return {"g": stage, "l": snappedf(stage_left, 0.05), "r": round_number, "t": tile_of, "s": steps, "m": marbles, "p": parts,
			"d": dice, "f": flags, "b": stands, "o": loose, "e": events, "h": gadgets, "n": bananas, "w": twist, "R": rounds,
			"c": [cat_awake, cat_spot.snapped(Vector2(0.05, 0.05)), snappedf(cat_left, 0.05)], "v": riders, "x": next_game, "z": launched}


func apply_state(state: Dictionary) -> void:
	stage = clampi(state.get("g", stage) as int, 0, Stage.size() - 1) as Stage
	stage_left = state.get("l", stage_left) as float
	round_number = state.get("r", round_number) as int
	tile_of.assign(state.get("t", tile_of) as Dictionary)
	steps.assign(state.get("s", steps) as Dictionary)
	marbles.assign(state.get("m", marbles) as Dictionary)
	parts.assign(state.get("p", parts) as Dictionary)
	dice.assign(state.get("d", dice) as Dictionary)
	flags = state.get("f", flags) as PackedInt32Array
	stands = state.get("b", stands) as PackedInt32Array
	loose.assign(state.get("o", loose) as Dictionary)
	events = state.get("e", events) as Array
	gadgets.assign(state.get("h", gadgets) as Dictionary)
	bananas.assign(state.get("n", bananas) as Dictionary)
	twist = clampi(state.get("w", twist) as int, 0, Twist.size() - 1) as Twist
	rounds = state.get("R", rounds) as int
	var cat: Array = state.get("c", [cat_awake, cat_spot, cat_left])
	cat_awake = cat[0]
	cat_spot = cat[1]
	cat_left = cat[2]
	riders.assign(state.get("v", riders) as Dictionary)
	next_game = state.get("x", next_game) as String
	launched = state.get("z", launched) as int
