class_name SockBop
extends Rounds
## Sock Bop: punch and dodge, with rolled-up socks on both hands.
##
## A punch winds up for a moment (the glove pulls back and swells), so it can be seen coming.
## Blocking stops it: the puncher staggers back and cannot punch for a moment (Alien.stop_with_block). Riskier, and better:
## diving out of the way in time trips the puncher and turns your next punch golden (double).
## Out of hearts means out of the round. Whoever wins two of three rounds wins (scripts/rounds.gd).

const WINDUP: float = 0.26
const GOLD_SECONDS: float = 5.0
const GOLD_COLOR := Color("ffc93a")

@export_group("Knockout")
@export_range(1, 8) var hearts_each: int = 4
@export_group("Punch")
## From the middle of the puncher to the middle of who is hit: exactly as far as the glove flies.
@export_range(0.8, 3.0, 0.05) var punch_reach: float = 1.65
## How far beside the straight line in front a punch still hits: half a glove and half an alien.
@export_range(0.2, 1.5, 0.05) var punch_lane: float = 0.6
## How big everybody is for a punch, compared to their real size. 1.25: a quarter bigger, so a near hit is a hit.
@export_range(0.5, 2.0, 0.05) var hitbox_scale: float = 1.25
@export_group("")


class Gloves extends RefCounted:
	var left: MeshInstance3D
	var right: MeshInstance3D
	var reach := Spring.new()
	var size := Spring.new(1.0)
	var out_time: float = 1.0
	var guard: float = 0.0
	var seen_swings: int = 0


## seat -> value; the host decides, everybody shows.
var hearts: Dictionary = {}
var gold_left: Dictionary = {}
var _dodges: Dictionary = {}
var _blocks: Dictionary = {}

var _seen_hearts: Dictionary = {}
var _seen_dodges: Dictionary = {}
var _seen_blocks: Dictionary = {}
var _gloves: Dictionary = {}
var _sock_paint: Dictionary = {}
var _gold_paint: StandardMaterial3D
var _bot_choice: Dictionary = {}


func title() -> String:
	return "SOCK BOP"


func rules() -> String:
	return "Punch the others out!\nWin two of three rounds.\nBlock a punch to make your attacker stagger.\nDodge just in time and your next punch does double damage."


func controls() -> Array:
	return [["move", "Move"], ["shove", "Punch"], ["lunge", "Dodge"], ["jump", "Jump"]]


func spawn_points() -> Array[Vector3]:
	return ring_of_spots(start_ring())


func start_ring() -> float:
	return ring_half() * (0.6 if crowd == 2 else 0.76)


func begin_round() -> void:
	for seat: int in seats():
		hearts[seat] = hearts_each
		gold_left[seat] = 0.0


## Time is up with several still in: more hearts is better.
func edge_of(seat: int) -> float:
	return float(hearts.get(seat, 0) as int) * 0.1


func mood() -> String:
	return "ring"


func camera_from() -> Vector3:
	return camera_target() + Vector3(0.0, 9.2, 14.4) * by_crowd(0.80, 0.90, 1.0, 1.26)


func camera_target() -> Vector3:
	return Vector3(0.0, 0.4, 0.2)


func ring_half() -> float:
	return by_crowd(4.0, 4.7, 5.4, 7.2)


func build_world() -> void:
	var half: float = ring_half()
	Look.add_mat(self, half, Color("d9cbe8"), Color("cbbade"), 0)
	RoomKit.fence(self, half, "ropes", [Color("e2574c"), Color("f4f0e6"), Color("4aa3d8"), Color("e2574c")] as Array[Color])
	keep_inside(half, half)
	RoomKit.sock_ring(self)
	_gold_paint = Look.glow_material(GOLD_COLOR, 0.7)


func on_aliens_ready() -> void:
	super()
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		alien.windup = WINDUP
		alien.shove_reach = punch_reach
		alien.shove_lane = punch_lane
		alien.hitbox_scale = hitbox_scale
		alien.stun_scale = 0.7
		alien.hit_landed.connect(_on_hit)
		alien.dodged.connect(_on_dodged)
		alien.blocked.connect(_on_blocked)
		hearts[seat] = hearts_each
		_seen_hearts[seat] = hearts_each
		for counter: Dictionary in [_dodges, _seen_dodges, _blocks, _seen_blocks]:
			counter[seat] = 0
		gold_left[seat] = 0.0
		_make_gloves(alien)


func tick_round(delta: float) -> void:
	for seat: int in seats():
		gold_left[seat] = maxf((gold_left.get(seat, 0.0) as float) - delta, 0.0)
		alien_of(seat).shove_scale = 1.5 if (gold_left[seat] as float) > 0.0 else 1.0


func collect_state() -> Dictionary:
	var rows := PackedInt32Array()
	for seat: int in seats():
		rows.append_array([seat, hearts[seat] as int, _dodges[seat] as int, int((gold_left[seat] as float) > 0.0), _blocks[seat] as int])
	var state: Dictionary = super()
	state["r"] = rows
	return state


func apply_state(game_state: Dictionary) -> void:
	super(game_state)
	var rows: PackedInt32Array = game_state.get("r", PackedInt32Array())
	for at: int in range(0, rows.size() - 4, 5):
		var seat: int = rows[at]
		hearts[seat] = rows[at + 1]
		_dodges[seat] = rows[at + 2]
		gold_left[seat] = float(rows[at + 3])
		_blocks[seat] = rows[at + 4]


func _on_hit(alien: Alien, victim: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING or rest != Rest.NONE:
		return
	var seat: int = alien.player_index
	var target: int = victim.player_index
	var golden: bool = (gold_left[seat] as float) > 0.0
	gold_left[seat] = 0.0
	hearts[target] = maxi((hearts[target] as int) - (2 if golden else 1), 0)
	victim.stun_scale = 0.7
	if (hearts[target] as int) <= 0:
		knock_out(victim)


func _on_dodged(alien: Alien, attacker: Alien) -> void:
	if not is_authority() or phase != Phase.PLAYING or rest != Rest.NONE:
		return
	gold_left[alien.player_index] = GOLD_SECONDS
	_dodges[alien.player_index] = (_dodges[alien.player_index] as int) + 1
	attacker.stun_scale = 0.9
	attacker.receive_shove.call_deferred(attacker.facing() * 2.5)  # swung at air, fell over it


func _on_blocked(alien: Alien, _attacker: Alien) -> void:
	if is_authority():
		_blocks[alien.player_index] = ((_blocks[alien.player_index] as int) + 1) & 255


## Computer player: circle in, punch when in range, and sometimes read a punch in time.
func bot_think(bot: Bot, alien: Alien, _delta: float) -> void:
	if phase != Phase.PLAYING or rest != Rest.NONE or alien.is_ghost():
		return
	bot.effort = bot.by_level(0.62, 0.78, 0.95)
	var target: Alien = _nearest_rival(alien)
	if target == null:
		return
	var seat: int = alien.player_index
	var offset: Vector3 = (target.global_position - alien.global_position) * Vector3(1.0, 0.0, 1.0)
	var toward: Vector3 = offset.normalized()
	var threat: Alien = _punch_coming_at(alien)
	if threat == null:
		_bot_choice.erase(seat)
	elif not _bot_choice.has(seat):
		var luck: float = randf()  # decide once per punch, or it would dodge them all
		var dodges: float = bot.by_level(0.08, 0.26, 0.42)
		_bot_choice[seat] = "dodge" if luck < dodges else ("block" if luck < dodges + bot.by_level(0.08, 0.2, 0.28) else "")
	if threat != null and _bot_choice[seat] == "block":
		bot.press("block", 1.0)
		return
	if threat != null and _bot_choice[seat] == "dodge":
		var away: Vector3 = (alien.global_position - threat.global_position).normalized().cross(Vector3.UP)
		if (alien.global_position + away * 2.0).length() > (alien.global_position - away * 2.0).length():
			away = -away
		bot.steer(Vector2(away.x, away.z))
		if alien.facing().dot(away) > 0.7:
			bot.press("lunge", 1.0)
		return
	if target.is_stunned():
		bot.steer(Vector2(-toward.x, -toward.z) * (0.5 if offset.length() < 2.2 else 0.0))
	elif offset.length() > punch_reach - 0.4:
		var side: Vector3 = toward.cross(Vector3.UP) * (0.5 if seat % 2 == 0 else -0.5)
		bot.steer(Vector2(toward.x + side.x, toward.z + side.z))
	else:
		bot.steer(Vector2(toward.x, toward.z) * 0.4)
		if alien.facing().dot(toward) > 0.9:
			bot.press("shove", 0.9)


func _nearest_rival(alien: Alien) -> Alien:
	var best: Alien = null
	var best_score: float = INF
	for other: Alien in net_world.alien_list():
		if other == alien or other.is_ghost() or Teams.together(alien.player_index, other.player_index):
			continue
		var score: float = other.global_position.distance_to(alien.global_position) + (3.0 if other.is_stunned() else 0.0)
		if score < best_score:
			best_score = score
			best = other
	return best


func _punch_coming_at(alien: Alien) -> Alien:
	for other: Alien in net_world.alien_list():
		var offset: Vector3 = alien.global_position - other.global_position
		if other != alien and other.is_winding() and offset.length() < 2.3 and other.facing().dot(offset.normalized()) > 0.5:
			return other
	return null


# ---- The picture, on every machine ---------------------------------------------------

func _process(delta: float) -> void:
	for alien: Alien in net_world.alien_list():
		var seat: int = alien.player_index
		if _gloves.has(seat):
			_draw_gloves(alien, _gloves[seat] as Gloves, delta)
			_show_changes(alien, seat)


func _draw_gloves(alien: Alien, gloves: Gloves, delta: float) -> void:
	var golden: bool = (gold_left[alien.player_index] as float) > 0.0
	var winding: bool = alien.is_winding()
	gloves.left.visible = not alien.is_ghost()
	gloves.right.visible = not alien.is_ghost()
	if alien.swing_count() != gloves.seen_swings:
		gloves.seen_swings = alien.swing_count()
		gloves.out_time = 0.0
		gloves.reach.v = 20.0
	gloves.out_time += delta
	gloves.guard = lerpf(gloves.guard, 1.0 if alien.is_blocking() else 0.0, 1.0 - exp(-22.0 * delta))
	var goal: float = 0.72 if gloves.out_time < 0.09 else (-0.55 if winding else 0.0)
	gloves.reach.wobble(goal, 6.0 if gloves.out_time < 0.3 else 5.0, 0.55, delta)
	gloves.size.wobble(1.5 if winding or gloves.out_time < 0.12 else (1.2 if golden else 1.0), 5.0, 0.45, delta)
	var bob: float = sin(Time.get_ticks_msec() * 0.009 + float(alien.player_index)) * 0.04
	gloves.right.position = Vector3(0.44 - 0.3 * clampf(gloves.reach.x, 0.0, 1.0), 0.62 + bob, -0.46 - gloves.reach.x)
	gloves.left.position = Vector3(-0.44, 0.62 - bob, -0.46 + 0.25 * gloves.reach.x)
	# Blocking: both fists up, close together in front of the face.
	gloves.right.position = gloves.right.position.lerp(Vector3(0.21, 0.86 + bob * 0.4, -0.66), gloves.guard)
	gloves.left.position = gloves.left.position.lerp(Vector3(-0.21, 0.86 - bob * 0.4, -0.66), gloves.guard)
	gloves.right.scale = Vector3.ONE * gloves.size.x
	gloves.left.scale = Vector3.ONE * (1.2 if golden else 1.0)
	var paint: Material = _gold_paint if golden else _sock_paint[alien.player_index] as Material
	gloves.right.material_override = paint
	gloves.left.material_override = paint


func _show_changes(alien: Alien, seat: int) -> void:
	var at: Vector3 = alien.picture_position() + Vector3(0.0, 1.6, 0.0)
	if hearts[seat] != _seen_hearts[seat]:
		if (hearts[seat] as int) < (_seen_hearts[seat] as int):
			var last: bool = (hearts[seat] as int) <= 0
			Fx.popup(self, at + Vector3(0.0, 0.5 if last else 0.0, 0.0), "FLATTENED!" if last else "BOP!", Color("ff8d6b") if last else Color("fff2c9"), 120 if last else 90)
			if last:
				Fx.burst(self, at, Color("fff2c9"), 22, 8.0)
				add_shake(0.6)
		_seen_hearts[seat] = hearts[seat]
	if _dodges[seat] != _seen_dodges[seat]:
		_seen_dodges[seat] = _dodges[seat]
		Fx.popup(self, at + Vector3(0.0, 0.4, 0.0), "DODGED!", GOLD_COLOR, 110)
		Fx.ring(self, alien.picture_position(), GOLD_COLOR, 1.5)
		Sfx.play("score", -5.0 if alien.is_mine() else -12.0)
		alien.rumble(0.4, 0.1, 0.10)
	if _blocks[seat] != _seen_blocks[seat]:
		_seen_blocks[seat] = _blocks[seat]
		Fx.popup(self, at + Vector3(0.0, 0.3, 0.0), "BLOCKED!", Brand.BLUE.lightened(0.4), 100)
		Fx.ring(self, alien.picture_position() + Vector3(0.0, 0.6, 0.0), Brand.BLUE, 1.3)
		Sfx.play("clack", 0.0 if alien.is_mine() else -8.0, 0.7)
		alien.rumble(0.3, 0.3, 0.1)
	var left: int = hearts[seat]
	var stars: String = stars_of(seat) + ("\n" if (wins.get(seat, 0) as int) > 0 else "")
	alien.set_tag(stars if alien.is_ghost() else stars + ("♥" if _has_heart() else "●").repeat(left), seat_color(seat).lightened(0.35), 2.0)


static var _heart_known: int = -1


## Not every font has a heart.
static func _has_heart() -> bool:
	if _heart_known < 0:
		_heart_known = int((load("res://assets/fonts/fredoka_bold.tres") as Font).has_char("♥".unicode_at(0)))
	return _heart_known == 1


func _make_gloves(alien: Alien) -> void:
	var seat: int = alien.player_index
	_sock_paint[seat] = Look.toy_material(seat_color(seat).lightened(0.3), 0.85)
	var gloves := Gloves.new()
	gloves.left = _make_glove(alien)
	gloves.right = _make_glove(alien)
	gloves.seen_swings = alien.swing_count()
	_gloves[seat] = gloves


## A rolled-up sock: a soft ball with a cuff.
func _make_glove(alien: Alien) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = 0.27
	ball.height = 0.5
	var node := MeshInstance3D.new()
	node.mesh = ball
	var cuff := TorusMesh.new()
	cuff.inner_radius = 0.12
	cuff.outer_radius = 0.24
	var band := MeshInstance3D.new()
	band.mesh = cuff
	band.material_override = Look.toy_material(Color("f6f1e6"), 0.85)
	band.rotation.x = PI / 2.0
	band.position.z = 0.2
	node.add_child(band)
	alien.picture().add_child(node)
	return node
