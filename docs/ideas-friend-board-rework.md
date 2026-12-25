# Idea from a friend: a bigger, turn-based board

Status: **noted 2026-12-24, not started, nothing decided.** The founder: write it down as a suggestion from a friend, "we work on it after"
(after the Mac version). This is the friend's text, only laid out as a list. It goes through `PROCESS.md` like everything else.

## Compare first with what we have

- **It turns a locked decision round.** Now everybody rolls and runs at the same time (`design/02`, `DECISIONS.md`), so nobody waits. The friend wants
  one player at a time, like the classics. With 8 players that means waiting, which the founder said they hate (long waits). The idea has its own
  answer: a fast pace (point 2). A small test with 4 and 8 players should come before a rebuild.
- Already there in some form: a minigame after every round, rocket parts, the cat that goes for the leader, gadgets, duels, a shortcut, flags.
- New: bigger maps with forks, coins, a shop, a goal that moves after every purchase, more items, big surprise events, a finale, awards at the end, and
  a build that makes a second board easy.
- Originality: take the genre, never another game's boards, items, names or art.

## The vision

- Larger board maps with several branching paths instead of a small outer loop.
- Classic turns, one player at a time, with a minigame after every round.
- One currency, coins, from tiles, events and minigames.
- One main goal item per board (rocket parts in the bedroom), bought with coins at a place on the map that moves.
- Strong items and random board events that can swing the game and make rivalries to remember.
- A build in Godot that knows no theme and runs on data, so new boards, themes, goal items, hazards and characters are easy to add.

## What to design

1. **Boards for many themes, and their size**
   - Rules for larger branching maps: how many spaces for a good pace, junctions, one-way shortcuts, toll gates, risky side paths with a big reward, one
     signature hazard or landmark in the middle of each board.
   - The giant bedroom as the example: rocket parts as the goal, the sleeping and waking cat as the hazard. The systems stay reusable.
   - How the goal moves after each purchase, and how players keep the overview: clear sightlines, a small map, arrows at forks.
2. **One player at a time, for 2 to 8 players**
   - The whole turn: start (use an item, look at the map), roll, walk step by step with choices and things you pass (shop, goal, traps, rivals), the tile you
     land on, end of turn, minigame at the end of the round.
   - Tricks that keep 8 players fast: camera speed, animation speed setting, quick dice, skip and fast-forward, short turn banners.
3. **Economy**
   - Balance: coins at the start, gain tiles, loss tiles, shop prices, minigame prizes for 2 to 8 players, price of the goal item. Tense, without dead turns.
   - Quiet help for those behind: duels with a stake, chance and swap events, hazards that go for the leader. Smart play must still pay.
4. **Items that turn a match** (10 to 12)
   - Movement: double, triple or loaded die, swap, warp.
   - Sabotage and combat: traps, attacks that knock you back or make you drop coins, stealing an item.
   - Economy: coin siphon, discount, magnet.
   - Hazard control: send or trigger the board's hazard.
   - Same rules on every board, only look and name change. Each has a price, a limit on how many you carry, and something you can do against it.
5. **Tiles and random events**
   - Tiles: coin gain, penalty, item shop, "?" event, duel or everybody against everybody, goal, and plain ones you just pass.
   - 6 to 8 dramatic events, some on the spot, some for the whole board. For the bedroom: the lamp goes out, the cat wakes early, a toy train sweeps
     through, two players swap places, the rocket part moves.
6. **The finale and awards**
   - The last 3 rounds (or last 5 turns) raise the stakes: double tiles, an extra goal, a busier hazard.
   - Awards at the end that fit every board: most coins, most minigames won, most items used, most event spaces, hazard victim.
7. **How to build it in Godot**
   - Parts the friend names: BoardData, TileNodeData, BoardThemeConfig, ItemDefinition, EventDefinition, a TurnManager with clear states, a CameraDirector, and
     a hook for the computer players (AIController).
   - Go from the board we have to this one in small steps, keeping the models and the minigames.

## Questions the friend wants answered before any code

- How is our Godot project set up now? (Claude can answer this from the code.)
- How long should a match take? (Now: 15 to 20 minutes for six rounds.)
- Can players attack or knock each other out, with health points?
