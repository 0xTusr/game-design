# Step 7: Characters, art and audio direction

Status: **in progress.** The founder picked **all four aliens**. Hats are built (2026-12-24); mood, music and voices are still open.

## Given by the founder and friend (2026-12-22)

- Style: **bright, stylized 3D cartoon aesthetic**, very high-end look.
- The character needs more depth, personality and creativity than the capsule with eyes.
- Art direction comes before more gameplay.

Still true from earlier: one shared small round chunky alien, told apart by colour and hats; solid body, not a ragdoll; fixed high camera; first world is a giant bedroom. Since 0.10.0 it belongs to a teenager: posters, a desk, a console, a guitar, strips of light.

## Proposed rules (from `docs/research/characters-animation-rendering.md`)

1. The character must be recognisable as a black shape and at real game size (about 80 px tall).
2. One signature feature that wobbles and shows which way it faces.
3. Big hands, tiny feet, no neck.
4. Eyes are the main actor: they blink, look at rivals and change with emotion.
5. Lighter on top, darker below; shadows go violet, never grey or black.
6. No black outlines. Soft vinyl-toy skin with a light rim.
7. Few details, in few places, with calm areas between them.
8. Player colours differ in brightness as well as hue, plus a second cue (ring or symbol).
9. Everything in the world has rounded edges.
10. Motion always overlaps: body leads, eyes, arms and tail follow.

## Concepts v1

![Four alien concepts](concepts/alien-concepts-v1.png)

| | Idea | Strength | Risk |
| --- | --- | --- | --- |
| A Gloop | Gumdrop with eyes on stalks, huge grin, spotted back, tail | Strongest shape from the high camera; the wobbling eyes are funny in every hit and always show facing | Hats must fit between the stalks, or be one tiny hat per eye |
| B Sprout | Big onion head with a curl, ear fins, small body | Cutest, clearest face | Shy more than chaotic; the head tip gets in the way of hats |
| C Chomp | Horned little monster, underbite, big fists | Shoving looks natural; best attitude | Closest to familiar cartoon monsters |
| D Bubble | Jelly alien in a toy space suit with a dome | Hats and costumes are easiest; suits are a natural unlock | Dome hides the face a little; busiest at small size |

**Picked: all four.** They are sculpted again with bones, animated and selectable in the lobby. Rebuild with `python tools/characters/aliens.py`; watch them move in `game/scenes/dev/rig_show.tscn`. How it works: `docs/knowledge/toy-sculpting.md`.

## Order of work

1. Final sculpts with bones: **done**
2. Movement, hits, blinks, wobble, win and lose: **done**
3. Same animation for online players: **done**
4. World: four themed maps with sculpted toys: **done**, themes in `docs/DECISIONS.md`, recipe in `docs/knowledge/map-building.md`
5. Sound: next (none in the game yet)
6. Hats: **done**, see below

## Questions for the founder

1. ~~Which alien?~~ All four (2026-12-22)
2. Main mood: goofy, cute, or cheeky?
3. ~~Hats only, or full costumes later?~~ Hats first (2026-12-24), costumes only if people ask for them
4. How should they sound: gibberish voices, squeaks and pops, or no voice?

## Hats (2026-12-24)

The aliens landed in a bedroom, so they wear **what they find there**: party hat, paper crown, propeller cap, flower pot,
old sock, traffic cone, cupcake, rubber duck, plunger, egg shell, tea cup, gift bow. All free from the start and only for show:
nothing to unlock, because the game must never grind.

- They act: a hard shove sends the hat flying and it lands on the head again, falling lifts it, a load squashes it, the propeller turns faster when you run.
- Gloop's eyes make room, Sprout tucks its curl in, Bubble wears it on the glass.
- Chosen in the Wardrobe of the lobby, each for themselves. Kept on this PC, seen by everybody online.
- Each computer player has its own, so you can tell them apart.
- Off in Clone Audit (it would give you away) and Snack Stack (the snacks go there).

Models `tools/characters/hats.py`, motion and places on the head `game/scripts/alien_hat.gd`. Look at all of them on all aliens:
`game/scenes/dev/rig_show.tscn` with `-- --hats --into=FOLDER`. The rules and the choice of hats are Claude's.

## The medieval four (2026-12-25)

Archer, Knight, Mage and Thief (founder's list): the same clay, skeleton, height and moves as the first four, so they work in every game. Their body takes your colour,
their kit (leather, steel, beard, scarf) has colours of its own that lean a little to yours (`KITS` in `alien_rig.gd`). Under one of our hats the mage's hat, the archer's cap and the knight's
plume tuck away. Eight portraits to choose from stand in the Wardrobe.

## Maps v1 (2026-12-22)

![The four maps](concepts/maps-v1.jpg)
