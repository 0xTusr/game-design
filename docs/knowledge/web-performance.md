---
id: web-performance
title: Fast and sharp in the browser
use: Touching the browser version: loading, caching, stutter, resolution, frame rate
tags: [web, webgl, shaders, caching, loading, performance, cloudflare]
related: [studio, godot-rendering, godot-engineering, map-building, netcode, being-found, sound]
updated: 2026-12-28
---
## Use this when
Touching `game/web/`, `web/`, `scripts/web_pace.gd`, or anything behind `Look.simple`. How it should look: [[godot-rendering]]. Texts, logo and link previews: [[being-found]]. Sound in the browser: [[sound]].

## What was wrong in 0.4.0, and what it is now
Measured on the founder's PC (RTX 4070 Laptop) in a real Chrome, 50 Mbit/s, 2560 x 1271, eight aliens.

| | 0.4.0 | 0.5.0 |
| --- | --- | --- |
| First visit, until the menu | 32.6 s | 5.8 s |
| Next visits | 6.5 s, 28 MB again | 1.7 s, 0 MB |
| Longest time the page does not react while loading | 40 s | 1.2 s |
| Slick Rink / Battery Thieves / Lava Carpet | 6 / 41 / 49 pictures a second | 60 / 60 / 60, and so do all others |
| Pictures that came late | up to 10% | 0 to 0.7% |
| Code per picture | 20 to 24 ms | 2 to 5 ms |
| Firefox, until the menu | not measured | 6.8 s, then 6.0 s |

The download was never the main problem. **Building shaders was: 25 of the 32 seconds.**

## Rules
**Weight** (0.17.0)
- New models with pictures doubled the game file at once (12 to 24 MB; Cloudflare refuses a file over 25). Pictures were most of it. The browser and phones have a light set of their own: [[studio]].

**Keeping files** (`web/worker.js`, `forever`)
- Only a file that is there may be kept for good. A rule in `_headers` also counts for missing files: in 0.5.2 a browser that came in the seconds of an
  update would have remembered "not there" for a year. `web/settled.mjs` waits after a deploy until every file is served ten times in a row.

**Shaders** (`game/web/boot.js`, "Workshop")
- Godot's Compatibility renderer builds a shader the moment it first draws with it, and has no way to do that beforehand
  ([docs](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html), [proposal](https://github.com/godotengine/godot-proposals/issues/15346)).
  So the page does it: it knows every program from a list, builds many at once
  ([KHR_parallel_shader_compile](https://developer.mozilla.org/en-US/docs/Web/API/KHR_parallel_shader_compile)) while the engine downloads, and hands the finished one over.
- Three of four big programs the engine asks for are never drawn with. Those stay "paper": the page answers questions about them and builds nothing.
  Only a real draw call makes one. Building at the second `useProgram` was too early: at its start the engine sets up a dozen effects nobody uses (1.8 s).
- **"Page Unresponsive"** comes when a click or key gets no answer for 15 seconds, on Android 5 (Chromium, `components/input/input_constants.h`). A page
  cannot switch that off, only stay out of its way: nothing long in one go. Four times slower than this PC the longest silence is 6 s. What is left is the
  engine with all scripts (0.6 s, in one piece, cannot be cut) and the menu with its first picture (0.4 s). `browser_test.mjs` fails above 5 s.
- Programs the engine throws away go on a shelf, because the next game wants them back.
- **Changed a look, a map or a shader? `sh tools/web.sh shaders`** (twelve minutes, `serve` must run), and commit `web/shaders.json.br`.
  Forgotten: nothing breaks, but it stutters. `browser_test.mjs` counts the unknown ones.
- Something you only see when a player falls or blocks also has to be on the list: add it to `_show_everything()` in `web_report.gd`. The ghost was missing at first and cost 200 ms.
- Emscripten passes its **whole memory** plus "from, how many" with every `uniform...v` call. Never copy that array, only the piece.

**Asking the graphics card something is the most expensive call there is.** `getParameter(SCISSOR_TEST)` once a picture cost 15 ms, because
the card first finishes everything; `checkFramebufferStatus` another 4 ms. Remember what was set instead ([MDN](https://developer.mozilla.org/en-US/docs/Web/API/WebGL_API/WebGL_best_practices)).

**Loading once** (`web/pack.mjs`, `web/worker.js`)
- Every file has its content in its name (`engine-<hash>.wasm`) and is `immutable`: a browser never asks again, and a new version can never mix with an old one. Only `index.html` is checked every time.
- Packed with brotli 11 beforehand (engine 39.5 to 6.9 MB). The Worker sends it as it is with [`encodeBody: "manual"`](https://developers.cloudflare.com/workers/runtime-apis/response/); Cloudflare's own packing is weaker.
- Chrome also keeps the *compiled* engine, but only for `compileStreaming` on an answer straight from the network with the same address ([V8](https://v8.dev/blog/wasm-code-caching)). Unpacking it in JavaScript, as 0.4.0 did, loses that.
- The films of the how-to-play screens come one by one after the start, and the game shows a picture until its film is there.
- No service worker: it adds nothing here and is known for serving old versions.

**Even pictures** (`boot.js`, "Rhythm")
- The page draws on every n-th beat of the screen (60, 120 to 60, 144 to 72, 240 to 80). A cap that does not divide the screen's rate looks uneven.
  At most 84 a second, never above 120. **Never take this out: it protects the PC.**
- **Only one clock.** Godot waits for its own frame cap in a browser by asking for the time in a loop, 31,000 times a picture, and then comes just too
  late for the screen. `Perf` had assumed a 60 Hz screen (a browser does not tell) and set that cap to 60, right on the page's beat. This was half of all the
  stutter. In the browser the engine now only has the 120 as a safety net.

**Sharpness** (`Look.WEB_LEVELS`, `web_pace.gd`)
- Six levels; the sixth draws every line of a 4K screen and is only tried on strong cards. **Never draw more lines than the screen has**: 1.25 times took an RTX 4070 from 60 to 36 pictures a second at 1080p.
- The first five, from half the resolution to full with 4x MSAA and SSAO, at most 1600 lines. It starts with a guess from the graphics card's name, goes
  down after two bad stretches of 2.5 s, up after eight good ones, never back to what failed, and remembers the result.
- Players can choose Automatic, Sharpest or Fastest in Settings. `--level=0` to `5` (in `measure.mjs`: `LEVEL=5` in front) fixes it for a test.

## Measuring
- `node web/measure.mjs http://localhost:8787 load 50` and `... play`: before and after every change. One at a time.
- `SLOW=2.5 node web/measure.mjs ...`: a processor that much slower, like an ordinary laptop. `WINDOW=1`: a real window on the screen.
- Windows slows a Chrome window down five to eight times when it is not the one in front (also when Claude steers it and nobody is at the PC). Numbers from
  such a window say nothing. Test: a plain loop of 10 million steps takes 15 ms, there it takes 110.
- `node web/browser_test.mjs http://localhost:8787 lazy`: every shader takes the last-moment way. This found the memory copy above, which would have crashed games.
- `node web/firefox.mjs`: starts the installed Firefox. Firefox cannot build side by side, so there "build less" is all that helps (28 s became 6 s).
- `node web/soak.mjs`: every game to its real end, half an hour. Finds what only happens late. 0.5.0, eight aliens at 1920 x 1080: all 22 games without a
  pause over 80 ms, no errors, memory between 66 and 144 MB. Shelf Scramble can still meet a rare shader that is not on the list (other lights at every
  height); that one made no pause. More rounds: `sh tools/web.sh shaders shelf_scramble`.
- The local server repacks the engine (14 MB instead of 6.9). Check the real size on the real website.

## Looked at and left out
Own engine build (every Godot update again), threads (needs special headers, breaks embedding), WebGPU (Godot cannot),
smaller textures (they are not what takes the time). CrazyGames asks for [at most 50 MB before the start and 20 s to play](https://docs.crazygames.com/requirements/technical/); we are well inside.

## Not known
Safari and Macs, real weak laptops. Simulated here with eight aliens: 2.5 times slower than this PC holds 57 to 60 pictures a second, 4 times slower only 20 to 50.
There the code is what takes long, not the picture, so a lower level does not help; fewer draw calls would (Biscuit Tower has 960).

## Letters

- A browser build has no other fonts to borrow from. The dots and hearts for your lives (●, ♥) and the arrows of One Putt were invisible in the browser up to 0.5.2, while Windows showed them.
  Ours are in `game/assets/fonts/symbols.ttf` (made by `tools/fonts/symbols.py`, used only in the browser). The smoke test fails when a script writes something neither font has.
- Bold words in a `RichTextLabel` (`[b]`) use a font Godot makes from ours, and that one forgets the extra symbols: the dots in every score table were little boxes with "25CF" up to 0.10.0.
  `Perf._bring_symbols()` now gives them to those fonts too. A new folder with scripts goes into the list in `_test_letters()`.
