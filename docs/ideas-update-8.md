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
