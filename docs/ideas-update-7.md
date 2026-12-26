# Phones, a new way to choose, levels, better models (from a friend, 2026-12-25)

**Released as 0.15.0 on 2026-12-26** (GitHub, website, itch.io). Not tried yet by a person: a real phone, the three new minigames with friends, aiming in Blaster Coaster with a controller.

Passed on by the founder while 0.14.1 was being tested: "maybe we can even do this what my friend said". The rest came an hour later, with: "do it properly one by one and also release that version in parallel as it finishes".
And then: "all the work my friend gave do it in one release". So: **everything below is one version, 0.15.0**, out when all of it is built and its checks pass (GitHub, website, itch.io).
Built on the branch `next` in `D:/ProjectParty/next`, part by part, so the version online stays whole meanwhile. The three new minigames were asked for here, so they may be built.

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
> - Models & silhouettes (Blender): Upgrade model quality across characters, props, and buildings. Models do not need to be completely rounded; prioritize crisp, cohesive, readable stylized quality over pure roundness. Reference strong stylized game art directions.
> - Textures & shaders (Godot + Blender): Upgrade water, lava, building, and model textures/materials so they look richer and higher quality.
> - Evaluate whether applying an HD-2D-style effect (lighting, depth-of-field, crisp rim/normal accents, stylized surface shading) noticeably improves overall visual quality, and apply it if it looks better without hurting web/mobile performance.
>
> **6. Minigames & Mode Updates**
> - Team Mode: Add a Team Mode setting to selected suitable minigames that randomly assigns players into even teams.
> - Minigames Room scoring: Track the winner of each minigame and award staggered points to everyone (1st place receives 3 more points than 2nd place, with remaining placements staggered down).
> - Preview text layout: Clean up the wording layout inside minigame mode previews so descriptions read more fluidly.
> - Slipper Derby: Make the map twice as long. Give the player in last place a +10% movement speed boost as a catch-up mechanic.
> - Card Flip: Re-enable the ability to steal other players' flipped cards/matches again.
>
> **7. New Minigames (Blender Assets + Godot Scenes)**
> - Ball Obstacle Course: Players ride inside a ball (similar to One Putt) and guide themselves down a long obstacle course without falling off to reach the finish. Include multiple ramps and one big spiral section. Allow players to pass through each other (no player-to-player ball collisions). Give every player their own camera (split-screen/SubViewport or local camera setup).
> - Boat / Jet Ski Race: Players ride boats, jet skis, or Sea-Doos following the same core concept as Paper Pilots on a longer water course. Include ramps paired with a dash mechanic, rings on the water for speed boosts, and per-player cameras.
> - Coaster Shooter: Players ride on a roller coaster through the room shooting enemies along the track. Include per-player cameras, a fitting scoring system, and theme-matched icons, targets, and obstacles.
>
> **8. Board Game Updates**
> - Round count: Set board game length to 25 rounds.
> - Pacing: Slow down overall board game pacing, especially for CPU turns, adding breathing room and smoother transitions so players can comfortably follow what's happening.
> - Animations & presentation: Add crisp animations for board game effect announcements, duel announcements, end-of-game award winners, and the final overall winner.
> - Feature removal: Remove the High or Low feature from board games.
> - Experimental Board placement: Remove the Experimental Board icon from the main lobby area and place it inside the Board Games lobby area as a small icon instead.
> - Minigame marble payouts: Track minigame winners using the same staggered placement flow as Minigames Room mode, rewarding staggered marbles instead of points.
> - Economy balancing: Reduce the amount of marbles earned from winning a match by 75%. Make items in board game shops 25% cheaper.
> - Team minigame event: Add a random board event that turns some upcoming minigames into a team event where everyone on the winning team receives the rewards.
> - End-of-match bonus trophies: Award trophies for: most minigame wins, most marbles earned, most distance traveled on the board, most marbles lost. In the event of a tie, award the trophy to all tied players.
>
> **Implementation instructions**
> - Before making large changes, outline the plan separating Blender asset specs/changes (meshes, UVs, rigs, export checklist) from Godot 4 implementation (scenes, scripts, shaders, UI, mobile/web export settings).
> - Flag any assumptions where the current project differs from this spec, and list all new @export tuning variables added for easy editor balancing.

## What we have today

- Phones: the website opens, but says "You need a keyboard or a controller". No touch control at all. All games already read the same ten actions (`player_input.gd`), so thumb buttons can feed those and no game has to change.
- Menu: your own alien in front, the seven other kinds dancing behind it.
- Lobby: a hall with four buildings; the rooms list has space for a fifth.
- Nothing about a player is kept except name, look and settings.

## The order, all in one version (0.15.0)

The friend's main priority first; then what everybody meets in every game; then the big building work.

| Part | What | Blender | Godot |
| --- | --- | --- | --- |
| **A** | **Phones** (1), four aliens in the menu (2) | nothing | thumb controls (`touch.gd`), page and export settings, menu, pictures light enough for a phone |
| **B** | **The board** (8) and points by place (6) | trophies, the small sign of the Experimental Board | rounds, pace, announcements, prices, team event, four trophies |
| **C** | **Minigames** (6): teams, Slipper Derby twice as long, Card Flip stealing, preview texts | more track pieces | teams as one shared part, not once per game |
| **D** | **Choosing** (3), **levels and achievements** (4) | fifth building, turntable, badges | card grid, save file, stats |
| **E** | **Looks** (5) | aliens, buildings, props, a group at a time | water, lava, HD-2D try-out measured on web and phone |
| **F, G, H** | **Three new minigames** (7), one at a time | balls and course, boats and buoys, coaster and targets | a camera of their own for everybody |

**Choosing (3), the recommendation:** big toy cards in a grid with one clear moving frame, for games, boards and settings; a turntable for your alien, hat and glasses. The pads in the lobby stay as the doors to it.
The same for controller, mouse and thumb. Not a radial wheel (23 games do not fit), not a carousel for the games (too long a way to the last card).

## Where our game differs from the text

- **25 rounds** with eight people is a whole evening. 25 becomes the normal length, and the lobby keeps shorter ones to choose from.
- **Levels:** our own rule from day one is never a grind, never unfair to new players. So a level shows what you did and never makes anybody stronger. Kept on the player's own device; no accounts.
- **Own camera for everybody:** online every player has a screen of their own already, and people do not play together on one PC any more (founder, 2026-12-23). So it is a local camera per screen, no split screen.
- **Rings and dash** exist in Paper Pilots, a ball with an alien in One Putt: the new games share those parts, and must still play differently (table in `design/05`).
- **Phones:** speed and memory on real phones, Safari above all, can only be tried by people who hold one. iPhones do not give full screen to web games.

## Export checklist for every model

Clean quads, normals weighted by face, no loose parts, scale and rotation applied, origin on the floor in the middle, one material per colour, under 3000 triangles for a prop and 9000 for a character, `.glb`, then a look at it in the game, in the browser and on a phone.

## New numbers to tune (`@export`)

- `touch.gd`: `stick_radius`, `stick_dead`, `stick_zone`, `main_radius`, `side_radius`, `reach`, `edge`, `glass`
- `highlight.gd` (the white frame round what is chosen): `glide_seconds`, `gap`, `thick`, `breath`
- `game_picker.gd`: `settle_seconds`, `film_after`
- `wardrobe.gd` (the turning plate): `swing`, `swing_seconds`, `stick_speed`, `drag_turns`
- `menu.gd` (aliens in the background): `stroll_crowd`, `stroll_speed`, `stroll_rest`, `stroll_apart`, `stroll_area`, `stroll_dances`, `stroll_hop`
- `progress_rules.tres` (levels): `for_a_game`, `for_a_place`, `for_a_round`, `for_a_board_win`, `first_level`, `more_each`, `at_most`, `levels_a_title`, `titles`; `progress_toast.gd`: `badge_seconds`
- `slipper_derby.gd`: `bump_rows`, `hills`, `ramps`, `ramp_kick`, `last_boost` (how much faster the last one is, 0.1 = 10%)
- `high_tide.gd`: boats `top_speed`, `pick_up`, `slow_down`, `turning`, `turn_response`, `grip`, `grip_gives_back`, `course_help`, `brake_slows`, `brake_turns`; water `swell_by_lap`, `wave_pull`, `current_speed`, `gravity`; ramps and dash `dash_every`, `dash_seconds`, `dash_boost`, `perfect_metres`, `good_leap`, `air_steering`, `air_follows`, `ramp_most`, `ramp_kick`, `leap_kick`, `landing_seconds`; rings `ring_seconds`, `ring_boost`, `ring_bonus`, `ring_bonus_most`; race `wake_help`, `wake_metres`, `catch_up`, `shove_power`, `shove_reach`, `shove_every`, `last_call_seconds`; `camera_back`, `camera_high`, `camera_wide`, `camera_fast`, `camera_air`
- `blaster_coaster.gd`: blaster `shots_per_second`, `magazine`, `refill_after`, `refill_speed`, `reload_seconds`, `hit_ease`; aiming `aim_start_speed`, `aim_full_speed`, `aim_stick`, `aim_follow`; points `worth`, `chain_double`, `chain_triple`; ducking `duck_seconds`, `warn_seconds`, `bonk_points`; ride `climb_speed`, `top_speed`, `slow_speed`, `targets_by_crowd`, `boss_darts_each`; `camera_fov`, `camera_lean`, `camera_lean_most`
- `rollaway.gd`: rolling `gravity`, `push_ahead`, `push_aside`, `push_brake`, `push_in_air`, `drag`, `road_help`, `road_help_steering`, `fastest`; `dash_push`, `dash_every`, `hop_speed`; bumps `wall_bounce`, `wall_least`, `yoyo_hits`, `drawer_hits`, `pin_hits`; falling `fall_seconds`, `back_speed`, `stuck_seconds`; race `catch_up`, `last_call_seconds`, `most_seconds`; `camera_back`, `camera_high`, `camera_ahead`, `camera_wide`, `camera_fast`
- `boards/great_bedroom.tres` (`board_data.gd`): `place_pay` (marbles for place 1, 2, 3), `trophy_parts`, `price_factor`; its theme: `awards`, `award_lines`
- `trek_board.gd`, how long every moment of the board takes: `round_seconds`, `spin_seconds`, `number_seconds`, `buy_seconds`, `land_seconds`, `event_seconds`, `draw_shows`, `battle_shows`, `use_seconds`, `duel_seconds`, `done_seconds`, `next_seconds`, `teams_seconds`, `award_seconds`, `award_suspense`, `sale_seconds`, `launch_seconds`, `cpu_pace`, `cpu_thinks`
- `trek_stage.gd` (the big announcements): `come_seconds`, `leave_seconds`, `letter_seconds`

Shaders (in the Inspector of a material): `toy_skin` and `toy_prop`: `crisp` (the sharp line of light on the outline), `toy_prop`: `brush` (painted strokes); `lava`: `plate`, `speed`, and its four colours; `water`: `deep`, `light`, `room`, `swirl`.

## Weak spots of the new games, seen while building

- High Tide: with many rings the speed limit is reached early in lap 3; another boat right in front of the camera is hidden for a moment.
- Rollaway: with eight players the back row stands between camera and front row at the start; somebody who does nothing keeps falling at the first bend.
- Blaster Coaster: little to shoot under the bed (seconds 24 to 27); hard computer players win clearly (`bot_think`); no rolling sound of the wheels yet.
