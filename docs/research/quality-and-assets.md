---
id: quality-research
title: Research: first quality pass and free asset packs
use: Choosing fonts, sounds or free asset packs
tags: [assets, licences, rendering]
related: [godot-rendering, game-feel]
updated: 2026-12-22
---
# Quality and assets research (2026-12-20)

Scope: make the Godot 4.7.2 prototype look and feel polished. Nothing was downloaded or installed. Property names were checked against the Godot 4.7.2-stable class XML (github.com/godotengine/godot, tag `4.7.2-stable`) and docs.godotengine.org. Values below are tuned from reasoning and have **not** been visually tested in the engine.

Note: Godot **4.8-stable** shipped 2026-12-10 (api.github.com/repos/godotengine/godot/releases). 4.7.2 is the latest 4.7 patch. Nothing here needs 4.8.

## 1. Rendering recipe (Forward+, fixed ~40 degree camera)

**Environment** (names from https://docs.godotengine.org/en/stable/classes/class_environment.html)

| Property | Value | Why |
|---|---|---|
| `background_mode` | `BG_SKY` (ProceduralSkyMaterial, pale blue top, cream horizon) | Sky also feeds ambient and reflections |
| `ambient_light_source` / `reflected_light_source` | `AMBIENT_SOURCE_SKY` / `REFLECTION_SOURCE_SKY` | Cheap soft fill, glossy plastic picks up colour |
| `ambient_light_energy` | 0.9 to 1.1 | Keep shadows bright, not black |
| `tonemap_mode` | `TONE_MAPPER_AGX` (4); fallback `FILMIC` (2) | Docs: AgX is "better than other tonemappers at maintaining the hue of colors as they become brighter" |
| `tonemap_agx_contrast` | 1.25 (default) to 1.4 | Docs: higher quality than `adjustment_contrast`, no extra cost |
| `adjustment_enabled` + `adjustment_saturation` | true, 1.15 to 1.25 | AgX desaturates highlights; this restores toy colours |
| `glow_enabled` | true, `glow_intensity` 0.4, `glow_hdr_threshold` 1.0, `glow_bloom` 0.0 | Only emissive things (sparkles, batteries, UI 3D) bloom. Give them emission energy 2+ |
| `ssao_enabled` | true, `ssao_radius` 0.8, `ssao_intensity` 1.5, `ssao_power` 1.5, `ssao_light_affect` 0.2 | Contact shading under toys and hats grounds everything. Project setting `rendering/environment/ssao/quality` default 2 is fine |
| `ssil_enabled` | false | Costly, noisy, small gain here |
| `ssr_enabled` | false (true only if the floor is a glossy tile) | Flicker and edge artefacts, little payoff |

**DirectionalLight3D** (https://docs.godotengine.org/en/stable/classes/class_directionallight3d.html, `.../class_light3d.html`)
- Rotation about (-55, -35, 0). Warm white, `light_energy` 1.1, `shadow_enabled` true.
- `directional_shadow_mode` = `SHADOW_ORTHOGONAL` (0): one cascade is sharpest for a 14 m arena viewed from one side. Default is 4 splits (2).
- `directional_shadow_max_distance` = camera-to-far-edge distance plus a margin (about 30 for a 14 m arena). Default is 100, which wastes texels.
- `directional_shadow_pancake_size` 20 default (raise if tall props lose shadows). Shadow map `rendering/lights_and_shadows/directional_shadow/size` = 4096 (default).
- Soft look: `light_angular_distance` 0.5 to 1.0 (PCSS, Forward+ only, has a cost above 0). Keep `shadow_blur` near default 1.0 (docs warn high values go grainy). `shadow_bias` 0.05, `shadow_normal_bias` 1.0, `shadow_opacity` 0.8 for lighter shadows.
- Project setting `rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality`: default 2 (Soft Low); use 3 or 4 (docs: High multiplies constant blur 1.5x).

**Anti-aliasing** (https://docs.godotengine.org/en/stable/tutorials/3d/3d_antialiasing.html): docs say MSAA "works well" for low-reflectivity or cartoon styles; TAA ghosts behind moving objects (bad for fast shoves). Use **MSAA 4x** (`rendering/anti_aliasing/quality/msaa_3d` = 2, or `Viewport.msaa_3d = MSAA_4X`) plus **SMAA** (`screen_space_aa` = 2) if shader/specular shimmer shows. No TAA. Both settings are read only at startup. Enable `use_debanding` if sky gradients band.

**Toon, outline, rim** (all hand-written; I found no addon worth the risk)
- Plastic look beats cel look here: `StandardMaterial3D` roughness 0.35 to 0.5, `rim_enabled` true, `rim` 0.5, `rim_tint` 0.5 (names confirmed in `BaseMaterial3D.xml`). 4.7 also fixed clearcoat energy conservation (https://godotengine.org/releases/4.7/), so `clearcoat_enabled` is usable on glossy toys.
- Inverted-hull outline: put this in the body material's `next_pass`. Works on the smooth capsule; hard-edged cubes need smoothed normals.
```glsl
shader_type spatial;
render_mode cull_front, unshaded;
uniform vec4 outline_color : source_color = vec4(0.12, 0.06, 0.2, 1.0);
uniform float outline_width = 0.03;
void vertex() { VERTEX += NORMAL * outline_width; }
void fragment() { ALBEDO = outline_color.rgb; }
```
- Addons checked: Flexible Toon Shader (github.com/atzuk4451/FlexibleToonShaderGD-4.0, MIT) last pushed 2023-05-19: skip. A forum "Print & Paint FX" outline sampler (MIT claim, seen only in a search snippet): not verified, skip.

## 2. Game feel (built-in nodes only)

- **Squash and stretch**: scale a visual child, never the physics body. `tw = create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT); visual.scale = Vector3(1.3, 0.7, 1.3); tw.tween_property(visual, "scale", Vector3.ONE, 0.3)`. Landing (1.3, 0.7), jump (0.8, 1.3), hit (1.3, 0.75). Kill the old tween first.
- **Hit-stop**: `Engine.time_scale = 0.05; await get_tree().create_timer(0.07, true, false, true).timeout; Engine.time_scale = 1.0`. The 4th argument `ignore_time_scale` is real (SceneTree docs). Caveat: time_scale also slows physics (Engine docs), so online it would desync the host. Do it visual-only instead: set the characters' `AnimationPlayer.speed_scale` and tween speed to 0 for 70 ms.
- **Screen shake**: trauma float, add 0.3 to 0.6 on hits, decay `trauma = maxf(trauma - 1.5 * delta, 0.0)`, shake = trauma squared. Each frame set `camera.h_offset`, `camera.v_offset` (about 0.4 m max) and `rotation.z` (about 2 degrees max) from `FastNoiseLite.get_noise_1d(time * 60.0)`.
- **Particles** (GPUParticles3D + ParticleProcessMaterial, all properties confirmed). Always `one_shot = true`, `explosiveness = 1.0`, restart on trigger. Draw mesh: `QuadMesh`, billboard, unshaded, radial `GradientTexture2D`.
  - Dust puff: amount 8, lifetime 0.5, sphere emission 0.2, `spread` 80, velocity 1 to 2, `damping` 3, scale curve grows then fades, alpha ramp 0.6 to 0.
  - Impact stars: amount 6, velocity 4 to 6, gravity (0, -9, 0), small yellow emissive star mesh, lifetime 0.6.
  - Confetti: amount 80, lifetime 2.5, box emission 6 x 0.1 x 6 at 5 m height, `angle_min/max` -180 to 180, `turbulence_enabled`, `hue_variation_max` 1.0.
  - Speed lines: stretched quads, `transform_align = TRANSFORM_ALIGN_Y_TO_VELOCITY`, lifetime 0.25.
- **Blob shadow**: `Decal` child of each character, `size` (1.2, 2, 1.2), `texture_albedo` radial `GradientTexture2D`, `modulate` black at 0.5. Forward+/Mobile only (Decal docs), fine here.
- **Camera**: `global_position = global_position.lerp(target, 1.0 - exp(-6.0 * delta))`; zoom to action by tweening `fov` 10 to 15 percent over 0.4 s with `TRANS_CUBIC`.
- **UI juice**: set `pivot_offset = size / 2`, then `scale = Vector2.ZERO` tweened to ONE with `TRANS_BACK`, `EASE_OUT`, 0.35 s. Countdown: each second set text, scale 1.6 to 1.0, play a beep. Score changes: scale punch 1.3 and back.

## 3. Free assets (all prices free; none downloaded)

| # | Item | URL | Licence (quoted) | Size | Format | Use |
|---|---|---|---|---|---|---|
| 1 | KayKit Furniture Bits | https://kaylousberg.itch.io/furniture-bits | "Free for personal and commercial use, no attribution required. (CC0 Licensed)" | 3.6 MB | glTF, FBX, OBJ | 50+ low-poly furniture props |
| 2 | Kenney Furniture Kit | https://kenney.nl/assets/furniture-kit | "CC0 License", 140 assets | not listed | not listed (Kenney 3D kits show "OBJ, FBX, and glTF" at kenney-assets.itch.io/car-kit) | Beds, tables, chairs |
| 3 | Kenney Cube Pets (cat, dog) | https://kenney.nl/assets/cube-pets | CC0, 24 animated assets, v2.0 2026-03-26 | not listed | not listed | Giant cat base |
| 4 | KayKit Board Game Bits | https://kaylousberg.itch.io/board-game-bits | "Creative Commons Zero v1.0 Universal ... no attribution required" | 35 MB | glTF, FBX, OBJ | Dice, tokens, cards |
| 5 | Kenney Impact Sounds (130) + Interface Sounds (100) | https://kenney.nl/assets/impact-sounds, https://kenney.nl/assets/interface-sounds | CC0 | not listed | not listed (Godot-ready WAV mirror: github.com/Calinou/kenney-interface-sounds) | Bonks, clicks, countdown beeps |
| 6 | Kenney Music Jingles (85) | https://kenney.nl/assets/music-jingles | CC0 | not listed | not listed | Victory/defeat stings |
| 7 | Fredoka (variable TTF) | https://github.com/google/fonts/tree/main/ofl/fredoka | "SIL Open Font License, Version 1.1" (OFL.txt in repo) | 159 KB | TTF | Rounded display font. Lilita One (28 KB, also OFL) for titles |
| 8 | KayKit Block Bits | https://kaylousberg.itch.io/block-bits | "Creative Commons Zero v1.0 Universal" | 5.3 MB | glTF, FBX, OBJ | Toy blocks as obstacles |
| 9 | KayKit Platformer Pack | https://kaylousberg.itch.io/kaykit-platformer | "Free for personal and commercial use, no attribution required. (CC0 Licensed)" | 22 MB | glTF, FBX, OBJ | Ramps, platforms, props |
| 10 | Tallbeard Music Loop Bundle | https://tallbeard.itch.io/music-loop-bundle | "CC-0 (Public Domain)", "any commercial or non-commercial project" | 12 zips, 743 MB total (smallest 0.78 MB, largest 152 MB) | not stated | 200+ loops; pick one zip only |

- **Verified total** for items 1, 4, 7, 8, 9: about 66 MB. Items 2, 3, 5, 6 are CC0 but their sizes are not on kenney.nl; expect tens of MB (guess, unverified). Item 10 is optional and needs one zip.
- Also CC0 and checked: Quaternius Ultimate House Interior (123 models) https://quaternius.com/packs/ultimatehomeinterior.html and Ultimate Furniture https://quaternius.com/packs/ultimatefurniture.html, both "CC0", but **FBX/OBJ/Blend only, no glTF**, size not listed. Godot imports FBX natively, so usable, but prefer items 1 and 2.
- **Alien/character**: no verified CC0 chunky alien exists. OpenGameArt "Simple lowpol Alien basemodel" lists conflicting CC0 and CC-BY (needs attribution); Grey Frog "Alien Character" is "basically like CC0" but asks no resale, not strictly CC0. Recommend keeping the code-generated capsule and building hats from `SphereMesh`, `CylinderMesh`, `TorusMesh`.
- **UI**: best option is zero download, `StyleBoxFlat` with large corner radii and Fredoka. Optional: Kenney UI Pack https://kenney.nl/assets/ui-pack (CC0, 430 assets, v2.0 June 2024).
- **Licence flags**: Freesound, OpenGameArt and Poly Pizza mix CC0 and CC-BY per file; only take CC0. Cheerful OGA tunes found ("Cheerful Upbeat Tune") were CC-BY or CC-BY-SA, so skip. OGA returned HTTP 403 to me, so its CC0 loops ("Party and Gameover Loop") are unverified.

## 4. Addons (all MIT, licence files read)

| Addon | Repo | Last commit | Godot | Verdict |
|---|---|---|---|---|
| Phantom Camera | https://github.com/ramokz/phantom-camera (MIT, v0.12.1.1) | 2026-12-06 | README badge 4.4+; 0.12 notes mention 4.6+ editor fix | **Install.** Follow mode "Group" keeps several players in frame, tweened camera switches. Not run on 4.7.2 by me |
| Sound Manager | https://github.com/nathanhoad/godot_sound_manager (MIT, v2.6.x) | 2026-03-29 | README: "Godot 4.6+" | Optional; pooled SFX and music crossfade. A 40-line autoload does the same |
| Debug Draw 3D | https://github.com/DmitriySalnikov/godot_debug_draw_3d (MIT, GDExtension binary) | 2026-04-03 | min 4.4.1 | Optional, dev only |

Skip tween/juice/shake addons: built-in `Tween` covers it.

## Prioritised quality plan

| # | Change | Effort | Download |
|---|---|---|---|
| 1 | Environment recipe (AgX, saturation, glow, SSAO, sky ambient) | small | no |
| 2 | Light and shadow settings (orthogonal cascade, PCSS, soft filter 3 or 4) | small | no |
| 3 | MSAA 4x + SMAA | small | no |
| 4 | Squash and stretch on all hits, jumps, landings | small | no |
| 5 | Blob-shadow Decals + dust puffs on landing | small | no |
| 6 | Plastic materials: roughness, rim, inverted-hull outline on aliens | medium | no |
| 7 | Fredoka font + rounded `StyleBoxFlat` UI + bouncy countdown and score pops | medium | font 159 KB |
| 8 | Kenney impact, interface sounds and jingles wired to every action | medium | yes (Kenney, sizes unlisted) |
| 9 | Dress the arena with KayKit/Kenney furniture and toy blocks | medium | yes (about 10 to 70 MB) |
| 10 | Camera trauma shake, zoom-to-action, Phantom Camera group framing, confetti on win | medium | optional (Phantom Camera) |

## Could not verify
Visual results of the values above; Kenney download sizes and formats; opengameart.org pages (403); Phantom Camera on 4.7.2 specifically; Sound Manager on 4.7.2; the claim that hit-stop would desync online play (reasoned from Engine docs, not tested).
