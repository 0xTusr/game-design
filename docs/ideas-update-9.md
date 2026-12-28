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

## The checklist

Filled in as we go, at the bottom of this file.
