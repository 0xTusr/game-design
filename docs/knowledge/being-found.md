---
id: being-found
title: Being found: search engines, AI answers and link previews
use: Changing the website's texts or pictures, the logo, or how the game is shared
tags: [web, seo, geo, logo, preview, marketing]
related: [web-performance, party-design]
updated: 2026-12-23
---
## Use this when
Touching `web/site/`, `tools/logo/`, or the top of `game/web/shell.html`. How fast it loads: [[web-performance]].

## What we know
- **Being found by AI answers is ordinary search work.** Google says its AI features use the normal search index, and names what is not needed:
  llms.txt, special markup, cutting texts into bits, rewriting for AI
  ([Google's guide](https://developers.google.com/search/docs/fundamentals/ai-optimization-guide)). Claims that llms.txt helps come from sellers and show no method, so we have none.
- What counts: a page that can be read without JavaScript, clear facts in plain text, own pictures, and **other places that talk about you**. The last one is the
  biggest gap and no code can fix it ([[party-design]] first: a game worth sharing).
- **A link preview needs whole addresses** (`https://...`), 1200 x 630, JPG or PNG. Sources disagree on WhatsApp's limit (300 or 600 KB), so we stay under 300.
- Invites lead to `/play/`, so that page has its own preview. It stays `noindex`: search engines should send people to the start page.
- Cloudflare serves a robots.txt of its own when a site has none. It blocked nothing, but had no sitemap. Now we have our own.

## Rules
- Our address stands in `web/domain.txt` (what the scripts use, not on GitHub) and, since the founder said yes on 2026-12-23, in `README.md`. Nowhere else. In the site's files write `%SITE%`, `%VERSION%`, `%TODAY%`; `web/pack.mjs` fills them in.
- Facts in the hidden JSON-LD block must also be true on the visible page. The number of games stands in several texts: `node web/browser_test.mjs http://localhost:8787 found` counts them.
- Chats keep a preview for days. Changed the picture? Give it a new file name.
- New logo or icon: change `tools/logo/logo.py`, then `sh tools/logo/make.sh` (Blender, processor only). `sizes` as argument only makes the sizes again.

## Pictures and films
- Films: drawn at 1920 x 1080, stored at 1280 x 720. They were 864 wide and shown up to 1100 wide: that was the blur.
- Small pictures need mipmaps **and** `small_picture.gdshader`. Without mipmaps pixels are skipped (rough), with plain mipmaps it is soft.
- A movie is as big as the project's own window size; `--resolution` does nothing for it. `tools/films/make.sh` uses a passing `override.cfg`.

## Checking it
| Tool | Command |
| --- | --- |
| Lighthouse 13.9.1 (Google, Apache 2.0) | `node D:/tools/lighthouse/node_modules/lighthouse/cli/index.js <address> --chrome-flags=--headless=new --output=html --output-path=D:/ProjectParty/audit/report.html` |
| GEO Optimizer 4.34.1 (MIT) | `D:/tools/geo/venv/Scripts/geo audit --url <address> --no-plugins` (`PYTHONUTF8=1`). Its score also counts llms.txt and other files nobody has shown to help: read the lines, not the number |
