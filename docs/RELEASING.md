# How a new version goes out

One version, three ways to play it: the Windows zip and the Mac zip (GitHub) and the browser version (Cloudflare). They are made from the same
files and carry the same number. Follow this list from top to bottom, every time.

**A version is only finished after step 7** (founder, 2026-12-23): GitHub and the website always have the same version.
Pushing to GitHub does not update the website.

| # | Step | Command | Good when |
| --- | --- | --- | --- |
| 1 | New number and what is new | `config/version` in `game/project.godot`, `docs/releases/<version>.md` | The notes are written for players |
| 2 | The website, if games were added | one `<li>` per game in `web/site/index.html`, its picture in `web/site/img/` (made by `tools/films/make.sh ... pics`), the number of games in the texts, in `game/web/shell.html`, in `README.md` and in `tools/logo/sizes.py` (the picture for shared links) | Step 3 counts them |
| 2b | Anything changed that you can see (a look, a map, a shader, an effect)? | `sh tools/web.sh shaders` with `sh tools/web.sh serve` running (twelve minutes), commit `web/shaders.json.br` | It ends with `web/dist is ready`. Otherwise the browser version stutters |
| 3 | Test everything | `sh tools/check.sh` (about fifteen minutes) | `CHECK (all): ALL PASSED` |
| 4 | Look with your own eyes | `python tools/pictures.py`, then open `web/pictures/sheet-games.jpg` and `sheet-online.jpg` | Every game looks right in the browser |
| 5 | Build the Windows and the Mac zip | `sh tools/build.sh` | Both joins passed, and it ends with `ok: both kinds of Mac` |
| 6 | Commit on `main`, publish | `sh tools/publish.sh` | GitHub Actions is green (it also opens the Mac game on real Macs; look at the pictures it keeps) and the release has **both** zips |
| 7 | Put the browser version online | `sh tools/web.sh deploy` | It ends with `Online: https://...` and the new version number, after testing the real website |

Step 7 needs two things on this PC that are not on GitHub: the Cloudflare sign-in (expired? `.\web login`, the founder clicks Allow)
and the website's address in `web/domain.txt`. Without that file it only goes to the `workers.dev` address.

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
| `web-crowd`, `web-friends`, `web-evening`, `web-trouble*` | The same evenings as above, but through room codes |
| `web-browser` | A real Chrome with real clicks and keys: page on a computer and a phone, host, invite link, how-to-play, a game together, CPUs in a room, leaving, coming back, old links, and every minigame with eight aliens at 45 frames a second or more, without one error |
| `web-late` | All minigames again, but every shader is built at the last moment, as if the list were empty |
| `web-firefox` | Two visits in the installed Firefox (skipped when there is none) |

**Never build the website (`build`, `shaders`, `deploy`) while room tests run**: it swaps the files, the local server starts again and every room drops
(2026-12-24, looked like four broken lobbies). `check.sh game` may run beside `shaders`; the rest one after another.

Only the Windows game changed? `sh tools/check.sh game`. Only the website? `sh tools/check.sh web`. For a release: everything.

A new minigame is picked up by all of these by itself, except its place on the website (step 2).

## What no test covers

Sound, controllers, fullscreen, Safari and Macs, real weak laptops, and whether it is fun.
Half an hour to spare? `node web/soak.mjs` plays every game to its real end and lists pauses, errors and unknown shaders. Try those by hand now and then.
