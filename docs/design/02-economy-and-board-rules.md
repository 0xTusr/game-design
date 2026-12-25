# Step 2: Board rules, the same on every board

Status: **Claude's design, 2026-12-23**, on the founder's word ("you decide how this should be", "fun, interactive, not boring, not one sided, our own
twist based on our theme"). Built completely on 2026-12-23. The founder liked running and shoving round the board; nobody has played it with minigames, gadgets and cat yet. The first draft (Data Cores, Credits, 100 Integrity) is in the git history of this file.
How a round goes: `03-turn-and-match-flow.md`. The boards: `06-board-maps.md`.

## What makes it ours

1. **You play the board, you do not watch it.** After the dice everybody runs over the board at the same time, with the same moves as in the minigames: shove, jump, dive, block.
2. **Invaders.** You plant your flag on every tile you end on. The house slowly fills with everybody's colours.
3. **The house fights back.** The cat smells rocket parts and goes for whoever is winning.

In one line: **crash-landed aliens invade a giant house; whoever collects the most rocket parts flies home.**

What a new player has to know: *Roll. Run. Buy rocket parts. When the time is up, do not stand on red.*

## What you collect

| Thing | How it works |
| --- | --- |
| **Marbles** | Money. From minigames, green tiles, flags and other players. You start with 10 |
| **Rocket parts** | Most parts at the end wins; same number: most marbles. Run over the rocket stand with 20 marbles and you have one. A part can never be stolen |
| **Flags** | The tile you end on becomes yours. Who ends on somebody else's flag pays the owner 3 marbles and takes the tile over. At the end the most flags are worth one part (everybody can see the count all match) |

- Everybody who runs over the stand in the same round gets a part. After a sale it moves somewhere else for the next round. One stand for 2 to 4 players, two for 5 to 8.
- Marbles you lose really roll over the floor, and whoever runs over them has them.
- Nobody ever misses a turn and nobody is ever out. There is no health to keep track of.

## The five tiles (they work when the time is up)

| Colour | Tile | Effect |
| --- | --- | --- |
| Green | Marbles | +6 marbles |
| Red | Ouch | You tumble and spill 5 marbles. Every board has its own picture for it |
| Purple | Gadget | A random gadget. You can hold one; hands full pays 4 marbles |
| Blue | Duel | You against whoever is winning. The better place in the next minigame takes 8 marbles from the other. Nobody has to wait for it |
| Yellow | Surprise | 4 marbles for you, and for everybody next round: parts at half price, marble rain, double steps, or the cat wakes |

## The five gadgets (one button, used while running)

| Gadget | What it does |
| --- | --- |
| Banana peel | Drop it on your tile. The next other alien there slides on two tiles |
| Magnet | Pulls 6 marbles from the nearest rival |
| Rain cloud | Rains on whoever is in first place: they spill 6 marbles |
| Swap | Change places with the nearest rival. Best in the last second |
| Umbrella | Works by itself: stops the next bad thing that hits you |

## Why nobody runs away with it

- The cat and the rain cloud go for the leader. Who has the most flags has the most to lose.
- From round 2 the last player gets a free gadget every round (the last two with 5 to 8 players).
- The last minigame pays double, and in the closing sale everybody may buy one more part, wherever they stand.
- All of it still has to be done by the player: a gadget has to hit, a flag has to be taken, marbles have to be earned.

## Tested with a simulation

`python tools/board/sim.py compare` plays 2,000 matches per number of players. Minigames, shoves and the cat are skill plus luck there; people will differ.

| Players | Winner has | Without a part | Leader at half time still loses | Best player wins | Weakest player wins |
| --- | --- | --- | --- | --- | --- |
| 2 | 4.3 parts | 0% | 47% | 61% | 39% |
| 4 | 4.3 | 0% | 69% | 36% | 15% |
| 8 | 4.3 | 0% | 83% | 21% | 6% |

- The first draft (one die, one way round, a part for 30) left 70% of four players without a single part.
- The part for the most flags matters: matches that end with the same number of parts go from 57% to 45% with four players.
- Health was tried and thrown out: about one knock-out per three players in a whole match, so a number to watch that hardly ever did anything.
- Not in the simulation: how good it feels to run and shove on the board, shortcuts, the surprise tile, each gadget by itself.

## Built (2026-12-23)

Everything above is in the game, alone against CPUs and online: the button "Experimental Board" in the lobby (since 0.12.0). Settings: 4, 6 or 8 rounds.
Rules `game/scripts/board/board_game.gd`, what you see `board_show.gd`, path `board_path.gd`, place `big_little_house.gd`, the match while a minigame runs `board_match.gd`.

Decided while building:

- More than one on a tile: whoever came last gets the flag. You run past each other, because somebody standing still closed the whole path.
- Nobody still on their way (no steps left, or a CPU that stands where it wants to be): five more seconds of shoving, then STOP.
- One gadget at a time instead of three: one button, one name on the screen, no list to read. Purple with your hands full: 4 marbles.
- The blue tile does not ask for a rival; it is always whoever is winning (or second, if you are). Two people cannot have two duels with each other.
- Yellow pays 4 marbles and draws one surprise for everybody in the next round: half price, marble rain, double steps, or the cat wakes. (One die and a dark house were dropped: less fun than getting something.)
- Skipping a minigame pays everybody 8 marbles.
- Somebody leaves online: their flags disappear, the others go on. Only one left: back to the lobby.

Measured without minigames, four CPUs: a match has about 19 shoves, 5 gadgets, 3 hits by the cat, 2 vacuum rides, 1 banana. Two hard against two easy CPUs: a hard one wins 10 of 12.
With six minigames a match of CPUs lasts about 8 minutes; people take longer.

## To watch in the first playtest

- Is a whole match (board, minigame, board ...) the right length with 6 rounds?
- With 8 players the leader before the last round loses 74% of the time. A comeback, or a lottery? If it feels like luck: no closing sale.
- Can you see your own alien among 8 on the big board?
