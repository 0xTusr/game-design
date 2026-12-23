# Step 6: Board maps (the worlds)

Status: **first board built 2026-12-23** with its trick, a shortcut, minigames and online (steps 1 to 3 of the order below). Its real look comes next. The other worlds are ideas from the friend's list (2026-12-22).
The rules of play are the same everywhere: `02-economy-and-board-rules.md` and `03-turn-and-match-flow.md`.

## Same on every board, different on every board

| The same everywhere (built once) | Different per board |
| --- | --- |
| Dice, the scramble, marbles, parts, flags, five tile colours, gadgets, minigames | The place and its look, the shape of the path, **one trick**, two shortcuts, what the red tile looks like, one landmark |

So a new board is a new map file and one trick, not a new game. Learn one board and you can play them all.

Rules every board follows:

- You are always tiny aliens, so even a kitchen is a landscape.
- **One trick per board.** It is announced a round ahead, never at random behind your back.
- One loop you can walk both ways, two shortcuts that cost marbles, one landmark you see from everywhere.
- Never two of the same tile in a row. No player is ever stuck for a turn.

## Size follows the number of players

| Players | Tiles | Shortcuts | Rocket stands |
| --- | --- | --- | --- |
| 2 to 4 | 20 | 1 | 1 |
| 5 to 6 | 26 | 1 | 2 |
| 7 to 8 | 32 | 1 | 2 |

(Four players had 26 tiles first. In the built test they hardly met and ended with 32 unspent marbles; with 20 tiles 17.)

The board is made of sections. One that is not needed is closed by something from that world (in the house: a shut door).

## Board 1: Big Little House

![Plan of the first board](../pictures/board-house.png)

(Drawn by `python tools/board/map.py`, with all rooms open, one of the two rocket stands shown.)

- **Place:** a house without a roof, like an open doll's house. Bedroom, hallway and kitchen are always there, the bathroom opens from 5 players, the living room from 7.
- **Trick: the cat.** She sleeps in the middle of the house. Every second round she sits up and hunts whoever is winning, twice in one run: a ring follows them,
  stands still for 0.7 seconds, then her paw comes down. Everybody inside spills 8 marbles and is pushed a tile along. So the leader runs into the others on purpose.
  Jump, dive or block in time and she misses.
- **Shortcut:** two robot vacuums, left and right. Walk into one and it takes you across the house for 5 marbles and one step. (The laundry chute is left out: with 32 tiles one shortcut is enough.)
- **Red tile:** a toy brick to step on.
- **Landmark:** the cat.

## The worlds

| World | Place | Signature trick | Danger tile | Shortcut | Landmark |
| --- | --- | --- | --- | --- | --- |
| **1. Big Little House** (first, see above) | Bedroom, hallway, kitchen, bathroom, living room | **The cat.** She sleeps on part of the loop. Every second round she wakes and hunts whoever has the most rocket parts | Toy brick | Laundry chute, robot vacuum | The cat's tail, up from behind everything |
| **2. Overtime Station** (sci-fi) | A space office where the robots never go home | **Gravity shift.** Every 3 rounds floor and ceiling swap: the other half of the board opens | Coffee spill: slide on to the next bend | Air vent, cargo lift | A huge clock stuck at 4:59 |
| **3. Moss Keep** (fantasy) | Mushroom village round a castle that is really a sleeping giant | **The giant breathes.** Three tiles rise and sink each round; high tiles pay double, low ones flood with moss | Grumpy signpost: points you the wrong way | Drawbridge, beanstalk | The giant's nose |
| **4. Bathtime Bay** (aquatic) | A bathtub ocean with duck ferries | **The tide.** The plug is pulled, then the tap runs: low tide opens the sea-bed path, high tide floats you across | Soap: slide 1 to 3 tiles | Duck ferry, drain pipe | The tap, tall as a tower |
| **5. Pillow Clouds** (dream) | Floating beds, doors that lead nowhere | **Doors.** Every door leads to another; after each round they all move on one place, and you can see where they go | Falling dream: drop to the bed below | Doors, paper plane | A moon that is a night light |
| **6. Crumbtown** (candy) | Biscuit streets, jam rivers | **It gets eaten.** Tiles you cross lose a bite; after 3 bites the tile is gone and a jam bridge replaces it at a toll | Sticky toffee: next roll at most 3 | Liquorice rope, waffle lift | A leaning cake with a clock in it |
| **7. Museum of Myths** (mythology) | A museum at night, statues awake | **The scales.** Two teams of statues weigh money: the richest player's side sinks and opens a shortcut for the poorest | Riddle door: pay, or walk round | Feather lift, thread through the maze | The scales in the main hall |

Myth world: only our own made-up statues and creatures, inspired by many cultures' myths. No living religion's gods as jokes.

## Minigames and worlds

All minigames work in every world, so nothing has to be built seven times. Each world lends a minigame
its light, wall and toys later on (the arena shapes and rules stay the same).

## Order to build

1. **Done.** The scramble alone, against CPUs. The founder played it and said yes.
2. **Done 2026-12-23.** The cat, gadgets, a shortcut, minigames in between, the ending.
3. **Done 2026-12-23.** Online, 2 to 8 players, Windows and browser.
4. The real look of the house.
5. Second board: Bathtime Bay (its trick is the easiest to see). Then one at a time, in the order the founder likes best.
