# Step 2: Core board economy and sabotage rules

Status: **DRAFT, not locked.** This is the proposal from the founder's Gemini
session, saved 2026-12-20. All numbers are starting guesses to be tested in the
paper prototype (Step 9). Lock it by answering Section E of `../QUESTIONS.md`.

## 1. Currency and win condition (the "Data Core" model)

- **Credits:** earned from minigames, Bounty tiles and mugging rivals. Spent on sabotage gadgets and Data Cores.
- **Data Cores:** most Data Cores at the end of the final turn wins. Tiebreaker is total Credits.
  - One active **Core Terminal** is on the board at a time (about 30 Credits to claim). Once claimed it teleports to a new random zone, so players keep crossing paths.
- **Integrity (HP):** every player has 100 Integrity on the board.
  - At 0 you do not sit out. You explode in confetti, drop 40% of your Credits on the tile, respawn at the start hub with full Integrity and a 2-turn **Vengeance Shield** against spawn-camping.

## 2. Tile types (5 colours per map)

| Colour | Tile | Effect |
| --- | --- | --- |
| Green | Credit | +5 Credits |
| Red | Hazard | Map-specific trap (coffee spill, laser sweep, gravity bump): -15 Integrity or -8 Credits |
| Purple | Sabotage Vending | Free random gadget, or a quick pop-up shop |
| Yellow | Glitch Event | 1-round board mutation (reverse turn order, double Core prices, everyone swaps 1 gadget) |
| Blue | Duel | Pick a rival for a 10-second 1v1 shove match, 15 Credits at stake |

## 3. Sabotage gadgets (one-use, hold up to 3)

| Gadget | Effect |
| --- | --- |
| EMP Banana Peel | Drop behind you. Next player to step on it slides 3 extra spaces and drops 10 Credits |
| Tractor Beam | Pull any rival onto your current tile |
| Orbital Microwave | Hits the player in 1st place only: 30 Integrity damage, and their next roll is 1 to 3 |
| Swap-inator | Trade board positions with a chosen player |
| Backup Warranty | The recovery item. Saves you once from losing a Data Core or being knocked out, then explodes with a "THANK YOU FOR PURCHASING" voice line |

## Open questions before locking

- Do the two of you agree with the model as written? (QUESTIONS.md, Section E)
- Dropped Credits on a knockout: who can pick them up, and when?
- How do you lose a Data Core at all? The Backup Warranty implies you can, but no gadget above steals one.
- Does the Blue duel tile reuse the minigame controller, or is it its own thing?
- Starting Credits, Credits per minigame placing, number of rounds.
