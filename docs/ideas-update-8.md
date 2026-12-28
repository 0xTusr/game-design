# One big polish pass: look, sound, screens, speed (from the founder, 2026-12-28)

Handed over right after the Android app went on the download page, with: "queue the below prompt, properly done, don't miss a single thing".
**One version, 0.16.0**, out when everything below is built, looked at and tested. What was done with every single point, and what is still weak: the checklist at the end.

## The founder's words

> document:
> GOAL: Major Visual, Audio, UI, Performance & QA Polish Pass for Party Invaders (Godot 4 + Blender, post-0.15.0)
> Version 0.15.0 is already live with the 3 new minigames (Ball Obstacle Course, Boat / Jet Ski Race, Coaster Shooter), 4 randomized menu characters, Trophies / Level 1 Crumb hub, basic mobile landscape controls, and recent board game updates. Do NOT rebuild those completed features—audit and elevate the entire game across all 8 pillars of game-design-architect so it looks, sounds, and runs like a studio-grade release on controller, Mac, PC, and web browser (including mobile landscape).
>
> CONSTRAINTS (DO NOT BREAK OR REMOVE)
> - Maintain the existing vibrant color palette designed to flex across future multiversal themes (medieval, fantasy, sci-fi). Models do NOT need to be completely rounded; prioritize crisp, cohesive quality.
> - Preserve existing controller, Mac, PC, and browser support, 2-to-8-player multiplayer/co-op parity, the 5-building lobby layout (Trophies, Minigames, Board Games, Wardrobe, Settings), the 4 randomized menu characters, and all 26 minigames + board game features.
> - Godot 4 typed GDScript + modular scenes + Resource-driven tuning configs. Keep a concise project bible (CLAUDE.md / AGENTS.md), isolate parallel edits by file/folder (or git worktrees), and do NOT hand-edit fragile .tscn/.tres UIDs or sub-resources.
> - Keep multiplayer authority in _enter_tree() or MultiplayerSpawner.spawn_function before _ready(); server-authoritative movement/validation; proper MultiplayerSynchronizer modes (unreliable/ordered for transforms, reliable/on-change for state flags); clean disconnect/rejoin handling.
>
> EXECUTION ORDER
>
> 1. References, Style Study & Full Minigame / Board Game Audit
> - Study stylized toy-diorama / modern party-game art direction (silhouettes, material separation, warm-vs-cool lighting, contact shadows, figure-ground readability).
> - Audit all 26 minigames (especially the 3 newly added ones: Ball Obstacle Course, Boat / Jet Ski Race, Coaster Shooter) and the board game against all 8 pillars (world design, graphics/VFX/materials, UI/UX & input parity, audio/dynamic mixing, game feel/camera comfort, browser-first performance budgets, Godot 4 multiplayer/save architecture, QA edge cases). Apply and fix whatever falls short.
> - For Ball Obstacle Course, Boat / Jet Ski Race, and Coaster Shooter specifically: focus on browser-friendly multi-viewport camera performance, simplified -colonly colliders on ramps/spirals, and Water Caustics + Fresnel + GPU spray particles on the water course.
> - Minigame tweaks & checks:
>   - Add Team Mode game types to suitable current minigames, splitting players into 2 or 3 teams depending on total player count. Every member of the winning team receives 1st-place winner rewards.
>   - Confirm Minigames Room staggered point tracking (1st +3 over 2nd, rest staggered), Slipper Derby double length + 10% last-place boost, and Card Flip card/match stealing.
>
> 2. Mobile, Display, Safe Area & UI / Selection Overhaul
> - Fix the left black letterbox bar visible across all screens using expand stretch handling + safe-area HUD margins. Verify on 16:9 desktop, Mac Retina scaling, browser resizing, and ultrawide/notched mobile screens.
> - Mobile landscape touch controls: scale down Grab, Block, Dive, Shove, and Jump, lower idle opacity, add crisp icon+label styling, and tuck them into a natural thumb arc so they never cover doorways, floor buttons ("Call Everybody"), or props.
> - Separate the top prompt pill from the rainbow progress bar and pause icon so nothing overlaps.
> - Replace the floor-button selection system by exploring proven video game selection UI concepts (radial wheel, card carousel, 3D turntable/pedestal, crisp focus grid, diegetic selector) and choosing the best fit. Wireframe layout/contrast/eye-flow in greyscale first.
> - Preserve full input parity and seamless switching across controller, Mac/PC keyboard, and mobile touch. Pair colors with shapes/icons (never rely on color alone for teams, tiles, or buttons).
> - Settings room: rename "ONE CPU LESS" to "REMOVE CPU" (or a - / + stepper).
> - Board Games room: fix the stretched/over-bright "The Great Bedroom" preview thumbnail, and shrink "Experimental Board" from a large floor pad into a small icon inside the Board Games lobby.
> - Fix wording layout in minigame mode previews so descriptions read fluidly.
>
> 3. Main Menu, Trophies Hub & Versioned Save System
> - Main Menu: shift the lava lamp and guitar clear of the "Party Invaders" logo silhouette and refine bed/pillow shapes.
> - Trophies room: add subtle light backing plates or Fresnel rim highlights inside each shelf slot so locked trophy silhouettes read cleanly against dark wood.
> - Implement a versioned save schema (JSON/Resource with safe migration defaults) so future updates never wipe player level/XP, stats, badges, or unlocks.
>
> 4. Visuals, Materials, Lighting, VFX & Blender-to-Godot Assets
> - Upgrade textures and shaders on water, lava, models, and buildings; evaluate HD-2D effects and keep them if they noticeably elevate quality.
> - Floor foam puzzle mats, wood planks, and Wardrobe polka-dot walls: add Procedural Noise, Roughness Mapping, and Normal Mapping to soften harsh glossy square seam highlights on the cream mat and break flat tiled repetition.
> - Strengthen Ambient Occlusion contact shadows where buildings, props, dice, pawns, shoes, and characters meet the floor.
> - Apply Soft Directional Shadows (tuned cascades), subtle Volumetric Fog / light shafts (never washing out gameplay), GPU Particles (dust motes, portal sparkles, button feedback, water spray), Water Caustics + Fresnel on water, restrained Emissive Bloom (arcade screens, RGB fans, lava lamps, portals), and ACES Filmic Tone Mapping + cohesive color grading.
> - Tone down washed-out monitor/screen textures with subtle glass roughness and balanced emission.
> - Blender-to-Godot glTF contract for rebuilt assets: apply Scale/Rotation transforms, use OpenGL (+Y up) normal maps, clean non-overlapping UVs with padding/margins and cage baking, uniform texel density, consistent triangulation, and simplified -colonly collision meshes.
>
> 5. Audio & Dynamic Mixing
> - Organize separate audio buses (Master, Music, SFX, UI, Ambience) with independent sliders, subtle ducking so critical cues cut through, and reliable Web Audio unlock compatibility alongside Mac/PC.
> - Layer key SFX (transient + body + tail) with slight pitch/volume randomization, synced tightly with hitstop, dashes/shoves, and board/trophy announcements.
>
> 6. Performance Budgets, QA & Craft Loop
> - Use web browser (including mobile web) as the strict performance ceiling for FPS, draw calls, texture sizes, shadows, and multi-viewport per-player cameras; profile before sign-off.
> - Run the full quality loop: fast preview captures across every room and key minigame -> zoom in on seams, silhouettes, trophy shelves, mats, and background props -> check back-to-back frames for flicker/shimmer/popping -> rebuild weak pieces rather than patching endlessly -> fresh expert critique pass -> second full polish pass.
> - Verify with real runnable Godot checks (headless load, actual rendered screenshots at desktop 16:9 and ultrawide mobile aspect ratios, disconnect/rejoin, input switching across controller/keyboard/touch, out-of-bounds recovery, save migration safety, and fast-motion readability). Finish with sharp final renders and honestly list anything still weak or unchecked.

---

# The checklist: every point, and what became of it (0.16.0)

**Done** = built, tested, and looked at in pictures. **Was fine** = checked, nothing to do. **Different** = done another way, with the reason.

## Constraints
| Point | |
| --- | --- |
| Palette, crispness, five buildings, four random aliens in the menu, 26 minigames, board, controller, Mac, PC, browser, 2 to 8 players | Kept. The smoke test plays every map with 2 to 8 |
| Typed GDScript, scenes, tuning in resources, short project bible, separate folders for parallel work, no edits to scene ids by hand | Kept. Two helpers worked in git worktrees of their own; AGENTS.md is up to date |
| Authority before `_ready`, host decides, synchronizers per kind of data, leaving and coming back | **Different, on purpose:** we have no `MultiplayerSynchronizer`. `net.gd` does the same by hand: positions may get lost, everything that counts arrives in order, the host decides. That survived 426 checks with people leaving, crashing and sending rubbish; a rebuild would risk that for nothing |

## 1. Study and audit
| Point | |
| --- | --- |
| References for toy dioramas | Done earlier in `docs/knowledge/` (light, materials, art direction); added: material rules, model contract, choosing |
| Audit of 26 minigames and the board, everything that fell short fixed | Done. The list of fixes per game is in the commits "Minigames: the audit fixes" and "Corners stay free on a phone" |
| Rollaway, High Tide, Blaster Coaster: cameras for the browser, simple colliders, water | Every machine draws only its own camera, so there are never several views. The tracks are formulas, not collision meshes: cheaper than `-colonly`. High Tide has light lines (caustics), a light edge (Fresnel) and spray |
| Two or three teams, the whole winning team first | Done, in every game but Clone Audit (you do not know there who anybody is). Three teams with six or seven people |
| First 3 points above second, Slipper Derby twice as long, last one 10% faster, stealing in Card Flip | Was fine: with four players 6, 3, 2, 1; 213.6 m instead of 99.3; the push and the stealing work |

## 2. Screens, thumbs, choosing
| Point | |
| --- | --- |
| Black bar on the left | Done: the picture goes under the camera hole, only words and buttons stay clear of it |
| 16:9, wide, notch, resizing | Pictures of 16:9, 21:9 and a phone with a hole. **Not checked on a real Mac screen** |
| Thumb buttons smaller, see-through, sign and word, in an arc, never over a door or stand | Done. In a game the camera steps back a little, so the corners of the arena stay above them |
| Prompt, rainbow bar and pause apart | Done |
| Another way to choose, compared, grey sketch first | Done: stands with a toy, a sign and a ring (`docs/design/14-choosing.md`). Lists keep the grid of cards |
| Same things possible with every input, change at any moment | Done, tested in the smoke test (part 8 with thumbs) and in real Chrome |
| Shapes with every colour | Done for players, teams, tiles and signs. The green and red tiles of the board stay as they are (founder: leave it) |
| REMOVE CPU | Done |
| Picture of The Great Bedroom, small Experimental Board | Done |
| Words in the previews | Done: rules are short points now |

## 3. Menu, trophies, what you have earned
| Point | |
| --- | --- |
| Lava lamp and guitar away from the logo, bed and pillows | Done |
| Light behind the shelves | Done |
| Saved with a version, never lost | Done: new file first, copy of last time, steps from old to new, unknown things kept. Settings too. Seven tests |

## 4. Look
| Point | |
| --- | --- |
| Water, lava, models, buildings | Done |
| HD-2D | Looked into. We keep the miniature blur, light beams and careful bloom; flat pixel figures would lose hats, glasses and movement |
| Mats, planks, dotted wall: noise, roughness, normals | Done; the seams of the cream mat no longer shine |
| Contact shadows | Done, everywhere, one drawing per room |
| Soft sun shadows, light beams, dust, sparkles, spray, bloom, ACES, colours | Done. One shadow map instead of several steps: our rooms are 44 m, more steps only cost |
| Calmer screens | Done |
| Contract for models | Done: `tools/props/check_glb.py`, 125 models pass. No new high-resolution bakes were needed |

## 5. Sound
| Point | |
| --- | --- |
| Five buses with sliders, ducking, browser unlock | Done. Ducking moves volumes, because the browser plays no bus effects |
| Layers, small differences each time, on the beat of the hit | Done. Music is new too |

## 6. Speed and quality
| Point | |
| --- | --- |
| The browser as the ceiling, measured before the end | Done: five of the heaviest games with eight players about 60 a second, like 0.15.0. A processor four times slower: about 5% behind 0.15.0 in Shelf Scramble (24 to 30 instead of 26 to 35) |
| Pictures of every room and game, zooming in, pictures right after each other | Done for all 26 games, all rooms, the board. Four games checked for flicker over six pictures in a row: only moving edges |
| Weak pieces rebuilt | Speakers turned round, colours of the Clone Audit mat, the glare in Lights Out, planes that filled the screen in Paper Pilots |
| A fresh critic, then a second pass | Done: 14 points. It found a real mistake: on the board the words of an item stayed up for the rest of the turn. Not followed: the poster in Rollaway, the guitar in Paper Pilots (a thing to fly round), and two rows of buttons on the first card of the board (they are for learning) |
| Runnable checks | Smoke test (nine parts), network (four kinds, also as a release build), real Chrome |

## Still weak, or nobody has checked it
1. **Nobody has listened to the music and the new sounds by ear.** They are measured (loudness, length, no harsh treble), not heard.
2. **No real phone, no real Mac, no Safari.** Phone pictures come from this PC and from a pretend phone on GitHub.
3. On a slow computer Shelf Scramble is the heaviest game in the browser.
4. In Memory Maze the tiles your friends found are sent to every machine and only not drawn: a cheater could read them.
5. With three teams the how-to-play screen is full.
6. The slow last seconds of a race and three-team games are not in the little films; those were all recorded again in the new light.
7. Whether three teams, the stands and the sizes are *fun*: that takes an evening with friends.
