# Agent instructions (game-design)

This repo is the design base and early prototype of a 2 to 8 player online party board game
with physics minigames (working title: Party Invaders; the old name Project Party lives on only in the folder for builds on drive D and in the folder where players' settings are kept: never rename that one, or everybody loses their settings). Design docs are in `docs/`, the Godot project is in `game/`.

## How we work here

- **Follow the staged process in `docs/PROCESS.md`.** One step at a time, in order.
- **Ask before deciding.** At each step, ask the founder the open questions for
  that step (with a recommendation), then write the answers into that step's
  doc under `docs/design/`. Never fill a design decision in silently.
- **Log every locked decision** in `docs/DECISIONS.md` (date, decision, why).
  A locked decision is not re-litigated without new information.
- Update the status table in `docs/PROCESS.md` when a step is locked.
- Tools: check `~/.claude/ARMORY.md` first, then `docs/TOOLS.md`.
- Originality: this is genre-inspired (party board game plus physics minigames).
  Never copy another game's characters, boards, minigames, names or art.

## Knowledge graph (read before building, update after learning)

- Start at `docs/knowledge/README.md`: a table of "when you are doing X, read Y" and a graph of linked notes.
- Learned something, or proved a note wrong? Change the note the same day, link it with `[[id]]`, then run `python tools/knowledge.py` (it fails on broken links).
- New map: follow `docs/knowledge/map-building.md`. New model: `docs/knowledge/toy-sculpting.md`.

## When code starts (Step 8 onward)

- Engine: Godot 4 (see `docs/TOOLS.md` for the version decision).
- Typed GDScript everywhere (`func roll_dice(sides: int) -> int:`).
- Scenes and resources stay text (`.tscn`, `.tres`) so they diff cleanly.

## Running the game (Godot 4.7.2 is at `D:\tools\godot-4.7.2\bin\`)

Project is in `game/`. Windows console exe: `Godot_v4.7.2-stable_win64_console.exe`.

- Play: double-click `play.bat`. In PowerShell, a quoted path needs `&` in front of it.
- Re-import after adding scripts or scenes: `godot --headless --path game --import`
- The menu has Single Player and Multiplayer (opens a room), both straight into the lobby, a box for a friend's code (in the download: their whole invite), and Options. What to play, your look and the CPUs are chosen only in the lobby. The pause menu has tabs (`scripts/tabs.gd`): Menu, Sound (five sliders), Options, Connection. The lobby is a hall with five buildings; each room is 60 m away in the same scene (`lobby_rooms.gd`, `lobby_stand.gd`, `lobby_panel.gd`), and every screen shows the room its own alien is in. Several people at one PC only from the command line. `-- --local --bots=1` opens the lobby alone, for tests. CPU brains live in `bot_think()` of the lobby and each minigame (helper: `scripts/bot.gd`).
- Online play: `play.bat` opens the menu. Command-line shortcuts after `--`: `--local`, `--host`, `--join=ADDRESS`, `--players=N`. The host adds CPUs in the lobby (`Net.add_cpu()`); they are players with an id below zero.
- Frame rate: autoload `Perf` caps at 120 or 60 (in the browser the page keeps the beat, at most 84) and logs drops to `logs/performance.csv`; F3 shows it. Speed test of a scene: `godot --path game res://scenes/minigames/trace_race.tscn -- --local --bots=3 --bench`
- **Never run the founder's PC hard.** Autoload `Guard` lowers the frame rate or stops the game when the graphics card gets warm; do not weaken it, and never remove the 120 cap. Run windowed tests and movie renders one at a time.
- New minigame: a script in `scripts/minigames/`, a scene in `scenes/minigames/`, one line each in `GAME_NAMES`, `GAME_PATHS` (`scripts/lobby.gd`), and a test. Games with lives build on `scripts/survival.gd`, games with rounds and a final on `scripts/rounds.gd`. Pictures of any game: `res://tests/game_pictures.tscn -- --game=paper_pilots --shots=3,9 --players=4`. The game picker (`scripts/game_picker.gd`) shows it by itself; record its film for the how-to-play screen and its picture (game picker and website) with `sh tools/films/make.sh <file name> pics` (one window, 10 s a game; the smoke test fails without them). **Before designing one, compare it with the table in `docs/design/05-minigames.md`: never build something close to a game we have.**
- **Every map builds itself for 2 to 8 players**: `by_crowd(two, three, four, eight)` (5 to 7 land in between), `ring_of_spots`, `far_apart`. The crowd test plays all of them.
- Before every game comes the how-to-play screen (`scripts/how_to.gd`, `Minigame.Phase.GUIDE`): film, `rules()`, `controls()`, Ready. `--demo` and `--bench` skip it, tests use `skip_intro()`.
- A game that moves the aliens itself (a ball, a rod) sets `alien.steered` and listens to `alien.pressed`. A timing press goes through `net_world.send_answer(0..1)`, judged on the player's own screen, so a slow connection does not make you miss.
- All minigames in a row: `-- --mix`. Game picker right away: `-- --page=games`. Settings live in `scripts/options.gd`, sounds in the `Sfx` autoload, effects in `scripts/fx.gd`.
- Fullscreen check (fills the screen for 15 s, run it alone): `godot --path game res://tests/fullscreen_check.tscn -- --local --bots=3 --demo`
- Build for friends: `sh tools/build.sh` (raise `config/version` first). Drive C is nearly full: tools, downloads and builds go to drive D.
- **Releasing: follow `docs/RELEASING.md`, every time.** `sh tools/check.sh` tests Windows and browser together (about half an hour, must end `ALL PASSED`).
- **Browser version** (`docs/design/09-web-version.md`): `sh tools/web.sh build`, then `serve` (http://localhost:8787, game at `/play/`), `deploy` puts it online.
  Website: `web/site/`, room server: `web/worker.js`, page round the game: `game/web/shell.html` and `boot.js`. Real-Chrome test: `node web/browser_test.mjs` (pictures in `web/pictures/`).
  Anything only for the browser hangs on `Look.simple`, `OS.has_feature("web")` or a `.web` setting: the Windows look never changes.
- **Changed anything you can see (look, map, shader, effect)? Run `sh tools/web.sh shaders`** (twelve minutes, `serve` must run) and commit
  `web/shaders.json.br`, or the browser version stutters. Speed: `node web/measure.mjs`, Firefox: `node web/firefox.mjs`, whole evening:
  `node web/soak.mjs` (half an hour). Why it is built this way: `docs/knowledge/web-performance.md`.
- New minigame or map: also look at it in the browser, and add it to `web/site/index.html`.
- **Android app** (`docs/design/13-phone-apps.md`): built on GitHub only (`git push origin <branch>:try-android`), played on a pretend phone there; look at its pictures. Anything only for phones hangs on `Phone.app` or `Phone.here` (`scripts/phone.gd`). With a browser in one room: `node web/app_test.mjs`.
- **Every new version goes to GitHub and to the website** (founder, 2026-12-22 and 2026-12-23). A version is only finished when `sh tools/web.sh deploy` ended with `Online: https://...`; pushing to GitHub does not update the website. Since 2026-12-25 also itch.io: `sh tools/itch.sh` after the deploy. For GitHub: raise `config/version`, write `docs/releases/<version>.md`, test, build, commit, then `sh tools/publish.sh`. GitHub tests it again and puts the zip on a release (`.github/workflows/release.yml`). The repository `0xTusr/game-design` is **public** (founder, 2026-12-22): never commit anything private (names, emails, addresses, keys). Workflow files go out from this PC with the signed-in `gh`, never through the GitHub website.
- The experimental board (Big Little House, a small button in the room of the board games): `-- --board`; code in `game/scripts/board/`. Between two rounds everybody is in a minigame, so the match lives in `BoardMatch` (static, host only) and the board saves and restores itself there.
  A whole match of CPUs without a window: `godot --headless --path game --fixed-fps 60 res://scenes/board/big_little_house.tscn -- --bots=3 --demo --once`, add `--no-minigames` (45 s) or `--rounds=2`.
  Pictures: `res://tests/board_pictures.tscn`, of the menu and lobbies: `res://tests/menu_pictures.tscn`.
  Add `--quiet` after `--` to anything with a window while the founder uses the PC: never fullscreen, never takes the keyboard or controller. `--name=Mia` gives a name for one run.
- **The big board, turn by turn** (`-- --board --big`): code in `game/scripts/trek/`, all numbers, tiles, items and events in `game/boards/great_bedroom.tres`, which `python tools/board/great_bedroom.py` writes (change the script, not the file; numbers tuned in Godot are kept, `--fresh` forgets them). Events are one small script each in `scripts/trek/events/`, icons come from `sh tools/icons/make.sh`. Design: `docs/design/11-great-bedroom.md`.
  Its test: `res://tests/trek_test.tscn` (part 7 of the smoke test). Pictures: `res://tests/trek_pictures.tscn`. A match of CPUs: the line above with `great_bedroom.tscn`. A new big board is a new script like that one, a scene and a line in `BOARD_PATHS` (`lobby.gd`).
- **Choosing:** cards (`toy_card.gd`, in `game_picker.gd` and `wardrobe.gd`), rows with arrows (`stepper.gd`), one white frame for controller, keys and mouse (autoload `Highlight`; never a focus look of your own). Every menu must work with a thumb too: `-- --touch` shows the stick and buttons on this PC (`touch.gd`, autoload `Touch`), `--resolution 1560x720` is the shape of a phone.
- **Choosing in the lobby:** stands (`lobby_stand.gd`, `PADS` in `lobby.gd`): walk into the ring, press jump, or click (`walk_to.gd`). Why: `docs/design/14-choosing.md`. White signs: `python tools/icons/signs.py`. Never colour alone: every seat has a shape (`marks.gd`).
- **Sound:** `Sfx` (effects, ducking by code) and `Tunes` (music), five buses without effects, all made by `tools/audio/`. `docs/knowledge/sound.md`.
- **At the edge of the screen?** `Phone.keep_clear(thing)`, or it lies under pause or the camera hole.
- **Levels and badges:** `progress.gd` (kept in `user://progress.json`, only on this device; changed its shape? raise `VERSION` and add a step, `save_file.gd`), numbers in `progress_rules.tres`. They never make anybody stronger. A new badge: one line in `BADGES`, one in `how_far()`.
- **Teams:** `teams.gd`. A minigame that supports them asks `Teams.are_on()`; switched on per game in the picker. Two teams, three with six or seven people.
- CPU levels: `bot.by_level(easy, normal, hard)`. Measure them with `--demo --once --levels=0,2,0,2` (a level per seat, one game, then quit), 20 games or more, seats swapped halfway.
- **Models with pictures** (wardrobe room, hats, glasses, the aliens' skin): `sh tools/studio/run.sh NAME`, then `python tools/studio/imports.py`, then `--import`. How and why: `docs/knowledge/studio.md`. Pictures of that room: `res://tests/look_pictures.tscn`.
- Changed a camera? `godot --headless --path game --fixed-fps 120 res://tests/camera_probe.tscn` says whether it moves smoothly. Players sinking through something? `res://tests/shelf_probe.tscn` counts it for Shelf Scramble.
- Watch CPUs play each other: add `--demo`. Lobby password on the command line: `--password=WORD`. Friends far away: `docs/play-with-friends.md`.
- Smoke test (six parts, the big board, thumbs on a phone and the sound, four at a time, about 30 s, must print `ALL PASSED` nine times): `sh game/tests/run_smoke.sh`. One part: add `-- --part=1` to 6 to `godot --headless --path game --fixed-fps 60 res://tests/smoke_test.tscn` (a scene, not `--script`, so the `Net` autoload exists)
- Full lobby test (host, seven friends and a ninth that is refused, no windows, about 50 s, `ALL PASSED` nine times): `sh game/tests/run_net_crowd.sh`
- Tests set `Options.use_file = false`, so they never overwrite the founder's own settings. Keep that in every new test scene.
- Network test (host + client processes, must end `ALL PASSED` twice): `sh game/tests/run_net_test.sh`
- **Anything online changed? Run these too.** A script error only prints in the editor, but crashes the game we hand out:
  `sh game/tests/run_net_flow.sh` (all games in a row with real scene changes, in a release build, 45 s) and
  `sh game/tests/run_net_chaos.sh` (people leaving, coming back, crashing, sending rubbish, bad internet; two and a half minutes), then the same with `release`.
- **How online feels**: `sh game/tests/run_net_feel.sh` (a minute, milliseconds per game; `--as-before` to compare). A friend's own alien goes first (`own_steps.gd`), the host puts it right. Friends report lag? Pause menu, "Copy connection report" (`net_stats.gd`), best from the host.
- Online rules: no `@rpc` in a scene (all in `net.gd`), and other scenes only through `Net.change_scene()`. Why: `docs/knowledge/netcode.md`.
- **Colours of menus, buttons, pads and words come from `Brand` (`game/scripts/brand.gd`), never a new hex code.** Which colour is for what: `docs/design/12-brand.md`.
- `untyped_declaration` is set to an error in `project.godot`, so untyped GDScript fails to load.
