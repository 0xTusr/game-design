# The founder's list of 2026-12-25, evening: polish, lobby, four minigames

Queued by the founder right after 0.13.0. **The pasted text stops in the middle of Slipper Derby ("a ramp"); the rest of that point, and anything after it, is still to come from the founder.**
General wish: look at the scenes and scripts before editing, keep changes modular, and put the numbers that matter in `@export` so they can be tuned in the editor.

## 1. Everywhere

- [ ] Look: props, characters, textures and materials cleaner and slightly more HD, still a bright 3D cartoon
- [ ] Smooth models: check every model in all minigames and shared assets for smooth shading, tidy rough edges
- [ ] Animations: transitions and loops of characters, props and minigames smoother
- [ ] Camera: no jagged or jittery movement in any minigame or scene (damping, same beat as the physics)

## 2. Lobby, wardrobe, menus

- [ ] Remove the monitor from the lobby
- [ ] "Shuffle All" is a separate button of its own in the minigame room, and really shuffles the order every time (Fisher-Yates, state reset)
- [ ] Wardrobe: remove the mirror image
- [ ] Wardrobe: when you open your look, the alien turns smoothly to face the camera
- [ ] While any menu is open, your alien cannot move in the background

## 3. Minigames

**Battery Thieves**
- [ ] The tape no longer moves things
- [ ] The magnet only pulls batteries that are outside the players' goals
- [ ] Batteries appear evenly over the map, not in clusters

**Sock Bop**
- [ ] Hitbox of the players 25% bigger
- [ ] Blocking works

**Shelf Scramble**
- [ ] Players fall through platforms and pop back up onto them. Not the connection. Look at the thickness of the shapes, one-way and tick timing, floor snap, moving platforms

**Slipper Derby**
- [ ] You drive forward by yourself and only steer left and right
- [ ] New track: smoother curves, bumps, a ramp ... *(the text stops here)*
