---
id: toy-sculpting
title: How our aliens and toys are sculpted in code
use: Making a new character, prop or item model
tags: [models, characters, props, python, sdf, animation]
related: [map-building, environment-art, characters-research]
updated: 2026-12-25
---
# How our aliens and toys are sculpted

Every model is ours: Python adds up smooth shapes (signed distance fields), then saves a `.glb`. No downloads, no licences, and any change is a small text edit.

- **Characters:** `python tools/characters/aliens.py` (about 10 s). Eight aliens share one skeleton in `skeleton()`, so every animation in `game/scripts/alien_rig.gd` works on all of them. Style rules: [[characters-research]].
- **Toys:** `python tools/props/toybox.py [name ...]` (about 7 s for all 27). Vertex colour is the paint and its alpha is a baked soft shadow; `game/shaders/toy_prop.gdshader` reads both.
- **Hats:** `python tools/characters/hats.py [name ...]` (3 s for all). Made with the toys' clay, standing on y = 0. A new one: a function there, one name each in `FILES` and `TITLES` of `game/scripts/alien_hat.gd` **at the end** (settings and network remember the number). Then the line for it in `WEAR` of `tools/characters/fit_hats.py` and run that.
- **How things sit on an alien:** `game/assets/characters/fit/<alien>.tres` (`alien_fit.gd`), one per alien, to tune in Godot. `python tools/characters/fit_hats.py` works out the hat numbers (where the rim touches the head) and **overwrites them**; it leaves the glasses alone.
- **Glasses:** `python tools/characters/glasses.py [name ...]` (2 s). One lens in sizes of an eye plus a bridge; the game hangs a lens on each eye and stretches the bridge between them, so they fit any face, also eyes on stalks. A new one: functions there, and `FILES`, `TITLES` and `INNER` of `alien_glasses.gd`, at the end.
- **Look at all of it:** `godot --path game res://scenes/dev/rig_show.tscn -- --quiet --looks --into=FOLDER` (add `--glasses`, `--kind=N`): one picture per alien, front and side.
- **A new character:** a function in `aliens.py` (start from `person()`), then one entry each in `KINDS`, `TITLES`, `KITS`, `LOOSE` and `MOUTH` of `alien_rig.gd`, always at the end, and a fit file (above). Paint 1 is the player's
  colour, 3, 4 and 5 are the kit's own colours, -1 goes back to the player's. Anything on the head is skinned to the tip bones, so it shrinks away under a hat. Then the portrait (below).
- **Icons and portraits** (`game/assets/icons/`): `sh tools/icons/make.sh` photographs the models themselves and cuts them out as stickers, so an icon always looks like its item.
- **Many copies on the screen?** `--coarse`, or a line in `build()` of `toybox.py`: the pictures on the tiles lie there twenty times and need only 5,000 triangles each.
- After any of them: `godot --headless --path game --import`.
- Look at a character moving: `game/scenes/dev/rig_show.tscn` with `-- --act=run --kind=2`.

## Rules

- Build in game metres. A block is 1.6 m and an alien about 1 m.
- Round every edge (0.05 m or more): the rounded edge catching light is what makes it look expensive.
- Shapes that should melt together (body and arm) use a big blend; parts of a toy (wheel, button) use almost none.
- Paint big areas; one small accent. Detail smaller than 5 cm vanishes at game distance.
- New bone parts (ears, tail) wobble through `spring.gd`: give them a base and a tip bone.

`tools/characters/concepts.py` and the `concepts/` models are the first shape studies, kept only as history. The script no longer runs with today's `clay.py`.

Placing the result in a room: [[map-building]].
