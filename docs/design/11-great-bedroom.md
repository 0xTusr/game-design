# The second board: THE GREAT BEDROOM (turn by turn)

Status: **Claude's design, 2026-12-25**, from the friend's brief (`../ideas-friend-board-rework.md`) on the founder's word ("do it all and release it").
Built for 0.11.0. The first board (Big Little House, `02` and `03`) stays as it is: the quick one, where everybody runs at the same time.

In one line: **one after the other through a giant bedroom full of forks; buy rocket parts with marbles, and ruin the plans of the others.**
What a new player has to know: *Roll. Pick a way. 20 marbles at the light buy a rocket part. Most parts fly home.*

## The friend's three questions, answered

| Question | Answer |
| --- | --- |
| How is the project set up? | A board is a `Minigame` on the host; friends get its state 30 times a second and draw it. Between two rounds everybody is in another scene, `BoardMatch` keeps the match. The new board uses all of that, so nothing online had to change |
| How long is a match? | 4, 6 or 8 rounds in the settings. Goal: 25 minutes or less, with 8 players too |
| Knock-outs with health? | No. Measured in 2026-12-23: a number to watch that hardly ever did anything. An attack costs marbles, steps or your place, never a turn |

## Nobody waits for nothing

The founder hates long waits, and the friend wants turns. Both, by design:

- **A turn takes about 8 seconds**: one die, quick steps, short words. A clock of 10 s for every choice, then it goes on by itself.
- **While somebody rolls, everybody else calls it: high or low.** Right = 1 coin. So you look at every roll of the evening.
- **CPUs take their turns faster**, and the setting "Board speed" makes everything 1.5 or 2 times as fast.
- **Faster!** Everybody who waits can press the dive button. When all of them did, the rest of that turn goes twice as fast (never the time somebody has to think).
- **Hold the block button: the whole map**, at any time, only on your own screen. So you plan your next turn while others play.
- **Walk past somebody and you take a marble from them.** So other turns are about you too.
- The camera goes ahead to whoever is next while the last words of a turn are still up.

## The map

About 55 tiles in one direction, with forks. The die goes from 1 to 10, so a way round takes about five turns.

| Place | What it is |
| --- | --- |
| The rug (front, left) | Start. Broad, friendly, many green tiles |
| The desk (back, right) | The long way with two shops |
| The bed (back, left) | A slope up, then the **slide**: one way only, back to the rug |
| **The cat's basket (middle)** | The short cut past the cat. The door costs 4 marbles (the **toll**, paid to whoever is last), and she wakes up |
| **Under the bed** | The risky side path: tiles that give or take twice as much |

- Arrows at every fork, in the colour of whoever has to choose. The small map at the top right shows all tiles, everybody's dot and the light of the rocket parts.
- **The goal moves** after every sale, to one of six places, never closer than 9 steps from whoever bought.

## Tiles

| Colour | Tile | Effect |
| --- | --- | --- |
| Green | Coins | +3 (last three rounds: +6) |
| Red | Ouch | -3 (last three rounds: -6) |
| Yellow | ? | One of the eight events |
| Blue | Duel | You against whoever is winning, settled in the next minigame: 8 marbles |
| Purple | Item | A random item, for nothing |
| Orange | Shop | You also get this when you pass: buy one of three items |
| White | Plain | Nothing |

## Twelve items (you carry three)

| Item | Price | What it does | Against it |
| --- | --- | --- | --- |
| Two dice | 5 | Roll two | Banana on your way: you stop there, whatever you rolled |
| Three dice | 10 | Roll three | Banana on your way, or buy at the light first |
| Loaded die | 7 | You pick the number | Banana on your way |
| Paper plane | 12 | Flies you to five steps before the light | They buy first |
| Swap | 9 | Change places with somebody | Umbrella |
| Banana peel | 4 | Lies on your tile: the next one stops there and drops 4 marbles | Umbrella, another way at a fork |
| Pillow | 6 | Hits somebody within 10 steps: 4 steps back, 5 marbles on the floor | Umbrella |
| Sticky hand | 8 | Takes an item from somebody (or 4 marbles) | Umbrella, empty pockets |
| Magnet | 8 | 7 marbles from somebody | Umbrella, spend them first |
| Coupon | 6 | Your next rocket part for half | Sticky hand |
| Catnip | 8 | The cat goes for somebody: 8 marbles | Umbrella |
| Umbrella | 5 | Works by itself: stops the next bad thing | A cheap pillow first |

One item a turn, before the dice.

## Eight events

| Event | For | What happens |
| --- | --- | --- |
| Lights out | all, one round | The light of the rocket parts and the small map are gone |
| The cat wakes | whoever is winning | She drops a paw on them: 8 marbles |
| The skateboard | everybody on the long carpet | Rolls through and takes them to the rug, 3 marbles |
| Musical chairs | two | You and somebody else change places |
| It moves | all | The rocket parts are somewhere else |
| Pocket money | all | 5 marbles each |
| Sale | all, one round | Parts for half |
| The vacuum | all | 3 marbles from everybody, for whoever has the least |

## The end

- **The last three rounds:** green and red twice as much, a second light, and the cat wakes up at the start of each round.
- **Awards**, 8 marbles each: most minigames won, most items used, most ? tiles, most marbles made, and the one the cat got most.
- Then the last sale: up to two more parts for 20 marbles each, wherever you are. Most parts wins, then most marbles. The rocket takes off.

## Help for those behind, without a gift

Duels, the cat and "whoever is winning" always point at the same person. The toll goes to the last one, and from round 2 the last one gets an item at the
start of a round. All of it has to be used well to matter.

## How it is built

Everything a board is stands in data, so a second big board is a new file and not new code:

| Part | File in `game/scripts/trek/` |
| --- | --- |
| `BoardData` (tiles, theme, items, events, prices) | `board_data.gd` |
| `TileNodeData` (place, kind, where it leads, toll) | `tile_node_data.gd` |
| `BoardThemeConfig` (words, colours, models of goal, trap, hazard and sweeper, light) | `board_theme_config.gd` |
| `ItemDefinition`, `EventDefinition` | `item_definition.gd`, `event_definition.gd` |
| `TurnManager` (whose turn, which state, the clock) | `turn_manager.gd` |
| `TrekBoard` (the rules, host) | `trek_board.gd` |
| `CameraDirector` | `camera_director.gd` |
| `TrekShow` (what you see) and `TrekHud` (what you read) | `trek_show.gd`, `trek_hud.gd` |
| `TrekBrain` (computer players) | `trek_brain.gd` |
| The bedroom itself | `game/boards/great_bedroom.tres`, made by `tools/board/great_bedroom.py`; the furniture in `great_bedroom.gd` |
