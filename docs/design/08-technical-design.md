# Step 8: Technical design

Status: **Locked 2026-12-20** (all four decisions answered). Research done 2026-12-20; the four decisions in the next
section were asked one at a time. Facts below were read from GitHub
and the Godot site on that date.

## Decisions to lock

| # | Decision | Recommendation | Status |
| --- | --- | --- | --- |
| T1 | Godot version | 4.7.2 | **Locked 2026-12-20** (founder chose 4.7.2; upgrade to 4.8 later is a documented path) |
| T2 | Online model | Host is the authority, clients predict their own movement | **Locked 2026-12-20** |
| T3 | How friends connect | Direct IP on a LAN or VPN while building, then a small free relay (noray) for real use | **Locked 2026-12-20**: VPN first, running from the founder's own PC (Tailscale, free Personal plan: up to 6 users per network plus device sharing, read from tailscale.com 2026-12-20, non-commercial use). Relay and room codes later, once the game is fun. **2026-12-22:** Tailscale installed, lobby password added, see `../play-with-friends.md` |
| T4 | AI tooling for the editor | Claude drives Godot from the command line; try the godot-ai plugin as an extra | **Locked 2026-12-20**: command line as the baseline, plus both godot-ai (telemetry switched off) and godot-mcp, installed once Godot is on the machine. If the two overlap or get in each other's way, keep whichever works better and log it |

## Facts that drive the choices

- **Godot 4.8** was released 2026-12-10. Its notes show no multiplayer or physics change that matters here, but it updates the TLS library (mbedTLS 4.1) and a guide says to re-test every network connection. **4.7.2** (2026-08-18) is the mature line.
- **godot-ai** (MIT) treats **Godot 4.7 as its supported floor**. It also sends usage telemetry by default; it is switched off with the environment variable `GODOT_AI_DISABLE_TELEMETRY=true`. Needs Python 3.11 or newer (this machine has 3.12).
- **godot-mcp** by Coding-Solo (MIT) needs Godot installed plus Node 18 or newer. It was last updated April 2026.
- **netfox** (MIT, v1.49.12 on 2026-11-23, actively maintained) is a set of Godot addons giving shared timing across machines, smooth interpolation, and client-side prediction with server correction. Its `netfox.noray` addon connects to noray.
- **noray** (MIT, updated 2026-12-15) is a small server that helps two players behind home routers reach each other, and relays traffic when that fails. It has to run somewhere reachable from the internet. Whether a free public instance exists was **not verified**.
- Godot's own high-level multiplayer (`MultiplayerAPI`, RPCs, `MultiplayerSynchronizer`) is built in and needs no addon.

## Proposed architecture

### Online model (T2)
- The host's game is the authority. It runs the real simulation for the board and every minigame.
- Clients send only their inputs (move, lunge, shove, grab, and so on). The host sends back positions and state, which clients smooth out.
- Each client predicts its own alien so controls feel instant, and the host corrects it when it disagrees (this is what netfox provides).
- Why: with solid shoveable characters instead of ragdolls (your question 21), one authoritative simulation keeps everyone's screen telling the same story. The cost is that a client's shove lands about one network delay late, which is fine for a friends-only game.
- Consequence already accepted at question 20: if the host leaves, the match ends.

### Connecting (T3)
Home routers block direct connections between players. Options, cheapest first:

| Option | Cost | Friends must | Notes |
| --- | --- | --- | --- |
| Direct IP over a LAN | free | be in the same house | For development only |
| VPN tool (Tailscale or ZeroTier) | free | install it and join your network | Zero code, works today, a hassle for friends |
| noray relay plus room codes | a server to run | nothing | Matches your "room code" answer. Needs a small always-on server |
| Steam networking | one-time Steam fee | own Steam | Only makes sense if you release on Steam |

### Project layout (proposed, nothing created yet)
```
game/                 Godot project root
  project.godot
  addons/             netfox, optional godot-ai
  scenes/lobby/
  scenes/minigames/   slick_rink/, battery_thieves/, trace_race/
  scenes/shared/      alien character, hats, UI
  scripts/            typed GDScript, one class per file
  tests/
```
The design docs stay in `docs/`. The Godot project goes in `game/` so the two do not mix.

### Build order
1. Empty project, one alien that moves, lunges and shoves, **local only**
2. Debug mode: several aliens on one PC, driven by keyboard plus controllers
3. Lobby room, still local
4. Host and join over direct IP: two instances on this PC, then two PCs
5. Room codes and relay
6. Slick Rink Brawl, then Battery Thieves, then Trace Race, each tested online before the next starts

## Risks
- **Prediction and shoving fight each other.** Being shoved is the case where the host's version of you must override your own prediction, and it must look funny instead of glitchy. Expect to tune this in step 1 to 4.
- **The relay needs hosting.** Until it exists, only VPN or LAN play works.
- **Telemetry in godot-ai.** Fine with the opt-out set; worth knowing before it is installed.

## Up to 8 players (built 2026-12-22, version 0.3.0)

1. **Seats.** `PlayerInput.MAX_PLAYERS` is 8 and everything else asks it. Ten colours; players 7 and 8 are the lightest and the darkest.
2. **Maps** fit the exact number: `by_crowd(two, three, four, eight)`, 5 to 7 in between. The changes per game are in `05-minigames.md`.
3. **Finding yourself.** An arrow with YOU while everybody waits for GO, then a soft ring under your own feet that only your screen shows.
4. **Lobby.** Since 0.10.0 a hall with four buildings; each leads to a room 60 m away in the same scene (`lobby_rooms.gd`), with stands to choose from (`lobby_stand.gd`, see `14-choosing.md`) and panels at the side (`lobby_panel.gd`). It does not grow with new games.
5. **Choosing games** has its own screen (`game_picker.gd`), opened from the menu, the button CHOOSE GAMES in the lobby or the pause menu. Games are switched on and off for the party mix and remembered.
6. **Network, measured** with eight copies on this PC: the host sends at most 2.6 Mbit/s (Battery Thieves) for seven friends. A ninth is told that the lobby is full. Not yet measured with real friends far away.
7. **Same PC.** Two on the keyboard, the rest on controllers.

