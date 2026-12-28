---
id: environment-art
title: Environment art for small fixed-camera toy arenas
use: Deciding how a scene should look: composition, colour, scale, readability
tags: [environment, composition, readability, lighting, colour, set-dressing, scale]
related: [map-building, game-feel, godot-rendering, godot-engineering]
updated: 2026-12-22
---

# Environment art

## Use this when
You build or dress a set (lobby, arena, board) or a map looks flat, empty or hard to read.
Engine side: [[godot-rendering]], [[godot-engineering]]. Hazard timing and juice: [[game-feel]].

Source marks: **[READ]** page fetched (mostly returned as a tool summary; TF2 papers as extracted text).
**[SEARCH]** search summary only, not opened. **[OURS]** our inference or maths from the code.

## Rules

### Composition and focal point
- Choose one dominant thing (brightest, clearest) and at most one counterpoint. Then layer: quiet dark foreground frame, dominant, muted low-detail background, small living extras. [composition](https://gamedeveloper.com/design/composition-in-level-design) [READ]
- Make the arena centre the brightest area (a soft floor gradient); keep border props out of the play zone. [For Sparta](https://gamedeveloper.com/design/game-design-in-for-sparta-improving-the-arena-art-while-not-distracting-the-player) [READ]
- Block out in grey, lock the camera, light roughly to find focal points, and only then detail. [dreamy room](https://80.lv/articles/dreamy-room-stylized-diorama-breakdown) [READ]
- Group props around one or two zones, each with its own light and rug. [cozy bedroom](https://80.lv/articles/how-to-create-a-cozy-bedroom-with-rich-details-storytelling-in-blender) [READ]

### Keeping play readable
- Characters, hazards and pickups get the highest contrast; terrain and background get less. If all shouts, nothing reads. [visual confusion](https://gamedeveloper.com/design/how-to-reduce-visual-confusion-in-your-game) [READ]
- Floor and walls must differ in value. [Uncharted 4 artist](https://gamedeveloper.com/design/-i-uncharted-4-i-artist-shares-tips-on-making-your-game-more-readable) [READ]
- Keep surroundings muted; spend saturation on paths, entrances and objectives. Put detail where it has a job. [LawBreakers](https://80.lv/articles/key-factors-in-environment-design-of-lawbreakers/) [READ]
- Screenshot, greyscale, blur: the eye should land on players and objective. [Blendo](https://blendogames.com/news/post/2026-06-xx-leveldesign_readability/) [READ]
- One colour or shape means one thing in every map. [Uncharted 4 artist](https://gamedeveloper.com/design/-i-uncharted-4-i-artist-shares-tips-on-making-your-game-more-readable) [READ]

### Shape language and hazards
- Boxy = usable or solid; round = harmless; diagonal or pointed = danger. Keep an interactive object's silhouette clear with empty space around it. [environment language](https://80.lv/articles/defining-environment-language-for-video-games/) [READ]
- Every object clearly allows or clearly refuses an action; no maybes. Same source. [READ]
- What must not be touched is sharp or on fire. [Iwata Asks, 3D World](https://iwataasks.nintendo.com/interviews/wiiu/super-mario-3d-world/0/2) [READ]
- A fixed camera helps players stay oriented (same source [READ]); Nintendo also kept a constant shadow under the player for depth. [Koizumi Q&A](https://gamespot.com/articles/super-mario-3ds-yoshiaki-koizumi-qanda/1100-6319714/) [SEARCH]
- Hazard rule of ours: reserve warm red-orange plus stripes for danger; show a ground shadow or path before anything arrives. [OURS]

### Tiny in a giant room
- Build the world big rather than shrinking the hero. [Grounded](https://inverse.com/gaming/grounded-release-concept-art-obsidian/amp) [READ]
- Use huge familiar objects as landmarks (juice box, baseball); add close-up material detail that still reads far off; bold period branding helps. [Grounded landmarks](https://gameinformer.com/2020/05/05/looking-into-groundeds-unnatural-wonders) [READ]
- Fudge real proportions when exact scale looks wrong. [Grounded biomes](https://www.gamesradar.com/behind-the-tiny-biomes-and-giant-bugs-of-obsidians-grounded) [SEARCH]
- Turn household objects into architecture: a book is a ramp, a ruler a bridge. [Tinykin](https://gamespot.com/articles/tinykins-larger-than-life-alien-setting-brought-me-right-back-to-toy-story/1100-6510157/) [SEARCH]
- Scale only reads by contrast: put something alien-sized (crayon stub, button, die) beside each giant. [OURS]

### Density, clusters, big/medium/small
- Three reads: a few big masses, several medium props, small clusters. A 70/30 quiet-to-busy split is a loose guide. [primer](https://mayabeginner.readthedocs.io/en/latest/Design/L3_DesignPrinicplesPrimer.html) [SEARCH]
- Tight clusters with a few things askew read better than even sprinkling. [set dressing](https://morphic.com/3d-glossary/set-dressing) [SEARCH]
- Leave rhythm and rest space; concentrate detail where attention is wanted. [visual guidance](https://gamedeveloper.com/design/6-elements-of-visual-guidance) [READ]
- Break a repeated pattern once to make a spot interesting. [visual guidance](https://gamedeveloper.com/design/6-elements-of-visual-guidance) [READ]

### Materials
- Paint surfaces broadly with little high-frequency noise; suggest repetition instead of modelling every piece; fine detail weakens composition by value. [TF2 paper](https://www.cs.princeton.edu/courses/archive/fall07/cos597B/papers/mitchell-team-fortress.pdf) [READ]
- Variety comes from a few colour variants per repeated object and simple wood, wallpaper and fabric patterns. [dreamy room](https://80.lv/articles/dreamy-room-stylized-diorama-breakdown) [READ]
- Vary roughness too: waxed floor, matte rug and wall, glossy plastic toys. [LawBreakers](https://80.lv/articles/key-factors-in-environment-design-of-lawbreakers/) [READ]
- It Takes Two: stylized scale and shapes, tiling textures that still say what the material is. [art blast](https://magazine.artstation.com/2021/04/hazelight-studios-it-takes-two-art-blast/) [SEARCH]

- **No hard line of light along every seam.** Bevels of foam and boards are wide and shallow (1 to 2 cm) and fade out with distance, or the floor looks like bathroom tiles and shimmers when the camera moves.
- Every tile and board a slightly different tone, plus one broad stain of wear: that is what hides the repetition, not more pattern.
- Roughness is never one number: noise in it makes foam look like foam and lacquer like lacquer.
- A dark soft spot under everything that stands on a floor (`RoomKit.contact`): the browser has no shade in corners, and without it things float.
- Pictures behind glass (`screen.gdshader`) shine at 0.7, below the point where bloom starts. Only fire, lamps and doors may bloom.

### Colour script
- Give each map its own identity, pick colours that keep characters visible in all of them, and reserve one colour for threat and one for safety. [Beast Breaker](https://gamedeveloper.com/art/how-color-scripting-conveyed-the-emotional-arcs-of-beast-breaker) [READ]
- Separate zones by hue, material and shape together (warm + wood + angles against cool + metal + right angles). Shadows go cool, not black. [TF2 talk](https://cdn.fastly.steamstatic.com/apps/valve/2008/GDC2008_StylizationWithAPurpose_TF2.pdf) [READ]

### Light and mood
- One strong window key that throws the pane shape across the room, a few soft point fills, a weak overall directional, a couple of god rays, some real shadow pockets. [dreamy room](https://80.lv/articles/dreamy-room-stylized-diorama-breakdown) [READ]
- Warm saturated lamp pools on the focal zones make cosiness. [cozy bedroom](https://80.lv/articles/how-to-create-a-cozy-bedroom-with-rich-details-storytelling-in-blender) [READ]

### Foreground and background life
- Foreground: dark, simple silhouettes that frame and never cover play. [composition](https://gamedeveloper.com/design/composition-in-level-design) [READ]
- Distant scenery gets less detail than reachable space, and real 3D depth gives parallax. [TF2 paper](https://www.cs.princeton.edu/courses/archive/fall07/cos597B/papers/mitchell-team-fortress.pdf) [READ]
- Motion grabs the eye, so keep background motion slow and small, save fast motion for gameplay. [visual guidance](https://gamedeveloper.com/design/6-elements-of-visual-guidance) [READ]
- Make props react when bumped; Astro Bot treated levels as touchable dioramas. [Team Asobi](https://blog.playstation.com/2019/01/24/astro-bot-rescue-mission-inside-the-art-and-animation-of-japan-studios-ps-vr-hit/) [READ]
- Gentle cloth sway and soft moving light patterns add life. [Sky](https://80.lv/articles/how-to-design-emotional-game-environments-for-sky-children-of-the-light/) [READ]

## Numbers
All [OURS]: from `game/scripts/look.gd` and the arena scripts, 16:9 assumed. Verify in engine.
- Default camera (0, 10.5, 14.5) to (0, 0, 0.5), FOV 45: about 17.5 m, 37 degrees down.
- **Screen top cuts low.** Visible up to about y = 2.9 m at the back wall (z = -15) and y = 4.2 m at the furniture row (z = -10). High posters, windows and lamp heads are never seen.
- Screen bottom hits the floor near z = +8. Half-width visible: about 9 m at z = +7, 13 m at centre, 17 m at z = -7.
- So: foreground framing lives at x = +-7.8 to 9, z = 5.5 to 7.5, under 1.5 m tall. Back story lives under 3 m, side story at x = 8 to 14.
- Value targets (starting points, 0 = black): floor 45 to 65 percent; background 30 to 55 with small range; players and objectives at least 20 points from the floor under them.
- Saturation: background about 0.2 to 0.45, play floor 0.3 to 0.5, players and pickups 0.65 and up.
- Per set: 3 big masses, 6 to 9 medium props, 4 or 5 small clusters of 3 to 7 items. Play area: flat decals only.
- Idle motion: 2 to 5 cm or 1 to 4 degrees, periods of 2 to 6 s, at most 3 movers on screen.

## Checklist
- [ ] Greyscale blurred screenshot: players, hazards, objective found first.
- [ ] One dominant and one counterpoint named for this set.
- [ ] Centre brighter than border; edge of play space unmistakable.
- [ ] Every big shape is inside the visible heights and widths above.
- [ ] Big, medium, small all present; visible rest areas; clusters, not a ring of evenly spaced items.
- [ ] One hero giant object unique to this map, with a tiny scale cue beside it.
- [ ] At least 3 surface responses (waxed, matte, glossy) and 2 patterns (planks, rug, wallpaper).
- [ ] Own colour script: one dominant hue, one accent, danger colour unused elsewhere.
- [ ] Warm key, cool shadow, one light event (window patch, lamp pool or night glow).
- [ ] Contact shadows under all props (SSAO or blob decals); nothing floats by accident.
- [ ] Two foreground silhouettes, two or three slow movers, one reactive prop.

## Set proposals
Shared first fix [OURS]: `Look.dress_bedroom` gives arenas the same wall, furniture and light. Give it a theme
argument (palette, light, hero object, clusters) so each map is a different corner of the room.

### A teenager's room (since 0.10.0)
- One table turns every old toy into a grown-up thing: `RoomKit.GROWN_UP`. Maps still ask for a "bunny" and get a chair, so 23 maps changed in one place. Pieces that belong to a game's rules keep their shape.
- Bright stays in the light, the floor and the small things; big furniture may be dark. Dark things need a light edge (speaker, console, chair) or they become holes.
- A room far from the middle of the world: the floor shader counts from the middle, so 60 m away it goes dark and at 120 m black. `Look.set_home(room, place)` tells it where the middle is. The camera's sharpness is a distance too: `Look.focus_at()` when a camera comes closer.
- Cards and lists cover the top corners: signs on buildings hang below them, and the line that says what to do stands top middle.

### Bedroom lobby: "Saturday morning"
- Palette: cream mat, honey planks, dusty blue wall; game pads are the only saturated floor spots.
- Dominant: a warm window-shaped light patch across the mat (window off screen; decal or light projector plus 2 faint additive beam meshes with dust motes). Counterpoint: lamp pool by the bed.
- Big: bed with draped blanket, shelf, toy box. Medium: stacked books as steps, ball, slippers. Small: crayon cluster, dice, stickers on the low wall.
- Foreground: giant crayon bottom left, sock or block corner bottom right. Life: curtain shadow sway, wind-up toy circling far back, pads that squash when stood on.

### Ice-rink arena: "Bathtub-cold night"
- Keep the island idea; make the surround a dark navy-violet rug far below so pale ice is the brightest mass. Moon-blue key, one warm night-light far off as counterpoint.
- Ice: skate-scratch decals, soft radial gradient, glossy. Rim: thick warm-red band or striped lip that reads as the fall line.
- Current snowballs (0.93, 0.97, 1.0) are near the ice and rim in value: add a dark blue contact shadow, a path streak and a warning mark at the entry edge.
- Surround: giant freezer-pop box, mitten, snow globe landmark; fade and blue-shift with depth; slow falling paper snowflakes beside, not over, the ice.

### Battery arena: "Robot workbench"
- Palette: muted grey-teal cutting mat with grid print; khaki and brown surround; batteries and four bases carry all saturation.
- Dominant: batteries (bright cap, soft glow). Bases: painted discs with seat colour and a matching raised shape.
- Big: half-built toy robot (hero, back centre, under 4 m), open toolbox, desk-lamp base with a warm cone. Medium: tape roll, screwdriver, spools. Small: screws and washers clusters outside the walls.
- Life: robot eye blinks, one gear turns, lamp flickers rarely; loose screws rattle on shoves. Replace plain yellow walls with rulers and pencils.

### Light-tracing arena: "Blanket-fort stargazing"
- Palette: deep indigo floor (already close), very dark low-detail surround; the line and player paint are the light.
- Lower sun and ambient strongly; cool fill; keep rim light on players. Raise glow only on line and paint.
- Big: blanket-fort fabric drape and pillows behind, a star-projector lamp (counterpoint). Medium: flashlight, storybooks, plush silhouettes. Small: glow-star stickers, dim, never dot-shaped like the path.
- Life: star patches drift slowly on the wall and surround (not on play floor), a fairy-light string pulses.

## Sources
- Read: the pages linked [READ] above, plus [Tinykin overview](https://en.wikipedia.org/wiki/Tinykin), [Overcooked post-mortem](https://mcvuk.com/the-develop-post-mortem-overcooked/) (compact levels for camera), [Fall Guys Q&A](https://gamedeveloper.com/design/q-a-designing-for-seasons-in-bumbling-platform-royale-i-fall-guys-i-) (little on art).
- Search only: [Fall Guys art coverage](https://blog.playstation.com/?p=224711), [Overcooked interview](https://godisageek.com/2016/08/overcooked-interview-phil-duncan/) (page refused fetch; search says the art lead wanted bright solid shapes readable at distance, exact source page unconfirmed).
- Gaps: nothing solid found on Fall Guys environment art, Mario Party boards, Moving Out readability, or It Takes Two beyond a search summary.
