# Tools

Verdicts for this repo. The universal index is `~/.claude/ARMORY.md`.
Facts below were read from the GitHub API and raw LICENSE files on 2026-12-20.

| Tool | Verdict | Facts |
| --- | --- | --- |
| [Godot 4](https://github.com/godotengine/godot) | **INSTALLED 4.7.2** at `D:\tools\godot-4.7.2\bin\` (console exe: `Godot_v4.7.2-stable_win64_console.exe`), SHA512 verified against the official SUMS file | MIT. Latest stable is **4.8** (released 2026-12-10, ten days old). Previous line is **4.7.2** (2026-08-18). Godot has no "LTS" releases; 4.7.2 is simply the mature previous version. Version pick is a Step 8 decision: 4.7.2 for plugin compatibility, or 4.8 once a 4.8.1 patch lands |
| [Tailscale](https://tailscale.com) | **INSTALLED 1.106.6** (2026-12-22, `winget`, official installer, hash checked by winget), signed in | Client is BSD-3-Clause per winget (raw LICENSE not read). Personal plan is free for non-commercial use, up to 6 users; sharing one machine works on all plans (tailscale.com/pricing and kb/1084, read 2026-12-22). A shared machine is all the friend can see. Adds its own Windows firewall rule, so the game is reachable on the 100.x address. How to: `play-with-friends.md` |
| Godot export templates 4.7.2 | **INSTALLED** 2026-12-22, only the two 64-bit Windows files, in `D:\tools\godot-4.7.2\templates\` | From `Godot_v4.7.2-stable_export_templates.tpz` (1,281 MB, official GitHub release, SHA512 checked). `game/export_presets.cfg` points at them |
| `tools/build.sh` | OURS, working | Builds, checks (a friend joins it, it joins a friend) and zips the game to `D:\ProjectParty\builds\` |
| [Coding-Solo/godot-mcp](https://github.com/Coding-Solo/godot-mcp) | CANDIDATE, not installed | MIT (raw LICENSE). 7,207 stars. Launches the editor, runs the project, captures debug output. Last push 2026-04-16, so eight months quiet; check it works with the chosen Godot version before relying on it |
| [hi-godot/godot-ai](https://github.com/hi-godot/godot-ai) | CANDIDATE, not installed | MIT (raw LICENSE). 4,224 stars, created 2026-04-12, pushed 2026-12-20 (active). Needs Godot 4.7 or newer (its AGENTS.md), sends telemetry by default (opt out with GODOT_AI_DISABLE_TELEMETRY=true) |

Not needed until Step 8. Design steps 2 to 7 need no engine.

## Assets installed (2026-12-20, founder approved the download)

| Asset | Source | Licence | Size | Where |
| --- | --- | --- | --- | --- |
| Fredoka (variable TTF) | github.com/google/fonts, `ofl/fredoka` | SIL OFL 1.1 (`OFL.txt` kept beside it) | 159 KB | `game/assets/fonts/`, used through `fredoka_bold.tres` (weight 650) as the project UI font |
| KayKit Furniture Bits 1.0 (glTF only) | github.com/KayKit-Game-Assets/KayKit-Furniture-Bits-1.0 (the author's own repo) | CC0 (`LICENSE.txt` kept beside it) | 1.1 MB of the glTF part (3.6 MB zip on itch) | `game/assets/kaykit_furniture/`, **no longer used** since our own sculpted toys replaced it (2026-12-22) |

Not downloaded: KayKit Block Bits (not on the author's GitHub; the itch.io page needs a browser click), Kenney sounds (download sizes not verified), Phantom Camera addon.

## Character tools (checked 2026-12-22)

| Tool | Verdict | Facts |
| --- | --- | --- |
| [Blender 5.3.1](https://www.blender.org) | **INSTALLED** by the founder at `C:\Program Files\Blender Foundation\Blender 5.3\` | GPL, the art you make is yours. Claude runs it from scripts in the background |
| Blender MCP servers (official Blender Lab, `ahujasid` community one) | NOT NEEDED now | They let Claude drive an open Blender window. Background scripts already do that, can be re-run and saved in the repo. The community one's extras are asset downloads and AI generators we are not using. Suggested by the founder; claims not verified beyond the repo |
| Sequential Thinking, Context7 / Fetch MCP | NOT NEEDED | Claude already plans steps and reads live docs |
| [Meshy](https://www.meshy.ai/pricing) | NOT CHOSEN | Free output is CC BY 4.0 (credit needed), paid output is yours |
| [Tripo](https://www.tripo3d.ai/pricing) | NOT CHOSEN | Commercial use on paid plans only (seen in search results, page not readable) |
| [Rodin](https://hyper3d.ai/legal/terms) | NOT CHOSEN | Terms do not state who owns the output |
| [Hunyuan3D 2.1](https://huggingface.co/tencent/Hunyuan3D-2.1/raw/main/LICENSE) | REJECTED | Licence excludes the EU, UK and South Korea |
| [TRELLIS.2](https://github.com/microsoft/TRELLIS.2) | REJECTED | MIT, but needs 24 GB of video memory and is tested on Linux only |
| `tools/characters/clay.py` + `aliens.py` | OURS, working | Python, numpy, scikit-image. Sculpts the four aliens with bones and saves .glb |
| `tools/props/toybox.py` | OURS, working | Sculpts the 27 toys used in the maps |
| `tools/audio/sfx.py` | OURS, working | Makes the 18 sound effects from maths (numpy, scipy). Claude cannot hear them, so the founder judges |
| `tools/knowledge.py` | OURS, working | Checks the links between notes and rewrites `docs/knowledge/README.md` |

## Browser version (2026-12-23, founder approved the downloads)

| Tool | Verdict | Facts |
| --- | --- | --- |
| [wrangler](https://developers.cloudflare.com/workers/wrangler/) 4.177.0 | **INSTALLED** at `D:\tools\wrangler` | Cloudflare's own tool: runs the website and rooms on this PC, and puts them online |
| Cloudflare Workers with Durable Objects | **CHOSEN** for the website and the rooms | Free plan: 100,000 room requests a day, files up to 25 MiB. Costs in `design/09-web-version.md` |
| Cloudflare Pages | NOT CHOSEN | Cannot hold a Durable Object by itself; Cloudflare advises Workers for new projects |
| Godot web export templates 4.7.2 (no threads) | **INSTALLED** at `D:\tools\godot-4.7.2\templates` | Without threads the page needs no special headers |
| `web/browser_test.mjs` | OURS, working | Drives the installed Chrome directly, nothing extra to install |
| `web/measure.mjs`, `web/soak.mjs`, `web/firefox.mjs`, `web/shaders.mjs` | OURS, working | Speed, every game to its end, Firefox, and the shader list. See `knowledge/web-performance.md` |
| [Lighthouse](https://github.com/GoogleChrome/lighthouse) 13.9.1 | **INSTALLED** at `D:\tools\lighthouse` | Google, Apache 2.0. Checks speed, readability and search basics of the website |
| [GEO Optimizer](https://github.com/Auriti-Labs/geo-optimizer-skill) 4.34.1 | **INSTALLED** at `D:\tools\geo` | MIT. Checks what AI crawlers can read. Its score also rewards files without proven use |
| [seo-audit-skill](https://github.com/seo-skills/seo-audit-skill), [geo-audit-skill](https://github.com/seo-skills/geo-audit-skill), [Seo-Promt-Master](https://github.com/umutxyp/Seo-Promt-Master) | CLONED, NOT RUN (`D:\tools\seo`) | MIT. The safety check on this PC does not let freshly cloned programs run. Read as checklists only (2026-12-25) |
| [Unlighthouse](https://github.com/harlan-zw/unlighthouse) | NOT NEEDED | MIT, runs Lighthouse over many pages; we have one |
| [butler](https://itch.io/docs/butler/) 15.32.0 | **INSTALLED** at `D:/tools/butler` | itch.io's own upload tool, 10.9 MB, signed. `tools/itch.sh` uses it; it only sends what changed |
| WebRTC in the browser (built into Godot's web export) with Cloudflare's free STUN server | USED since 0.12.1 | `game/scripts/straight_line.gd`. The Windows game would need an extra plugin, not used |
| `tools/logo/` | OURS, working | Blender draws logo and icon from our aliens and Fredoka; `sizes.py` makes every size and the link preview |

## Design skills (read for the colour audit of 2026-12-25)

Cloned to `D:/tools/design-skills` as reading matter. None is installed in Claude Code, and nothing in them was run. What came out of it is our own `design/12-brand.md`.

| Skill | Verdict | Facts |
| --- | --- | --- |
| [pbakaus/impeccable](https://github.com/pbakaus/impeccable) | **USED** for the method | Apache 2.0. Best audit: a checklist with a score, contrast, "one job per colour" |
| [ahmed1921/mobile-game-ui-skill](https://github.com/ahmed1921/mobile-game-ui-skill) | **USED** for games | MIT, tiny and unknown, but the only one about games: which colour for start, agree, danger |
| [Owl-Listener/designer-skills](https://github.com/Owl-Listener/designer-skills) | **USED** for brand and accessibility | MIT. How to judge a picture of a screen |
| [wondelai/skills](https://github.com/wondelai/skills), refactoring-ui | READ | MIT. Greyscale first, few loud things |
| [nextlevelbuilder/ui-ux-pro-max-skill](https://github.com/nextlevelbuilder/ui-ux-pro-max-skill) | READ, not needed | MIT. Ready-made palettes for websites; ours comes from the logo |
