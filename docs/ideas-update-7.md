# Phones, a new way to choose, levels, better models (from a friend, 2026-12-25)

Passed on by the founder while 0.14.1 was being tested: "maybe we can even do this what my friend said". **After 0.14.1, not in it.**
**The text stops in the middle of a sentence at "Models do": ask for the rest.**

## The friend's words

> I am rolling out the next major update pass for Party Invaders (2-to-8-player party game) using Godot 4 and Blender (glTF/GLB export pipeline). Please inspect the existing scenes, scripts, shaders, and Blender/mesh assets before editing, keep systems modular for future multiversal themes, and expose tuning parameters with @export variables in Godot.
>
> Where 3D assets, silhouettes, or UVs need upgrades, specify what should be created/refined in Blender (clean topology, smooth/weighted normals, UVs, .glb export) versus handled in Godot 4 (materials, shaders, animation, gameplay, UI).
>
> Implement/plan the following updates grouped by system:
>
> **1. Mobile & Web Browser Support**
> - Main priority: make the game accessible and playable for testing in a mobile web browser (Web/HTML5 export settings, touch handling, responsive scaling).
> - Add basic mobile touch controls laid out for easy thumb access in landscape (side-view) orientation (virtual joystick/D-pad + crisp action buttons hidden on desktop unless touch is detected).
>
> **2. Main Menu**
> - Display only 4 characters on the main menu at a time.
> - Randomize which 4 characters appear on each load and have them actively move around in the background.
>
> **3. UI / Selection System Redesign**
> - The current button selection system doesn't fit well. Evaluate proven video game selection UI concepts (e.g., radial wheel, card carousel, 3D turntable/pedestal selector, crisp focus grid, or diegetic in-world selector) rather than just copying a specific game. Recommend and implement the concept that best fits Party Invaders' style and controller/mouse/touch usability.
>
> **4. Progression, Achievements & Lobby Hub**
> - Lay the groundwork for a persistent player Level / XP system and Achievement system (saveable via Resource/JSON save data).
> - Add a new hub/building in the lobby for Progression / Player Stats (whichever fits the lobby layout best), showing level, XP progress, key stats, and unlocked achievements.
>
> **5. Visuals, Art Direction, Models & Textures (Blender + Godot)**
> - Multiversal goal: keep the currently maintained color palette, designed to flex across future board themes (medieval, fantasy, sci-fi, etc.).
> - Models & silhouettes (Blender): Upgrade model quality across characters, props, and buildings. Models do

## What we have today

- Phones: the website opens, but says "You need a keyboard or a controller". No touch control at all. All games already read the same ten actions (`player_input.gd`), so thumb buttons can feed those and no game has to change.
- Menu: your own alien in front, the seven other kinds dancing behind it.
- Lobby: a hall with four buildings; the rooms list has space for a fifth.
- Nothing about a player is kept except name, look and settings.

## Proposed order (each its own version; not started)

- [ ] **A. Phones** (the friend's main priority): joystick left, action buttons right, only shown after a touch, and only the buttons this game uses. "Turn your phone" when it is upright. Lighter picture, words big enough to read.
      Unknown until tried on real phones: speed, memory on an iPhone (Safari has never been tried), and full screen, which iPhones do not give to web games. The founder and friends have to hold the phones.
- [ ] **B. The menu:** four aliens, others each time, walking about.
- [ ] **C. Choosing.** Recommendation: **big toy cards in a grid with one clear moving frame**, for games, boards and settings; **a turntable** for your alien, hat and glasses. The pads in the lobby stay as the doors to it. The same for controller, mouse and thumb.
      Not a radial wheel (23 games do not fit), not a carousel for the games (too long a way to the last card).
- [ ] **D. Levels, stats and achievements**, with a fifth building. Our own rule from day one holds: **never a grind, never unfair to new players**. So a level shows what you did and never makes anybody stronger.
      Kept on the player's own device (a phone and a PC each count for themselves); an account system is not planned.
- [ ] **E. Models**, in Blender, a group at a time. Wait for the rest of the text first.
