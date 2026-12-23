---
id: party-design
title: Party minigame design, lessons and checklist
use: Designing or balancing a minigame, or planning a playtest
tags: [party, minigames, onboarding, pacing, comeback, elimination, playtesting]
related: [game-feel, godot-engineering, environment-art]
updated: 2026-12-22
---
# Party design

## Use this when
Proposing, building or cutting a minigame, or tuning the board's comeback rules. Proposals here are not
locked decisions (see `docs/DECISIONS.md`).

Source tags: **[read]** page fetched (through a summarising fetch tool), **[search]** search summary only,
**[ours]** from our code and docs, **[judgement]** my own view.

## Rules
### Onboarding and readability
1. A minigame should be statable as one verb and one picture. WarioWare specced a game as a drawing plus
   "Pick!". [read: [Iwata Asks](https://iwataasks.nintendo.com/interviews/wii/warioware_smooth_moves/0/2)]
2. Show success and failure on the object itself, readable in seconds. [read: [WarioWare](https://gamedeveloper.com/design/digging-into-the-creation-of-one-pick-ticular-i-warioware-i-minigame)]
3. Keep controls the same across games; too much change leaves players unsure what to do. [read: Iwata Asks]
4. Ask for one thing at a time and reveal instructions one step at a time. [read: [Jackbox](https://builtin.com/articles/jackbox-games-design-party-pack)]
5. Keep the task set small and add new mechanics gradually. [read: [Overcooked post-mortem](https://mcvuk.com/development-news/the-develop-post-mortem-overcooked/)]
6. Use one colour and shape language for "you can use this" and "this hurts". Visual noise kills reading.
   [search: [Fall Guys team](https://scmp.com/yp/discover/entertainment/tech-gaming/article/3104705/talking-level-design-creators-fall-guys)]
### Fun, chaos, skill
7. Rounds should be simple, replayable and produce a moment people retell. [read: [Fall Guys Q&A](https://gamedeveloper.com/design/q-a-designing-for-seasons-in-bumbling-platform-royale-i-fall-guys-i-)]
8. A failure should feel like the player's own fault, so they want another go. [read: same]
9. Fall Guys aimed at roughly half chaos, half skill per course. [search: [GamesBeat](https://gamesbeat.com/fall-guys-ultimate-knockout-how-mediatonic-crafted-a-cute-battle-royale/)]
10. Pressure from a clock beat a lives system in Overcooked; overlapping timers let things unravel. [read: post-mortem]
11. Move the arena during play so no one settles into a routine. [read: same]
12. Watch strangers play early; what they enjoy may not be what you designed. [read: same]
13. Physics makes comedy when a player keeps enough control to have meant something. Gang Beasts built
    around one satisfying punch, wants more than button mashing, and offers harmless verbs (hug, taunt).
    [read: [bit-tech](https://bit-tech.net/reviews/gaming/pc/interview-gang-beasts/1/); first sentence judgement]
14. Surprise and unplanned collisions drive laughs, and so does who you play with. [search: [PC Gamer](https://www.pcgamer.com/why-i-love-ragdoll-physics), opinion not research]
### Comeback, downtime, elimination
15. Some luck lets mixed-skill groups compete; too much feels like skill did not matter. [search: [GameSpot](https://www.gamespot.com/articles/how-nintendo-uses-luck-to-make-games-fun-for-every/1100-6465850/), page blocked]
16. Mario Party's end-of-game bonus stars reward side achievements and can overturn the leader; players can
    usually switch them off. [read: [MarioWiki](https://www.mariowiki.com/Bonus_Star)]
17. A comeback feels earned when the trailing player still has to do something (win, steal, aim), and
    unearned when the game just hands it over. Announce the rule before it matters. [judgement]
18. Eliminated players need a verb: hinder, help or vote. [search: [design page](https://math.vu.nl/~eliens/demo/pattern-earlyelimination.html)]
    Keep it weaker than a living player and never let it decide the winner alone. [judgement]
19. Eliminate late or keep rounds short; sitting out is the worst downtime. [search, same]
### Camera
20. Keep the whole play space on screen and do not pull back so far it stops reading. [read: Overcooked post-mortem]

## Numbers [judgement unless marked]
| Thing | Target |
| --- | --- |
| Understand the goal | 10 s with no text read |
| Rules text | 8 words or fewer, plus button icons |
| Intro | about 4 s once known; a 2 s practice or demo loop the first time |
| Round | 30 to 75 s (our ideas are 45 to 60 s [ours]) |
| Time out before round end | under 20 s, or give ghosts a verb |
| Between rounds | under 10 s results, skippable |
| First hit or meaningful action | within 3 s of GO |
| Skill check | better player wins about 2 of 3, not every time |

## Laughter triggers [judgement]
Near miss; own plan backfires; chain reaction; big reaction to a small input; silly loser animation; a
reveal everyone sees at once; revenge that is possible right away.

## Checklist for any new minigame
- [ ] Goal is one verb, readable from the arena alone with the sound off.
- [ ] Buttons used are shown as icons; each does the same thing as elsewhere.
- [ ] You can find yourself at a glance (colour plus shape or marker).
- [ ] Your progress and who is winning are visible without reading numbers.
- [ ] Something happens in the first 3 s; tension rises to the end.
- [ ] Every hazard warns before it hits (sound and picture).
- [ ] One mistake does not end the round for a beginner in the first 15 s.
- [ ] Skill matters (dodge, timing, routing) and luck can still surprise.
- [ ] The trailing player has a live way back that they must perform.
- [ ] Knocked-out players act within 2 s.
- [ ] Shoving has a reason and a counter.
- [ ] Ties are rare or fun.
- [ ] Works with 2, 3 and 4 players, and against bots.
- [ ] Works with online delay ([[godot-engineering]]).
- [ ] Stranger test: someone plays with no explanation and laughs once ([[game-feel]]).
- [ ] Original: no copied layout, character, name or art.

## Review of our first 3 minigames
(The four newer ones are checked in `../design/05-minigames.md`; none of them has been played by people yet.)
**Changed after the founder's first playtest (2026-12-22):** softer shoves, 18 m rink, touch pick-up, throwing,
big battery counts, sound, and a bar that shows every button. Points below marked ~~so~~ are done.

From code, not from playtesting [ours plus judgement]. Shared by all: rules are two sentences (about 18 to 24
words) shown for a 4 s countdown, with no button icons; there is no sound; results last 7 s.

### Slick Rink Brawl
- Good: the goal reads from the picture, the island shrinks, drift arrows warn, ghosts throw snowballs.
- ~~Likely too lethal~~ (the playtest agreed). A shove gives about 11 m/s for a 0.9 s stun, roughly 10 m of travel on ice, on an
  island 13 m across that shrinks to 8.4 m. One landed hit is close to a knock-out. Test a lower shove on ice,
  or shorter stun so the victim can steer back. This is the first thing to playtest.
- Snowballs appear at the edge with no warning beyond their approach, and push harder than a shove (13).
- No comeback for the living. Ghost throws have no aim preview; ghosts can gang up on one player.
- Last to fall wins, so hiding can pay until drift and shrink force contact.

### Battery Thieves
- Best of the three: a clear verb (steal), carrying slows and is visible, being robbed gives a siren and
  free lunges, which is an earned comeback. No one is eliminated.
- ~~Grab is never shown~~; the rules omit the button, and a grab near nothing gives no "miss" feedback.
- ~~Score is only readable~~ by counting batteries or comparing beacon glow. Add big counts and a leader marker.
- Likely ties (whole numbers) and turtling: guarding your base costs nothing. Try a last-10-seconds
  golden battery, or double value for stealing from the leader.

### Trace Race (new rules since 0.3.0)
- The first version, following a drawn line, was four people doing the same thing next to each other: no steals, no
  story, and a thin line on a big empty floor. The founder asked for cubes you can steal.
- Now every step matters, everybody can take from everybody, and a closed ring gives one loud moment (+12 at once).
- A rival inside keeps a ring from filling. That one rule stops the "run round the whole map" win and makes people run into each other's rings.
- Watch in playtests: is the ring rule understood without reading? Is the bucket for the last player fair?

## CPU levels, measured 2026-12-22

CPU against CPU, two of each, seats swapped halfway. Wins, better level first.

| Game | Hard : Easy | Games |
| --- | --- | --- |
| Slick Rink | 18 : 2 | 20 |
| Battery Thieves | 9 : 3 (rest tied) | 8 |
| Trace Race, Sock Bop, Slipper Derby | 8 : 0 each | 8 |
| Lava Carpet | 6 : 2 | 8 |
| Shelf Scramble | 15 : 5 | 20 |
| Laser Hop, Tumble Room | 5 : 0 and 7 : 0 | 6 |
| Snack Stack, Toy Traffic | 6 : 0 each | 8 |
| Clone Audit | 6 : 1 | 8 |
| Card Flip, Brick Breach | 4 : 0 and 4 : 1 | 6 |
| Biscuit Tower | 3 : 0 | 6 |
| Hot Core | 3 : 2 (close, needs more games) | 6 |

- More speed and less waiting made Shelf Scramble CPUs **worse**: they missed jumps. Better choices (less guessing,
  shorter jumps, a higher place in the view) made them better. Measure, do not assume.
- In a carrying game a shove that takes too much makes the best player lose: in Snack Stack hard CPUs came last until a hit
  took less and the victim was safe for longer.
- One Putt: count how many random putts go in (`_imagine`), per hole and per start spot. Under 1 in 100 is no fun; 2 to 17 felt right.
- Knock-outs with few lives end a game for eight much sooner than for two: always measure with eight (Lights Out: 24 s with two lives, the full time with three).
- Under about 20 games the order is mostly luck in games with knock-outs.
- How hard they feel to a person is not known yet.

## Open questions for the founder
Ghost influence on results; whether a practice loop before first play is worth 5 s; whether Trace Race keeps
one shared picture.

## Sources
Linked inline. Not obtained: a Pummel Party developer account of its design (only a Japanese interview
listing [search]), a GDC Overcooked or Jackbox talk transcript, evidence on comeback mechanics "feeling
earned", and research on why shared physics chaos causes laughter. Blocked pages: GamesRadar Fall Guys
interview (truncated), GameSpot and GameRevolution (403), PC Gamer Overcooked (truncated).
