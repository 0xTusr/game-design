# Knowledge graph

What we have learned about building this game, as small linked notes. Written by `python tools/knowledge.py`; do not edit by hand.

**How to use it:** find your job in the table, read that note, follow its `[[links]]`. After learning something new, change the note (or add one with the same header), link it from a related note, and run the script.

| When you are... | Read | Tags | Updated |
| --- | --- | --- | --- |
| Changing the website's texts or pictures, the logo, or how the game is shared | [Being found: search engines, AI answers and link previews](being-found.md) | web, seo, geo, logo, preview, marketing | 2026-12-25 |
| Deciding how a scene should look: composition, colour, scale, readability | [Environment art for small fixed-camera toy arenas](environment-art.md) | environment, composition, readability, lighting, colour, set-dressing, scale | 2026-12-22 |
| Making a move, hit or win feel better: shake, squash, timing, sound | [Game feel and juice for a tiny-alien party brawler](game-feel.md) | game-feel, juice, controls, camera, audio, accessibility, godot | 2026-12-22 |
| Writing GDScript, physics or tests, or hunting an engine bug | [Godot 4.7 engineering rules for this game](godot-engineering.md) | godot, gdscript, physics, patterns, testing, performance | 2026-12-25 |
| Changing light, shaders, fog, glow or graphics settings | [A high-end toy-room look in Godot 4.7, built from code](godot-rendering.md) | godot, rendering, lighting, shaders, post-processing, performance | 2026-12-23 |
| Making or changing an arena, a room, a prop or a board world | [How to build a new map, step by step](map-building.md) | maps, props, workflow, recipe, performance | 2026-12-23 |
| Touching online play: snapshots, prediction, latency | [Netcode for 2 to 8 friends, host authoritative](netcode.md) | netcode, enet, rpc, interpolation, prediction | 2026-12-25 |
| Designing or balancing a minigame, or planning a playtest | [Party minigame design, lessons and checklist](party-design.md) | party, minigames, onboarding, pacing, comeback, elimination, playtesting | 2026-12-22 |
| Adding or changing a sound, the music, a volume, or hunting a sound problem in the browser | [Sound: buses, layered effects, ducking and music](sound.md) | audio, sound, music, web, godot | 2026-12-28 |
| Making or changing a detailed model with baked pictures (wardrobe room, hats, glasses, the aliens' skin) | [Studio models: built in layers in Blender, baked onto light meshes](studio.md) | models, blender, baking, textures, normal-map, materials, web | 2026-12-28 |
| Making a new character, prop or item model | [How our aliens and toys are sculpted in code](toy-sculpting.md) | models, characters, props, python, sdf, animation | 2026-12-28 |
| Touching the browser version: loading, caching, stutter, resolution, frame rate | [Fast and sharp in the browser](web-performance.md) | web, webgl, shaders, caching, loading, performance, cloudflare | 2026-12-28 |
| Designing or animating a character | [Research: characters, animation and the cartoon look](../research/characters-animation-rendering.md) | characters, animation, style | 2026-12-22 |
| Choosing fonts, sounds or free asset packs | [Research: first quality pass and free asset packs](../research/quality-and-assets.md) | assets, licences, rendering | 2026-12-22 |

```mermaid
graph LR
  being-found
  environment-art
  game-feel
  godot-engineering
  godot-rendering
  map-building
  netcode
  party-design
  sound
  studio
  toy-sculpting
  web-performance
  characters-research
  quality-research
  being-found --- party-design
  being-found --- web-performance
  characters-research --- game-feel
  characters-research --- godot-rendering
  characters-research --- toy-sculpting
  environment-art --- game-feel
  environment-art --- godot-engineering
  environment-art --- godot-rendering
  environment-art --- map-building
  environment-art --- party-design
  environment-art --- studio
  environment-art --- toy-sculpting
  game-feel --- godot-engineering
  game-feel --- netcode
  game-feel --- party-design
  game-feel --- quality-research
  game-feel --- sound
  godot-engineering --- godot-rendering
  godot-engineering --- map-building
  godot-engineering --- netcode
  godot-engineering --- party-design
  godot-engineering --- sound
  godot-engineering --- web-performance
  godot-rendering --- map-building
  godot-rendering --- netcode
  godot-rendering --- quality-research
  godot-rendering --- studio
  godot-rendering --- web-performance
  map-building --- studio
  map-building --- toy-sculpting
  map-building --- web-performance
  netcode --- web-performance
  sound --- web-performance
  studio --- toy-sculpting
  studio --- web-performance
  toy-sculpting --- web-performance
```
