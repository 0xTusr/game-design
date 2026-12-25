class_name FrontDoor
extends Node
## Lets friends in from anywhere without extra programs: asks the host's own router (UPnP) to pass
## one UDP port on to this PC while the lobby is open, and takes that back when it closes.
## Asking takes a few seconds, so it happens on a thread. Lives inside Net.

signal changed

enum State { CLOSED, OPENING, OPEN, FAILED }

const NAME: String = "Party Invaders"
## If the game crashes, the router forgets about us after this many seconds.
const LEASE: int = 8 * 60 * 60

var state: State = State.CLOSED
## Where friends find us from outside, while OPEN.
var address: String = ""
## Why it did not work, while FAILED.
var reason: String = ""

var _port: int = 0
var _wanted: bool = false
var _router: UPNP
var _opener: Thread
var _closer: Thread


func open(port: int) -> void:
	if OS.has_feature("web"):
		return  # a browser cannot let anybody in; it uses rooms
	_wanted = true
	if _opener != null:
		return  # still asking; _answered looks at _wanted
	_port = port
	_set_state(State.OPENING)
	_opener = Thread.new()
	_opener.start(_open_on_thread.bind(port, _closer))
	_closer = null


func close() -> void:
	_wanted = false
	if state == State.OPEN:
		_shut(_router, _port)
	if state != State.CLOSED:
		_set_state(State.CLOSED)


## Runs on the thread. `before` is an older closing that has to be finished first.
func _open_on_thread(port: int, before: Thread) -> Array:
	if before != null:
		before.wait_to_finish()
	var answer: Array = _ask_router(port)
	_answered.call_deferred(answer)
	return answer


## [router or null, outside address, why not]. Takes seconds. Tests replace this.
func _ask_router(port: int) -> Array:
	if not Options.use_file:  # a test: whatever it presses, never open the founder's own router
		return [null, "", "Not in a test."]
	var router := UPNP.new()
	if router.discover(2500, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS:
		return [null, "", "Your router does not answer (UPnP is off)."]
	var gate: UPNPDevice = router.get_gateway()
	if gate == null or not gate.is_valid_gateway():
		return [null, "", "Your router does not answer (UPnP is off)."]
	var outside: String = router.query_external_address()
	if not is_public(outside):
		return [null, "", "Your internet provider shares one address between homes."]
	var answer: int = router.add_port_mapping(port, port, NAME, "UDP", LEASE)
	if answer != UPNP.UPNP_RESULT_SUCCESS:  # some routers only know "until I say stop"
		answer = router.add_port_mapping(port, port, NAME, "UDP", 0)
	if answer != UPNP.UPNP_RESULT_SUCCESS:
		return [null, "", "Your router said no (%d)." % answer]
	return [router, outside, ""]


## Runs on a thread. Tests replace this.
func _tell_router_to_close(router: UPNP, port: int) -> void:
	router.delete_port_mapping(port, "UDP")


func _answered(answer: Array) -> void:
	_opener.wait_to_finish()
	_opener = null
	var router: UPNP = answer[0]
	if not _wanted:  # the lobby closed while we were asking
		if router != null:
			_shut(router, _port)
		return
	_router = router
	address = answer[1]
	reason = answer[2]
	_set_state(State.OPEN if router != null else State.FAILED)


func _shut(router: UPNP, port: int) -> void:
	if _closer != null:
		_closer.wait_to_finish()
	_closer = Thread.new()
	_closer.start(_tell_router_to_close.bind(router, port))
	_router = null


func _set_state(value: State) -> void:
	state = value
	if value != State.OPEN:
		address = ""
	changed.emit()


## Quitting: never leave the router open behind us.
func _exit_tree() -> void:
	close()
	if _opener != null:
		var opener: Thread = _opener
		_opener = null
		var answer: Array = opener.wait_to_finish()
		if answer[0] != null:
			_tell_router_to_close(answer[0] as UPNP, _port)
	if _closer != null:
		_closer.wait_to_finish()
		_closer = null


## False for addresses that only exist inside a home, or that a provider shares between homes.
static func is_public(text: String) -> bool:
	var parts: PackedStringArray = text.split(".")
	if parts.size() != 4 or not text.is_valid_ip_address():
		return false
	var first: int = int(parts[0])
	var second: int = int(parts[1])
	if first == 0 or first == 10 or first == 127 or first >= 224:
		return false
	if first == 100 and second >= 64 and second <= 127 or first == 192 and second == 168 or first == 169 and second == 254:
		return false
	return not (first == 172 and second >= 16 and second <= 31)
