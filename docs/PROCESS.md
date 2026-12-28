# Development process

Each step ends with a doc in `docs/design/` and rows in `DECISIONS.md`.
A step is **locked** only after the founder has answered its questions.
Design steps (1 to 7) are cheap to change; everything after Step 8 costs code.

| # | Step | Output | Status |
| --- | --- | --- | --- |
| 1 | Concept and pillars | `design/01-concept-and-pillars.md` | Locked, Pillar 3 amended (2026-12-20) |
| 2 | Core economy and board rules | `design/02-economy-and-board-rules.md` | Designed by Claude on the founder's word (2026-12-23), built, waits for a playtest with minigames |
| 3 | Turn flow and match structure | `design/03-turn-and-match-flow.md` | Built 2026-12-23: everybody moves at the same time, 6 rounds, a minigame after each |
| 4 | Items and sabotage | `design/02-economy-and-board-rules.md` | Five gadgets, built 2026-12-23. No doc of its own |
| 5 | Minigames (format, categories, first 3) | `design/05-minigames.md` | **22 built** (2026-12-23), each for 2 to 8 players. Rules are proposals until playtested |
| 6 | Board worlds, then the first board tile by tile | `design/06-board-maps.md` | First board, Big Little House: built 2026-12-23, simple look. Six more worlds are ideas |
| 7 | Characters, art and audio direction | `design/07-art-and-audio.md` | In progress: four animated aliens and four themed maps (2026-12-22), twelve hats (2026-12-24), nine pairs of glasses and one palette for everything (`design/12-brand.md`, 2026-12-25), music, room sounds and layered effects, film curve and softer materials (2026-12-28). Open: voices |
| 8 | Technical design (netcode, engine version, project layout) | `design/08-technical-design.md` | Locked (2026-12-20). Up to 8 players since 0.3.0 |
| 8b | Browser version and website | `design/09-web-version.md` | **Built 2026-12-23** from 0.4.0, online on the founder's Cloudflare since 2026-12-23 |
| 9 | Paper prototype and balance sim | `tools/board/sim.py`, findings in `design/02` | Simulation done 2026-12-23, no paper prototype |
| 10 | Prototype milestones (see below) | playable builds | **M1-M3 built 2026-12-20**: menu, host/join over the network (host authority, tested with two processes), 3D lobby with one pad per minigame, and the first three minigames (Slick Rink Brawl, Battery Thieves, Trace Race) with shared intro, timer, results and points. Solo play vs CPU added. First playtest feedback built in on 2026-12-22 (physical actions, sound, controls, pause menu, play all). Then four more minigames, maps for 2 to 4 players, lobby password, fullscreen and Tailscale (2026-12-22). CPU levels and a zipped Windows build are ready too. Next: a playtest online with friends, then lock Step 2 and build the first board |
| 11 | Playtest and iterate | playtest notes, rule changes | Not started |
| 12 | Scope and production plan | content list, cut list, schedule | Not started |

## Build order change (founder, 2026-12-20)

First playable is the **lobby plus 2 to 3 minigames**, before the board.
So the working order is: answer `QUESTIONS.md` sections A to D, then a short
technical design (Step 8), then lobby, then minigames (Step 5). Board economy
(Steps 2 to 4, 6) follows once the minigames are fun.

## What each step decides

1. **Concept and pillars.** What the game is, who it is for, the rules every later decision is tested against.
2. **Economy and board rules.** What players collect, how you win, whether players can be hurt or knocked out, tile types, how loot moves between players.
3. **Turn flow and match structure.** Exact order of a turn and a round, when minigames fire, match length, turn timers, end-of-match bonuses.
4. **Items and sabotage.** Item model, how items are obtained, the first item list, the comeback mechanics that deliver the 20% side of the 80/20 rule.
5. **Minigames.** The rule-card format, categories (free-for-all, 2v2, 1v3), control scheme, the first three to build.
6. **First board.** Layout, tile counts, the board's signature twist, hazards.
7. **Art and audio direction.** Character style, colour and silhouette rules, UI tone, sound.
8. **Technical design.** Who is authoritative online, how physics minigames sync, hosting model, engine version, folder layout.
9. **Paper prototype.** Play the board rules with dice and tokens, or simulate thousands of matches in a script, before any engine work. Catches runaway leaders and dead turns cheaply.
10. **Prototype milestones.**
   - M1: grey-box board, 4 players on one machine, full turn loop, no art
   - M2: one physics minigame, local
   - M3: board plus minigame loop online for 4 players
   - M4: items and sabotage in, first real playtest build
11. **Playtest and iterate.** Real people, written notes, rule changes logged as decisions.
12. **Scope and production plan.** How many boards, minigames and items ship in v1, and what is cut.

## Known big risks (tracked from day one)

- **Online physics minigames are the hardest part.** Ragdoll-style physics does not stay in sync across machines by itself. Step 8 must pick an approach before any minigame is designed around precise physics.
- **Scope.** Boards, minigames, items, characters and netcode are each a project. Step 12 exists to keep v1 small: one board, a handful of minigames.
- **Needs 4 people to test.** Bots or hot-seat play are needed early or nothing can be tested solo.
