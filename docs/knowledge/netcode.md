---
id: netcode
title: Netcode for 2 to 8 friends, host authoritative
use: Touching online play: snapshots, prediction, latency
tags: [netcode, enet, rpc, interpolation, prediction]
related: [godot-engineering, game-feel, godot-rendering]
updated: 2026-12-25
---
## Use this when
Touching `net.gd`, `net_world.gd`, puppet movement, minigame state sync, or latency feel.
Decision T2 (host authority, client predicts itself) is locked. See [[godot-engineering]], [[game-feel]].

## Rules
**Learned the hard way (0.3.2 crashed when a game started)**
- **No `@rpc` in a scene, ever.** All messages live in the autoload `Net` ("Messages for the scene we are in"). A scene that is
  being swapped out is out of the tree but still gets what was on its way: `multiplayer` is null there. The editor prints an
  error, **the release build dies without a word**. Each message carries `NetWorld.tag` and is dropped when it is for another scene.
- **Change scenes only with `Net.change_scene()`** (deferred). `change_scene_to_file` takes the old scene out of the tree at
  once, so whatever called it goes on without a tree.
- So `SCRIPT ERROR` in any test log is a crash for a player. The test scripts fail on it.
- A signal of `Net` can reach a node that is leaving: start with `if not is_inside_tree(): return`.
- Results are made only for seats that still have an alien.
- **CPUs online** (`Net.add_cpu`) are entries in `Net.players` with an id below zero (`-1 - seat`), so every screen knows them without a new
  message. Never send to such an id, count people with `Net.people()`, and only the host gives an alien a `Bot`. An alien whose seat goes
  from a CPU to a friend is made new (`NetWorld._sync_aliens`), or it would keep its brain.
- **Your own alien goes first** (`own_steps.gd`, since 0.7.0). On a friend's screen the own alien walks, jumps, dashes and shoves at once, and every
  message of the host pulls it 10% toward where the host has it. The host sends each friend seven bytes ("feel": may walk alone, speed, ice, jump, grip)
  when they change. Off while the host says stunned, held, led, steered or ghost. **Not** `frozen`: that is always true on a friend's screen, which
  kept it switched off without any error until `run_net_feel.sh` measured it. A new game that changes how aliens walk on the host needs nothing, as long as it
  uses `speed_scale`, `grip`, `jump_scale` and `external_accel`.
- **Things drawn ahead on a friend's screen must follow the same rule as at the host.** Paper planes were 2.6 m off online: only the host counted that
  the outside of a bend is longer. A steady error that is the same on every friend's screen is a wrong rule, not a slow line; do not raise the limit of the test.
- **Measure, do not guess:** `sh game/tests/run_net_feel.sh` plays through a bad line (45 ms each way, 1% lost) and prints per game how long a turn takes
  to show and how far the host had to put us right; `--as-before` is the same without going first. 2026-12-24: 200 to 300 ms before, 40 to 150 ms now.
- **What friends really have:** `net_stats.gd` asks every friend twice a second and keeps the last minutes. Pause menu: a table and "Copy connection report"
  (no names, codes or addresses in it). It says in words whose computer or whose internet is slow. The report of the host covers everybody.
- State goes out in parts: only changed keys (three times) and everything twice a second. `_on_state` puts it together.

**Through the room server (browser, `RoomPeer`, see [the design](../design/09-web-version.md))**
- Test it all with `ROOMS=ws://127.0.0.1:8787` in front of any `run_net_*.sh`, and in a real Chrome with `node web/browser_test.mjs`.
- A browser stops drawing a covered tab, and Godot with it. While online, `web/shell.html` keeps the game going with a worker clock.
  It must start **before** the handshake (`_tell_page()` in `join_room`), or a slow tab is refused as "wrong password".
- Two halves of a trip: `RoomPeer.trip` is to the room server and back (text "ping", answered by Cloudflare without waking the room), `Net.stats` is to the host and back.
- WebSocket never loses anything but can stall. Movements are gathered for 30 ms (the host with up to three friends: 15) and dropped when 48 KB is waiting.
- **Straight line** (`straight_line.gd`, WebRTC, browser to browser): whatever may get lost goes there while both say they hear each other, the rest through the room.
  Agreed on through the room (`Net.send_line_word`), so the worker knows nothing about it. On one PC: 36 ms to the host and back instead of about 95 through a local room server.
  So a reliable message can now arrive **after** an unreliable one that was said later: the results came after the state "finished" and were thrown away (`Minigame._on_state` waits for them now).
- **A trip to another scene goes in pieces** (`Net._change_now`): load, aliens, map, the rest, with one step for messages in between. The last picture stays until all is there (`render_loop_enabled`, never longer
  than 3 s). A new scene script builds in `build_world` and `on_aliens_ready` as before; only `built` tells whether it is done. `Net.prepare_everywhere(path)` loads what comes next in a quiet moment.
- **ENet holds packets back on purpose** unless told not to (`Net._never_hold_back`, 0.14.1). One late answer, and loading a game always gives one, and it throws away nearly everything
  "unreliable", then trusts the line again in steps of 1/16 per half second. Measured in the trouble test: GO more than 1 s late 24 of 120 times (worst 4.65 s), after the fix 4 of 123 (1.32 s).
  The browser version has no ENet and never had this. `net_chaos.gd` fails when it comes back.
- Somebody left: throw away what they still had in the queue, or the engine complains about a stranger (`_forget`).
- Say the reason first, close afterwards: a close code alone does not always arrive.

**Godot** ([high-level multiplayer](https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html))
- Default `@rpc` is authority, call_remote, reliable, channel 0. Client requests use `any_peer`, and the host checks `get_remote_sender_id()`.
- Positions and held input: `unreliable_ordered`. Events that must arrive: `reliable`. Each transfer mode is its own stream, so never assume order between a reliable and an unreliable call.
- RPCs need the same node path and the same RPC declarations on both ends.
- Never trust client values: check finite, clamp, rate limit. Keep `allow_object_decoding` false. [SceneMultiplayer](https://docs.godotengine.org/en/stable/classes/class_scenemultiplayer.html)
- The API is polled on process frames, not physics ticks. [SceneTree](https://docs.godotengine.org/en/stable/classes/class_scenetree.html)
- [Spawner](https://docs.godotengine.org/en/stable/classes/class_multiplayerspawner.html) and [Synchronizer](https://docs.godotengine.org/en/stable/classes/class_multiplayersynchronizer.html): do not use them for the aliens. Our roster already spawns them, and a Synchronizer writes properties on arrival with no tick number or interpolation buffer. They suit slow state if hand-written RPCs grow.

**Theory**
- Draw remote things slightly in the past, between two known states. [Entity interpolation](https://www.gabrielgambetta.com/entity-interpolation.html)
- Buffer enough to survive two lost packets plus jitter; a higher send rate allows a shorter delay. Do not extrapolate through collisions. [Snapshot interpolation](https://gafferongames.com/post/snapshot_interpolation/)
- Predict your own player: number inputs, apply at once, and when the host acknowledges number N, take its state and replay the later ones. [Reconciliation](https://www.gabrielgambetta.com/client-side-prediction-server-reconciliation.html)
- Correct visually with a decaying offset rather than a pop. [State sync](https://gafferongames.com/post/state_synchronization/)
- [Lag compensation](https://www.gabrielgambetta.com/lag-compensation.html) rewinds the host to what the shooter saw. For shoving, skip it at first; if client shoves whiff, widen range or cone slightly for remote players.

**For a handful of friends**
- Bandwidth is not the problem: 4 aliens are about 100 bytes of payload per tick. Send at 60 Hz, draw 100 ms behind. Skip compression and priority schemes.
- Jitter, and shoves arriving late, are what will be felt. Test with added delay and loss.

## Recipes
**Step 0, small fixes**
```gdscript
# net_world.gd _ready: snapshot after every alien has moved this tick
process_physics_priority = 100
# net_world.gd _rpc_move
if Net.mode != Net.Mode.HOST or not move.is_finite():
	return
```

**Step 1, snapshot buffer.** Ran headless on their own (out-of-order drop, midpoint, hold at end,
teleport, delay stayed 5.8 to 6.6 ticks with 0 to 3 ticks jitter and 5% loss). Not yet tried over a network.
```gdscript
class_name SnapshotBuffer
extends RefCounted
const MAX_FRAMES: int = 32
const TELEPORT_DISTANCE: float = 4.0
class Frame extends RefCounted:
	var tick: int = 0; var packed: int = 0
	var position: Vector3 = Vector3.ZERO; var yaw: float = 0.0
var _frames: Array[Frame] = []
func push(tick: int, position: Vector3, yaw: float, packed: int) -> void:
	if not _frames.is_empty() and tick <= _frames[-1].tick:
		return
	var frame := Frame.new()
	frame.tick = tick; frame.position = position; frame.yaw = yaw; frame.packed = packed
	_frames.append(frame)
	if _frames.size() > MAX_FRAMES:
		_frames.remove_at(0)
func sample(at: float) -> Frame:
	while _frames.size() >= 2 and float(_frames[1].tick) <= at:
		_frames.remove_at(0)
	if _frames.is_empty():
		return null
	var from: Frame = _frames[0]
	if _frames.size() == 1 or at <= float(from.tick):
		return from
	var to: Frame = _frames[1]
	if from.position.distance_to(to.position) > TELEPORT_DISTANCE:
		return from
	var t: float = (at - float(from.tick)) / float(to.tick - from.tick)
	var out := Frame.new()
	out.tick = from.tick; out.packed = from.packed
	out.position = from.position.lerp(to.position, t)
	out.yaw = lerp_angle(from.yaw, to.yaw, t)
	return out
```
Client clock, one per `NetWorld`; `advance()` once per physics tick:
```gdscript
var render_tick: float = -1.0
var _newest: int = -1
func received(tick: int) -> void:
	_newest = maxi(_newest, tick)
func advance() -> float:
	if _newest < 0:
		return -1.0
	var error: float = float(_newest) - 6.0 - render_tick  # 6 ticks = 100 ms
	if render_tick < 0.0 or absf(error) > 30.0:
		render_tick = maxf(float(_newest) - 6.0, 0.0)
	else:
		render_tick += 1.0 + clampf(error * 0.05, -0.1, 0.1)
	return render_tick
```
Wiring (not run): host prepends a tick number to the snapshot; client calls `received(tick)` and
`push` per seat; `NetWorld` then calls this instead of `_process_puppet`:
```gdscript
func show_at(at: float) -> void:  # in Alien
	var frame: SnapshotBuffer.Frame = _buffer.sample(at)
	if frame == null:
		return
	var jumped: bool = global_position.distance_to(frame.position) > PUPPET_SNAP_DISTANCE
	global_position = frame.position
	if jumped:
		reset_physics_interpolation()
	_apply_packed(frame.packed)  # the state and counter part of apply_snapshot
	_puppet_yaw = frame.yaw
```
State flags come from the same frame, so shove animations stay in step with positions.
**Step 2, predict only your own walking** (no replay yet)
- Input becomes `{seq, move, buttons}` every tick; the snapshot adds the last `seq` applied per seat.
- While your alien is NORMAL, run the normal movement code locally and remember position by `seq`.
- When the host says STUNNED, LUNGING or GHOST, stop predicting and follow the buffer. The host always wins a shove.
```gdscript
var _history: Dictionary[int, Vector3] = {}
func record(seq: int, position: Vector3) -> void:
	_history[seq] = position
## How far to move the predicted alien now.
func correction(acked_seq: int, host_position: Vector3) -> Vector3:
	if not _history.has(acked_seq):
		return Vector3.ZERO
	var error: Vector3 = host_position - _history[acked_seq]
	var fix: Vector3 = error if error.length() > 1.5 else error * 0.2
	for seq: int in _history.keys():
		if seq <= acked_seq:
			_history.erase(seq)
		else:
			_history[seq] += fix
	return fix
```
Checked headless. The client also needs `speed_scale`, `external_accel` and other knobs now set only on the host.

**Step 3, only if step 2 feels wrong:** full replay, or [netfox](https://github.com/foxssake/netfox) (MIT, v1.49.12).
netfox [caveats](https://foxssake.github.io/netfox/latest/netfox/tutorials/rollback-caveats/): scale velocity by
`NetworkTime.physics_factor` around `move_and_slide`, refresh the floor flag with a zero-velocity move,
no rigid body rollback, cooldowns and state machines must be rollback aware. Try it on a branch first.

## Traps
- A lerp toward the latest packet has little delay but turns jitter and loss into speed changes.
- Interpolating remote aliens means you aim shoves at where they were, about 100 ms plus ping ago.
- Puppets are still solid on the client; a predicted alien will bump into their delayed positions.
- Interpolating a list by index breaks when items are removed. Give snowballs ids first.
- ENet can take half a minute to notice somebody whose PC died. Everybody sends a sign of life every second; the host drops who is silent for 15 s, and friends leave a host who is; shorter would drop slow PCs that are loading. [ENetPacketPeer](https://docs.godotengine.org/en/stable/classes/class_enetpacketpeer.html)

- A check after `peer_connected` is too late: the newcomer already gets the roster. Use `SceneMultiplayer.auth_callback`;
  a peer is not connected until both sides call `complete_auth`. The host sends random bytes, the friend answers with an
  HMAC of them and the password, so the password never travels. (`net.gd`, tested in `tests/net_test.gd`)
- To refuse with a reason, send it with `send_auth` and close about a second later, so the message can arrive.
- The first time the game hosts, Windows asks about the firewall.

- **Every solid thing and every rule that moves an alien must exist on every machine**, not only on the host. A shelf or a side wall that only the host knows makes a friend sink in and pop back (Shelf Scramble, 6.4 m of corrections, 0.7 m after the fix).
- Rides that drive by themselves (Slipper Derby) go ahead too: `_ride_step` in `own_steps.gd` corrects place **and** direction.

## Our code: gaps
Line numbers as read on 2026-12-22; files were being edited at the time.

**Right:** host runs all rules (`net.gd:1-22`); client sends inputs, never positions; host maps sender
to alien itself (`net_world.gd` `_rpc_move`, `_rpc_action`); move length clamped (`alien.gd:160`);
move unreliable_ordered and actions reliable; roster, scene load and results reliable;
`Minigame._rpc_state` ignores late state after results; shove and grab sent as counters, so one lost
packet loses no animation; only 2 to 4 peers accepted, joins closed during matches.

| Risk | Where | Status |
| --- | --- | --- |
| **Fixed 2026-12-22:** Host favoured: simultaneous shoves stun only the later seat (fix in [[godot-engineering]]) | `alien.gd` ~208, ~323 | reproduced |
| **Fixed 2026-12-22:** `NaN` move passes the clamp; in ghost state the position becomes `NaN` for everyone | `alien.gd:160`, `net_world.gd:178` | reproduced by calling `set_remote_move` |
| Snapshot is sent before aliens move, so it is one tick old (`NetWorld` precedes them in the tree) | `net_world.gd:65-68,147` | tree order checked |
| No tick number; lerp chase of latest packet | `net_world.gd:147-160`, `alien.gd:291` | read |
| Points not reset or synced; each machine adds its own | `minigame.gd:223`, `menu.gd:88` | read |
| Battery and snowball positions snap at 15 Hz; a carried battery steps behind its carrier | `minigame.gd:184`, `battery_thieves.gd:135`, `slick_rink.gd:125` | read |
| Host does not wait for clients to load; a slow PC misses part of the intro (late messages are dropped by tag now) | `net.gd` | by design |
| **Fixed 2026-12-22:** A join refused mid-match says why | `net.gd` `_on_auth_message` | tested for a wrong password only |
| A jump pressed just before landing is dropped, worse with delay | `alien.gd` `_process_normal` | reasoned; add a short buffer |

**A friend's screen runs before the first state arrives.** Anything the host sends (a seed, a path, tiles) is still empty then, and
`_physics_process` and `_process` already run. Check for it first: Memory Maze read an empty list there, a crash in the game we hand out (found by `run_net_test.sh`).

**Text from friends** (names): the host cleans it (`Session.clean_name`), whatever the friend's copy did. No `[ ]`, because results are BBCode, only letters our
font has, 12 at most. While a box is being typed in, `PlayerInput.is_typing()` keeps the letters away from the alien: online the game goes on behind a menu.

**Tests:** `run_net_test.sh` (basics), `run_net_flow.sh` (all games, real scene changes, release build), `run_net_chaos.sh`
(leaving, coming back, kills, rubbish, 120 ms with 6% loss; `release` runs it in a release build, `SEED=n` varies it), `run_net_crowd.sh` (eight), `run_net_feel.sh` (how it feels, a minute).

**Reading a connection report** (two reports of 0.7.0 studied 2026-12-25):
- "To the host" = both legs to the room server added up, plus about 45 to 50 ms waiting in the two games (messages gather for up to 30 ms on each side, `GATHER_MS`, and are read once per picture). The relay itself passes everything on at once.
- `fixed 0.0` in Slipper Derby and Paper Pilots means **not measured**: nothing walks ahead while an alien rides, is steered or frozen (`may_walk_ahead`). After 400 ms of silence it also stops counting.
- Until 0.12.0 a row covered only the last of its five seconds, so most trouble was in no row. Since 0.12.1 it keeps the worst of all five, everybody's report names whose computer stood still or whose way to the room server was stuck, and `own alien` says how much of the time it went ahead and how often that was checked.
- Exactly 30 pictures a second with 38 ms as the slowest is most likely the clock of a covered tab (`boot.js`, 33 ms).
- Silences of about half a second on a steady 60 s beat are not ours: nothing in the code runs once a minute. Reproduced with a bare WebSocket on a PC on Wi-Fi, where the router did not answer either at that moment; a room server on the same PC had none.
- A game's start, browser, fast PC, eight aliens: one stop of 66 to 272 ms in 0.12.0 (usually about 115), now pieces of 60 to 150 ms and often none over 60. See `Net.build_in_pieces`.

## Sources
Linked inline. How well netfox handles one player shoving another is unverified.
