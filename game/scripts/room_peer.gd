class_name RoomPeer
extends MultiplayerPeerExtension
## Plays online through our room server (web/worker.js) instead of straight from PC to PC. Works in a
## browser and behind every router, because everybody only calls out. The host still decides everything.
## Everything said between two frames goes out as one message: the server counts messages, not bytes.

const HOST: int = 1
## Movements may wait this long for company. Anything that has to arrive goes at once.
const GATHER_MS: int = 30
## The host of a small round sends twice as often: friends see everybody a little earlier. (With eight that would be too many messages.)
const GATHER_FEW_MS: int = 15
const FEW_FRIENDS: int = 3
## A straight line that does not work after this long is given up, and tried again a little later.
const LINE_WAIT_MS: int = 15000
const LINE_AGAIN_MS: int = 20000
const LINE_TRIES: int = 3
## How often we ask the room server for a sign of life, to know how far away it is. It answers without waking up the room.
const ASK_EVERY_MS: int = 500
## This much unsent means the connection is stuck: new movements are dropped, they would arrive too late.
const STUCK_BYTES: int = 48 * 1024
const MOST_BYTES: int = 60000
const REASONS: Dictionary[String, String] = {
	"no_room": "There is no room with that code. Is the host's lobby still open?",
	"full": "That lobby is full.",
	"removed": "The host removed you from the lobby.",
	"over": "The host left the game.",
	"too_long": "The room was open for a very long time, so it was closed.",
}

## The four letters friends type.
var code: String = ""
## Why it ended, in words for the player ("" = no idea).
var reason: String = ""

## Straight to somebody, next to the room (browser only): id -> line.
var lines: Dictionary[int, StraightLine] = {}
var _line_tries: Dictionary[int, int] = {}
var _line_later: Dictionary[int, int] = {}  # id -> when to try again

var _socket := WebSocketPeer.new()
var _status: ConnectionStatus = CONNECTION_CONNECTING
var _id: int = 0
var _is_host: bool = false
var _who: Dictionary[int, String] = {}  # everybody we are connected to -> nameless mark of their connection
var _inbox: Array[Array] = []  # [sender, flags, bytes]
var _outbox: Array[Array] = []  # [receivers, flags, bytes]
var _outbox_bytes: int = 0
var _hurry: bool = false
var _over: bool = false
## Milliseconds to the room server and back, -1 = not known yet.
var trip: int = -1
## The slowest answer since somebody last asked (take_slowest).
var _slowest: int = -1
var _waits: bool = false  # for an answer to our last question
var _asked: int = 0
var _last_sent: int = 0
var _target: int = 0
var _channel: int = 0
var _mode: TransferMode = TRANSFER_MODE_RELIABLE
var _refusing: bool = false
## For the tests: messages and bytes that went out.
var sent_messages: int = 0
var sent_bytes: int = 0


## `server` is like wss://example.com, without anything after it. An empty room means: open a new one.
func start(server: String, room: String = "") -> Error:
	_is_host = room.is_empty()
	_id = HOST if _is_host else 0
	_socket.inbound_buffer_size = 1 << 20
	_socket.outbound_buffer_size = 1 << 20
	_socket.max_queued_packets = 4096
	var error: Error = _socket.connect_to_url("%s/room/%s" % [server, "new" if _is_host else room])
	if error != OK:
		_status = CONNECTION_DISCONNECTED
	return error


## The same friend has the same mark every time they join this room.
func who(id: int) -> String:
	return _who.get(id, "")


func _poll() -> void:
	if _status == CONNECTION_DISCONNECTED:
		return
	if _over:  # everything that came before the end has been read by now
		_end()
		_socket.close(1000)
		_say_goodbye(_socket)  # hanging up can take a while, nobody has to wait for it
		return
	_socket.poll()
	while _status != CONNECTION_DISCONNECTED and _socket.get_available_packet_count() > 0:
		var data: PackedByteArray = _socket.get_packet()
		if _socket.was_string_packet():
			_on_order(data.get_string_from_utf8())
		else:
			_unpack(data)
	if _status != CONNECTION_DISCONNECTED and _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		if reason.is_empty():
			reason = REASONS.get(_socket.get_close_reason(), "")
		_over = true
		return
	_poll_lines()
	var now: int = Time.get_ticks_msec()
	if now - _last_sent >= (GATHER_FEW_MS if _is_host and _who.size() <= FEW_FRIENDS else GATHER_MS):
		_flush()
	if _status == CONNECTION_CONNECTED and now - _asked >= (5000 if _waits else ASK_EVERY_MS) and _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_asked = now
		_waits = true
		_socket.send_text("ping")


## Milliseconds of the slowest answer from the room server since the last time, -1 = there was none.
func take_slowest() -> int:
	var worst: int = _slowest
	_slowest = -1
	return worst


# ---- Straight lines ----------------------------------------------------------------------

## Host: this friend is in, try to reach them without the detour.
func open_line(id: int) -> void:
	_line_tries[id] = 0
	_line_later[id] = 0


func _new_line(id: int, first: bool) -> void:
	_drop_line(id)
	lines[id] = StraightLine.new(Net.send_line_word.bind(id), first)


func _drop_line(id: int) -> void:
	if lines.has(id):
		lines[id].close()
		lines.erase(id)


func hear_line(id: int, kind: String, text: String) -> void:
	if not StraightLine.possible() or not _who.has(id):
		return
	if kind == "offer" and not _is_host:
		_new_line(id, false)
	if lines.has(id):
		lines[id].hear(kind, text)


func line_works(id: int) -> bool:
	return lines.has(id) and lines[id].works()


func _poll_lines() -> void:
	if not StraightLine.possible():
		for id: int in lines.keys():
			_drop_line(id)
		return
	var now: int = Time.get_ticks_msec()
	for id: int in lines.keys():
		var line: StraightLine = lines[id]
		line.poll()
		for letter: Array in line.inbox:
			_inbox.append([id, letter[0], letter[1]])
		line.inbox.clear()
		if line.works():
			_line_tries[id] = 0
		elif _is_host and (line.is_dead() or now - maxi(line.began, line.last_heard()) > LINE_WAIT_MS):
			_drop_line(id)
			_line_later[id] = now + LINE_AGAIN_MS
	if not _is_host:
		return
	for id: int in _line_later:
		if not lines.has(id) and _who.has(id) and now >= _line_later[id] and _line_tries[id] < LINE_TRIES:
			_line_tries[id] += 1
			_new_line(id, true)


## Our own stick turned: do not wait for company.
func hurry() -> void:
	_hurry = true
	_flush.call_deferred()


func _on_order(text: String) -> void:
	if text == "pong":
		var took: int = Time.get_ticks_msec() - _asked
		_waits = false
		_slowest = maxi(_slowest, took)
		trip = took if trip < 0 else roundi(lerpf(float(trip), float(took), 0.15))
		return
	var order: Dictionary = JSON.parse_string(text) as Dictionary
	if order.is_empty():
		return
	var id: int = int(order.get("id", 0) as float)
	match order.get("t", "") as String:
		"open":
			code = order.get("code", "")
			Net.last_near = str(order.get("near", ""))
			_status = CONNECTION_CONNECTED
		"in":
			code = order.get("code", "")
			Net.last_near = str(order.get("near", ""))
			_id = id
			_status = CONNECTION_CONNECTED
			_who[HOST] = ""
			peer_connected.emit(HOST)
		"join":
			_who[id] = order.get("who", "")
			peer_connected.emit(id)
		"gone":
			if _who.erase(id):
				_forget(id)
				peer_disconnected.emit(id)
		"no", "over":
			reason = REASONS.get(order.get("why", "over"), "The connection to the room was lost.")
			_over = true


func _unpack(data: PackedByteArray) -> void:
	var at: int = 0
	while at + 7 <= data.size():
		var size: int = data.decode_u16(at + 5)
		if at + 7 + size > data.size():
			return
		var from: int = data.decode_u32(at)
		if _who.has(from):  # not from somebody we just put out
			_inbox.append([from, data.decode_u8(at + 4), data.slice(at + 7, at + 7 + size)])
		at += 7 + size


func _flush() -> void:
	if _outbox.is_empty() or _status != CONNECTION_CONNECTED or _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	var data := PackedByteArray()
	for letter: Array in _outbox:
		var to: PackedInt32Array = letter[0]
		var bytes: PackedByteArray = letter[2]
		var end := PackedByteArray([letter[1], 0, 0])
		end.encode_u16(1, bytes.size())
		data.append(to.size())
		data.append_array(to.to_byte_array())
		data.append_array(end)
		data.append_array(bytes)
	_outbox.clear()
	_outbox_bytes = 0
	_hurry = false
	_last_sent = Time.get_ticks_msec()
	sent_messages += 1
	sent_bytes += data.size()
	_socket.send(data, WebSocketPeer.WRITE_MODE_BINARY)


func _put_packet_script(bytes: PackedByteArray) -> Error:
	if _status != CONNECTION_CONNECTED:
		return ERR_UNCONFIGURED
	if bytes.size() > MOST_BYTES:
		return ERR_OUT_OF_MEMORY
	var must_arrive: bool = _mode == TRANSFER_MODE_RELIABLE
	var flags: int = int(_mode) | _channel << 2
	if not must_arrive:
		var to_one: int = _target if _is_host else HOST
		if line_works(to_one) and lines[to_one].put(flags, bytes):
			return OK
		if _socket.get_current_outbound_buffered_amount() > STUCK_BYTES:
			return OK
	# The host says the same thing to each friend in turn: send it once, with all their names on it.
	if _is_host and _target > 0 and not _outbox.is_empty():
		var last: Array = _outbox.back()
		var names: PackedInt32Array = last[0]
		if last[1] == flags and not names.is_empty() and not names.has(_target) and last[2] == bytes:
			names.append(_target)
			last[0] = names
			_outbox_bytes += 4
			return OK
	if _outbox_bytes + bytes.size() + 64 > MOST_BYTES:
		_flush()
	var to: PackedInt32Array = []
	if _is_host and _target > 0:
		to.append(_target)
	elif _is_host and _target < 0:
		for id: int in _who:
			if id != -_target:
				to.append(id)
		if to.is_empty():
			return OK
	_outbox.append([to, flags, bytes])
	_outbox_bytes += 4 + 4 * to.size() + bytes.size()
	if must_arrive and not _hurry:
		_hurry = true
		_flush.call_deferred()  # at the end of this step, with everything else that is said in it
	return OK


func _end() -> void:
	var was: ConnectionStatus = _status
	_status = CONNECTION_DISCONNECTED
	for id: int in lines.keys():
		_drop_line(id)
	var ids: Array = _who.keys()
	_who.clear()
	if was == CONNECTION_CONNECTED:
		for id: int in ids:
			peer_disconnected.emit(id)


func _close() -> void:
	if _status == CONNECTION_DISCONNECTED:
		return
	_flush()
	_status = CONNECTION_DISCONNECTED
	for id: int in lines.keys():
		_drop_line(id)
	_who.clear()
	_inbox.clear()
	_socket.close(1000)
	_say_goodbye(_socket)


## The goodbye only leaves while somebody keeps asking the socket, and we are about to be thrown away.
static func _say_goodbye(socket: WebSocketPeer) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for turn: int in 120:
		socket.poll()
		if tree == null or socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			return
		await tree.process_frame


func _disconnect_peer(id: int, force: bool) -> void:
	if not _is_host:
		_close()
		return
	if not _who.erase(id):
		return
	_forget(id)
	_flush()  # what we still wanted to tell them
	_socket.send_text(JSON.stringify({"t": "drop", "id": id}))
	if not force:
		peer_disconnected.emit(id)


## Nobody may read letters from somebody who has gone: the engine complains about a stranger.
func _forget(id: int) -> void:
	_drop_line(id)
	_line_later.erase(id)
	_line_tries.erase(id)
	_inbox = _inbox.filter(func(letter: Array) -> bool: return letter[0] != id)


func _get_packet_script() -> PackedByteArray:
	return PackedByteArray() if _inbox.is_empty() else _inbox.pop_front()[2] as PackedByteArray


func _get_available_packet_count() -> int:
	return _inbox.size()


func _get_packet_peer() -> int:
	return 0 if _inbox.is_empty() else _inbox[0][0] as int


func _get_packet_channel() -> int:
	return 0 if _inbox.is_empty() else (_inbox[0][1] as int) >> 2


func _get_packet_mode() -> TransferMode:
	return TRANSFER_MODE_RELIABLE if _inbox.is_empty() else ((_inbox[0][1] as int) & 3) as TransferMode


func _get_max_packet_size() -> int:
	return MOST_BYTES


func _get_connection_status() -> ConnectionStatus:
	return _status


func _get_unique_id() -> int:
	return _id


func _is_server() -> bool:
	return _is_host


func _is_server_relay_supported() -> bool:
	return false


func _set_target_peer(id: int) -> void:
	_target = id


func _set_transfer_channel(channel: int) -> void:
	_channel = channel


func _get_transfer_channel() -> int:
	return _channel


func _set_transfer_mode(mode: TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> TransferMode:
	return _mode


func _set_refuse_new_connections(enable: bool) -> void:
	_refusing = enable


func _is_refusing_new_connections() -> bool:
	return _refusing
