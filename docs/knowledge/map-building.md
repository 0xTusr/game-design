---
id: map-building
title: How to build a new map, step by step
use: Making or changing an arena, a room, a prop or a board world
tags: [maps, props, workflow, recipe, performance]
related: [environment-art, godot-rendering, toy-sculpting, godot-engineering, web-performance]
updated: 2026-12-23
---
# How to build a new map

The why is in [[environment-art]] and [[godot-rendering]]. This is the how, using the parts we already have.

## The parts

| Part | Where | What it does |
| --- | --- | --- |
| Light and air | `Look.add_lighting(parent, mood)` in `game/scripts/look.gd` | One recipe line per mood: `day`, `bench`, `fort`, `ice`. Sun, soft fill, unseen window, dust, bloom |
| Arena floor | `Look.add_mat(parent, half, light, dark, style)` | Style 0 jigsaw foam, 1 planks, 2 cutting mat |
| Low wall | `RoomKit.fence(parent, half, style, colors)` | `blocks` or `cushions`. Solid walls are invisible boxes, so every style plays the same |
| Room | `RoomKit._shell(...)` | Floor, back wall (0 wallpaper, 1 pegboard, 2 hanging blanket), skirting |
| Toys | `RoomKit.prop / lamp / stack / scatter / rug / fairy_lights` in `game/scripts/room_kit.gd` | Everything around the arena |
| Models | `tools/props/toybox.py` | 27 sculpted toys, see [[toy-sculpting]] |

## Steps

1. Say the map in one line ("stargazing in a blanket fort"). Pick **one** hero object and one lamp that fit it.
2. Add a mood line in `Look.add_lighting`, and return its name from the minigame's `mood()`.
3. Add a function in `RoomKit`: shell, hero, 6 to 9 medium toys, 2 or 3 scatters, 2 shapes in the front corners.
4. Colours: arena calm, background quieter still (`quiet` 0.1 to 0.35), strong colour only on players, pickups and dangers.
5. Render it with players in it and look, at full size and at thumbnail size.
6. Run the smoke test, then the speed test (`--bench`). Both graphics levels must stay above 120 FPS here.

## For 2 to 8 players

- `crowd` is known before `build_world()`. Pick numbers with `by_crowd(two, three, four, eight)` (5 to 7 land in between), places with `ring_of_spots(radius)`, `oval_of_spots(wide, deep)` or `far_apart(places, count)`,
  and turn a seat into a place with `slot_of(seat)` (online, seats can have holes).
- A duel needs its own layout, not two empty corners: face each other, less floor, something to fight over in the middle.
- Move the camera closer by the same amount. The smoke test opens every map with 2, 3, 4, 5, 6, 7 and 8; still look at the big ones.
- Grow wide rather than deep: the screen is wide, and deep arenas push the camera away until aliens are ants. The room behind grows with `room_size()`.
- With eight, anything that sends several players to "the best place" sends them all to the same one. Lava Carpet threw everybody who burned onto one cushion, which then sank. Count who is already on the way.
- Walls named front, right, back, left do not survive a fifth player. Ask for a side by number and work out its direction (`BrickBreach.out_of`).

## Where things can go (camera at 0, 12, 18.4)

- Behind the arena: z -9 to -13. Under 3 m tall; only the lamp and hero may be taller.
- **Keep x -2.5 to 2.5 free behind the arena**: the game's title and timer sit there. The robot was hidden by the timer until it moved to x 4.6.
- Top left holds the lobby text and the score bars: nothing important there.
- Sides: x 9 to 14, z -7 to 4. Front corners: x about 9.8, z 7.4, under 1.5 m.

## Lessons (all seen in our own renders)

- Window light above about 8 energy burns out pale floors. Ice and foam need less than wood.
- A coloured mood light drains players of the opposite colour: yellow turned brown under blue light. Keep the sun near white, and let the floor, walls and lamps carry the mood.
- Saturated ambient plus saturated paint gives neon. Lower the paint first.
- A `sin()` hash in shaders makes blocky marks. Use `shaders/noise.gdshaderinc`.
- Flat text on the floor washes out in fog and glow. Use `ALPHA_CUT_OPAQUE_PREPASS`, a large `font_size`, mipmaps and no outline.
- Lava at full brightness hides the players. Keep most of it dark crust, with thin bright seams.
- Same boards everywhere are fine once they are tinted by the mood (`Look.haze_color`).

## A board is a map too (learned 2026-12-23)

- It is a `Minigame` that goes away and comes back: other scenes run in between. Anything it must remember goes through `BoardMatch`; a new number on the board means a line in `save_match()` and `_restore()`, and the smoke test "everything is where it was" will tell.
- Whoever is `steered` (in the vacuum, on a rocket) has no running clocks: `_safe_left` stands still until you let go.
- Waiting is the enemy. CPUs that had arrived kept their steps, so everybody watched the clock; now a CPU that is content counts as finished.
- Look at the film, not only at the numbers: the tests said the cat worked, the film showed that her paw never came down.
- Eight rows of a score table cover tiles. Check the picture with 8, not with 4.
