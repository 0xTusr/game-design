---
id: toy-sculpting
title: How our aliens and toys are sculpted in code
use: Making a new character, prop or item model
tags: [models, characters, props, python, sdf, animation]
related: [map-building, environment-art, characters-research, studio]
updated: 2026-12-28
---
# How our aliens and toys are sculpted

Every model is ours: Python adds up smooth shapes (signed distance fields), then saves a `.glb`. No downloads, no licences, and any change is a small text edit.

- **Characters:** `python tools/characters/aliens.py` (four minutes, with their skin: [[studio]]). Eight aliens share one skeleton in `skeleton()`, so every animation in `game/scripts/alien_rig.gd` works on all of them. Style rules: [[characters-research]].
- **Toys:** `python tools/props/toybox.py [name ...]` (about 40 s for all 76). Vertex colour is the paint and its alpha is a baked soft shadow; `game/shaders/toy_prop.gdshader` reads both.
- **Hats:** `sh tools/studio/run.sh hats` (a minute and a half, [[studio]]), standing on z = 0. A new one: a function there, one name each in `FILES` and `TITLES` of `game/scripts/alien_hat.gd` **at the end** (settings and network remember the number). Then the line for it in `WEAR` of `tools/characters/fit_hats.py` and run that.
- **How things sit on an alien:** `game/assets/characters/fit/<alien>.tres` (`alien_fit.gd`), one per alien, to tune in Godot. `python tools/characters/fit_hats.py` works out the hat numbers (where the rim touches the head) and **overwrites them**; it leaves the glasses alone.
- **Glasses:** `sh tools/studio/run.sh glasses` ([[studio]]). One lens in sizes of an eye plus a bridge; the game hangs a lens on each eye and stretches the bridge between them, so they fit any face, also eyes on stalks. A new one: functions there, and `FILES`, `TITLES` and `INNER` of `alien_glasses.gd`, at the end.
- **Look at all of it:** `godot --path game res://scenes/dev/rig_show.tscn -- --quiet --looks --into=FOLDER` (add `--glasses`, `--kind=N`): one picture per alien, front and side.
- **A new character:** a function in `aliens.py` (start from `person()`), then one entry each in `KINDS`, `TITLES`, `KITS`, `LOOSE` and `MOUTH` of `alien_rig.gd`, always at the end, and a fit file (above). Paint 1 is the player's
  colour, 3, 4 and 5 are the kit's own colours, -1 goes back to the player's. Anything on the head is skinned to the tip bones, so it shrinks away under a hat. Then the portrait (below).
- **Icons and portraits** (`game/assets/icons/`): `sh tools/icons/make.sh` photographs the models themselves and cuts them out as stickers, so an icon always looks like its item.
- **Lean meshes** (`tools/characters/lean.py`, runs by itself in both): the clay comes out of a grid of cubes, with as many triangles on a flat wall as on a corner. `lean()` takes away all that would not be missed, measuring place, colour, shadow and bend together, then every corner is put back on the exact surface with its exact direction. A crate went from 104,000 triangles to 12,000, all props from 121 to 22 MB. `near` (metres) and `tint` in `clay.py` say how strict it is.
- **Painted edges:** `EDGE_LIGHT` in `toybox.py` makes every outer edge a little lighter, `brush` in `toy_prop.gdshader` paints soft strokes, `crisp` there and in `toy_skin` draws a thin line of light along the outline. That is what makes a toy read from far away.
- **Old next to new:** `godot --path game res://tests/model_pictures.tscn -- --quiet --from=FOLDER,FOLDER --names=crate,mug --into=FOLDER` (reads `.glb` files as they are).
- **Many copies on the screen?** `--coarse`, or a line in `build()` of `toybox.py`: the pictures on the tiles lie there twenty times and need only 5,000 triangles each.
- After any of them: `godot --headless --path game --import`.
- Look at a character moving: `game/scenes/dev/rig_show.tscn` with `-- --act=run --kind=2`.

## Rules

- Build in game metres. A block is 1.6 m and an alien about 1 m.
- Break every edge, but do not melt it: 0.03 to 0.05 m on hard things (wood, metal, plastic), more only on what is soft (pillow, slipper). A crisp edge that catches light is what makes it look expensive.
- Shapes that should melt together (body and arm) use a big blend; parts of a toy (wheel, button) use almost none.
- Paint big areas; one small accent. Detail smaller than 5 cm vanishes at game distance.
- New bone parts (ears, tail) wobble through `spring.gd`: give them a base and a tip bone.

`tools/characters/concepts.py` and the `concepts/` models are the first shape studies, kept only as history. The script no longer runs with today's `clay.py`.

Placing the result in a room: [[map-building]].

## The contract with Godot (checked by `python tools/props/check_glb.py`)

- Metres, +Y up, front toward +Z, feet at height 0. Scale and rotation are in the points, never on the node.
- Triangles only, with normals. At most 60,000 a model; [[web-performance]] says why fewer is better.
- **Our toys carry their colour and their soft shade in the corners of the mesh** (`COLOR_0`), not in pictures. So there are no UVs, no seams, no padding and nothing to bake, one material serves every toy, and the browser loads no texture. Fine grain, roughness and scratches come out of `toy_prop.gdshader`.
- If a model ever does need pictures: UVs that do not overlap, 8 pixels of padding at 1024, about 256 pixels a metre everywhere, normal maps the OpenGL way (+Y), baked with a cage, tangents exported.
- What you bump into is never the model itself: a box, a cylinder or a ball in code (`LobbyRooms._wall_box`, `RoomKit.solid_prop`), or for tracks a simplified strip. No `-colonly` meshes, because a simple shape is faster still and nobody can snag on it.
