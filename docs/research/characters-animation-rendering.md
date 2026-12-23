---
id: characters-research
title: Research: characters, animation and the cartoon look
use: Designing or animating a character
tags: [characters, animation, style]
related: [toy-sculpting, godot-rendering, game-feel]
updated: 2026-12-22
---
# Research: characters, animation and the premium cartoon look (2026-12-22)

[R] = page was read. [S] = only seen in a search result. "Ours" = our own judgement, to be tested.
This feeds `docs/design/07-art-and-audio.md`. Rendering basics are in `quality-and-assets.md`.

## 1. Character design

- Fall Guys: big arms and hands for flailing, tiny legs so they trip comically, kept plain because many are on screen; lowering the eyes made it look naive ([Dan Hoang](https://threadreaderapp.com/thread/1296917830244405254.html) [R]). A chunky vinyl toy started the shape; small details get lost, so zoom out and simplify ([PlayStation Blog](https://blog.playstation.com/2020/05/25/creating-the-character-designs-of-fall-guys-out-on-ps4-this-summer/) [R]).
- The silhouette must read at first glance and show which way the character faces. Darker at the feet, lighter at the head. No pure black, white or maxed colours ([Valve Dota 2 art guide](https://help.steampowered.com/en/faqs/view/0688-7692-4D5A-1935) [R]).
- Shadows shift cool, not black; edges are lifted with rim highlights instead of dark outlines ([Valve TF2 paper](https://cdn.akamai.steamstatic.com/apps/valve/2007/NPAR07_IllustrativeRenderingInTeamFortress2.pdf) [R]).
- Detail everywhere is as good as no detail; block big shapes while zoomed out ([80.lv, Riot artist](https://80.lv/articles/character-design-shape-language-and-readability/) [R]).
- Cute faces: round, high forehead, large eyes, small mouth ([study](https://pmc.ncbi.nlm.nih.gov/articles/PMC3260535/) [R]). Astro Bot's eyes change shape to carry emotion ([PlayStation Blog](https://blog.playstation.com/2024/08/26/the-evolution-of-astro-bots-adorable-character-design/) [R]).
- Never rely on colour alone to tell players apart ([Game Accessibility Guidelines](https://gameaccessibilityguidelines.com/ensure-no-essential-information-is-conveyed-by-a-fixed-colour-alone/) [R]).
- Avoid (ours, not legal advice): inset oval face bean, one wide visor plus backpack, yellow capsule with goggles, pink ball with blush and red feet, black screen face with blue LED eyes.

## 2. Animation

- Anticipation is a trade: too long feels unresponsive, follow-through is freer. Keep volume when squashing ([Jonathan Cooper](https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games) [R]).
- Few strong key poses plus code (tilt from acceleration, stride tied to distance, springs) can carry a whole character ([David Rosen, GDC slides](https://media.gdcvault.com/GDC2014/Presentations/Rosen_David_Animation_Bootcamp_An.pdf) [R]).
- Exact, frame-rate-stable springs ([Daniel Holden](https://theorangeduck.com/page/spring-roll-call) [R]).
- Show other online players slightly in the past, between two real snapshots ([Gambetta](https://www.gabrielgambetta.com/entity-interpolation.html) [R]).
- Godot 4.7 has `SkeletonModifier3D`, `SpringBoneSimulator3D` and `LookAtModifier3D` for this ([docs](https://docs.godotengine.org/en/4.7/classes/class_springbonesimulator3d.html) [R]).

Starting timings (ours, no source gave numbers; tune in play), in ms:

| Action | Wind-up / active / recovery | Height stretch |
| --- | --- | --- |
| Jump | 0 / 100 / 150 | 1.25 |
| Land | 0 / 60 / 180 | 0.70 to 0.85 by fall speed |
| Shove | 40 / 80 / 200 | 0.9 then 1.1 |
| Lunge | 0 / 180 / 200 | 1.2 along travel |
| Hit | 60 to 100 freeze, then tumble | 0.75 |
| Get up | 80 / 150 / 200 | 0.85 then 1.15 |

Blink every 2 to 5 s at random, about 120 ms. Freeze only the visuals on a hit, never the physics.

**Problems found in our own game:** online clients never see jump, landing or hit squash; shove, carry, win and lose are not sent at all; the squash adds 18% volume (1.3 x 0.7 x 1.3).

## 3. Rendering, by visible impact

1. Rounded edges on every wall, floor and block. Hard `BoxMesh` edges are what look cheap.
2. Character skin: soft light, tinted shadows, rim light, slight sheen (built: `shaders/toy_skin.gdshader`).
3. Three lights (key, cool fill, back light) and warm light bouncing off the floor.
4. Remove the black outlines, replace with rim light.
5. Slight background blur so the room feels miniature. The play area stays sharp.
6. Warm highlights and violet shadows through colour grading; less glow haze.
7. Real coloured bounce light (SDFGI) as a High quality option.

## 4. How we make characters

Blender run from scripts: rounded shapes, smooth skin, bones, face shapes, and pictures Claude can check itself.
Our own clay tool (`tools/characters/clay.py`) already makes the concept shapes and is the fallback.
AI model generators were checked and not chosen: see `docs/TOOLS.md`.

## Gaps

No usable talk was found on Overcooked, Party Animals, or how Astro Bot and Fall Guys are animated. No videos were watched.
