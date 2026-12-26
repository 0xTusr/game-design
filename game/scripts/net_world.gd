class_name NetWorld
extends Node
## Lives inside the lobby and the arena (always named "NetWorld", so network calls find it).
## Spawns one alien per seat, and moves the right data around:
##   host   - simulates everything, sends a snapshot of every alien each physics tick
##   client - sends its own inputs to the host and only displays snapshots
##   local  - nothing is sent; everyone plays on this machine

## The messages themselves live in Net (see "Messages for the scene we are in" there), never here:
## this node comes and goes with its scene.

signal status_received(text: String)
signal offer_received(offer: PackedInt32Array)
signal state_received(phase: int, time_left: float, whole: bool, part: Dictionary)
signal results_received(results: Array, after_text: String)
## Host: a friend's screen says what happened there. The game checks whether that can be.
signal claimed(alien: Alien, data: PackedByteArray)

const ALIEN_SCENE_PATH: String = "res://scenes/shared/alien.tscn"
## One alien in a snapshot: seat (1 byte), place (3 x 2), direction (2), what it is doing (2).
const SNAPSHOT_STRIDE: int = 11
const PLACE_STEPS: float = 200.0  # half a centimetre, up to 163 m from the middle
const STATUS_INTERVAL: float = 1.0
## How our own alien moves goes to each friend when it changes, and now and then.
const FEEL_EVERY: int = 12
const MOVE_EVERY: int = 3  # ticks between "still holding the same direction"
## Actions from here on are not a button but a number from 0 to 1, in hundredths (see send_answer).
const ANSWER: int = 100
const CLAIM_MOST: int = 16  # bytes in a claim (see send_claim)
const ACTIONS: PackedStringArray = ["jump", "jump_end", "shove", "lunge", "grab", "block"]

## Text the lobby wants every client to show. The host fills this in.
var status_text: String = ""
## The games on the lobby's pads. The host fills this in; it travels along with the text.
var offer: PackedInt32Array = []
## Where each seat starts (a minigame may set its own list before adding this node).
var spawn_points: Array[Vector3] = Session.SPAWNS.duplicate()
## alien seat -> alien
var aliens: Dictionary[int, Alien] = {}
var _looks: Dictionary[int, Array] = {}  # seat -> what it was last dressed as

## Tells our messages from those of the scene before or after this one.
var tag: int = 0

var _scene_root: Node3D
var _sent_status: Array = []
var _sent_feel: Dictionary[int, PackedByteArray] = {}  # seat -> what its player was last told
var _feel_ticks: int = 0
var _sent_move: Vector2i = Vector2i.ZERO
var _move_repeats: int = 0
var _move_ticks: int = 0
var _status_clock: float = 0.0
var _test_move_active: bool = false
var _test_move: Vector2 = Vector2.ZERO


class Seat extends RefCounted:
	var seat: int = 0
	var color_index: int = 0
	var character: int = 0
	var hat: int = 0
	var glasses: int = 0
	var controller: Alien.Controller = Alien.Controller.LOCAL
	var input_player: int = 0
	var peer_id: int = 0


func _ready() -> void:
	_scene_root = get_parent() as Node3D
	tag = tag_of(_scene_root.scene_file_path)
	Net.world = self
	Net.players_changed.connect(sync_aliens)
	sync_aliens()


func _exit_tree() -> void:
	if Net.world == self:
		Net.world = null


static func tag_of(path: String) -> int:
	return path.hash() & 0xFFFF


func alien_for_seat(seat: int) -> Alien:
	if aliens.has(seat):
		return aliens[seat]
	return null


## All aliens in seat order.
func alien_list() -> Array[Alien]:
	var seats: Array = aliens.keys()
	seats.sort()
	var result: Array[Alien] = []
	for seat: int in seats:
		result.append(aliens[seat])
	return result


## Tests use this to make a client "hold" a direction without a keyboard.
func set_test_move(move: Vector2) -> void:
	_test_move_active = true
	_test_move = move


func _enter_tree() -> void:
	process_physics_priority = 100  # after the aliens have moved, so friends get this tick, not the last one


func _physics_process(delta: float) -> void:
	match Net.mode:
		Net.Mode.HOST:
			_send_snapshot()
			_send_feel()
			_status_clock += delta
			if not status_text.is_empty() and (_status_clock >= STATUS_INTERVAL or _sent_status != [status_text, offer]):
				_status_clock = 0.0
				_sent_status = [status_text, offer]
				Net._rpc_status.rpc(tag, status_text, offer)
		Net.Mode.CLIENT:
			_send_input()


func _seats() -> Array[Seat]:
	var seats: Array[Seat] = []
	if Net.mode == Net.Mode.LOCAL:
		for index: int in Session.player_count:
			var controller: Alien.Controller = Alien.Controller.REMOTE if Session.is_bot(index) else Alien.Controller.LOCAL
			seats.append(_make_seat(index, Session.color_indices[index], Session.character_indices[index], Session.hat_of(index), Session.glasses_of(index), controller, index, 0))
		return seats
	var my_id: int = multiplayer.get_unique_id()
	for peer: int in Net.players:
		var entry: Array = Net.players[peer]
		var controller: Alien.Controller = Alien.Controller.PUPPET
		if Net.mode == Net.Mode.HOST:
			controller = Alien.Controller.LOCAL if peer == my_id else Alien.Controller.REMOTE
		seats.append(_make_seat(entry[0] as int, entry[1] as int, entry[2] as int, entry[3] as int, entry[5] as int, controller, 0, peer))
	return seats


func _make_seat(seat: int, color_index: int, character: int, hat: int, glasses: int, controller: Alien.Controller, input_player: int, peer_id: int) -> Seat:
	var result := Seat.new()
	result.seat = seat
	result.color_index = color_index
	result.character = character
	result.hat = hat
	result.glasses = glasses
	result.controller = controller
	result.input_player = input_player
	result.peer_id = peer_id
	return result


func sync_aliens() -> void:
	if not is_inside_tree():
		return
	var seats: Array[Seat] = _seats()
	var present: Array[int] = []
	for entry: Seat in seats:
		present.append(entry.seat)
		if aliens.has(entry.seat) and aliens[entry.seat].peer_id != entry.peer_id:
			aliens[entry.seat].queue_free()  # the seat changed hands: a friend sits where a computer player was
			aliens.erase(entry.seat)
		if aliens.has(entry.seat):
			# Only what changed: a game may dress its aliens up (Clone Audit), and this also runs when somebody leaves.
			var look: Array[int] = [entry.color_index, entry.character, entry.hat, entry.glasses]
			if _looks.get(entry.seat, []) != look:
				_looks[entry.seat] = look
				aliens[entry.seat].set_body_color(Session.PALETTE[entry.color_index])
				aliens[entry.seat].set_character(entry.character)
				aliens[entry.seat].set_hat(entry.hat)
				aliens[entry.seat].set_glasses(entry.glasses)
		else:
			_spawn(entry)
	for seat: int in aliens.keys():
		if not present.has(seat):
			aliens[seat].queue_free()
			aliens.erase(seat)


func _spawn(entry: Seat) -> void:
	var scene: PackedScene = load(ALIEN_SCENE_PATH)
	var alien := scene.instantiate() as Alien
	alien.player_index = entry.seat
	alien.input_player = entry.input_player
	alien.controller = entry.controller
	alien.peer_id = entry.peer_id
	alien.character = entry.character
	alien.hat = entry.hat
	alien.glasses = entry.glasses
	_looks[entry.seat] = [entry.color_index, entry.character, entry.hat, entry.glasses] as Array[int]
	alien.body_color = Session.PALETTE[entry.color_index]
	alien.spawn_position = spawn_points[entry.seat]
	alien.position = spawn_points[entry.seat]
	alien.can_block = not _scene_root.has_method("allows_block") or _scene_root.call("allows_block")
	alien.can_catch = _scene_root.has_method("allows_catch") and _scene_root.call("allows_catch")
	alien.process_mode = process_mode  # off while the room is being built: there is no floor yet
	_scene_root.add_child(alien)
	aliens[entry.seat] = alien
	if Session.is_bot(entry.seat) and Net.mode != Net.Mode.CLIENT:
		var bot := Bot.new()
		bot.name = "Bot"
		alien.add_child(bot)


func _alien_of_peer(peer: int) -> Alien:
	for alien: Alien in aliens.values():
		if alien.peer_id == peer:
			return alien
	return null


func _send_snapshot() -> void:
	if not aliens.is_empty():
		Net._rpc_snapshot.rpc(tag, pack_snapshot())


func _send_feel() -> void:
	_feel_ticks += 1
	for seat: int in aliens:
		var alien: Alien = aliens[seat]
		if alien.controller != Alien.Controller.REMOTE or alien.peer_id <= 1:
			continue
		var data: PackedByteArray = OwnSteps.pack_feel(alien)
		if _sent_feel.get(seat, PackedByteArray()) != data or _feel_ticks % FEEL_EVERY == 0:
			_sent_feel[seat] = data
			Net._rpc_feel.rpc_id(alien.peer_id, tag, data)


func pack_snapshot() -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(aliens.size() * SNAPSHOT_STRIDE)
	var at: int = 0
	for seat: int in aliens:
		var alien: Alien = aliens[seat]
		var place: Vector3 = alien.global_position
		data.encode_u8(at, seat)
		for axis: int in 3:
			data.encode_s16(at + 1 + 2 * axis, clampi(roundi(place[axis] * PLACE_STEPS), -32768, 32767))
		data.encode_s16(at + 7, roundi(wrapf(alien.facing_yaw(), -PI, PI) / PI * 32767.0))
		data.encode_u16(at + 9, alien.pack_state())
		at += SNAPSHOT_STRIDE
	return data


func receive_snapshot(data: PackedByteArray) -> void:
	for at: int in range(0, data.size() - SNAPSHOT_STRIDE + 1, SNAPSHOT_STRIDE):
		var alien: Alien = alien_for_seat(data.decode_u8(at))
		if alien != null:
			alien.apply_snapshot(
					Vector3(data.decode_s16(at + 1), data.decode_s16(at + 3), data.decode_s16(at + 5)) / PLACE_STEPS,
					float(data.decode_s16(at + 7)) / 32767.0 * PI, data.decode_u16(at + 9))


func _send_input() -> void:
	if not Net.is_online_ready() or alien_for_seat(Net.local_seat()) == null:
		return
	_send_move(Vector2i((my_move() * 127.0).round()))
	if not PlayerInput.can_press():
		return
	for action: String in ["jump", "shove", "lunge", "grab", "block"] as Array[String]:
		if Input.is_action_just_pressed(PlayerInput.action_name(0, action)):
			send_action(action)
	if Input.is_action_just_released(PlayerInput.action_name(0, "jump")):
		send_action("jump_end")


## A friend's own stick, right now.
func my_move() -> Vector2:
	if _test_move_active:
		return _test_move
	if PlayerInput.is_typing():
		return Vector2.ZERO
	return Input.get_vector(
			PlayerInput.action_name(0, "left"), PlayerInput.action_name(0, "right"),
			PlayerInput.action_name(0, "up"), PlayerInput.action_name(0, "down"))


## A new direction goes out at once, and twice more in case one gets lost; after that now and then.
func _send_move(move: Vector2i) -> void:
	_move_ticks += 1
	if move != _sent_move:
		# A real turn goes at once; a stick that trembles may wait for company, the server counts messages.
		if Net.room != null and Vector2(move - _sent_move).length() > 40.0:
			Net.room.hurry()
		_sent_move = move
		_move_repeats = 3
	if _move_repeats > 0 or _move_ticks >= MOVE_EVERY:
		_move_repeats -= 1
		_move_ticks = 0
		Net._rpc_move.rpc_id(1, tag, move.x, move.y)


func send_action(action: String) -> void:
	var own: Alien = alien_for_seat(Net.local_seat())
	if own != null:
		own.press_ahead(action)
	Net._rpc_action.rpc_id(1, tag, ACTIONS.find(action))


## Timing games: this PC tells the host where the marker was, so a slow connection never makes you miss.
func send_answer(value: float) -> void:
	Net._rpc_action.rpc_id(1, tag, ANSWER + roundi(clampf(value, 0.0, 1.0) * 100.0))


## The same for a game where one number is not enough: a few bytes of its own (Blaster Coaster: when, at what, and which way).
func send_claim(data: PackedByteArray) -> void:
	Net._rpc_claim.rpc_id(1, tag, data)


func receive_claim(peer: int, data: PackedByteArray) -> void:
	var alien: Alien = _alien_of_peer(peer)
	if alien != null:
		claimed.emit(alien, data)


func receive_move(peer: int, move: Vector2) -> void:
	var alien: Alien = _alien_of_peer(peer)
	if alien != null:
		alien.set_remote_move(move)


func receive_action(peer: int, action: int) -> void:
	var alien: Alien = _alien_of_peer(peer)
	if alien != null and action >= ANSWER and action <= ANSWER + 100:
		alien.answered.emit(alien, float(action - ANSWER) / 100.0)
	elif alien != null and action >= 0 and action < ACTIONS.size():
		alien.queue_action(ACTIONS[action])
