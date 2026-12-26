extends Node
## Autoload "Net": who is connected, and the host/join plumbing.
## The host owns the truth. Clients get the player list from the host and never decide it.

signal players_changed
signal join_failed
## Host: our room is open, friends can use the code now.
signal room_opened

enum Mode { LOCAL, HOST, CLIENT }

const DEFAULT_PORT: int = 24565
const MAX_PLAYERS: int = PlayerInput.MAX_PLAYERS
## Wrong passwords one address may send before the host stops listening to it.
const MAX_WRONG: int = 8
const FINGERPRINT_SIZE: int = 32
## Every game, also the host's, says once a second that it still runs. Silent for this long = gone (crashed, no internet).
## Not shorter: a slow PC says nothing while it loads a map.
const SILENCE_SECONDS: float = 15.0
const MENU_PATH: String = "res://scenes/menu.tscn"
## The letters a room code is made of (web/worker.js deals them): no vowels, so it never spells a word.
const CODE_LETTERS: String = "BCDFGHJKLMNPQRSTVWXZ"
const CODE_LENGTH: int = 4

var mode: Mode = Mode.LOCAL
## Host: what friends must type to get in ("" = anyone who has the address). Client: what we typed.
var password: String = ""
var _questions: Dictionary = {}  # peer id -> the random bytes we asked it to mix with the password
var _wrong: Dictionary = {}  # address -> wrong passwords so far
var port: int = DEFAULT_PORT
## The host only lets new players in while this is true (the lobby sets it).
var joinable: bool = false
## Message for the menu to show after something went wrong.
var last_message: String = ""
## Lets friends in from outside while we host (only when the Host button asks for it).
var door: FrontDoor = FrontDoor.new()
var _heard: Dictionary = {}  # host: peer id -> when it last said something (ms)
var _alive_clock: float = 0.0
var _joining: String = ""  # the address we are trying to reach
## Set while we play through the room server instead of straight from PC to PC.
var room: RoomPeer
## How the connection is doing, for everybody.
var stats: NetStats = NetStats.new()
## For the connection report, also after we left.
var last_way_was_room: bool = false
var last_near: String = ""
## peer id -> [seat, colour index, character index, hat, name ("" = none), glasses]. Peer id 1 is always the host.
## A computer player has no PC of its own: its id is below zero (see cpu_id). Never send anything to one.
var players: Dictionary = {}
var _look_told: bool = false  # client: the host knows what we want to look like
## The NetWorld of the scene we are in (it puts itself here). Everything for it goes through us, see below.
var world: NetWorld


func _ready() -> void:
	add_child(door)
	add_child(stats)
	if WebReport.wanted():
		add_child(WebReport.new())
	# A browser stops drawing a tab nobody looks at. While we play online the page keeps us going (web/shell.html).
	players_changed.connect(_tell_page)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	var gate := multiplayer as SceneMultiplayer
	gate.auth_callback = _on_auth_message
	gate.auth_timeout = 10.0  # a browser that is still warming up needs a moment
	gate.server_relay = false  # friends only ever talk to the host, never to each other
	gate.peer_authenticating.connect(_on_peer_authenticating)
	gate.peer_authentication_failed.connect(_on_auth_failed)


## A phone that lay aside stood still, so everybody else seems to have been silent: give them a new chance.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		for id: int in _heard:
			_heard[id] = Time.get_ticks_msec()


func _process(delta: float) -> void:
	if _left_at > 0:
		if mode == Mode.HOST and is_online_ready():
			_rpc_alive.rpc()  # friends hear from us, also while we build
		if Time.get_ticks_msec() - _left_at > LONGEST_TRIP_MS:
			_arrived()
	_alive_clock += delta
	if _alive_clock < 1.0 or mode == Mode.LOCAL:
		return
	_alive_clock = 0.0
	if not is_online_ready() or not players.has(multiplayer.get_unique_id()):
		return
	_rpc_alive.rpc()
	for id: int in players.keys():
		if id < 0 or id == multiplayer.get_unique_id() or mode == Mode.CLIENT and id != 1:
			continue
		if Time.get_ticks_msec() - (_heard.get_or_add(id, Time.get_ticks_msec()) as int) <= int(SILENCE_SECONDS * 1000.0):
			continue
		if mode == Mode.CLIENT:
			_back_to_menu("The connection to the host was lost.")
			return
		(multiplayer as SceneMultiplayer).disconnect_peer(id)
		_on_peer_disconnected(id)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_alive() -> void:
	_heard[multiplayer.get_remote_sender_id()] = Time.get_ticks_msec()
	if mode == Mode.CLIENT:
		stats.word()


# ---- The door: nobody is in the game before they proved they know the password. ----------
# The host sends random bytes, the friend answers with a fingerprint of those bytes plus the
# password. The password itself never goes over the network.

func _on_peer_authenticating(id: int) -> void:
	if mode != Mode.HOST:
		return
	var question: PackedByteArray = Crypto.new().generate_random_bytes(16)
	_questions[id] = question
	(multiplayer as SceneMultiplayer).send_auth(id, PackedByteArray([1]) + question)


func _on_auth_message(id: int, data: PackedByteArray) -> void:
	if data.is_empty():
		return
	var gate := multiplayer as SceneMultiplayer
	if mode == Mode.CLIENT:
		if data[0] == 1:
			gate.send_auth(id, _fingerprint(data.slice(1), password) + version().to_utf8_buffer())
			gate.complete_auth(id)
		else:
			_refused.call_deferred(data.slice(1).get_string_from_utf8())
		return
	if mode != Mode.HOST or not _questions.has(id):
		return
	var question: PackedByteArray = _questions[id]
	_questions.erase(id)
	var address: String = _address_of(id)
	var reason: String = ""
	if (_wrong.get(address, 0) as int) >= MAX_WRONG:
		reason = "Too many wrong passwords. Ask the host to open the lobby again."
	elif data.slice(FINGERPRINT_SIZE).get_string_from_utf8() != version():
		reason = "Different versions of the game: the host has %s. Ask the host for the newest one." % version()
	elif data.slice(0, FINGERPRINT_SIZE) != _fingerprint(question, password):
		_wrong[address] = (_wrong.get(address, 0) as int) + 1
		reason = "Wrong password. Ask the host for the one on their screen."
	elif people() >= MAX_PLAYERS:
		reason = "That lobby is full (%d players)." % MAX_PLAYERS
	elif not joinable:
		reason = "They are in the middle of a minigame. Try again when they are back in the lobby."
	if reason.is_empty():
		gate.complete_auth(id)
		return
	gate.send_auth(id, PackedByteArray([2]) + reason.to_utf8_buffer())
	# Give the message a moment to arrive before closing the door.
	await get_tree().create_timer(1.0).timeout
	if mode == Mode.HOST and gate.get_authenticating_peers().has(id):
		gate.disconnect_peer(id)


## Goes up with every build we hand out (project setting application/config/version).
static func version() -> String:
	return ProjectSettings.get_setting("application/config/version", "?")


static func _fingerprint(question: PackedByteArray, secret: String) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, question, ("party:" + clean_password(secret)).to_utf8_buffer())


## Capitals and spaces do not matter, so a password can be read out loud.
static func clean_password(text: String) -> String:
	return text.strip_edges().to_upper().replace(" ", "")


func _address_of(id: int) -> String:
	if room != null:
		return room.who(id)
	var peer: ENetPacketPeer = (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
	return peer.get_remote_address() if peer != null else ""


func _refused(reason: String) -> void:
	if mode != Mode.CLIENT:
		return
	leave()
	last_message = reason
	join_failed.emit()


func _on_auth_failed(id: int) -> void:
	_questions.erase(id)
	if mode == Mode.CLIENT:
		_refused("The host did not let us in. Check the password.")


## Client: stop waiting for a host that does not answer.
func give_up() -> void:
	if mode != Mode.LOCAL and not is_online_ready():
		_on_connection_failed()


# ---- Computer players online. They are on the list like everybody else, so friends see them by themselves. ----
# The host plays them (see Bot). They take the last seats, and one of them makes room when a friend needs it.

static func cpu_id(seat: int) -> int:
	return -1 - seat


func is_cpu(seat: int) -> bool:
	return players.has(cpu_id(seat))


## The seats computers play online, in the order they came: the last seat first.
func cpu_seats() -> Array[int]:
	var found: Array[int] = []
	for seat: int in range(MAX_PLAYERS - 1, -1, -1):
		if is_cpu(seat):
			found.append(seat)
	return found


## Everybody online who is not a computer player.
func people() -> int:
	return players.size() - cpu_seats().size()


## Host, in the lobby: one more computer player. False when it is full.
func add_cpu() -> bool:
	if mode != Mode.HOST or not joinable:
		return false
	for seat: int in range(MAX_PLAYERS - 1, -1, -1):
		if not _seat_taken(seat):
			Session.points[seat] = 0
			players[cpu_id(seat)] = [seat, _free_color(), AlienRig.BY_SEAT[seat], AlienHat.for_cpu(seat), "", AlienGlasses.for_cpu(seat)]
			_broadcast_players()
			return true
	return false


## Host, in the lobby: the computer player who came last goes. False when there is none.
func remove_cpu() -> bool:
	if mode != Mode.HOST or not joinable or not _drop_cpu():
		return false
	_broadcast_players()
	return true


func _drop_cpu() -> bool:
	var seats: Array[int] = cpu_seats()
	if seats.is_empty():
		return false
	Session.points[seats[-1]] = 0
	return players.erase(cpu_id(seats[-1]))


## Host: put a player out of the lobby.
func remove_player(seat: int) -> void:
	if mode != Mode.HOST:
		return
	for id: int in players:
		if id > 1 and (players[id] as Array)[0] == seat:
			_rpc_removed.rpc_id(id)
			await get_tree().create_timer(0.3).timeout
			if mode == Mode.HOST and players.has(id):
				multiplayer.multiplayer_peer.disconnect_peer(id)
			return


@rpc("authority", "call_remote", "reliable")
func _rpc_removed() -> void:
	_back_to_menu.call_deferred("The host removed you from the lobby.")


func _back_to_menu(message: String) -> void:
	leave()
	last_message = message
	change_scene(MENU_PATH)


## Finds address and password in whatever was pasted (see invite_text).
static func read_invite(text: String) -> PackedStringArray:
	var number := RegEx.create_from_string("\\b(\\d{1,3}(?:\\.\\d{1,3}){3})\\b").search(text)
	var secret := RegEx.create_from_string("(?i)password:?\\s*(\\S+)").search(text)
	return PackedStringArray([number.get_string(1) if number != null else "", secret.get_string(1) if secret != null else ""])


func invite_text() -> String:
	if room != null:
		var page: String = play_page()
		var with: String = "" if password.is_empty() else "  Password: %s" % password
		return "Join my Party Invaders lobby!  Room code: %s%s" % [room.code, with] + ("" if page.is_empty() else "\n%s?room=%s" % [page, room.code])
	var addresses: PackedStringArray = share_addresses()
	var text: String = "Join my Party Invaders lobby!  Address: %s" % (addresses[0] if not addresses.is_empty() else "?")
	return text + ("" if password.is_empty() else "  Password: %s" % password)


## Works for friends who live somewhere else; the others only work on the same network (Wi-Fi).
static func is_far_address(address: String) -> bool:
	return FrontDoor.is_public(address)


## What to say when nobody answered at this address.
static func no_answer_text(address: String) -> String:
	if not is_far_address(address) and address.is_valid_ip_address():
		return "No answer from %s.\nThat address only works on the host's own Wi-Fi.\nFrom anywhere else, ask the host for a new invite." % address
	return "No answer from %s.\nIs the host's lobby open right now, and is this the newest invite?\nThe host's card must say \"Works from anywhere\"." % address


## Easy to say, easy to type.
static func random_password() -> String:
	var words: PackedStringArray = ["DUCK", "SOCK", "LAVA", "MOON", "TOAST", "ROBOT", "JELLY", "PICKLE", "WAFFLE", "BUTTON", "NOODLE", "ROCKET"]
	return "%s%d" % [words[randi() % words.size()], randi_range(100, 999)]


func host_game() -> Error:
	leave()
	_wrong.clear()
	var peer := ENetMultiplayerPeer.new()
	var error: Error = peer.create_server(port, MAX_PLAYERS + 1)  # room to tell a ninth why not
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	_new_evening()
	players = {1: [0, Session.color_indices[0], Session.character_indices[0], Session.hats[0], Options.nick, Session.glasses[0]]}
	return OK


## Opens a room on the room server. `room_opened` tells when friends can come, `join_failed` that it did not work.
func host_room() -> Error:
	leave()
	_wrong.clear()
	_joining = ""
	var peer := RoomPeer.new()
	var error: Error = peer.start(room_server())
	if error != OK:
		return error
	room = peer
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	_new_evening()
	players = {1: [0, Session.color_indices[0], Session.character_indices[0], Session.hats[0], Options.nick, Session.glasses[0]]}
	_tell_page()
	_tell_when_open(peer)
	return OK


func _tell_when_open(peer: RoomPeer) -> void:
	while room == peer and peer.code.is_empty():
		await get_tree().process_frame
	if room == peer:
		room_opened.emit()


func join_room(code: String) -> Error:
	leave()
	_joining = code
	var peer := RoomPeer.new()
	var error: Error = peer.start(room_server(), code)
	if error != OK:
		return error
	room = peer
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	_new_evening()
	_tell_page()  # from the first moment: a friend in a slow or covered tab has to answer the host in time
	return OK


## Where rooms are opened: the website we were loaded from, or the one this build was made for ("" = no rooms).
static func room_server() -> String:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--room-server="):
			return arg.substr(14)
	var page: String = _own_site() if OS.has_feature("web") else ProjectSettings.get_setting("party/website", "")
	return page.replace("http", "ws")  # https becomes wss


## The page that plays the game in a browser, for the invite.
static func play_page() -> String:
	var page: String = _own_site() if OS.has_feature("web") else ProjectSettings.get_setting("party/website", "")
	return "" if page.is_empty() else page + "/play/"


## On itch.io the page says where our website is (web/itch.mjs).
static func _own_site() -> String:
	return str(JavaScriptBridge.eval("window.partyHome || location.origin", true))


## The code in the address of the page, when a friend clicked on an invite.
static func invited_room() -> String:
	if not OS.has_feature("web"):
		return ""
	return read_code(str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('room') || ''", true)))


## Finds a room code in whatever was typed or pasted: "bcdf", "Room code: BCDF" or a link. "" when there is none.
static func read_code(text: String) -> String:
	var found := RegEx.create_from_string("(?i)(?:room=|code:?\\s*|^\\s*)([%s]{%d})(?![a-z0-9])" % [CODE_LETTERS, CODE_LENGTH]).search(text)
	return found.get_string(1).to_upper() if found != null else ""


func _tell_page() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.partyOnline = %s" % ("true" if mode != Mode.LOCAL else "false"), true)


func join_game(address: String) -> Error:
	leave()
	_joining = address.strip_edges()
	var peer := ENetMultiplayerPeer.new()
	var error: Error = peer.create_client(_joining, port)
	if error != OK:
		return error
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	_new_evening()
	return OK


func leave() -> void:
	door.close()
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	if peer != null:
		peer.close()
	multiplayer.multiplayer_peer = null
	room = null
	mode = Mode.LOCAL
	_tell_page()
	joinable = false
	_look_told = false
	players.clear()
	_questions.clear()
	_heard.clear()


func is_online_ready() -> bool:
	var peer: MultiplayerPeer = multiplayer.multiplayer_peer
	return peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func _new_evening() -> void:
	stats.begin()
	last_way_was_room = room != null
	last_near = ""


## This machine's seat number (0 when playing locally).
func local_seat() -> int:
	if mode == Mode.LOCAL:
		return 0
	var entry: Variant = players.get(multiplayer.get_unique_id())
	if entry == null:
		return 0
	return (entry as Array)[0] as int


func request_cycle_color() -> void:
	match mode:
		Mode.HOST:
			_cycle_color_for(1)
		Mode.CLIENT:
			_rpc_cycle_color.rpc_id(1)


func request_cycle_character() -> void:
	match mode:
		Mode.HOST:
			_cycle_character_for(1)
		Mode.CLIENT:
			_rpc_cycle_character.rpc_id(1)


## Our own hat, from the menu in the lobby.
func request_hat(hat: int) -> void:
	match mode:
		Mode.HOST:
			wear_hat(1, hat)
		Mode.CLIENT:
			_rpc_wear_hat.rpc_id(1, hat)


## Host, in the lobby.
func wear_hat(id: int, hat: int) -> void:
	if mode == Mode.HOST and joinable and players.has(id) and hat >= 0 and hat < AlienHat.FILES.size():
		(players[id] as Array)[3] = hat
		_broadcast_players()


## From the wardrobe in the lobby: alien, colour, hat and glasses at once.
func request_look(kind: int, color: int, hat: int, glasses: int) -> void:
	match mode:
		Mode.HOST:
			wear_look(1, kind, color, hat, glasses)
		Mode.CLIENT:
			_rpc_wear_look.rpc_id(1, kind, color, hat, glasses)


## Host, in the lobby. A colour that another person wears stays theirs; a computer player swaps with you.
func wear_look(id: int, kind: int, color: int, hat: int, glasses: int) -> void:
	if mode != Mode.HOST or not joinable or not players.has(id):
		return
	if kind < 0 or kind >= AlienRig.KINDS.size() or color < 0 or color >= Session.PALETTE.size() or hat < 0 or hat >= AlienHat.FILES.size():
		return
	if glasses < 0 or glasses >= AlienGlasses.FILES.size():
		return
	var entry: Array = players[id]
	for other: int in players:
		var theirs: Array = players[other]
		if other != id and theirs[1] == color:
			if is_cpu(theirs[0] as int):
				theirs[1] = entry[1]
			else:
				color = entry[1]
	entry[1] = color
	entry[2] = kind
	entry[3] = hat
	entry[5] = glasses
	_broadcast_players()


## You typed another name.
func request_name(text: String) -> void:
	Options.nick = Session.clean_name(text)
	Options.save()
	match mode:
		Mode.HOST:
			give_name(1, Options.nick)
		Mode.CLIENT:
			if is_online_ready():
				_rpc_give_name.rpc_id(1, Options.nick)


## Host, in the lobby. What a friend sends is cleaned here once more: never trust it.
func give_name(id: int, text: String) -> void:
	if mode == Mode.HOST and joinable and players.has(id):
		(players[id] as Array)[4] = _free_name(id, text)
		_broadcast_players()


## Two people called Sam become "Sam" and "Sam 2".
func _free_name(id: int, text: String) -> String:
	var wanted: String = Session.clean_name(text)
	var taken: PackedStringArray = []
	for other: int in players:
		if other != id:
			taken.append(((players[other] as Array)[4] as String).to_lower())
	var free: String = wanted
	var number: int = 2
	while not free.is_empty() and taken.has(free.to_lower()):
		free = "%s %d" % [wanted.left(Session.NAME_LENGTH - 2).strip_edges(), number]
		number += 1
	return free


## The name a player online typed, "" when there is none.
func name_of(seat: int) -> String:
	for id: int in players:
		var entry: Array = players[id]
		if entry[0] == seat:
			return entry[4]
	return ""


## THE way to another scene, for all code. The old scene leaves only when nobody is in the middle of
## something: a scene that swaps itself out halfway through its own _physics_process goes on without
## a tree, and that crashes the game we hand out.
func change_scene(path: String) -> void:
	_change_now.call_deferred(path)


## Counts the trips to other scenes, so a newer one wins from one that is still waiting.
var _journey: int = 0
const LONGEST_WAIT_MS: int = 6000
## A trip never keeps the picture still for longer than this.
const LONGEST_TRIP_MS: int = 3000

# Loading and building a scene in one go keeps the host silent for a quarter of a second, and longer on a slow PC. So it goes
# in pieces, with a moment for the messages in between. Meanwhile the last picture stays: nobody sees a half-built room.
var _left_at: int = 0  # 0 = no trip under way
var _luggage: PackedScene
var _luggage_path: String = ""
var _builder: Node
var _pieces: Array[Callable] = []


## Everybody loads a scene that comes soon, while the results or the wheel are still on the screen.
func prepare_everywhere(path: String) -> void:
	if mode == Mode.CLIENT:
		return
	if mode == Mode.HOST:
		_rpc_prepare.rpc(path)
	prepare(path)


func prepare(path: String) -> void:
	if path == _luggage_path and _luggage != null:
		return
	_luggage = load(path)
	_luggage_path = path
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.partySoon && partySoon('%s')" % path.get_file().get_basename(), true)


## A new scene asks in its _ready: may I build the rest of me piece by piece? False: not on a trip (a test), do it all at once.
func build_in_pieces(builder: Node, pieces: Array[Callable]) -> bool:
	if _left_at == 0:
		return false
	_builder = builder
	_pieces = pieces
	return true


func _arrived() -> void:
	_left_at = 0
	RenderingServer.render_loop_enabled = true


func _change_now(path: String) -> void:
	_journey += 1
	var journey: int = _journey
	if OS.has_feature("web"):
		# On a first visit the graphics card may still be busy with what the next scene needs. The scene we are in
		# moves on meanwhile and the page says so, instead of everything standing still (game/web/boot.js).
		var ask: String = "window.partyNext ? partyNext('%s') : 0" % path.get_file().get_basename()
		var until: int = Time.get_ticks_msec() + LONGEST_WAIT_MS
		while int(JavaScriptBridge.eval(ask, true)) > 0 and Time.get_ticks_msec() < until:
			await get_tree().create_timer(0.05).timeout
			if journey != _journey:
				return  # somebody wants to go elsewhere by now
		JavaScriptBridge.eval("window.partyThere && partyThere()", true)
	prepare(path)
	var scene: PackedScene = _luggage
	_luggage = null
	_luggage_path = ""
	await get_tree().process_frame
	if journey != _journey:
		return
	_left_at = Time.get_ticks_msec()
	RenderingServer.render_loop_enabled = false
	get_tree().change_scene_to_packed(scene)
	await get_tree().scene_changed
	while not _pieces.is_empty():
		await get_tree().process_frame
		if not is_instance_valid(_builder) or not _builder.is_inside_tree():
			_pieces.clear()  # gone already, somebody went elsewhere
		elif not _pieces.is_empty():
			(_pieces.pop_front() as Callable).call()
	_builder = null
	_arrived()


## The host loads a scene on every machine; clients wait to be told.
func change_scene_everywhere(path: String) -> void:
	if mode == Mode.CLIENT:
		return
	if mode == Mode.HOST:
		_rpc_load_scene.rpc(path)
	change_scene(path)


## Addresses a friend can type to join: the one that works from anywhere first, then the ones for the same Wi-Fi.
func share_addresses() -> PackedStringArray:
	if room != null:
		return PackedStringArray([room.code])
	var all := PackedStringArray()
	if door.state == FrontDoor.State.OPEN:
		all.append(door.address)
	for address: String in IP.get_local_addresses():
		if is_home_address(address):
			all.append(address)
	return all


## 192.168.x.x, 10.x.x.x and 172.16 to 172.31: the addresses routers hand out inside a home.
static func is_home_address(address: String) -> bool:
	var parts: PackedStringArray = address.split(".")
	if parts.size() != 4:
		return false
	var second: int = int(parts[1])
	return parts[0] == "192" and second == 168 or parts[0] == "10" or parts[0] == "172" and second >= 16 and second <= 31


func _free_seat() -> int:
	for seat: int in MAX_PLAYERS:
		if not _seat_taken(seat):
			return seat
	return -1


func _seat_taken(seat: int) -> bool:
	return players.values().any(func(entry: Array) -> bool: return entry[0] == seat)


func _free_color() -> int:
	var used: Array[int] = []
	for id: int in players:
		used.append((players[id] as Array)[1] as int)
	for index: int in Session.PALETTE.size():
		if not used.has(index):
			return index
	return 0


func _cycle_color_for(id: int) -> void:
	if not players.has(id):
		return
	var taken: Array[int] = []
	for other: int in players:
		if other != id:
			taken.append((players[other] as Array)[1] as int)
	var entry: Array = players[id]
	var next: int = entry[1]
	for step: int in Session.PALETTE.size():
		next = (next + 1) % Session.PALETTE.size()
		if not taken.has(next):
			break
	entry[1] = next
	_broadcast_players()


func _cycle_character_for(id: int) -> void:
	if not players.has(id):
		return
	var entry: Array = players[id]
	entry[2] = ((entry[2] as int) + 1) % AlienRig.KINDS.size()
	_broadcast_players()


## Host: tell everyone the current point totals (they travel with the player list).
func share_points() -> void:
	if mode == Mode.HOST:
		_broadcast_players()


func _broadcast_players() -> void:
	if is_online_ready():  # not while we are hanging up
		_rpc_sync_players.rpc(players, Session.points)
	players_changed.emit()


func _on_peer_connected(id: int) -> void:
	_never_hold_back(id)
	if mode != Mode.HOST:
		_forget_after_silence(id)
		return
	if joinable and _free_seat() < 0:
		_drop_cpu()  # a friend goes before a computer player
	var seat: int = _free_seat()
	if not joinable or seat < 0:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	_forget_after_silence(id)
	_heard[id] = Time.get_ticks_msec()
	if room != null:
		room.open_line(id)
	players[id] = [seat, _free_color(), AlienRig.BY_SEAT[seat], 0, "", 0]
	_broadcast_players()


## ENet throws away more and more of what may get lost (movement, the state of a game) as soon as an answer is late once,
## and needs about 8 s to trust the line again. Loading a game is such a pause, so every game began with holes and a late GO.
## Our messages are small: send them all. This also tells the other side, so it counts both ways.
func _never_hold_back(id: int) -> void:
	var direct := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var peer: ENetPacketPeer = direct.get_peer(id) if direct != null else null
	if peer != null:
		peer.throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)


## Somebody whose game or internet died says no goodbye. Not too short: a slow PC is silent while it loads a map.
func _forget_after_silence(id: int) -> void:
	if room != null:
		return  # the room server notices
	var peer: ENetPacketPeer = (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
	if peer != null:
		peer.set_timeout(32, 6000, 18000)


func _on_peer_disconnected(id: int) -> void:
	_heard.erase(id)
	if mode == Mode.HOST and players.has(id):
		players.erase(id)
		_broadcast_players.call_deferred()  # not while the connection is still being taken apart


func _on_connection_failed() -> void:
	var why: String = no_answer_text(_joining)
	if room != null:
		why = room.reason if not room.reason.is_empty() else "The room server does not answer. Is your internet working?"
	leave()
	last_message = why
	join_failed.emit()


func _on_server_disconnected() -> void:
	if room != null and (mode == Mode.HOST or room.reason.is_empty()):
		var why: String = room.reason if not room.reason.is_empty() else "The connection to the room was lost."
		_back_to_menu(why)
		return
	_back_to_menu(room.reason if room != null else "The host left the game.")


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_players(roster: Dictionary, points: Array) -> void:
	players = roster
	Session.points.assign(points)
	if not _look_told and players.has(multiplayer.get_unique_id()):
		_look_told = true
		if Options.alien >= 0 or Options.color >= 0 or Options.hat > 0 or Options.glasses > 0 or not Options.nick.is_empty():
			_rpc_own_look.rpc_id(1, Options.alien, Options.color, Options.hat, Options.nick, Options.glasses)
	players_changed.emit()


## A friend who just came in says what they look like; the colour only when nobody has it yet.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_own_look(alien: int, color: int, hat: int, nick: String, glasses: int) -> void:
	var id: int = multiplayer.get_remote_sender_id()
	if mode != Mode.HOST or not joinable or not players.has(id):
		return
	var entry: Array = players[id]
	if alien >= 0 and alien < AlienRig.KINDS.size():
		entry[2] = alien
	if hat >= 0 and hat < AlienHat.FILES.size():
		entry[3] = hat
	if glasses >= 0 and glasses < AlienGlasses.FILES.size():
		entry[5] = glasses
	var free: bool = color >= 0 and color < Session.PALETTE.size()
	for other: int in players:
		if other < 0 and free and (players[other] as Array)[1] == color:
			(players[other] as Array)[1] = entry[1]  # a computer player does not mind
		free = free and (other == id or (players[other] as Array)[1] != color)
	if free:
		entry[1] = color
	entry[4] = _free_name(id, nick)
	_broadcast_players()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_cycle_color() -> void:
	if mode == Mode.HOST and joinable:
		_cycle_color_for(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_cycle_character() -> void:
	if mode == Mode.HOST and joinable:
		_cycle_character_for(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_wear_hat(hat: int) -> void:
	wear_hat(multiplayer.get_remote_sender_id(), hat)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_wear_look(kind: int, color: int, hat: int, glasses: int) -> void:
	wear_look(multiplayer.get_remote_sender_id(), kind, color, hat, glasses)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_give_name(text: String) -> void:
	give_name(multiplayer.get_remote_sender_id(), text)


@rpc("authority", "call_remote", "reliable")
func _rpc_load_scene(path: String) -> void:
	if _is_a_scene(path):
		change_scene(path)


## About the straight line between two browsers (StraightLine): said through the room.
func send_line_word(kind: String, text: String, to: int) -> void:
	if room != null and is_online_ready() and multiplayer.get_peers().has(to):
		_rpc_line_word.rpc_id(to, kind, text)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_line_word(kind: String, text: String) -> void:
	if room != null:
		room.hear_line(multiplayer.get_remote_sender_id(), kind, text)


@rpc("authority", "call_remote", "reliable")
func _rpc_prepare(path: String) -> void:
	if _is_a_scene(path):
		prepare(path)


static func _is_a_scene(path: String) -> bool:
	return path == Minigame.LOBBY_PATH or Lobby.GAME_PATHS.has(path) or Lobby.BOARD_PATHS.has(path)


# ---- Messages for the scene we are in -----------------------------------------------------
# ALL of them come in here, at the autoload, because this node is never swapped out. A message that
# is late (its scene is gone) or early (its scene is still loading) carries another scene's tag and
# is dropped. Never put an @rpc in a scene: that is how 0.3.2 crashed.

func _is_for_us(tag: int, from: Mode) -> bool:
	return mode == from and is_instance_valid(world) and world.is_inside_tree() and world.tag == tag


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _rpc_move(tag: int, x: int, y: int) -> void:
	if _is_for_us(tag, Mode.HOST):
		world.receive_move(multiplayer.get_remote_sender_id(), Vector2(float(x), float(y)) / 127.0)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_action(tag: int, action: int) -> void:
	if _is_for_us(tag, Mode.HOST):
		world.receive_action(multiplayer.get_remote_sender_id(), action)


## A friend's own screen tells what happened there, in a few bytes ("at this second I shot at that one"). What they mean and
## whether it can be true, only the game itself knows (see BlasterCoaster).
@rpc("any_peer", "call_remote", "reliable")
func _rpc_claim(tag: int, data: PackedByteArray) -> void:
	if _is_for_us(tag, Mode.HOST) and data.size() <= NetWorld.CLAIM_MOST:
		world.receive_claim(multiplayer.get_remote_sender_id(), data)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _rpc_snapshot(tag: int, data: PackedByteArray) -> void:
	stats.word()
	if _is_for_us(tag, Mode.CLIENT):
		world.receive_snapshot(data)


## How our own alien moves right now, so it can answer our keys at once (OwnSteps).
@rpc("authority", "call_remote", "unreliable")
func _rpc_feel(tag: int, data: PackedByteArray) -> void:
	if _is_for_us(tag, Mode.CLIENT) and world.alien_for_seat(local_seat()) != null:
		world.alien_for_seat(local_seat()).feel(data)


## How long does it take there and back? (NetStats)
@rpc("any_peer", "call_remote", "unreliable")
func _rpc_question(number: int, own: PackedInt32Array) -> void:
	if mode == Mode.HOST:
		var from: int = multiplayer.get_remote_sender_id()
		stats.question(from, own)
		_rpc_answer.rpc_id(from, number, stats.flat_table())


@rpc("authority", "call_remote", "unreliable")
func _rpc_answer(number: int, table: PackedInt32Array) -> void:
	if mode == Mode.CLIENT:
		stats.answer(number, table)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _rpc_state(tag: int, phase: int, time_left: float, whole: bool, part: Dictionary) -> void:
	if _is_for_us(tag, Mode.CLIENT):
		world.state_received.emit(phase, time_left, whole, part)


@rpc("authority", "call_remote", "reliable")
func _rpc_results(tag: int, results: Array, after_text: String) -> void:
	if _is_for_us(tag, Mode.CLIENT):
		world.results_received.emit(results, after_text)


@rpc("authority", "call_remote", "unreliable_ordered", 3)
func _rpc_status(tag: int, text: String, offered: PackedInt32Array) -> void:
	if _is_for_us(tag, Mode.CLIENT):
		world.status_received.emit(text)
		world.offer_received.emit(offered)
