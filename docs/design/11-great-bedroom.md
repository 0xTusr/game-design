# The second board: THE GREAT BEDROOM (turn by turn)

Status: **Claude's design, 2026-12-25**, from the friend's brief (`../ideas-friend-board-rework.md`) on the founder's word ("do it all and release it").
Built for 0.11.0, reworked for 0.12.0 on the founder's list of 2026-12-25 (`../ideas-update-3.md`). It is now THE board. The first one (Big Little House, `02` and `03`) stays
as it is, as the **Experimental Board**: a small button in the corner of the room of the board games (0.15.0).

In one line: **one after the other through a giant bedroom full of forks; spend your marbles on items, buy rocket parts, and ruin the plans of the others.**
What a new player has to know: *Roll. Pick a way. 20 marbles at the light buy a rocket part. Most parts fly home.*

## The friend's three questions, answered

| Question | Answer |
| --- | --- |
| How is the project set up? | A board is a `Minigame` on the host; friends get its state 30 times a second and draw it. Between two rounds everybody is in another scene, `BoardMatch` keeps the match. The new board uses all of that, so nothing online had to change |
| How long is a match? | **25 rounds** (the friend, 0.15.0): a whole evening. 6, 10 and 15 are in the settings for a shorter one |
| Knock-outs with health? | No. Measured in 2026-12-23: a number to watch that hardly ever did anything. An attack costs marbles, steps or your place, never a turn |

## Nobody waits for nothing

The founder hates long waits, and the friend wants turns. Both, by design:

- **A breath between two turns** (0.15.0, the friend: slower, so everybody can follow). CPUs take as long as people do. A clock of 10 s for every choice, then it goes on by itself.
- Calling the roll high or low is gone (0.15.0, the friend).
- The setting "Board speed" makes everything 1.5 or 2 times as fast.
- **Faster!** Everybody who waits can press the dive button. When all of them did, the rest of that turn goes twice as fast (never the time somebody has to think).
- **Hold the block button: the whole map**, at any time, only on your own screen. So you plan your next turn while others play.
- **Walk past somebody and you take a marble from them.** So other turns are about you too.
- The camera goes ahead to whoever is next while the last words of a turn are still up.

## The map

About 55 tiles in one direction, with forks. The die goes from 1 to 10, so a way round takes about five turns.

| Place | What it is |
| --- | --- |
| The rug (front, left) | Start. Broad, friendly, many green tiles |
| The desk (back, right) | The long way, with a shop on each side |
| The bed (back, left) | A slope up, then the **slide**: one way only, back to the rug |
| **The cat's basket (middle)** | The short cut past the cat. The door costs 4 marbles (the **toll**, paid to whoever is last), and she wakes up |
| **Under the bed** | The risky side path: tiles that give or take twice as much |

- Arrows at every fork, in the colour of whoever has to choose. The small map at the top right shows all tiles, everybody's dot and the light of the rocket parts.
- **The goal moves** after every sale, to one of six places, never closer than 9 steps from whoever bought.

## Tiles

No numbers on them, only colour (founder, 2026-12-25). Green is lighter than red, so they also differ for the colour-blind, and all others carry a picture.
A gold rim means twice as much.

| Colour | Tile | Effect |
| --- | --- | --- |
| Green | Adds | +3 (last three rounds: +6) |
| Red | Subtracts | -3 (last three rounds: -6) |
| Yellow, ? | Event | Cards turn, you stop them: one of thirteen events |
| Blue, swords | Duel | You against whoever is winning, settled in the next minigame: 8 marbles. Both faces slam together on the screen |
| Purple, present | Item | A random item, for nothing |
| Orange, bag | Shop | You also get this when you pass |
| White | Plain | Nothing |

## Marbles and the four shops

The money of this room is **marbles**, and it is there to buy items. Its name, icon and model stand in the theme, never in the rules.
Four stalls, spread evenly: **Toy box** (rug), **Backpack** (middle), **Desk drawer** (desk), **Nightstand** (at the bed). Each lays four different items on the counter, the cheapest
first; all twelve can turn up in every shop (`ShopDefinition.stock` can limit one). Measured with CPUs: about as many marbles go to items as to rocket parts.

## Twelve items (you carry three)

From the weakest to the strongest. **The prices are placeholders**, to be tuned.

| Item | Price | What it does | Against it |
| --- | --- | --- | --- |
| Banana peel | 3 | Lies on your tile: the next one stops there and drops 4 marbles | Umbrella, another way at a fork |
| Umbrella | 4 | Works by itself: stops the next bad thing | A cheap pillow first |
| Two dice | 5 | Roll two | Banana on your way: you stop there, whatever you rolled |
| Pillow | 6 | Hits somebody within 10 steps: 4 steps back, 5 marbles on the floor | Umbrella |
| Coupon | 7 | Your next rocket part for half | Sticky hand |
| Magnet | 8 | 7 marbles from somebody | Umbrella, spend them first |
| Catnip | 9 | The cat goes for somebody: 8 marbles | Umbrella |
| Sticky hand | 10 | Takes an item from somebody (or 4 marbles) | Umbrella, empty pockets |
| Loaded die | 11 | You pick the number | Banana on your way |
| Swap | 12 | Change places with somebody | Umbrella |
| Three dice | 13 | Roll three | Banana on your way, or buy at the light first |
| Paper plane | 15 | Flies you to five steps before the light | They buy first |

One item a turn, before the dice. Everybody sees everybody's items as small pictures in the list.

## Fourteen events

You land on "?", cards turn above your head, and you stop them. Which one comes is chance, not skill: some come more often (`weight`).

| Event | For | What happens |
| --- | --- | --- |
| **The floor turns over** | all, for the rest of the match | 8 tiles change places. Never shops, gates or the start |
| **Pillow fight** | you and somebody else | Both dice spin, each stops their own. The higher number takes 7 marbles; no draws |
| **Behind the sofa** | you | +8 marbles |
| **A hole in your pocket** | you | -6 marbles |
| **Lost and found** | you | An item, or 6 marbles when your pockets are full |
| Lights out | all, one round | The light of the rocket parts and the small map are gone |
| The cat wakes | whoever is winning | She drops a paw on them: 8 marbles |
| The skateboard | everybody on the long carpet | Rolls through and takes them to the rug, 3 marbles |
| Musical chairs | two | You and somebody else change places |
| It moves | all | The rocket parts are somewhere else |
| Pocket money | all | 5 marbles each |
| Sale | all, one round | Parts for half |
| The vacuum | all | 3 marbles from everybody, for whoever has the least |

| Team up | all (4 or more) | The next two minigames are played in two teams, drawn by chance; everybody in the winning team is paid like the first |

## What a minigame brings (0.15.0)

First 5 marbles, second 2, everybody else 1; twice that in the last three rounds. Before: 10 for the first, 6 for the last. With four players that is 9 instead of 32 for the
whole table, about 75% less, as the friend asked. Shops: all prices times 0.75.

## The big moments (0.15.0)

`TrekStage` draws them over the board: a round begins, who uses which item on whom, a duel, two teams, an event, a trophy, the winner. They only read what the
board says (`act`, `banner`, `act_seats`, `act_number`), so they cost nothing online. Everything comes in within half a second and then stands still to be read.

## The end

- **The last three rounds:** green and red twice as much, a second light, and the cat wakes up at the start of each round.
- **The last sale**: up to two more parts for 20 marbles each, wherever you are.
- **Four trophies**, each worth one rocket part: most minigames won, most marbles earned, most tiles walked, most marbles lost. With a tie, all of them get it.
  First the question, then the names, so nobody knows who has won before the last one.
- Most parts wins, then most marbles. The rocket takes off.

## Help for those behind, without a gift

Duels, the cat and "whoever is winning" always point at the same person. The toll goes to the last one, and from round 2 the last one gets an item at the
start of a round. All of it has to be used well to matter.

## Tuning it in Godot

Open `game/boards/great_bedroom.tres`: prices, items, events and shops are lists there. **What you change is kept** when `python tools/board/great_bedroom.py` lays the tiles again
(`--fresh` forgets it). The numbers for the whole board:

| Number | Now | What it does |
| --- | --- | --- |
| `walk_speed` | 0.25 | How fast everybody walks; 1 = as in 0.11.0 |
| `step_seconds`, `step_length` | 0.21, 2.3 | Seconds a tile at speed 1, and how far apart tiles usually lie |
| `hop` | 0.05 | How high you hop from tile to tile |
| `shelf` | 4 | Items a shop shows at a time |
| `price_factor` | 0.75 | All shop prices times this |
| `place_pay` | 5, 2, 1 | What first, second, third ... bring; the last number counts for everybody after that |
| `trophy_parts` | 1 | What a trophy is worth |
| `draw_seconds`, `draw_speed` | 4, 9 | How long and how fast the event cards turn |
| `battle_seconds` | 5 | Time to stop your die in a battle |
| `goal_price`, `gain`, `loss`, `start_coins`, `duel_stake` ... | | As before |

In the scene, on the board: `round_seconds`, `spin_seconds`, `number_seconds`, `land_seconds`, `event_seconds`, `draw_shows`, `battle_shows`, `use_seconds`, `duel_seconds`,
`done_seconds` (the breath between turns), `next_seconds`, `teams_seconds`, `award_seconds`, `award_suspense`, `sale_seconds`, `launch_seconds`, `cpu_pace`, `cpu_thinks`; `at_shop` (distance) on the `CameraDirector`.
Measured with CPUs, 6 rounds, without the minigames: about 4.5 minutes with four players, 8.5 with eight.

## How it is built

Everything a board is stands in data, so a second big board is a new file and not new code:

| Part | File in `game/scripts/trek/` |
| --- | --- |
| `BoardData` (tiles, theme, items, events, shops, prices) | `board_data.gd` |
| `TileNodeData` (place, kind, where it leads, toll) | `tile_node_data.gd` |
| `BoardThemeConfig` (money and prize with name, icon and model; words, colours of tiles and path, models of trap, hazard and sweeper, light) | `board_theme_config.gd` |
| `ItemDefinition`, `ShopDefinition` | `item_definition.gd`, `shop_definition.gd` |
| `EventDefinition` and one small script per event (`able`, `run`) | `event_definition.gd`, `events/` |
| `TurnManager` (whose turn, which state, the clock) | `turn_manager.gd` |
| `TrekBoard` (the rules, host) | `trek_board.gd` |
| `CameraDirector` | `camera_director.gd` |
| `TrekTrack` (path and tiles), `TrekShow` (everything else you see), `TrekHud` (what you read) | `trek_track.gd`, `trek_show.gd`, `trek_hud.gd` |
| `TrekBrain` (computer players) | `trek_brain.gd` |
| The bedroom itself | `game/boards/great_bedroom.tres`, made by `tools/board/great_bedroom.py`; the furniture in `great_bedroom.gd` |

**A new event:** a script like those in `events/`, a line in `EVENTS` of the board's Python file, a line in `trek_test.gd`. **A new item icon or model:** see [toy-sculpting](../knowledge/toy-sculpting.md).
Words in events and items may hold `{coins}`, `{parts}`, `{hazard}` and so on; the theme fills them in.
