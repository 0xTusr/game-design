# How a new version goes out

One version, three ways to play it: the Windows zip and the Mac zip (GitHub) and the browser version (Cloudflare). They are made from the same
files and carry the same number. Follow this list from top to bottom, every time.

**A version is only finished after step 8** (founder, 2026-12-23 and 2026-12-25): GitHub, the website and itch.io always have the same version.
Pushing to GitHub does not update the website.

| # | Step | Command | Good when |
| --- | --- | --- | --- |
| 1 | New number and what is new | `config/version` in `game/project.godot`, `docs/releases/<version>.md` | The notes are written for players |
| 2 | The website, if games were added | one `<li>` per game in `web/site/index.html`, its picture in `web/site/img/` (made by `tools/films/make.sh ... pics`), the number of games in the texts, in `game/web/shell.html`, in `README.md` and in `tools/logo/sizes.py` (the picture for shared links) | Step 3 counts them |
| 2b | Anything changed that you can see (a look, a map, a shader, an effect)? | `sh tools/web.sh shaders` with `sh tools/web.sh serve` running (sixteen minutes), commit `web/shaders.json.br` | It ends with `web/dist is ready`. Otherwise the browser version stutters |
| 3 | Test everything | `sh tools/check.sh` (about half an hour) | `CHECK (all): ALL PASSED` |
| 4 | Look with your own eyes | `python tools/pictures.py`, then open `web/pictures/sheet-games.jpg` and `sheet-online.jpg` | Every game looks right in the browser |
| 5 | Build the Windows and the Mac zip | `sh tools/build.sh` | Both joins passed, and it ends with `ok: both kinds of Mac` |
| 6 | Commit on `main`, publish | `sh tools/publish.sh` | GitHub Actions is green (it also opens the Mac game on real Macs; look at the pictures it keeps) and the release has **both** zips and the Android `.apk` |
| 7 | Put the browser version online | `sh tools/web.sh deploy` | It ends with `Online: https://...` and the new version number, after testing the real website |
| 8 | Put the same version on itch.io | `sh tools/itch.sh` (`look` behind it only shows what would go) | It ends with `On itch.io: https://...`, and the game starts on that page in Chrome |

**The Android app** is made by step 6 as well and is put on the release beside the zips. Pictures from a pretend phone lie under Artifacts of that GitHub run (`pictures-android`): look at them.
It must have the same version as the website, or friends with the app cannot come into a room with a browser. So whoever has the app needs the new file after every release.

Step 8 needs itch.io's own tool, butler (`D:/tools/butler`), signed in once with `butler login` (the founder clicks Authorize). It sends the browser game, the Windows zip and the Mac zip,
and only what changed. The text and pictures of the page: `docs/itch/page.md`. Changed how the game starts in the browser? `ITCH=1 sh tools/web.sh serve`, then
`node web/itch.mjs <folder> http://localhost:8787` and `node web/itch_test.mjs <folder>` try it inside a frame of another website.

Step 7 needs two things on this PC that are not on GitHub: the Cloudflare sign-in (expired? `.\web login`, the founder clicks Allow)
and the website's address in `web/domain.txt`. Without that file it only goes to the `workers.dev` address.

GitHub run red with "The job was not acquired by Runner"? Then no Mac was free, nothing is wrong with the game: `gh run rerun <number> --failed` until it is green (0.16.0 needed three tries).
"Quit unexpectedly" in the pictures of the **Intel** Mac is always there, that one has no graphics card; the pictures of `macos-latest` are the ones that count.

Something wrong online? `cd web`, then `node D:/tools/wrangler/node_modules/wrangler/bin/wrangler.js rollback` puts the version before
back at once. The Windows zip of every older version stays on GitHub.

## What the check covers

| Part | What it plays |
| --- | --- |
| `smoke` | All minigames, rules, CPUs, maps for 2 to 8 players |
| `friends-*` | PC to PC, like the Windows game: eight players and a ninth, a whole evening, people leaving, crashing, bad internet; in the editor's engine and in a release build |
| `friends-feel` | Milliseconds until your own alien turns, on a bad line; read the numbers when online play changed |
| `web-build` | Makes the website. No file may be over 25 MB, Cloudflare's limit |
| `web-rooms` | The room server: codes, who hears what, limits, strangers kept out |
| `web-app` | The Android app's way of playing (thumbs) and a browser in one room, both as host |
| `web-crowd`, `web-friends`, `web-evening`, `web-trouble*` | The same evenings as above, but through room codes |
| `web-browser` | A real Chrome with real clicks and keys: page on a computer and a phone, host, invite link, how-to-play, a game together, CPUs in a room, leaving, coming back, old links, and every minigame with eight aliens at 45 frames a second or more, without one error |
| `web-late` | All minigames again, but every shader is built at the last moment, as if the list were empty |
| `web-firefox` | Two visits in the installed Firefox (skipped when there is none) |

**Never build the website (`build`, `shaders`, `deploy`) while room tests run**: it swaps the files, the local server starts again and every room drops
(2026-12-24, looked like four broken lobbies). Everything one after another.
A test that fails now and then has a reason. "Left and came back in 4 of 6 games" was called "the PC is busy" twice; the third look found a real fault that every friend felt (0.14.1, `knowledge/netcode.md`).
**Open case, 2026-12-25:** once, in `web-trouble`, a host's program was gone without a word at the results of Memory Maze (room closed, no trace, nothing in Windows' log).
Not found again in dozens of repeats, cause not known. The trouble test then started 35 copies of the game at once and left the PC 0.01 GB of memory; now 16 at most.
Memory is a suspect, not proven: a copy that ran out of it on purpose always wrote a line first. Since then the test says how every copy ended ("ended with code"): if it happens again, start there.

Only the Windows game changed? `sh tools/check.sh game`. Only the website? `sh tools/check.sh web`. For a release: everything.

A new minigame is picked up by all of these by itself, except its place on the website (step 2).

## What no test covers

Sound, controllers, fullscreen, Safari and Macs, real weak laptops, and whether it is fun.
Half an hour to spare? `node web/soak.mjs` plays every game to its real end and lists pauses, errors and unknown shaders. Try those by hand now and then.
