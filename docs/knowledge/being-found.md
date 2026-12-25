---
id: being-found
title: Being found: search engines, AI answers and link previews
use: Changing the website's texts or pictures, the logo, or how the game is shared
tags: [web, seo, geo, logo, preview, marketing]
related: [web-performance, party-design]
updated: 2026-12-25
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

## What people type (2026-12-25)
Search Console only shows words for which our own site already appeared, so these come from Google's suggestions and Trends (12 months, relative).

| Words | How much | Our page for it |
| --- | --- | --- |
| free party games (online, with friends) | 44 | start page |
| online party games (with friends, no download) | 31 | `/play-with-friends/` |
| multiplayer browser games, browser games with friends | 9 and 4 | start page, `/play-with-friends/` |
| games like mario party (pc, free, online) | 2, but exactly what we are | `/games-like-mario-party/` |
| party games for 8 players | in the suggestions | `/play-with-friends/` |

**Real numbers, from Bing Webmaster Tools, Keyword Research** (times shown on Bing, 24 September to 21 December 2026; Google is many times that):

| Words | Shown |
| --- | --- |
| minigames / mini games / mini games online | 31.6K / 63.1K / 3.6K |
| multiplayer games / online multiplayer games / free online multiplayer games | 34.8K / 11K / 3K |
| games to play with friends / online games to play with friends | 3.8K / 2.7K |
| party games / party games online / online party games | 7.3K / 755 / 605 |
| games like mario party, party invaders | too few to show |

So "multiplayer" and "play with friends" stand in the titles, not only "party game". CrazyGames and Poki own the short words; the long ones are ours to win.

- **The bare name belongs to a film.** "+1" (2013) is called "Party Invaders" in German and fills Google's first page. Realistic: "party invaders game", then the itch.io page
  and ours for the bare name as links come in. The start page says in one line that we are not the film.
- One page per question, with something to read on it. Pages that only repeat words get a site ranked lower, so no page for every search word.
- The comparison page must stay honest: dated, with links to the shops, our own row marked as ours. Look at it again every few months.

## itch.io
- The search box there matches **titles**. "party invaders" shows us first.
- Browse pages work by tags. [Their rules](https://itch.io/docs/creators/quality-guidelines): only true tags, prefer suggested ones, none that repeats another field (multiplayer, controller), no two for the same
  thing. Breaking them can take the page out of the lists.
- The page's own fields say "single-player" until somebody fills them in: Edit game, Metadata (inputs, players, kind of multiplayer, languages, links). Done on 2026-12-25.
- New players come through devlogs, followers, collections, comments and visitors from outside. Publishing the page again for a boost is forbidden.

## Before and after
| | 2026-12-25, before | 2026-12-25, evening | About 2027-01-08 |
| --- | --- | --- | --- |
| Lighthouse | 100 in all, one page | 100 in all, four pages | |
| GEO Optimizer | 68 | 76 (start page), 69 to 70 (new pages) | |
| Pages Google knows from the sitemap | 1 | 4 | |
| New pages in Google | none | asked for all four, in its queue | |
| Bing knows the site | no, never heard of it | sitemap read, 4 pages, all four submitted | |
| Bing's own site scan | not measured | 5 pages, 0 errors, 0 warnings; live test "can be indexed", "no SEO/GEO issues" | |
| Google "party invaders" | not on page 1 (the film) | the same | |
| Google "party invaders game" | not on page 1 | the same | |
| Google "party invaders itch.io" | not measured | 1st and 2nd | |
| Bing "party invaders game" | not on page 1 | the same | |
| itch.io "party invaders" | first | first | |

The search engines had not visited the new pages yet that evening: places move after days to weeks. Fill in the last column then.

## Rules
- A new page: a folder in `web/site/`, its name in the list in `web/pack.mjs`, a line in `sitemap.xml`, a link from another page. `browser_test.mjs ... found` checks links and facts of all of them.
- A deploy tells Bing and others by itself (`web/indexnow.mjs`; the key file in `web/site/` is public on purpose). Google: Search Console, "Request indexing", for new pages only.
  Bing: Webmaster Tools, property of the whole domain, "URL Submission" takes several at once. Both read the sitemap by themselves from now on.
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
