# The plan: everything that is asked for, in order

Founder, 2026-12-25: "a proper plan about it all together", then "do it all and release it properly, one by one, write it down, don't forget anything".
It joins two lists: **the big update** (`ideas-big-update.md`, called U) and **the friend's board** (`ideas-friend-board-rework.md`, called F).
**No new minigames for now**, only what stands in these two lists (founder, 2026-12-25). Claude's own ideas (`IDEAS.md`) stay on the side until the founder picks one.
Tick a line only when it is built, tested and seen. A version is finished when it is on GitHub and on the website (`RELEASING.md`).

## Order, and why

| Version | What | Why now |
| --- | --- | --- |
| 0.8.0 | Shared moves, and 9 games that need changes, not a new idea | Quick to feel, every game gets better |
| 0.8.1 | 8 more of those | Small versions are easier to try and to put right |
| 0.9.0 | The 5 games that become a different game | Each is as much work as a new minigame |
| 0.10.0 | New look, better aliens, lobby with rooms to walk into | All films and pictures are made again, so after the games |
| 0.11.0 | The friend's big board, turn by turn | It uses the new look, the new lobby and all the games |

## 0.8.0

- [x] **After a hit:** back on your feet sooner, full movement while safe; safe only from players and what they set off. Go through every game: a hazard of the world always counts
- [x] **Pick up and throw:** in every game where it makes sense; a short, clear throw the way you face
- [x] **Paper Pilots:** roll the way you steer; up is up; no transition; no braking in corners; map 50% bigger
- [x] **Battery Thieves:** surroundings that join in during the match, in steps
- [x] **Trace Race:** speed to 1.5x over the match; fading trail
- [x] **Sock Bop:** hitboxes; best of 3 rounds
- [x] **Slipper Derby:** bigger map, wider track, bumpers, water and boosts move each lap
- [x] **Laser Hop:** floor 25% larger; pillar turns; nicer lasers; charge before a new one
- [x] **Bedroom Dash:** camera back; longer and wider; balls too big to jump
- [x] **Biscuit Tower:** triangles; theme; 2 more layers; slower
- [x] **Card Flip:** no swapping; shove flips too; no stealing

## 0.8.1

- [x] **Hot Core:** round or eight-sided, solid walls; homing; dash sends it back; 3 s more
- [x] **Shelf Scramble:** boards back sooner; nobody through objects
- [x] **Toy Traffic:** smaller vehicles; 2 more lanes; camera out; fewer parcels and a big one
- [x] **Brick Breach:** own ball never breaks own wall
- [x] **Tumble Room:** clear circle, no jumps; random objects, half size; pillars change every 5 s
- [x] **Big Catch:** harder; 80% less shaking; no choosing; exact strength counts
- [x] **Bathtime Crossing:** clearer bubbles; bigger map
- [x] **Memory Maze:** own path only for your eyes; shorter pause; 1 wider, no doubled blocks; hitboxes

## 0.9.0: five games that become something else

| Game | Now | Becomes | Files |
| --- | --- | --- | --- |
| [x] Snack Stack | Catch falling food, bring it to your plate | A sandwich race by recipe, best of 3 rounds, bombs, no shove | `snack_stack.gd` on `rounds.gd` |
| [x] Lava Carpet | Last one standing on islands | A race over a floor that falls away | `lava_carpet.gd`, new course |
| [x] Clone Audit | Reach targets without being seen | Hide and seek: find the players in the crowd | `clone_audit.gd` |
| [x] One Putt | One putt a hole on flat ground | Mini golf with slopes and curves, everybody from one tee, through each other | `one_putt.gd`, course pieces |
| [x] Lights Out | Fetch from the lamp and back | A longer obstacle course, a watcher you see turning, a cookie jar each | `lights_out.gd` |

### Outline of 0.9.0, before the work (files, and where the list left room)

Shared: `alien.gd` gets `can_shove` (off = no shoving at all), `room_kit.gd` gets `solid_prop` (a toy to walk round), `bot.gd` gets `around`.
Tests in `game/tests/smoke_test.gd`, texts in `web/site/index.html`, `README.md` and `docs/design/05-minigames.md`, new films and pictures.

- **Snack Stack** (`snack_stack.gd`, now on `rounds.gd`). The list says "ordered recipe" and "best of 3", not who sees which recipe: everybody
  gets the same one, so it is a fair race. Food no longer falls, it lies around the arena. The sock is now a bomb with a shadow that takes two layers.
  The leaning stays, but only as something to look at: a bomb is the only thing that costs you food.
- **Lava Carpet** (`lava_carpet.gd`). Lives are gone, because a race you are out of is no race: the lava throws you back onto the course and you lose time.
  The floor behind everybody falls for good, so nobody stays far behind.
- **Clone Audit** (`clone_audit.gd`). The stamps are gone, players hunt players. Without them nobody has to move, and nobody can be told
  apart, so there is one new thing: a bell. When it rings every clone hops. Hop too, or you are the one that did not.
- **One Putt** (`one_putt.gd`, new `putt_course.gd` for the shapes). Still one putt a hole, because that is its name. Holes have curved
  edges, hills, banks and bowls; the ball rolls by the slope under it. Six new holes, a camera that follows your ball.
- **Lights Out** (`lights_out.gd`). The course now goes away from the camera, so the watcher is always in sight at the end of it.
  Caught = your cookies are gone and you go back a line. Nobody is out any more: each player has an own jar to fill.

## 0.10.0: look and lobby

- [x] Bedroom for a teenager or young adult: posters, desk with a screen, console, guitar, LED strip, plants, skateboard instead of baby toys. Bright stays. `room_kit.gd` and the models
- [x] Aliens with better proportions and rounder joints, the same four characters. `alien_rig.gd` and the models
- [x] Main lobby bigger, the 3 recommended games gone
- [x] Buildings to walk into instead of round buttons: Board Games (largest, middle), Minigames Hub, Customization Hub, Lobby Settings, each with its own room
- [x] Minigames Hub: shuffle all games; choose games with a switch per game
- [x] Customization Hub: alien, colour, hat, name
- [x] Lobby Settings: CPUs, players, room for more
- [x] Controls bar restyled; Change Alien and Change Color gone from it
- [x] All films, pictures, the shader list and the website again

### Outline of 0.10.0, before the work (files, and where the list left room)

| Part | Files |
| --- | --- |
| Rooms and doors | new `lobby_rooms.gd` (where everything is, what stands in it) |
| Buttons on the floor | new `lobby_pad.gd` |
| Panels at the side | new `lobby_panel.gd` |
| The rules of the lobby | `lobby.gd`, written again |
| The bedroom | `room_kit.gd`, `poster.gdshader`, `wall.gdshader`, 21 new models in `tools/props/toybox.py` |
| Aliens | `tools/characters/aliens.py`, resting face in `alien_rig.gd` |
| Controls bar | `controls_bar.gd` |
| Around it | `menu.gd`, `net.gd` (`request_look`), `minigame.gd` (`home`), `player_input.gd` (`in_menu`), tests |

- **Rooms are in the same scene, 60 m apart**, not scenes of their own: friends may be in different rooms at the same moment, and online a new
  scene would take everybody along. Each screen shows only the room its own player is in, with that room's own light.
- **"Round buttons gone":** in the big lobby they are. Inside a room a button on the floor stays, because everybody standing together is how a game
  starts without a menu. The host can also call everybody into a room.
- **The bedroom also dresses the minigames.** The change from small child to teenager is made in one place, so all maps change together. Things that are
  part of a game (the bricks, the slippers you race in, the balls) keep their shape: changing those would change the games.
- **Aliens keep their height, bones and collision body**, so nothing in the games shifts. What changes is the shape: long legs, slim body, small hands, sneakers.
- **Alone against CPUs** the menu still starts a game in two clicks; the lobby is a third way ("Walk into the lobby").

## 0.11.0: the friend's board

**Decision:** the board we have stays as it is, the quick one where everybody runs together. The friend's idea becomes a second, bigger board with turns.
So the locked decision (nobody waits) still holds for the quick board, and the group can choose. Waiting is kept short by design: a turn has
a time limit, everything is fast-forward for the others, and those who wait have something to do.

- [x] Data instead of code: `BoardData`, `TileNodeData`, `BoardThemeConfig`, `ItemDefinition`, `EventDefinition` as resources; `TurnManager`, `CameraDirector`, CPU players
- [x] A large bedroom map with forks, one-way shortcuts, a toll gate, a risky side path, the cat in the middle
- [x] The whole turn: start (item, look at the map), roll, walk with choices, what you pass, the tile, end; minigame after every round
- [x] Fast for 8: speed setting, quick dice, skip, short banners, turn clock
- [x] Coins; a rocket part for sale at a place that moves; prices balanced by playing CPU matches
- [x] 10 to 12 items with a price, a limit and an answer to them; shop
- [x] Tiles: gain, loss, shop, event, duel, goal, plain
- [x] 6 to 8 big events; a finale for the last 3 rounds; awards at the end
- [x] Small map, arrows at forks, sight lines
- [x] 4 and 8 players: a match in 25 minutes or less

## Where the code differs from the list (found before starting)

- Biscuit Tower has hexagons, not octagons. The wish is the same: another shape.
- Paper Pilots' transition from the board was asked for on 2026-12-24 and goes again on 2026-12-25. The newest word counts.
- "Brick Break" is called Brick Breach here, "Bath Time Crossing" Bathtime Crossing.
- Slick Rink Brawl is on neither list and stays as it is.
- Picking up and throwing players exists already, but not in every game.
- `IDEAS.md` holds Claude's own suggestions. They are not part of this plan until the founder names numbers.

## New `@export` numbers

Added here per version, so they can be balanced in the editor.

### 0.8.0

- `alien.gd`: `stun_seconds` STUN_TIME, `world_immunity` 0.7, `throw_speed` 5.6, `throw_lift` 4.2
- `battery_thieves.gd`: `tape_from` 12.0, `tape_every` 7.0, `magnet_from` 25.0, `magnet_every` 13.0, `sparks_from` 38.0, `sparks_every` 5.0, `warning_seconds` 1.3, `tape_speed` 7.5, `magnet_reach` 4.0, `magnet_pull` 5.5, `magnet_seconds` 2.6, `spark_size` 1.15
- `biscuit_tower.gd`: `crumble_seconds` 0.95, `stand_seconds` 1.9, `patience_at_end` 0.55, `hurry_after` 70.0
- `card_flip.gd`: `show_miss` 1.0, `open_for` 8.0
- `laser_hop.gd`: `disc_sizes` Vector4(6.1, 6.9, 7.6, 9.7), `charge_seconds` 2.2, `tower_spin` 1.0
- `paper_pilots.gd`: `map_size` 2.1 (changed), `cruise_speed` 12.4 (changed), `slowest_speed` 8.8 (changed), `fastest_speed` 31.0 (changed), `height_is_fuel` 16.0 (changed), `steer_speed` 14.5 (changed), `climb_speed` 12.0 (changed), `dash_boost` 10.0 (changed), `roll_push` 15.0 (changed)
- `slipper_derby.gd`: `track_sizes` Vector4(1.08, 1.17, 1.26, 1.45), `half_widths` Vector4(2.0, 2.25, 2.45, 2.85), `bumper_bounce` 0.75, `bumper_least` 3.0, `top_speed` 9.2
- `sock_bop.gd`: `punch_reach` 1.65, `punch_lane` 0.6
- `trace_race.gd`: `speed_at_end` 1.5, `trail_seconds` 6.0, `trail_width` 0.36
- `rounds.gd`: `best_of_three` false

### 0.8.1

- `hot_core.gd`: `extra_fuse` 3.0, `homing` 1.1, `reflect_speed` 15.0
- `shelf_scramble.gd`: `crumble_after` 0.75, `grow_back` 1.3
- `toy_traffic.gd`: `parcel_every` 1.7, `big_every` 11.0, `big_grows` 1.6, `big_from` 2, `big_most` 6
- `brick_breach.gd`: `own_ball_is_safe` true
- `tumble_room.gd`: `spin_seconds` 1.3, `aim_seconds` 0.9, `pull_seconds` 2.4, `calm_seconds` 0.4 (together 5 s), `pull_from` 4.3, `pull_to` 7.4
- `big_catch.gd`: `cast_zone` 0.26, `cast_speed` 0.68, `perfect` 0.32, `big_chance` 0.55, `boot_chance` 0.3, `miss_wait` 1.1, `shake_strength` 0.026
- `memory_maze.gd`: `rest_seconds` 1.2, `forgive` 0.16

### 0.9.0

- `alien.gd`: `can_shove` is a switch a game sets, not a number
- `snack_stack.gd`: `recipe_length` 6 (one longer every round), `food_back` 1.2, `bomb_every` 2.6, `bomb_every_late` 1.3, `bomb_fall` 1.6, `bomb_radius` 1.9, `bomb_takes` 2, `bomb_aims` 0.55, `slow_per_layer` 0.012, `camera_out` 1.0
- `lava_carpet.gd`: `warning` 1.0, `loose_share` 0.5, `chase_speed` 2.9, `chase_wait` 5.0, `spout_every` 2.8, `spout_seconds` 0.7, `throw_up` 13.0
- `clone_audit.gd`: `game_seconds` 75, `clone_counts` Vector4(15, 17, 19, 22), `fewest_clones` 8, `catch_points` 3, `caught_costs` 1, `wrong_costs` 1, `wrong_stun` 0.5, `hidden_seconds` 2.2, `bell_every` 9.0, `hop_after` Vector2(0.3, 1.15)
- `one_putt.gd`: `aim_seconds` 7.5, `roll_limit` 11.0, `look_seconds` 2.6, `slowest` 4.0, `fastest` 23.0, `drag` 1.7, `drag_share` 0.33, `slope_pull` 15.0, `bounce` 0.8, `nudge` 3.6, `meter_speed` 0.52, `catch_speed` 12.0, `turn_speed` 1.7, `camera_near` 19.0, `camera_far` 29.0, `overview_seconds` 2.2. Changed one of the rolling numbers? Run `res://tests/putt_hints.tscn` and copy the hints, or the CPUs miss.
- `lights_out.gd`: `game_seconds` 120, `sneak_pace` 0.86, `carry_most` 3, `cookie_weight` 0.05, `take_seconds` 0.5, `jar_size` 8, `sleep_seconds` Vector2(2.0, 4.2), `turn_seconds` 1.7, `look_seconds` Vector2(1.5, 2.4), `grace` 0.16, `fake_share` 0.2, `slippery` 0.15

### 0.10.0

- `lobby.gd`: `countdown_seconds` 3.0, `press_seconds` 0.8, `camera_follow` 0.55, `door_seconds` 0.22

### 0.11.0

All numbers of the big board stand in `game/boards/great_bedroom.tres` (open it in the editor) or on the scene:

- `board_data.gd`: `start_coins` 10, `goal_price` 20, `last_sale` 2, `goals_for` Vector4(1, 2, 2, 4) (lights for 2, 3, 4 and 8 players), `gain` 3, `loss` 3, `duel_stake` 8, `hazard_bite` 8, `good_guess` 1, `award` 8, `pass_by` 1, `die` 10, `pockets` 3, `think_seconds` 10.0, `step_seconds` 0.21, `hot_rounds` 3, `goal_apart` 9
- `item_definition.gd` and `event_definition.gd`: price, strength and how often, for each of the 12 items and 8 events
- `trek_board.gd`: `round_seconds` 2.4, `spin_seconds` 1.5, `number_seconds` 1.0, `buy_seconds` 2.2, `land_seconds` 1.25, `event_seconds` 3.0, `use_seconds` 1.5, `done_seconds` 0.45, `award_seconds` 2.0, `launch_seconds` 7.0, `cpu_pace` 1.35, `hurry_pace` 2.0, `cpu_thinks` 0.8
- `camera_director.gd`: `close` 11.5, `normal` 15.0, `at_fork` 19.0, `everything` 43.0, `follow` 3.6
