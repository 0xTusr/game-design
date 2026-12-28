class_name TrekStage
extends Control
## The big moments of a board, drawn over it: a round begins, somebody uses an item, a duel, two teams, an event, a trophy, the winner.
## It only reads what the board says (act, banner, act_seats, act_number), so every screen shows the same without asking anybody.
## Everything here moves by one clock that starts when something new is said: in fast with a little too much swing, then it stands still to be read.

const FONT: FontFile = preload("res://assets/fonts/Fredoka.ttf")
const BOLD: Font = preload("res://assets/fonts/fredoka_bold.tres")
const TROPHY: Texture2D = preload("res://assets/icons/trophy.png")
const TEAMS: Texture2D = preload("res://assets/icons/flags.png")
const A := TrekBoard.Act

## How long something takes to come in, and to leave (seconds at normal speed).
@export var come_seconds: float = 0.42
@export var leave_seconds: float = 0.22
## Between one letter of a title and the next.
@export var letter_seconds: float = 0.028

var game: TrekBoard
var _act: TrekBoard.Act = A.NONE
var _about := PackedInt32Array()
var _number: int = -1
var _title: String = ""
var _line: String = ""
var _t: float = 0.0
var _leaving: float = -1.0
var _known: float = 0.0  # since when we know who gets the trophy
var _faces: Dictionary[int, Texture2D] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	var now: TrekBoard.Act = game.act if game.phase == Minigame.Phase.PLAYING else A.NONE
	var title_now: String = game.banner[0]
	var same_trophy: bool = now == A.TROPHY and _act == A.TROPHY and game.act_number == _number
	if now != _act or title_now != _title and now != A.NONE:
		if now == A.NONE and _act != A.NONE:
			_leaving = 0.0 if _leaving < 0.0 else _leaving
		else:
			_begin(now)
	elif same_trophy and _about != game.act_seats:  # the envelope is open
		_about = game.act_seats
		_line = game.banner[1]
		_known = _t
		if not Session.demo and _about.has(0 if Net.mode == Net.Mode.LOCAL else Net.local_seat()):
			Progress.add("trophies")
		Sfx.play("trophy", -4.0)
	var pace: float = maxf(game.turns.pace, 1.0)
	_t += delta * pace
	if _leaving >= 0.0:
		_leaving += delta * pace
		if _leaving > leave_seconds:
			_act = A.NONE
			_title = ""
			_leaving = -1.0
	visible = _act != A.NONE
	if visible:
		queue_redraw()


func _begin(now: TrekBoard.Act) -> void:
	_act = now
	_title = game.banner[0]
	_line = game.banner[1]
	_about = game.act_seats
	_number = game.act_number
	_t = 0.0
	_known = -1.0
	_leaving = -1.0
	if now == A.DUEL or now == A.TEAMS:
		Sfx.play("smash", -7.0, 0.8)


## Does the stage say it already? Then the list and the lines of the screen keep quiet.
func is_busy() -> bool:
	return _act != A.NONE


# ---- How things move --------------------------------------------------------------------------

## 0 to 1 with a little too much in between, `late` seconds after the beginning.
func _pop(late: float, length: float = -1.0) -> float:
	var part: float = clampf((_t - late) / (length if length > 0.0 else come_seconds), 0.0, 1.0)
	var swing: float = part - 1.0
	return (1.0 + 2.2 * swing * swing * swing + 1.2 * swing * swing) * (1.0 - _gone())


## 0 to 1, fast at first, without swinging over.
func _slide(late: float, length: float = 0.35) -> float:
	return (1.0 - pow(1.0 - clampf((_t - late) / length, 0.0, 1.0), 4.0)) * (1.0 - _gone())


func _gone() -> float:
	return 0.0 if _leaving < 0.0 else smoothstep(0.0, 1.0, clampf(_leaving / leave_seconds, 0.0, 1.0))


# ---- Drawing ----------------------------------------------------------------------------------

func _draw() -> void:
	var middle := Vector2(size.x * 0.5, 0.0)
	match _act:
		A.ROUND:
			_ribbon(middle + Vector2(0.0, 196.0), 92.0, Brand.PURPLE if not game.is_hot() else Brand.RED)
			_words(_title, middle + Vector2(0.0, 196.0), 58, Brand.TITLE)
			_under(_line, middle + Vector2(0.0, 262.0))
		A.SALE:
			_with_picture(middle + Vector2(0.0, 214.0), game.data.theme.goal_icon, Brand.PURPLE)
		A.EVENT:
			var event: EventDefinition = game.data.events[clampi(_number, 0, game.data.events.size() - 1)]
			_with_picture(middle + Vector2(0.0, 214.0), event.icon, event.color.darkened(0.42))
		A.ITEM:
			_draw_item(middle + Vector2(0.0, 178.0))
		A.DUEL:
			_draw_sides([_about.slice(0, 1), _about.slice(1, 2)], [_dark(_color(0)), _dark(_color(1))], "VS")
		A.TEAMS:
			var groups: Array = []
			var team := PackedInt32Array()
			for seat: int in Array(_about) + [-1]:  # -1 stands between one team and the next
				if seat < 0:
					groups.append(team.duplicate())
					team.clear()
				else:
					team.append(seat)
			var colors: Array = [Teams.COLORS[0].darkened(0.25), Teams.COLORS[1].darkened(0.3), Teams.COLORS[2].darkened(0.3)]
			if groups.size() == 3:
				_draw_thirds(groups, colors)
			elif groups.size() == 2:
				_draw_sides(groups, colors, "")
		A.TROPHY:
			_draw_trophy(middle + Vector2(0.0, 250.0))
		A.WINNER:
			_draw_winner(middle + Vector2(0.0, 206.0))


## A band across the screen that opens from its middle line, a little askew.
func _ribbon(at: Vector2, high: float, color: Color, late: float = 0.0) -> void:
	var open: float = _pop(late)
	if open <= 0.01:
		return
	var wide: float = size.x * _slide(late, 0.3) * 0.5 + 40.0
	var half: float = high * 0.5 * open
	var lean: float = 16.0
	for band: Array in [[half + 7.0, Color(Brand.OUTLINE, 0.92)], [half, color], [half - 5.0, color.lightened(0.10)]]:
		var tall: float = maxf(band[0] as float, 0.5)
		draw_colored_polygon(PackedVector2Array([at + Vector2(-wide, -tall + lean), at + Vector2(wide, -tall - lean), at + Vector2(wide, tall - lean), at + Vector2(-wide, tall + lean)]), band[1] as Color)


## A title whose letters drop in one after the other.
func _words(text: String, at: Vector2, points: int, color: Color, late: float = 0.08) -> void:
	var wide: float = BOLD.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x
	var most: float = size.x - 60.0
	var shrink: float = minf(most / maxf(wide, 1.0), 1.0)
	var x: float = at.x - wide * shrink * 0.5
	for index: int in text.length():
		var letter: String = text[index]
		var advance: float = BOLD.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x * shrink
		var open: float = _pop(late + letter_seconds * float(index), 0.3)
		if open > 0.02 and letter != " ":
			draw_set_transform(Vector2(x + advance * 0.5, at.y + float(points) * 0.34 * shrink - (1.0 - minf(open, 1.0)) * 34.0), 0.0, Vector2.ONE * open * shrink)
			var from := Vector2(-advance * 0.5 / shrink, 0.0)
			draw_string_outline(BOLD, from, letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points, int(float(points) * 0.24), Brand.OUTLINE)
			draw_string(BOLD, from, letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points, color)
		x += advance
	draw_set_transform(Vector2.ZERO)


## The smaller line below, on a pill, so it can be read on anything.
func _under(text: String, at: Vector2, late: float = 0.35, points: int = 25) -> void:
	if text.is_empty():
		return
	var open: float = _slide(late)
	if open <= 0.02:
		return
	var wide: float = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x
	var fit: int = points if wide < size.x - 90.0 else int(float(points) * (size.x - 90.0) / wide)
	wide = FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fit).x
	at.y += (1.0 - open) * 16.0
	_pill(Rect2(at.x - wide * 0.5 - 20.0, at.y - 21.0, wide + 40.0, 42.0), Color(Brand.PLATE, 0.9 * open))
	draw_string(FONT, Vector2(at.x - wide * 0.5, at.y + float(fit) * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fit, Color(1.0, 1.0, 1.0, open))


func _pill(where: Rect2, color: Color) -> void:
	var skin := StyleBoxFlat.new()
	skin.bg_color = color
	skin.set_corner_radius_all(int(where.size.y * 0.5))
	draw_style_box(skin, where)


## Slowly turning rays behind something that matters.
func _rays(at: Vector2, reach: float, color: Color, strength: float) -> void:
	if strength <= 0.01:
		return
	var points := PackedVector2Array()
	for ray: int in 12:
		var turn: float = _t * 0.35 + TAU * float(ray) / 12.0
		points = PackedVector2Array([at, at + Vector2.from_angle(turn - 0.12) * reach * strength, at + Vector2.from_angle(turn + 0.12) * reach * strength])
		draw_polygon(points, PackedColorArray([Color(color, 0.55 * strength), Color(color, 0.0), Color(color, 0.0)]))


func _picture(what: Texture2D, at: Vector2, wide: float, open: float, turn: float = 0.0) -> void:
	if what == null or open <= 0.02:
		return
	draw_set_transform(at, turn, Vector2.ONE * open)
	draw_texture_rect(what, Rect2(-wide * 0.5, -wide * 0.5, wide, wide), false)
	draw_set_transform(Vector2.ZERO)


## Picture above, title on a band, one line below.
func _with_picture(at: Vector2, what: Texture2D, color: Color) -> void:
	_rays(at + Vector2(0.0, -68.0), 220.0, Brand.TITLE, _slide(0.1, 0.5))
	_ribbon(at + Vector2(0.0, 26.0), 88.0, color)
	_words(_title, at + Vector2(0.0, 26.0), 52, Brand.TITLE)
	_picture(what, at + Vector2(0.0, -74.0), 148.0, _pop(0.05), (1.0 - _slide(0.05, 0.6)) * -1.4 + 0.05 * sin(_t * 3.0))
	_under(_line, at + Vector2(0.0, 94.0))


# ---- Faces ------------------------------------------------------------------------------------

func _color(place: int) -> Color:
	return game.seat_color(_about[place]) if place < _about.size() else Color.WHITE


func _dark(color: Color) -> Color:
	return color.darkened(0.42)


## The head of somebody on a round plate in their colour, and the name under it.
func _face(seat: int, at: Vector2, wide: float, open: float, named: bool = true) -> void:
	if open <= 0.02:
		return
	var alien: Alien = game.alien_of(seat)
	if alien == null:
		return
	var color: Color = game.seat_color(seat)
	draw_set_transform(at, 0.0, Vector2.ONE * open)
	draw_circle(Vector2(0.0, 5.0), wide * 0.5 + 7.0, Color(Brand.OUTLINE, 0.6), true, -1.0, true)
	draw_circle(Vector2.ZERO, wide * 0.5 + 6.0, Brand.CREAM, true, -1.0, true)
	draw_circle(Vector2.ZERO, wide * 0.5, color.darkened(0.18), true, -1.0, true)
	draw_texture_rect(_face_of(alien), Rect2(-wide * 0.46, -wide * 0.47, wide * 0.92, wide * 0.92), false)
	if named:
		var points: int = int(clampf(wide * 0.24, 17.0, 34.0))
		var called: String = Session.seat_name(seat, true)
		var long: float = BOLD.get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x
		points = int(float(points) * minf(wide * 1.55 / maxf(long, 1.0), 1.0))
		long = BOLD.get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x
		var feet := Vector2(-long * 0.5, wide * 0.5 + 12.0 + float(points))
		draw_string_outline(BOLD, feet, called, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points, int(float(points) * 0.32), Brand.OUTLINE)
		draw_string(BOLD, feet, called, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _face_of(alien: Alien) -> Texture2D:
	if not _faces.has(alien.character):
		_faces[alien.character] = load("res://assets/icons/face_%s.png" % AlienRig.KINDS[alien.character]) as Texture2D
	return _faces[alien.character]


# ---- The acts ---------------------------------------------------------------------------------

## Who, what, on whom: all in one row.
func _draw_item(at: Vector2) -> void:
	var item: ItemDefinition = game.data.items[clampi(_number, 0, game.data.items.size() - 1)]
	var two: bool = _about.size() > 1
	var gap: float = 210.0
	_ribbon(at, 104.0, item.color.darkened(0.5))
	if not _about.is_empty():
		_face(_about[0], at + Vector2(-gap if two else -100.0, -6.0), 96.0, _pop(0.0))
	var fly: float = _slide(0.35, 0.45) if two else 1.0
	_picture(item.icon, at + Vector2(lerpf(-60.0, 40.0, fly) if two else 70.0, -4.0 - 60.0 * sin(PI * fly) * float(two)), 116.0, _pop(0.12), fly * TAU if two else 0.05 * sin(_t * 4.0))
	if two:
		var hit: float = maxf(0.0, 1.0 - absf(_t - 0.85) / 0.18) * 14.0
		_face(_about[1], at + Vector2(gap + hit, -6.0), 96.0, _pop(0.2))
	_words(_title, at + Vector2(0.0, 104.0), 40, Brand.TITLE, 0.2)


## Two halves that slam together, with the people of each on them.
func _draw_sides(who: Array, colors: Array, between: String) -> void:
	var at := Vector2(size.x * 0.5, 292.0)
	var high: float = 118.0
	var come: float = _slide(0.0, 0.32)
	var shake: float = maxf(0.0, 1.0 - absf(_t - 0.36) / 0.16) * 9.0
	at += Vector2(sin(_t * 90.0), cos(_t * 77.0)) * shake
	for side: int in 2:
		var way: float = -1.0 if side == 0 else 1.0
		var off: float = way * (1.0 - come) * (size.x * 0.5 + 120.0)
		var lean: float = 34.0
		var inner_top := at + Vector2(off + lean, -high)
		var inner_low := at + Vector2(off - lean, high)
		var far: float = way * (size.x * 0.5 + 60.0)
		draw_colored_polygon(PackedVector2Array([inner_top + Vector2(0.0, -8.0), at + Vector2(off + far, -high - 8.0), at + Vector2(off + far, high + 8.0), inner_low + Vector2(0.0, 8.0)]), Color(Brand.OUTLINE, 0.92))
		draw_colored_polygon(PackedVector2Array([inner_top + Vector2(5.0 * way, 0.0), at + Vector2(off + far, -high), at + Vector2(off + far, high), inner_low + Vector2(5.0 * way, 0.0)]), colors[side] as Color)
		var seats: PackedInt32Array = who[side]
		var wide: float = [150.0, 150.0, 118.0, 92.0, 78.0][clampi(seats.size(), 0, 4)]
		for index: int in seats.size():
			var step: float = wide * 1.5
			var x: float = way * (70.0 + step * 0.5 + minf(step, (size.x * 0.5 - 110.0) / float(seats.size())) * float(index) + (70.0 if seats.size() == 1 else 0.0))
			_face(seats[index], at + Vector2(off + x, -16.0), wide, _pop(0.22 + 0.07 * float(index)))
		if between.is_empty():
			_team_name(side, at + Vector2(off + way * size.x * 0.25, -high + 22.0))
	if not between.is_empty():
		var stamp: float = _pop(0.36, 0.3)
		if stamp > 0.02:
			draw_set_transform(at, -0.12, Vector2.ONE * stamp)
			draw_circle(Vector2(0.0, 4.0), 53.0, Color(Brand.OUTLINE, 0.9), true, -1.0, true)
			draw_circle(Vector2.ZERO, 47.0, Brand.GOLD, true, -1.0, true)
			var long: float = BOLD.get_string_size(between, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 46).x
			draw_string(BOLD, Vector2(-long * 0.5, 16.0), between, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 46, Brand.INK)
			draw_set_transform(Vector2.ZERO)
	else:
		_picture(TEAMS, at + Vector2(0.0, -4.0), 116.0, _pop(0.36, 0.3), 0.04 * sin(_t * 3.0))
	_words(_title, at + Vector2(0.0, -high - 26.0), 62, Brand.TITLE, 0.3)
	_under(_line, at + Vector2(0.0, high + 44.0), 0.6)


## Three teams side by side: the outer two slam in from the sides, the middle one from below.
func _draw_thirds(who: Array, colors: Array) -> void:
	var at := Vector2(size.x * 0.5, 292.0)
	var high: float = 118.0
	var come: float = _slide(0.0, 0.32)
	var shake: float = maxf(0.0, 1.0 - absf(_t - 0.36) / 0.16) * 9.0
	at += Vector2(sin(_t * 90.0), cos(_t * 77.0)) * shake
	var third: float = size.x / 3.0
	var lean: float = 20.0
	for side: int in [1, 0, 2] as Array[int]:
		var off := Vector2(float(side - 1) * (1.0 - come) * (size.x * 0.5 + 120.0), (1.0 - come) * 560.0 if side == 1 else 0.0)
		var middle: Vector2 = at + Vector2(float(side - 1) * third, 0.0) + off
		var left: float = -third * 0.5 - (70.0 if side == 0 else 0.0)
		var right: float = third * 0.5 + (70.0 if side == 2 else 0.0)
		var shape := PackedVector2Array([middle + Vector2(left + lean, -high), middle + Vector2(right + lean, -high), middle + Vector2(right - lean, high), middle + Vector2(left - lean, high)])
		draw_colored_polygon(shape, colors[side] as Color)
		shape.append(shape[0])
		draw_polyline(shape, Color(Brand.OUTLINE, 0.92), 8.0, true)
		var seats: PackedInt32Array = who[side]
		var wide: float = [112.0, 112.0, 100.0, 86.0][clampi(seats.size(), 0, 3)]
		var step: float = minf(wide * 1.45, (third - 30.0) / float(maxi(seats.size(), 1)))
		for index: int in seats.size():
			_face(seats[index], middle + Vector2((float(index) - float(seats.size() - 1) * 0.5) * step, -6.0), minf(wide, step - 22.0), _pop(0.22 + 0.07 * float(index)))
		_team_name(side, middle + Vector2(0.0, -high + 22.0))
	_words(_title, at + Vector2(0.0, -high - 26.0), 62, Brand.TITLE, 0.3)
	_under(_line, at + Vector2(0.0, high + 44.0), 0.6)


## The team's sign and name, so nobody needs the colour.
func _team_name(side: int, at: Vector2) -> void:
	var open: float = _slide(0.25)
	if open <= 0.02:
		return
	var called: String = "%s %s" % [Teams.SIGNS[side], (Teams.NAMES[side] as String).to_upper()]
	var from: Vector2 = at + Vector2(-BOLD.get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24).x * 0.5, 8.0)
	draw_string_outline(BOLD, from, called, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, 8, Color(Brand.OUTLINE, open))
	draw_string(BOLD, from, called, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24, Color(1.0, 1.0, 1.0, open))


## The cup, what it is for, and then who gets it.
func _draw_trophy(at: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Brand.OUTLINE, 0.42 * _slide(0.0)))
	var open: bool = not _about.is_empty()
	var since: float = _t - _known if open else 0.0
	_rays(at + Vector2(0.0, -70.0), 330.0 if open else 200.0, Brand.TITLE, _slide(0.1, 0.5))
	var drop: float = _slide(0.0, 0.35)
	var tremble: float = 0.0 if open or _number < 0 else sin(_t * 34.0) * 0.05 * clampf(_t / game.award_suspense, 0.0, 1.0)
	_picture(TROPHY, at + Vector2(0.0, -78.0 - 260.0 * (1.0 - drop)), 176.0, _pop(0.0) * (1.0 + 0.16 * maxf(0.0, 1.0 - since / 0.25) * float(open)), tremble)
	_ribbon(at + Vector2(0.0, 52.0), 80.0, Brand.PURPLE, 0.1)
	_words(_title, at + Vector2(0.0, 52.0), 48, Brand.TITLE, 0.18)
	_under(_line, at + Vector2(0.0, 118.0), 0.35)
	for index: int in _about.size():
		var wide: float = 128.0 if _about.size() < 5 else 92.0
		var x: float = (float(index) - float(_about.size() - 1) * 0.5) * wide * 1.5
		_face(_about[index], at + Vector2(x, 118.0 + 38.0 + wide * 0.5), wide, _pop(_known + 0.08 * float(index), 0.4))


## First nobody says it, then the name comes down, and then the rocket goes up behind it.
func _draw_winner(at: Vector2) -> void:
	var name_at: float = 1.3
	var up: float = smoothstep(4.6, 5.2, _t)
	at.y -= up * 60.0
	if _t < name_at:
		_ribbon(at, 74.0, Brand.PURPLE)
		_words("AND THE WINNER IS...", at, 40, Brand.CREAM, 0.05)
		return
	_rays(at + Vector2(0.0, 6.0), 420.0, Brand.TITLE, _slide(name_at, 0.5) * (1.0 - up * 0.6))
	_ribbon(at + Vector2(0.0, 40.0), 112.0, _dark(_color(0)), name_at)
	if not _about.is_empty() and _about[0] >= 0:
		_face(_about[0], at + Vector2(0.0, -74.0), 132.0, _pop(name_at + 0.1), false)
	_words("%s WINS!" % _title if _title != "YOU" else "YOU WIN!", at + Vector2(0.0, 40.0), 76, Brand.TITLE, name_at + 0.15)
	_under(_line, at + Vector2(0.0, 122.0), name_at + 0.6)
