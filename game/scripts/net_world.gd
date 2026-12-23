class_name NetWorld
extends Node
## Lives inside the lobby and the arena (always named "NetWorld", so network calls find it).
## Spawns one alien per seat, and moves the right data around:
##   host   - simulates everything, sends a snapshot of every alien each physics tick
##   client - sends its own inputs to the host and only displays snapshots
##   local  - nothing is sent; everyone plays on this machine

## MESSAGES CAN COME TOO LATE. While a scene is being swapped, the old NetWorld is already out of the
## tree but still gets what was on its way. `multiplayer` and `get_tree()` are null then, and in the
## game we hand out that is not an error message but a crash. So everything that is called from the
## network or by a signal of Net starts with `if not is_inside_tree(): return`.

signal status_received(text: String)
signal offer_received(offer: PackedInt32Array)

const ALIEN_SCENE_PATH: String = "res://scenes/shared/alien.tscn"
const SNAPSHOT_STRIDE: int = 6
const STATUS_INTERVAL: float = 0.25

## Text the lobby wants every client to show. The host fills this in.
var status_text: String = ""
## The games on the lobby's pads. The host fills this in; it travels along with the text.
var offer: PackedInt32Array = []
## Where each seat starts (a minigame may set its own list before adding this node).
var spawn_points: Array[Vector3] = Session.SPAWNS.duplicate()
## alien seat -> alien
var aliens: Dictionary[int, Alien] = {}

var _scene_root: Node3D
var _status_clock: float = 0.0
var _test_move_active: bool = false
var _test_move: Vector2 = Vector2.ZERO


class Seat extends RefCounted:
	var seat: int = 0
	var color_index: int = 0
	var character: int = 0
	var controller: Alien.Controller = Alien.Controller.LOCAL
	var input_player: int = 0
	var peer_id: int = 0


func _ready() -> void:
	_scene_root = get_parent() as Node3D
	Net.players_changed.connect(_sync_aliens)
	_sync_aliens()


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
			_status_clock += delta
			if _status_clock >= STATUS_INTERVAL and not status_text.is_empty():
				_status_clock = 0.0
				_rpc_status.rpc(status_text, offer)
		Net.Mode.CLIENT:
			_send_input()


func _seats() -> Array[Seat]:
	var seats: Array[Seat] = []
	if Net.mode == Net.Mode.LOCAL:
		for index: int in Session.player_count:
			var controller: Alien.Controller = Alien.Controller.REMOTE if Session.is_bot(index) else Alien.Controller.LOCAL
			seats.append(_make_seat(index, Session.color_indices[index], Session.character_indices[index], controller, index, 0))
		return seats
	var my_id: int = multiplayer.get_unique_id()
	for peer: int in Net.players:
		var entry: Array = Net.players[peer]
		var controller: Alien.Controller = Alien.Controller.PUPPET
		if Net.mode == Net.Mode.HOST:
			controller = Alien.Controller.LOCAL if peer == my_id else Alien.Controller.REMOTE
		seats.append(_make_seat(entry[0] as int, entry[1] as int, entry[2] as int, controller, 0, peer))
	return seats


func _make_seat(seat: int, color_index: int, character: int, controller: Alien.Controller, input_player: int, peer_id: int) -> Seat:
	var result := Seat.new()
	result.seat = seat
	result.color_index = color_index
	result.character = character
	result.controller = controller
	result.input_player = input_player
	result.peer_id = peer_id
	return result


func _sync_aliens() -> void:
	if not is_inside_tree():
		return
	var seats: Array[Seat] = _seats()
	var present: Array[int] = []
	for entry: Seat in seats:
		present.append(entry.seat)
		if aliens.has(entry.seat):
			aliens[entry.seat].set_body_color(Session.PALETTE[entry.color_index])
			aliens[entry.seat].set_character(entry.character)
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
	alien.body_color = Session.PALETTE[entry.color_index]
	alien.spawn_position = spawn_points[entry.seat]
	alien.position = spawn_points[entry.seat]
	_scene_root.add_child(alien)
	aliens[entry.seat] = alien
	if Session.is_bot(entry.seat):
		var bot := Bot.new()
		bot.name = "Bot"
		alien.add_child(bot)


func _alien_of_peer(peer: int) -> Alien:
	for alien: Alien in aliens.values():
		if alien.peer_id == peer:
			return alien
	return null


func _send_snapshot() -> void:
	if aliens.is_empty():
		return
	var data := PackedFloat32Array()
	for seat: int in aliens:
		var alien: Alien = aliens[seat]
		var at: Vector3 = alien.global_position
		data.append(float(seat))
		data.append(at.x)
		data.append(at.y)
		data.append(at.z)
		data.append(alien.facing_yaw())
		data.append(float(alien.pack_state()))
	_rpc_snapshot.rpc(data)


func _send_input() -> void:
	if not Net.is_online_ready() or alien_for_seat(Net.local_seat()) == null:
		return
	var move: Vector2 = _test_move
	if not _test_move_active:
		move = Input.get_vector(
				PlayerInput.action_name(0, "left"), PlayerInput.action_name(0, "right"),
				PlayerInput.action_name(0, "up"), PlayerInput.action_name(0, "down"))
	_rpc_move.rpc_id(1, move)
	for action: String in ["jump", "shove", "lunge", "grab"]:
		if Input.is_action_just_pressed(PlayerInput.action_name(0, action)):
			_rpc_action.rpc_id(1, action)
	if Input.is_action_just_released(PlayerInput.action_name(0, "jump")):
		_rpc_action.rpc_id(1, "jump_end")


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_move(move: Vector2) -> void:
	if not is_inside_tree() or Net.mode != Net.Mode.HOST:
		return
	var alien: Alien = _alien_of_peer(multiplayer.get_remote_sender_id())
	if alien != null:
		alien.set_remote_move(move)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_action(action: String) -> void:
	if not is_inside_tree() or Net.mode != Net.Mode.HOST:
		return
	var alien: Alien = _alien_of_peer(multiplayer.get_remote_sender_id())
	if alien != null:
		alien.queue_action(action)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_snapshot(data: PackedFloat32Array) -> void:
	if not is_inside_tree() or Net.mode != Net.Mode.CLIENT:
		return
	var index: int = 0
	while index + SNAPSHOT_STRIDE <= data.size():
		var alien: Alien = alien_for_seat(int(data[index]))
		if alien != null:
			alien.apply_snapshot(
					Vector3(data[index + 1], data[index + 2], data[index + 3]),
					data[index + 4], int(data[index + 5]))
		index += SNAPSHOT_STRIDE


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_status(text: String, now_offered: PackedInt32Array) -> void:
	if not is_inside_tree():
		return
	status_received.emit(text)
	offer_received.emit(now_offered)
