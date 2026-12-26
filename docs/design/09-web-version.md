# The browser version (2026-12-23)

Founder: the full game in the browser with multiplayer, next to the download page, on their own Cloudflare. Built from 0.4.0.

## How it works

One Cloudflare Worker (`web/`) does three jobs, so there is one address and nothing to connect:

| Address | What | Made from |
| --- | --- | --- |
| `/` | Download page with "Play in your browser" | `web/site/` |
| `/play/` | The whole game, all minigames | Godot's web export, page around it: `game/web/shell.html` |
| `/room/...` | Room server for online play | `web/worker.js`, one Durable Object per room |

**Online play.** A browser cannot open a port, so nobody can host the way the Windows game does. Everybody calls the room server
instead, which passes messages on. It has no game rules: the host's browser still decides everything, exactly as in the Windows
game, so all 22 games work without changes. The host gets a code of four letters and a link; a friend only has to click the link.
Nobody sees anybody's internet address.

**The Windows look stays as it is.** Browsers only have Godot's simple renderer. Everything for it sits behind `Look.simple` or a
`.web` setting: its own beat (60 to 84 frames, whatever divides the screen's rate), light made for that renderer, lighter models
(`addons/web_diet`). Since 0.5.0 it is as sharp as the screen allows and drops a level by itself on a weak PC.

## From the founder's two prompts

| Asked | Done |
| --- | --- |
| Compatibility renderer, single thread, files under 25 MB, own loading page, canvas focus, no scrolling | Yes. The engine itself is 40 MB, so it travels packed (6.9 MB) and the browser unpacks it |
| Room codes of four letters, WebSocket relay on a Worker with a Durable Object, clean leaving | Yes |
| Deploy script with wrangler | `tools/web.sh` |
| Full screen | By itself at the first click or key (a browser forbids it earlier, and controller buttons do not count). Whoever leaves it stays out until the next visit; switched off in the settings it stays off. The whole page goes full, not the canvas, and `boot.js` tells the engine it was the canvas |
| Picture | Six levels. A guess from the graphics card's name, then measured every 2.5 s: late pictures go one down, 20 smooth seconds one up. The finest (every line of a 4K screen instead of 1600) only for strong cards. More lines than the screen has was tried and dropped: 60 to 36 pictures a second at 1080p on an RTX 4070 |
| Pause key | Tab, because Esc leaves fullscreen in a browser. P already means "only this game" in the picker |
| Keyboard, arrows, controllers, button pictures | Were there already |
| Simple renderer for everything | No: only in the browser, or the Windows game loses its light and fog |
| Cloudflare Pages | A Worker with files: Pages cannot hold the room server itself, and Cloudflare advises Workers for new projects |
| WebRTC | Not now. It would be quicker on bad connections, but fails behind some routers and then needs a relay anyway |
| Sounds as .ogg | No: all sounds together are 0.5 MB |
| Shader prewarming | Yes, since 0.5.0, by our own page: it was what made 0.4.0 slow. How and why: `docs/knowledge/web-performance.md` |

## What it costs

The free plan is enough for friends: 100,000 room requests a day, where 20 incoming messages count as one and outgoing ones are free.
Movements wait up to 30 ms for company, so by our estimate that is about 6 hours a day with four players or 3 hours with eight.
Above that, rooms stop until the next day (the page keeps working). Files are free and unlimited, except the three packed ones
(engine, game, shader list): each counts as a request, so a first visit costs 3 of the 100,000 and later visits none.

## Putting it online the first time (founder)

1. `.\web login`: a Cloudflare page opens in the browser. Sign in and allow it.
2. `.\web deploy`: builds, uploads, then tests the real website. If Cloudflare asks for a `workers.dev` name, pick one.
3. Optional, your own address: write it in `web/domain.txt` (one line, like `party.example.com`; the domain has to be in the same
   Cloudflare account, the file is not put on GitHub) and deploy again. The site already on that domain is not touched.

Done on 2026-12-23, with an own address.

## Phones and tablets (0.15.0)

- **Who gets it:** a device with only a finger, no mouse (`partyPhone` in `game/web/boot.js`). It must be held sideways, otherwise a sign says so. Fullscreen and turning the picture work on Android; an iPhone allows neither.
- **Thumbs:** autoload `Touch` (`game/scripts/touch.gd`): the stick appears where the left thumb lands, the buttons on the right carry the words of this very game (`controls()`), those it does not use are not there. A tap on a menu is a click. A keyboard or controller hides everything again.
- **Speed:** 60 pictures a second at most (no fan), and the picture starts at a light level (`WebPace.PHONE`) and gets finer by itself.
- **Try it on this PC:** `play.bat -- --touch`, with `--resolution 1560x720` for the shape. In a real Chrome: `node web/browser_test.mjs http://localhost:8787 phone` (from the first tap to a running game, eight pictures `web/pictures/phone-*.jpg`).
- **No test covers** a real phone's speed and heat, Safari, and how the thumbs feel. Letters are small on a small phone: menus are laid out for a screen 720 lines high.

## Later, if wanted

- Real apps for iPhone and Android: the plan is in `13-phone-apps.md`.
- Room codes in the Windows game as well, also together with browser friends: put the address in the project setting
  `party/website`. The code is there; Windows and browser together in one lobby is **not tested yet**.
