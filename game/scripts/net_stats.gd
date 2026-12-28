class_name NetStats
extends Node
## How the connection is doing, for everybody: how long a message takes to the host and back, the longest silence, and
## whether somebody's computer is the slow one. Lives in Net (`Net.stats`). Friends tell the host twice a second, the
## host tells everybody. A small line on the screen (Settings: Connection) and a report to copy and send.
## The report holds numbers only: no names, codes or addresses.

enum Show { WHEN_SLOW, ALWAYS, NEVER }

const SHOW_NAMES: PackedStringArray = ["When slow", "Always", "Never"]
const ASK_EVERY: float = 0.5
const ROW_EVERY: float = 5.0
const MOST_ROWS: int = 360  # half an hour
const MOST_EVENTS: int = 200
const STALL_MS: int = 250
## A row of the table: the seat, and then these. Milliseconds, -1 = not known.
enum { TRIP, ROOM, SILENCE, FPS, WORST, ROOM_WORST, AWAY, STRAIGHT }
const NUMBERS: int = 8
const COLUMNS: int = NUMBERS + 1
const GOOD_MS: int = 110
const FAIR_MS: int = 190

## seat -> to the host and back, to the room server and back, longest silence, pictures a second, slowest picture, slowest answer
## of the room server, 1 = nobody sees that game right now (another tab or window lies over it), 1 = straight line to the host.
static var THIS: String = "this phone" if Phone.here else "this computer"
var table: Dictionary[int, PackedInt32Array] = {}
var rows: PackedStringArray = []
var events: PackedStringArray = []

var _trip: float = -1.0
var _asked: Dictionary[int, int] = {}  # number of a question -> when we asked it
var _number: int = 0
var _ask_clock: float = 0.0
var _row_clock: float = 0.0
var _began: int = 0
var _last_word: int = 0
var _silence: int = 0
var _silence_shown: int = 0
var _frames: int = 0
var _worst: int = 0
var _fps: int = 60
var _worst_shown: int = 0
var _second: float = 0.0
var _last_frame: int = 0
var _bad_for: float = 0.0
var _good_for: float = 0.0
var _label: Label
## The menu is open: there everybody's connection is listed already.
var menu_open: bool = false
var _own_seat: int = 0
var _room_worst: int = -1
var _away: bool = false
## The worst of everybody since the last row, so a row leaves nothing out.
var _peaks: Dictionary[int, PackedInt32Array] = {}
var _told: Dictionary[String, int] = {}  # what we wrote down about whom -> when
var _away_since: Dictionary[int, int] = {}  # seat -> when


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless" or OS.has_feature("movie"):
		return
	var layer := CanvasLayer.new()
	layer.layer = 20  # over the game, under every window
	add_child(layer)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE, 12)
	_label.position.y = 284.0  # under everything that stands top left: eight names in the lobby, the list on the board
	_label.add_theme_font_size_override("font_size", 17)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Brand.OUTLINE)
	_label.visible = false
	Phone.keep_clear.call_deferred(_label)
	layer.add_child(_label)


## A new evening: forget the old numbers.
func begin() -> void:
	table.clear()
	rows.clear()
	events.clear()
	_asked.clear()
	_peaks.clear()
	_told.clear()
	_away_since.clear()
	_trip = -1.0
	_began = Time.get_ticks_msec()
	_last_word = 0
	_silence = 0
	_bad_for = 0.0


## Milliseconds from our key to seeing what the host made of it. 0 = not known yet, or we are the host.
func trip_ms() -> int:
	return maxi(roundi(_trip), 0)


## Client: something came from the host.
func word() -> void:
	var now: int = Time.get_ticks_msec()
	if _last_word > 0:
		var gap: int = now - _last_word
		_silence = maxi(_silence, gap)
		if gap >= STALL_MS and gap < 20000:
			note("nothing from the host for %d ms%s" % [gap, "" if _worst < gap / 2 else ", this computer stood still for %d ms" % _worst])
	_last_word = now


func note(what: String) -> void:
	if events.size() < MOST_EVENTS:
		events.append("%6.1f s  %-16s %s" % [_seconds(), _place(), what])


## Host: a friend asks, and says how it is doing.
func question(from: int, own: PackedInt32Array) -> void:
	if own.size() != NUMBERS or not Net.players.has(from):
		return
	for index: int in own.size():
		own[index] = clampi(own[index], -1, 60000)
	var seat: int = (Net.players[from] as Array)[0]
	table[seat] = own
	_remember(seat, own)
	_tell_about(seat, own)


func flat_table() -> PackedInt32Array:
	var flat: PackedInt32Array = []
	for seat: int in table:
		flat.append(seat)
		flat.append_array(table[seat])
	return flat


## Client: the host's answer.
func answer(number: int, flat: PackedInt32Array) -> void:
	if _asked.has(number):
		var took: float = float(Time.get_ticks_msec() - _asked[number])
		_asked.erase(number)
		_trip = took if _trip < 0.0 else lerpf(_trip, took, 0.15 if took > _trip * 1.6 else 0.3)  # one slow one says little
	table.clear()
	for at: int in range(0, flat.size() - COLUMNS + 1, COLUMNS):
		var numbers: PackedInt32Array = flat.slice(at + 1, at + COLUMNS)
		table[flat[at]] = numbers
		_remember(flat[at], numbers)
		if flat[at] != _own_seat:
			_tell_about(flat[at], numbers)


## The numbers in the table are about one second. A row is about five, so it gets the worst of them.
func _remember(seat: int, numbers: PackedInt32Array) -> void:
	if not _peaks.has(seat):
		_peaks[seat] = numbers.duplicate()
		return
	var worst: PackedInt32Array = _peaks[seat]
	for index: int in NUMBERS:
		worst[index] = mini(worst[index], numbers[index]) if index == FPS else maxi(worst[index], numbers[index])
	worst[TRIP] = numbers[TRIP]
	worst[STRAIGHT] = numbers[STRAIGHT]
	_peaks[seat] = worst


## Everybody's report tells what happened to the others too, above all to the host.
func _tell_about(seat: int, numbers: PackedInt32Array) -> void:
	var who: String = "P%d%s" % [seat + 1, " (host)" if seat == 0 else ""]
	if numbers[AWAY] == 1 and not _away_since.has(seat):
		_away_since[seat] = Time.get_ticks_msec()
		note("%s: another tab or window lies over the game, it runs slower" % who)
	elif numbers[AWAY] != 1 and _away_since.has(seat):
		note("%s: the game is back in sight after %d s" % [who, roundi(float(Time.get_ticks_msec() - _away_since[seat]) / 1000.0)])
		_away_since.erase(seat)
	if numbers[WORST] >= STALL_MS:
		_tell_once("%s: the computer stood still for %d ms" % [who, numbers[WORST]])
	if numbers[ROOM_WORST] >= STALL_MS:
		_tell_once("%s: the way to the room server was stuck for %d ms" % [who, numbers[ROOM_WORST]])


## The same number comes by two or three times.
func _tell_once(what: String) -> void:
	var now: int = Time.get_ticks_msec()
	if now - (_told.get(what, -100000) as int) > 3000:
		note(what)
	if _told.size() > 100:
		_told.clear()
	_told[what] = now


func _own_numbers() -> PackedInt32Array:
	var host: bool = Net.mode == Net.Mode.HOST
	return [0 if host else -1 if _trip < 0.0 else roundi(_trip), Net.room.trip if Net.room != null else -1, 0 if host else _silence_shown,
			_fps, _worst_shown, _room_worst, int(_away), int(Net.room != null and Net.room.line_works(1))]


## The page stopped drawing us, and only its small timer keeps the game going (game/web/boot.js).
func _is_away() -> bool:
	return OS.has_feature("web") and Net.mode != Net.Mode.LOCAL and int(JavaScriptBridge.eval("window.partyAway && partyAway() ? 1 : 0", true)) == 1


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_msec()
	if _last_frame > 0:
		_worst = maxi(_worst, now - _last_frame)
	_last_frame = now
	_frames += 1
	_second += delta
	if _second >= 1.0:
		_fps = roundi(float(_frames) / _second)
		_worst_shown = _worst
		_silence_shown = _silence
		if Net.mode == Net.Mode.HOST and _worst >= STALL_MS and Net.players.size() > 1:
			note("this computer (the host) stood still for %d ms" % _worst)
		_room_worst = Net.room.take_slowest() if Net.room != null else -1
		if _room_worst >= STALL_MS and _worst < _room_worst / 2:
			note("our own way to the room server was stuck for %d ms" % _room_worst)
		elif _room_worst >= STALL_MS:
			_room_worst = Net.room.trip  # it was this computer, not the way
		if _is_away() != _away:
			_away = not _away
			note("another tab or window lies over our game, it runs slower" if _away else "our game is back in sight")
		_frames = 0
		_worst = 0
		_silence = 0
		_second = 0.0
	if Net.mode == Net.Mode.LOCAL or not Net.is_online_ready():
		if _label != null:
			_label.visible = false
		return
	_own_seat = Net.local_seat()
	_ask_clock += delta
	if _ask_clock >= ASK_EVERY:
		_ask_clock = 0.0
		_ask()
		_judge()
	_row_clock += delta
	if _row_clock >= ROW_EVERY:
		_row_clock = 0.0
		_write_row()


func _ask() -> void:
	if Net.mode == Net.Mode.HOST:
		table[_own_seat] = _own_numbers()
		_remember(_own_seat, table[_own_seat])
		for seat: int in table.keys():
			if not Net.players.values().any(func(entry: Array) -> bool: return entry[0] == seat):
				table.erase(seat)
		return
	if not Net.players.has(multiplayer.get_unique_id()):
		return
	_number += 1
	_asked[_number] = Time.get_ticks_msec()
	if _asked.size() > 20:
		_asked.erase(_asked.keys()[0])
	Net._rpc_question.rpc_id(1, _number, _own_numbers())


# ---- What it means ----------------------------------------------------------------------

## "" when all is well, or what holds this player up, in words for a person.
static func trouble_of(numbers: PackedInt32Array, host: PackedInt32Array) -> String:
	if numbers.size() < NUMBERS:
		return ""
	var host_known: bool = host.size() == NUMBERS
	if host_known and host[AWAY] == 1:
		return "the host is looking at another tab or window"
	if numbers[3] < 28 or numbers[4] > 400:
		return THIS + " is slow (%d pictures a second)" % numbers[3]
	if host_known and (host[3] < 28 or host[4] > 400):
		return "the host's computer is slow (%d pictures a second)" % host[3]
	if numbers[0] <= FAIR_MS and numbers[2] < STALL_MS:
		return ""
	if numbers[1] >= 0 and host_known and host[1] > 90 and host[1] > numbers[1]:
		return "the host's internet"
	if numbers[1] > 90 or numbers[2] >= STALL_MS:
		return "the internet here"
	return "far apart, or busy internet"


func trouble() -> String:
	if Net.mode == Net.Mode.HOST:
		var own: PackedInt32Array = table.get(_own_seat, PackedInt32Array())
		if own.size() == NUMBERS and (own[3] < 28 or own[4] > 400):
			return THIS + " is slow, so it is slow for your friends too"
		return "your internet, so it is slow for your friends too" if own.size() == NUMBERS and own[1] > 150 else ""
	return trouble_of(_own_numbers(), table.get(0, PackedInt32Array()) as PackedInt32Array)


func _judge() -> void:
	var why: String = trouble()
	_bad_for = _bad_for + ASK_EVERY if not why.is_empty() else 0.0
	_good_for = 0.0 if not why.is_empty() else _good_for + ASK_EVERY
	if _label == null:
		return
	var warn: bool = _bad_for >= 2.0 or _label.visible and _good_for < 3.0 and Options.connection == Show.WHEN_SLOW
	_label.visible = not menu_open and (Options.connection == Show.ALWAYS or Options.connection == Show.WHEN_SLOW and warn)
	if not _label.visible:
		return
	if why.is_empty() and Options.connection == Show.WHEN_SLOW:
		return  # leave the words a moment longer
	_label.text = line_of(_own_seat) + ("\nSlow: " + why if not why.is_empty() else "")
	_label.modulate = Brand.GOOD if why.is_empty() else Brand.TITLE


## One player in a few words.
func line_of(seat: int) -> String:
	var own: PackedInt32Array = _own_numbers() if seat == _own_seat and Net.mode == Net.Mode.CLIENT else table.get(seat, PackedInt32Array()) as PackedInt32Array
	if own.size() != NUMBERS:
		return Session.seat_name(seat) + "  ..."
	var who: String = Session.seat_name(seat)
	if own[AWAY] == 1:
		who += " (in another tab)"
	if seat == 0:
		return "%s  host, %d fps%s" % [who, own[3], ", %d ms to the room" % own[1] if own[1] >= 0 else ""]
	var word_of: String = "good" if own[0] <= GOOD_MS else "fair" if own[0] <= FAIR_MS else "slow"
	return "%s  %s, %d fps%s" % [who, "%d ms, %s" % [own[0], word_of] if own[0] >= 0 else "...", own[3], ", straight" if own[STRAIGHT] == 1 else ""]


## Everybody, for the pause menu.
func summary() -> String:
	var lines: PackedStringArray = ["Connection"]
	var seats: Array = table.keys()
	seats.sort()
	var host: PackedInt32Array = table.get(0, PackedInt32Array()) as PackedInt32Array
	for seat: int in seats:
		lines.append(line_of(seat))
		var why: String = trouble_of(table[seat], PackedInt32Array() if seat == 0 else host)
		if seat == 0:
			why = "a slow computer, so it is slow for everybody" if why.begins_with("this computer") else ""
			if host[AWAY] == 1:
				why = "is looking at another tab, so it is slower for everybody"
		elif why.begins_with("the host's computer") or why.begins_with("the host is looking"):  # said once, at the host
			why = ""
		if not why.is_empty():
			lines.append("    " + why.replace(THIS + " is slow", "a slow computer").replace("the internet here", "their internet"))
	return "\n".join(lines) if seats.size() > 1 else "Connection\nNobody else is here yet"


# ---- The report -------------------------------------------------------------------------

func _seconds() -> float:
	return float(Time.get_ticks_msec() - _began) / 1000.0


func _place() -> String:
	var scene: Node = get_tree().current_scene
	return scene.scene_file_path.get_file().get_basename() if scene != null else "loading"


func _write_row() -> void:
	var cells: PackedStringArray = []
	var seats: Array = _peaks.keys()
	seats.sort()
	for seat: int in seats:
		var numbers: PackedInt32Array = _peaks[seat]
		cells.append("P%d %d/%d/%d/%d/%d/%d%s%s" % [seat + 1, numbers[TRIP], numbers[ROOM], numbers[ROOM_WORST], numbers[SILENCE], numbers[FPS],
				numbers[WORST], " straight" if numbers[STRAIGHT] == 1 else "", " AWAY" if numbers[AWAY] == 1 else ""])
	_peaks.clear()
	var fixed: String = ""
	if Net.mode == Net.Mode.CLIENT and is_instance_valid(Net.world) and Net.world.alien_for_seat(_own_seat) != null:
		fixed = "  own alien: " + Net.world.alien_for_seat(_own_seat).ahead_report()
	rows.append("%6.1f s  %-16s %s%s" % [_seconds(), _place(), "  ".join(cells), fixed])
	if rows.size() > MOST_ROWS:
		rows.remove_at(0)


func has_report() -> bool:
	return not rows.is_empty()


func report() -> String:
	var card: String = RenderingServer.get_video_adapter_name()
	if OS.has_feature("web"):
		card = str(JavaScriptBridge.eval("(window.partyCard ? partyCard() : '') + ' | ' + navigator.userAgent", true))
	var trips: Array[int] = []
	for row: String in rows:
		var at: int = row.find("P%d " % (_own_seat + 1))
		if at >= 0:
			trips.append(int(row.substr(at + 3).get_slice("/", 0)))
	trips.sort()
	var usual: String = "%d ms usually, %d ms at worst" % [trips[trips.size() / 2], trips[-1]] if not trips.is_empty() and trips[-1] > 0 else "we are the host"
	return "\n".join(PackedStringArray([
		"PARTY INVADERS connection report, version %s" % Net.version(),
		"We are P%d. To the host and back: %s." % [_own_seat + 1, usual],
		"%s | %s" % ["Browser" if OS.has_feature("web") else OS.get_name(), card],
		"Way: %s%s" % ["room server" if Net.last_way_was_room else "straight to the host's PC", ", nearest data center " + Net.last_near if not Net.last_near.is_empty() else ""],
		"Every player: to the host and back / to the room server and back / slowest answer of the room server / longest silence / fewest pictures a second / slowest picture (in ms, the worst since the row before, -1 = unknown)",
		"straight = not past the room server. AWAY = another tab or window lay over that game. Own alien: how much of the time it went ahead of the host, how often that was checked, and how far it was off",
		"", "WHAT HAPPENED", "\n".join(events) if not events.is_empty() else "no stalls",
		"", "EVERY 5 SECONDS", "\n".join(rows), ""]))
