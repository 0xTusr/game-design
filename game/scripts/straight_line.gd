class_name StraightLine
extends RefCounted
## Browser only: a line straight to one person in the room, next to the room server (WebRTC). It carries what may get lost:
## where everybody is and which way a stick points. That skips the way past the server, and one lost packet holds nothing up.
## Everything that has to arrive still goes through the room, and so does all the rest while the line does not work: many
## routers let nobody in. RoomPeer decides per message (`works`). The two agree on it through the room (`Net.send_line_word`).

## Only asked "what is my address from outside?". It never sees the game.
const HELPERS: PackedStringArray = ["stun:stun.cloudflare.com:3478"]
const SIGN_EVERY_MS: int = 250
const SILENT_MS: int = 900
const STUCK_BYTES: int = 32 * 1024
const MOST_BYTES: int = 12000
const MOST_WORD: int = 8000

## First byte of a message: a sign of life with "I hear you" or without, or letters for the game.
enum Kind { DEAF, HEARS, LETTERS }

## (kind: String, text: String): to be told to the other one, through the room.
var tell: Callable
## [flags, bytes] that came in.
var inbox: Array[Array] = []
var began: int = Time.get_ticks_msec()

var _line := WebRTCPeerConnection.new()
var _channel: WebRTCDataChannel
var _outbox := PackedByteArray([Kind.LETTERS])
var _heard: int = -100000
var _hears_us: bool = false
var _signed: int = 0
var _knows_them: bool = false
var _answer_with: String = "offer"  # what we wait for from the other one
var _early: Array[Array] = []  # addresses that came before their description


static func possible() -> bool:
	return OS.has_feature("web") and Options.straight


func _init(told: Callable, first: bool) -> void:
	tell = told
	_line.initialize({"iceServers": [{"urls": HELPERS}]})
	_line.session_description_created.connect(_on_description)
	_line.ice_candidate_created.connect(_on_address)
	_channel = _line.create_data_channel("fast", {"negotiated": true, "id": 1, "ordered": true, "maxRetransmits": 0})
	if first:
		_answer_with = "answer"
		_line.create_offer()


func _on_description(type: String, sdp: String) -> void:
	_line.set_local_description(type, sdp)
	tell.call(type, sdp)


func _on_address(media: String, index: int, address: String) -> void:
	tell.call("address", JSON.stringify([media, index, address]))


## The other one said something about the line. It comes from somebody else's PC, so nothing in it is trusted.
func hear(kind: String, text: String) -> void:
	if text.length() > MOST_WORD:
		return
	match kind:
		"offer", "answer":
			if _knows_them or kind != _answer_with or _line.set_remote_description(kind, text) != OK:
				return
			_knows_them = true
			for address: Array in _early:
				_line.add_ice_candidate(address[0] as String, address[1] as int, address[2] as String)
			_early.clear()
		"address":
			var parts: Array = []
			var read: Variant = JSON.parse_string(text)
			if read is Array:
				parts = read
			if parts.size() != 3 or not parts[0] is String or not parts[1] is float or not parts[2] is String or _early.size() > 40:
				return
			var address: Array = [parts[0], int(parts[1] as float), parts[2]]
			if _knows_them:
				_line.add_ice_candidate(address[0] as String, address[1] as int, address[2] as String)
			else:
				_early.append(address)


func _is_open() -> bool:
	return _channel != null and _channel.get_ready_state() == WebRTCDataChannel.STATE_OPEN


## Both hear each other right now.
func works() -> bool:
	return _hears_us and _is_open() and Time.get_ticks_msec() - _heard < SILENT_MS


func poll() -> void:
	_line.poll()
	if not _is_open():
		return
	_channel.poll()
	while _channel.get_available_packet_count() > 0:
		_read(_channel.get_packet())
	var now: int = Time.get_ticks_msec()
	if now - _signed >= SIGN_EVERY_MS:
		_signed = now
		_channel.put_packet(PackedByteArray([Kind.HEARS if now - _heard < SILENT_MS else Kind.DEAF]))


func _read(data: PackedByteArray) -> void:
	if data.is_empty():
		return
	_heard = Time.get_ticks_msec()
	if data[0] != Kind.LETTERS:
		_hears_us = data[0] == Kind.HEARS
		return
	var at: int = 1
	while at + 3 <= data.size():
		var size: int = data.decode_u16(at + 1)
		if at + 3 + size > data.size():
			return
		inbox.append([data.decode_u8(at), data.slice(at + 3, at + 3 + size)])
		at += 3 + size


## False: too big for this line, send it through the room.
func put(flags: int, bytes: PackedByteArray) -> bool:
	if bytes.size() + 4 > MOST_BYTES:
		return false
	if _channel.get_buffered_amount() > STUCK_BYTES:
		return true  # it would only arrive too late
	if _outbox.size() + bytes.size() + 3 > MOST_BYTES:
		_flush()
	if _outbox.size() == 1:
		_flush.call_deferred()  # at the end of this step, with everything else that is said in it
	var head := PackedByteArray([flags, 0, 0])
	head.encode_u16(1, bytes.size())
	_outbox.append_array(head)
	_outbox.append_array(bytes)
	return true


func _flush() -> void:
	if _outbox.size() > 1 and _is_open():
		_channel.put_packet(_outbox)
	_outbox = PackedByteArray([Kind.LETTERS])


func last_heard() -> int:
	return _heard


## Broken for good: the browser gave up on it.
func is_dead() -> bool:
	return _line.get_connection_state() in [WebRTCPeerConnection.STATE_FAILED, WebRTCPeerConnection.STATE_CLOSED]


func close() -> void:
	inbox.clear()
	_channel.close()
	_line.close()
