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
`.web` setting: a cap of 60 frames, simpler light, lighter models (`addons/web_diet`: 53 MB of game data became 18 MB with the films).

## From the founder's two prompts

| Asked | Done |
| --- | --- |
| Compatibility renderer, single thread, files under 25 MB, own loading page, canvas focus, no scrolling | Yes. The engine itself is 40 MB, so it travels packed (10 MB) and is unpacked on arrival |
| Room codes of four letters, WebSocket relay on a Worker with a Durable Object, clean leaving | Yes |
| Deploy script with wrangler | `tools/web.sh` |
| Pause key | Tab, because Esc leaves fullscreen in a browser. P already means "only this game" in the picker |
| Keyboard, arrows, controllers, button pictures | Were there already |
| Simple renderer for everything | No: only in the browser, or the Windows game loses its light and fog |
| Cloudflare Pages | A Worker with files: Pages cannot hold the room server itself, and Cloudflare advises Workers for new projects |
| WebRTC | Not now. It would be quicker on bad connections, but fails behind some routers and then needs a relay anyway |
| Sounds as .ogg | No: all sounds together are 0.5 MB |
| Shader prewarming | Not built. No hitch was seen in the test, weak PCs are not measured |

## What it costs

The free plan is enough for friends: 100,000 room requests a day, where 20 incoming messages count as one and outgoing ones are free.
Movements wait up to 30 ms for company, so by our estimate that is about 6 hours a day with four players or 3 hours with eight.
Above that, rooms stop until the next day (the page and solo play keep working). The website files are free and unlimited.

## Putting it online the first time (founder)

1. `.\web login`: a Cloudflare page opens in the browser. Sign in and allow it.
2. `.\web deploy`: builds, uploads, then tests the real website. If Cloudflare asks for a `workers.dev` name, pick one.
3. Optional, a nicer address: Cloudflare dashboard, Workers & Pages, `party-invaders`, Settings, Domains & Routes, Add, Custom domain,
   for example a `party.` address in front of a domain you already have there. The existing site is not touched. Later deploys then need
   `WEBSITE=https://party...` in front, so the test looks at that address.

## Later, if wanted

- Room codes in the Windows game as well, also together with browser friends: put the address in the project setting
  `party/website`. The code is there; Windows and browser together in one lobby is **not tested yet**.
- WebRTC, touch controls for phones.
