---
id: studio
title: Studio models: built in layers in Blender, baked onto light meshes
use: Making or changing a detailed model with baked pictures (wardrobe room, hats, glasses, the aliens' skin)
tags: [models, blender, baking, textures, normal-map, materials, web]
related: [toy-sculpting, environment-art, godot-rendering, web-performance, map-building]
updated: 2026-12-28
---
# Studio models

Since 0.17.0 the wardrobe room, the hats, the glasses and the aliens carry real pictures: colour, small relief, roughness, soft shade. Everything else is still painted at its corners ([[toy-sculpting]]).

## Things (`tools/studio/`)

- **One function per part, two qualities.** `make(q)`: `q = 1` is the light mesh the game draws, `q = FINE` the same shape with every fold and stitch. Blender bakes the fine one onto the light one.
- `Asset(name, folder)`, then `part(make, stuff, extra=...)`, then `build(size)`. `Stuff` is the material (colour, second colour, roughness, wear on edges, dirt in corners, bumps). `extra` exists only on the fine one: stitches, stickers, screws.
- `begin(piece)` starts a model of its own on the **same** pictures: 13 hats share one set, 9 pairs of glasses another, so the browser binds one material. `bare(piece, mesh)` is a model without pictures (glass, bulbs).
- Out come `NAME.glb` and three pictures: `_color`, `_normal` (OpenGL, +Y), `_orm` (R shade, G roughness, B what it is: 0 plain, .25 leaf, .5 cloth, 1 metal). One shader reads them all: `game/shaders/studio.gdshader`, put in place by `game/scripts/studio.gd`.
- Order: `sh tools/studio/run.sh hats`, `python tools/studio/imports.py`, `godot --headless --path game --import`. Pictures are kept as Basis Universal.
- New hat shape? Its rim goes into `RIMS` of `tools/characters/fit_hats.py`, then run that.

## The aliens' skin (`tools/characters/`)

- `aliens.py` still builds the body out of smooth shapes. `charts.py` cuts it into about 38 patches, `unfold.py` (Blender) lays them flat, `skin.py` asks the shapes themselves for every dot of the picture: no baking, no cage, no seams.
- `c.relief(f)`: fine detail as a formula (folds, stitches, scales). `c.stuff(shape, roughness, kind)`: what it is made of.
- `python aliens.py NAME --details` makes only the pictures again (when no shape changed). The picture and the `.glb` belong together: **never import while it runs**, or the skin lies in the wrong places (looks like camouflage).

## The light set for the browser and phones

`tools/studio/imports.py` also makes `game/assets/light/`: the same pictures in half the size, shade and roughness in a quarter. Always ask for a picture with `Studio.picture(path)`: it hands out the light one where `Look.simple` is on.
In the light set colours, roughness and shade are WebP (a quarter of the download, but unpacked in the graphics card's memory), folds are Basis Universal: WebP smears the red and green a normal map lives on.
All of it as Basis was 9.4 MB instead of 4.5, and a stronger `rdo_quality_loss` hardly helps (3 to 10 saved one tenth). Measure after new pictures: `sh tools/web.sh build` prints the game file's size.
`export_presets.cfg` leaves the light set out of Windows and Mac, and the big one out of the browser and Android, so nobody downloads both. A new folder of pictures? Add it to `FOLDERS` there **and** to those two lines.

## What we learned the hard way

- Stickers and decals come out black when their patch runs the wrong way round: the fine normal looks inward. Flip u.
- A round end (`caps`) is as long as the radius. Shape big and radius 1? Then the end is a metre long. Keep the radius small and scale the shape.
- `ring()` stands upright and looks to the front. Lying flat: `.turn(x=90)`.
- Woven cloth as a picture makes moire rings far away. Felt noise in the picture, weave only close by.
- Side veins of a leaf must lie in the dents between its pillows, or they show as dashes.
- Letting Blender even out the size of the patches used 6 to 25% of the picture; our own scale in `unfold.py` reaches 56%.
- Thinning a mesh can leave a missing triangle where two folds touch: `mend()` in `clay.py` closes it. Count open edges after a change.
- A patch that folds over itself when laid flat shares paint between two places. `unfold.py` counts that and cuts it in two; the halves are calmed first, or they fall apart into confetti that sparkles far away.
- Paint borders: measure the width along the surface (`edge()` in `skin.py`). By depth alone a border smears wherever the shape only grazes the surface (hairline, visor).
- Stopped `aliens.py`? Its four helpers go on and overwrite the next run's pictures. Stop the whole tree (`taskkill /T`).
- White dots inside a soft shadow are too few samples, not a wrong bias: `soft_shadow_filter_quality`.

- **A picture nobody holds is read from disk again.** Godot forgets a resource with its last user, and every change of scene removes all aliens: eight of them took 120 to 260 ms in every lobby and every game instead of 20, and friends' screens started late. `Studio.picture()` and `Studio.mesh_of()` keep what they have read (0.17.0; the smoke test looks after it). Found by the full lobby test, not by eye.

## Look at it

- Room: `res://tests/look_pictures.tscn -- --quiet --into=FOLDER` (`--only=crown,plant`, `--count` for draw calls, `--still=20` for flicker, `--soft=N` for shadows).
- One thing: `res://tests/studio_pictures.tscn -- --quiet --names=plant --into=FOLDER`.
- Aliens with hats and glasses from close by: `res://scenes/dev/rig_show.tscn -- --quiet --close --into=FOLDER` (`--bare`, `--kinds=gloop,mage`).
