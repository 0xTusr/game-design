# Update 9: the models themselves (founder, 2026-12-28)

"One more update properly do it". The founder's text, whole, then our checklist.

## The text

GOAL: Studio-Grade 3D Model, Material, Background, Lighting & Graphics Enhancement Overhaul (Party Invaders — Wardrobe Room + Player Characters First, Blender + Godot 4)
UI, safe-area viewport, mobile touch buttons, scoreboard shapes, and the crown pedestal are already improved. Do NOT touch UI, HUD, networking, scripts, gameplay, or other rooms unless needed to swap in rebuilt 3D assets cleanly.
100% of this pass is focused on raising the actual 3D models, mesh layers, textures, background, lighting, bloom, and graphics enhancements to the level where a working game artist would be impressed.

HARD CONSTRAINTS
- Preserve the vibrant color palette and charming toy-room / multiversal identity (models do NOT need to be completely rounded; prioritize crisp, sculpted silhouettes).
- Do NOT stop at shader slider tweaks on raw primitive cylinders, spheres, or flat boxes. Rebuild weak geometry in Blender with layered mesh detail, proper bevels, clean UVs, and baked PBR maps (Albedo, OpenGL +Y Normal, Roughness, Ambient Occlusion).
- Blender-to-Godot glTF contract: apply Scale/Rotation transforms, triangulate consistently, pack non-overlapping UVs with margin padding, use cage baking for normals, enforce uniform texel density, and export simplified -colonly colliders where needed.
- Never hand-edit fragile .tscn/.tres UIDs. Keep Web/browser as the strict performance ceiling (smart polycount + shared trim sheets/atlases where appropriate).

PHASE 1: RESEARCH & VISUAL AUDIT
- Before modeling, research professional stylized 3D diorama / modern party-game techniques (layered trim/bevel modeling, baked cavity/AO maps, fabric fold sculpting, EVA foam micro-normal shaders, matte-vs-satin roughness separation, restrained bloom, and grounded interior lighting without harsh blown-out key wash).
- Capture a baseline overview plus tight close-up screenshots of every hero prop, character/accessory combo, seam, and background surface in the current room.

PHASE 2: REBUILD MODELS WITH REAL MESH DETAIL & LAYERS (BLENDER)
- Player Characters, Hats & Glasses:
  - Audit every player character body, silhouette, eye/mouth detail, and limb junction for crisp topology, clean bevels/creases, and subtle PBR variation (soft matte skin/fabric vs. glossy eyes and Fresnel rim highlights) rather than flat uniform blobs.
  - Hats: rebuild with layered mesh detail (brims, stitched bands, folds, crowns, rivets, or trim), proper matte felt/fabric/metal roughness breakup, and consistent head anchor points so nothing floats or clips.
  - Glasses: give frames proper thickness, hinged arms, nose bridges, and subtle beveled edges; separate matte/metallic/plastic frame materials from translucent tinted lenses with Fresnel edge sheen.
- Pink Dressing Curtain & Rod (Center Hero Prop):
  - Scrap the uniform vertical cylinders. Model/simulate layered pleated cloth with asymmetric gravity drape, tight gathers near rings, stitched/weighted bottom hem, and fabric edge thickness.
  - Replace the plain yellow tube with a beveled rod, wall brackets, end finials, and real hanging rings hooked into grommets. Material: woven fabric normal map, high matte roughness (0.8–0.92), subtle microfiber sheen/Fresnel edge softness.
- Twin Wardrobes & Display Shelves:
  - Eliminate floating/overlapping shelves across open doors. Reposition/size cleanly with visible mounting brackets or pegs so everything is physically attached.
  - Rebuild wardrobes with layered door frames, inset shaker panels, beveled wood moulding, brass knobs, interior trim, and distinct hanging clothes on curved hangers (real shirt/jacket sleeves and folds, not flat vertical slabs).
- Potted Plant:
  - Scrap flat circular discs on straight sticks. Build curved organic stems of varied thickness and cupped, bent leaves with tapered tips. Add veined leaf normal/albedo maps, soft Subsurface Scattering (backlit translucency), textured dark soil, and a glazed ceramic pot (glossy body vs. matte unglazed rim).
- Sneakers & Purple Backpack:
  - Sneakers: layered multi-part upper, rubber foxing tape, toe cap, sole tread, metal eyelets, and draped fabric laces. Swap glossy plastic sheen for matte woven canvas normal/roughness + matte rubber sole.
  - Backpack: rounded stitched fabric panels, piped seams, pocket flap, zipper track + pull tab, padded shoulder straps, and crisp integrated trim (no stretched floating cylinders).
- Foam Puzzle Mats, Wood Planks & Green Perimeter Blocks:
  - Foam mat: beveled physical seam depth (or deep baked normal + crevice AO) plus fine EVA foam cell Procedural Noise in normal/roughness maps so interlocking edges look physical and matte, not printed or glossy.
  - Wood planks: real plank-gap bevels/AO, rich grain normal relief, knots, subtle plank-to-plank hue variation, and matte-to-satin roughness breakup.
  - Perimeter blocks: chamfered edges, subtle micro-surface wear, and tight grounded contact AO where blocks rest on the mat.

PHASE 3: REMAKE THE BACKGROUND, LIGHTING & GRAPHIC ENHANCEMENTS
- Remake the background wall, baseboard moulding, framing trim, and distant room props if they still feel flat or empty after hero-prop upgrades. Replace repetitive flat paint/dots with subtle layered paneling, wainscoting/trim depth, and gentle surface texture variation that frames the room without fighting the foreground silhouette.
- Remove or disable the unmotivated diagonal off-screen shadow streaks crossing the foam puzzle mats. Keep shadows clean, Soft Directional, and anchored strictly to visible props and characters.
- Lower the flat high-key ambient wash so warm key lighting contrasts cleanly against cooler soft shadows (separating the cream mat from the wall).
- Strengthen grounded contact AO (and subtle SSAO where browser-safe) beneath every sneaker, backpack, pot, pedestal, wardrobe, character, and block so nothing floats.
- Add bloom and other graphic enhancements as needed where they genuinely elevate quality without hurting readability or web performance:
  - Emissive Bloom: restrained, soft luminous glow on hero accents (golden crown pedestal, fairy/accent bulbs, glowing trim, lens glints) without blowing out silhouettes or cream mats.
  - Volumetric Fog / subtle light shafts: gentle room atmosphere and depth separation without washing out the foreground.
  - GPU Particles: subtle ambient dust motes, soft sparkles around the crown/pedestal, and crisp feedback bursts.
  - Atmospheric/Fresnel polish: Fresnel rim highlights on characters, glasses, crown, and hero props; Subsurface Scattering on leaves/soft plastics; Planar Reflections or refined specular roughness on mirrors/glossy surfaces (and Water Caustics wherever water appears).
  - ACES Filmic Tone Mapping + cohesive Color Grading (LUT/contrast curve) + optional subtle Motion Blur only where fast movement benefits.
  - Keep every enhancement balanced for browser/mobile-web frame rate and never let bloom, fog, or post-processing smear gameplay clarity.

PHASE 4: CRAFT, ZOOM-IN & ITERATION LOOP (DO NOT SKIP)
1. Build fast preview passes first, then export cleanly to Godot.
2. Capture an overview PLUS tight close-up zoom renders of:
   - Front, 3/4, and side views of multiple player character + hat + glasses combos (checking detail, fit, and zero clipping)
   - Curtain pleats, rings, hem, and cloth weave
   - Shelf brackets, wardrobe shaker doors, and hanging shirts
   - Plant leaf curl, veins, translucency, and pot glaze
   - Sneaker canvas/rubber separation and backpack seams
   - Puzzle mat interlocking seams, wood plank gaps, and block contact AO
3. Inspect every close-up like a picky senior game artist. If any piece still looks like raw primitives, flat decals, or glossy plastic, scrap and rebuild it cleanly instead of patching sliders.
4. Check back-to-back frames for shadow shimmer, bloom flicker, z-fighting, or texture popping; verify Godot loads cleanly with browser-safe frame time and draw calls.
5. Treat the first finished pass as a first draft: run a fresh expert critique pass on the rendered frames, then complete a second full polish pass.
6. Return sharp final overview + close-up before/after renders and honestly list anything that still looks weak or could not be verified.

## The checklist: every point, and what became of it (0.17.0)

**Rules of the brief**

| Asked | What we did |
| --- | --- |
| Do not touch screens, network, rules or other rooms | Kept. Changed outside the room: soft shadows take more samples in every room (Windows and Mac), and the browser and phones load a lighter set of pictures |
| Keep colours and the toy room | Same colour list, same shapes, same places. What you bump into is unchanged |
| Rebuild, no sliders on plain shapes | Every thing of the room, 13 hats and hat parts, 9 pairs of glasses and the skin of 8 aliens are new models with pictures of their own (`tools/studio/`, `tools/characters/`) |
| Baked colour, normal (OpenGL, +Y), roughness, soft shade | `NAME_color`, `NAME_normal`, `NAME_orm` for everything. The things are baked in Blender with a cage; the aliens straight from their formula, which needs no cage |
| Transforms applied, triangles, no overlapping places, padding, even detail | The scripts export it so; overlap is counted for every alien (0.00%, a patch that folds over itself is cut in two) |
| Colliders | Not needed: the room keeps the plain boxes it had, nothing in it is new to bump into |
| Never edit ids of scenes by hand | None touched: the room is built from code |
| The browser is the limit | See "Speed" below |

**The models**

| Asked | What we did |
| --- | --- |
| Aliens: creases, limb junctions, eyes and mouth, matte against glossy, rim | Folds at every bend, seams, lips, lids, scales, hammered steel, felt, leather; roughness per material; wet eyes; a line of light along the outline |
| Hats: brims, stitched bands, folds, rivets, matte against metal | All 12 new. Fitted again on all 8 aliens (`fit_hats.py`), 96 pairs worked out by numbers, a part of them looked at |
| Glasses: thickness, hinges, bridge, bevels, tinted glass with a bright edge | All 9 new, glass is a material of its own |
| Curtain and rod | Pleats that differ, gathered at the rings, a stitched hem; rod with wall brackets, end knobs, rings through eyelets; woven cloth |
| Wardrobes and shelves | Panelled doors, mouldings, brass knobs, clothes with sleeves and folds on bent hangers; racks on legs with brackets, clear of the doors |
| Plant | Bent stems, cupped leaves with veins that light shines through, crumbly earth, glazed pot with a matte rim |
| Sneakers and backpack | Canvas, toe cap, rubber strip, sole, eyelets, laces; seams with piping, flap, zipper with a tab, padded straps |
| Mat, boards, blocks | Pieces with a real gap and a round edge, foam grain; boards with gaps, grain, knots and differing tones; blocks with bevelled panels |

**Background, light, extras**

| Asked | What we did |
| --- | --- |
| New wall and skirting | Panelling with depth, skirting board, striped wallpaper with small stars |
| No shadow streaks from outside | Gone: this room has no window any more, every shadow belongs to something you see |
| Warm key light against cool shade, less flat | Warmer sun, cooler and weaker fill light in this room |
| Contact shade | Drawn into the floor along the blocks and under the pedestal, soft spots under every big thing, SSAO on top |
| Bloom, light shafts, dust, sparkles | Bulbs along the curtain, one beam on the crown, stars round it, dust in the air; the mat does not bloom |
| Bright rims, light through leaves, ACES, grading | All in. Grading by saturation and contrast, no separate colour table (LUT) |
| Motion blur, mirrors, water shimmer | Left out on purpose: nothing fast, no mirror and no water in this room |

**The last round (phase 4)**

| Asked | What we did |
| --- | --- |
| Overview and close-ups | 22 places in the room and 16 aliens (front, three quarters, side), before and after, on Windows and in the browser's renderer |
| Scrap and rebuild what is weak | Thrown away and made again: the way the aliens' skin was cut open, the icing, the pedestal's rings, the heart glasses, the star on the backpack, the leaves' veins |
| Back to back pictures | 16 in a row from one place: only walking aliens, bulbs and sparkles change, no shimmer in shadows, no two faces fighting |
| Second full pass | Done after a critique of the first; what it found is in the line above |
| A fresh pair of eyes | A reviewer who knew nothing of the work looked at 43 pictures and named 15 faults. Checked one by one: the curtain falls less evenly, the sneakers got their tongue and lining back (you could look through the shoe), crumbs off the backpack, smooth veins, Gloop's belly stops below the lip, a clearer glass helmet for Bubble, the sock lies on its shelf |

## Speed

Measured 2026-12-28 on the founder's PC, 1600 x 900, eight aliens in the room, 60 pictures a second in both versions.

| | 0.16.0 | 0.17.0 |
| --- | --- | --- |
| Windows: things drawn, triangles | 308, 496 000 | 233, 718 000 |
| Windows: picture memory | 510 MB | 606 MB |
| Windows: graphics card per picture | 5.6 ms | 5.5 ms |
| Browser's renderer: things drawn | 345 | 295 |
| Browser's renderer: picture memory | 105 MB | 149 MB |
| Browser's renderer: graphics card per picture, best of three | 1.6 ms | 1.9 ms (up to 3.8: the card changes gear by itself) |

The browser and phones do not get the big pictures but `assets/light/`: half the size, colours as WebP, folds in the format graphics cards read.
The browser's game file: 12.2 MB in 0.16.0, 19.0 MB now (24 MB before the light set was packed smaller). Once per version, about a second more on a normal line.

## Still weak, or not checked

- Not seen on a real phone, a weak laptop or a Mac by us: numbers come from one strong PC and from GitHub's Macs.
- 96 pairs of hat and alien were fitted by numbers, about 20 were looked at. The duck and the egg sit on Bubble's glass helmet, not on the head. Paper glasses stand a little off the knight's visor.
- The white mage is white on white (beard, hair, robe) and the thief a very dark figure: their old colours, kept on purpose.
- A close look at the browser version shows softer stitches and a blurrier wardrobe than Windows: that is the price of the small download.
- The other rooms and the minigames keep their old, simpler things; next to the new aliens you notice it more.

## Found by the last double-check (2026-12-28)

- Clear glasses hid the eyes behind a milky veil: the glass is clear now, the eyes stay black.
- The new skins were read from disk again at every start of a game or lobby (eight aliens: 120 to 260 ms, before 0.17.0 about 20 ms). They stay in memory now: 20 ms again. The full lobby test, eight times each against 0.16.0: as far apart as before (rides 0.49 m, planes 1.43 and 1.46 m, middle values).
- Two tests compared too early (a computer player that comes and goes, an alien still landing); they wait now. After that the whole check again from the start: ALL PASSED.
