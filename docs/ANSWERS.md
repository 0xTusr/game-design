# Answers to QUESTIONS.md

Founder's answers, given in chat. Dated per section.

## A. You and the goal (2026-12-20)

| # | Question | Answer |
| --- | --- | --- |
| 1 | Who is building | Solo. Friends are playtesters |
| 2 | Skills | Can code and review code. Claude writes all of it under his direction. No art, 3D or sound skills stated, so those come from asset packs or generation |
| 3 | Time | Not a constraint. Available to review and steer whenever Claude is building |
| 4 | Purpose | Fun with friends first, learn game dev along the way, release publicly only if it turns out good |
| 5 | Working title | **Party Invaders** for now (chosen 2026-12-23, before that the placeholder Project Party). Title ideas floated and not chosen: Warranty Void, Orbital Grudge, Core Meltdown Party, Glitch & Shove, Terms of Sabotage, Bonk Station |

## B. Look, camera, platform (2026-12-20)

| # | Question | Answer |
| --- | --- | --- |
| 6 | 2D or 3D | **2.5D**: 3D world, fixed camera |
| 7 | Platform | Windows PC only for now |
| 8 | Controls | Keyboard and controller, both |
| 9 | Characters | One shared body shape, told apart by colour and hats. **Changed 2026-12-22:** four aliens to choose from (Gloop, Sprout, Chomp, Bubble), all play the same |
| 10 | Creature | Small alien (round and chunky so it reads from a fixed camera) |
| 11 | Art source | Free asset packs for now, real art later |

## C. Online and lobby (2026-12-20)

| # | Question | Answer |
| --- | --- | --- |
| 12 | Who plays | Friends only, join by room code |
| 13 | Connection | One player hosts, others join. Router/NAT fix to be chosen in technical design |
| 14 | Player count | 2 to 4. **Changed 2026-12-22:** 2 to 8 |
| 15 | Fewer than 4 | Play with fewer, no bots. A debug mode puts several players on one PC for solo testing |
| 16 | Couch play | No. Online only |
| 17 | Lobby | Playable 3D room where the aliens run around and shove each other |
| 18 | Lobby choices | All of: name, colour, hat/skin, board (host), match length (host), minigame rotation (host). Build order: name and colour, then hats, then host options as those systems exist |
| 19 | Chat | None in game, Discord covers it |
| 20 | Disconnects | Match carries on without them. If the host drops, the match ends (accepted for now) |

## D. Minigames (2026-12-20)

| # | Question | Answer |
| --- | --- | --- |
| 21 | Floppiness | Solid, controllable character that can be shoved, knocked over and sent tumbling, then gets up. Not full ragdoll |
| 22 | Actions | All six in the shared controller (move, jump, grab/carry, shove, lunge/dash, throw). Each minigame enables only what it needs |
| 23 | First three | Founder delegated the pick. Build order: **1. Slick Rink Brawl** (slippery tilting ice island, punch rivals off, last one standing), **2. Battery Thieves**, **3. Trace Race**. Goofy Grand Prix is the likely fourth |
| 24 | Length | 45 to 60 seconds |
| 25 | Formats | Free-for-all only for now |
| 26 | Knocked out early | Become a ghost who can meddle with survivors |
| 27 | Taste | Loved Mario Party and Pummel Party as whole games. Reference for tone only; nothing is copied from either |

## E. Board economy (2026-12-20)

| # | Question | Answer |
| --- | --- | --- |
| 28 | Win condition | Credits buy Data Cores, most Data Cores at the end wins, tiebreak on credits |
| 29 | Health | Integrity (HP) bar. At zero: drop some credits, respawn at start with a short shield |
| 30 | Items | One-use gadgets, hold up to 3, one per turn. No per-character abilities |
| 31 | Match length | 15 to 20 minutes, about 6 rounds. Economy numbers must be tighter than Gemini's draft (see design/02) |
| 32 | Minigame timing | One minigame after every round (about 6 per match) |
| 33 | Meanness | 3 of 5: ruthless but funny, recovery always possible |
| 34 | First board | **Bedroom or house**, played by tiny aliens (toys, pillows, a giant cat). Also settles the theme question: the game is an anthology of worlds, not sci-fi only. Later worlds floated: sci-fi, fantasy, aquatic, dream, candy, mythology |

## F. Anything else (2026-12-20)

| # | Question | Answer |
| --- | --- | --- |
| 35 | Must have | All three: a comeback that feels earned, scream-and-laugh moments, minigames you want to replay |
| 36 | Must never be | A grind; unfair to new players; long waits between turns; too complicated to explain quickly |

These are the tests for later design choices. Example: a feature that adds waiting between turns fails question 36.
