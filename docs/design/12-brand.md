# The look of Party Invaders: colours, buttons, brand

Made on 2026-12-25 after an audit of every screen. **This is the one place that says which colour is for what.** In the code it is `game/scripts/brand.gd`;
the website has the same colours at the top of `web/site/style.css`. The smoke test checks that letters can be read and that the menus take their colours from there.

## Who we are

Tiny, cheeky toy aliens who take over a big bedroom. **Bright, chunky, friendly, a bit naughty.** Never dull, never grim, never glossy like a casino.
Everything looks like something you could pick up: thick, rounded, with a darker edge underneath.

## The logo

Fat letters (Fredoka) in six toy colours with an ink outline, aliens climbing on them. Always on a calm background, never stretched, never recoloured, never next to other rainbow lettering.
All other colours come from it.

## One colour, one job

| Name | Colour | Job | Letters on it |
| --- | --- | --- | --- |
| Gold `GO` | `#ffc93c` | The one thing that starts the fun: Single Player, Play these games, the start pads | ink |
| Sky blue `FRIENDS` | `#56b9f7` | Friends and online: Multiplayer, Join, Open my lobby, Call everybody | ink |
| Green `YES` | `#62cf7b` | Done, agreed, carry on, one more | ink |
| Red `LEAVE` | `#d03c4b` | Away from here, one less | white |
| Purple `PICKED` | `#7a5be0` | What is chosen now, the open tab, and pads that open a choice | white |
| Dusk `CHOICE` | `#54469c` | Every ordinary button | white |
| Orange, pink | `#ff914f`, `#ff8fbc` | Never on a button in a menu. Rooms, toys and decoration | ink |

The Experimental Board is purple, not gold: it is a try-out, not the main thing.

**At most one gold button on a screen.** If everything shouts, nothing does: the rest is dusk.

| Surface | Colour | For |
| --- | --- | --- |
| Ink | `#2b2050` | Our black. Letters on bright colours. Never use real black |
| Panel | ink, 95% | Every window: options, pause, lists |
| Plate | `#1c1238`, 80% | Small things over the game: controls, hints, names |
| Well | `#1c1238` | Boxes to type in, prices |
| Outline | `#1c1238` | Round letters that stand straight on the picture |

| Letters on dark | Colour | For |
| --- | --- | --- |
| Title | `#ffe08a` | Headings. A pale gold, so a heading never looks like a button |
| Text, soft | white, `#d9d2f3` | Everything else; soft for the second line |
| Good, bad | `#9ff0a8`, `#ffa79d` | You gain, you lose. Always with + or − or a word as well |

## Rooms

Each room has one colour, on its fence and next to the names of whoever is there: lobby pale gold, board games purple, minigames orange, wardrobe green, settings blue.
The pads in it follow the jobs above, not the colour of the room. The way back is dusk everywhere.

## Players

Ten colours in `Session.PALETTE`, chosen so that colour-blind players can tell them apart. They belong to the players: a menu never uses them to mean something. Every player also has a name and a ring on the floor.

## Buttons

- Thick lower edge in a deeper, warmer shade of the same colour (`Brand.shade`), never black. Rounded 14, big ones 24.
- Where you are with the controller: **a cream line with an ink line round it**, the same everywhere, on every colour.
- Not possible now: same button in shade. Never only by colour: it also says why, or cannot be reached.
- Something that only tells you something (whose turn it is) is flat, with a coloured line round it. Only what you can press has the thick lower edge.
- Pads on the floor are lettered like buttons: ink with a cream line on bright colours, white with an ink line on deep ones.
- Words, not symbols alone. The word says what happens: "Play these 23 games", not "OK".

## Letters

Fredoka everywhere. Titles 30 and up, buttons 20 to 34, nothing under 13. Small letters need a contrast of 4.5, big ones 3 (`Brand.contrast` measures it).
Longer text over the game always stands on a plate.

## Do and don't

- New screen? Use `UiKit.button`, `UiKit.panel`, `UiKit.label`; pass a **job** (`Brand.YES`), never a new colour.
- Toys, floors and effects inside a minigame keep their own paint; this page is about menus, words, pads and buttons.
- Something new needs a new job? Write it here first, then in `brand.gd`.
