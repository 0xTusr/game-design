---
id: godot-engineering
title: Godot 4.7 engineering rules for this game
use: Writing GDScript, physics or tests, or hunting an engine bug
tags: [godot, gdscript, physics, patterns, testing, performance]
related: [netcode, game-feel, godot-rendering]
updated: 2026-12-25
---
## Use this when

Writing or reviewing GDScript, adding a minigame, touching physics, or hunting a bug that
only shows at some frame rates. Networking is in [[netcode]], feel in [[game-feel]], look in [[godot-rendering]].

## Rules

**Physics**
- Call `move_and_slide()` only from the physics step. `velocity` is metres per second; never multiply it by delta. [CharacterBody3D](https://docs.godotengine.org/en/stable/classes/class_characterbody3d.html)
- `is_on_floor()` describes the last `move_and_slide()`, not the current position. Same source.
- Use CharacterBody3D for players. Keep RigidBody3D for toys nobody steers; change one only through impulses or `_integrate_forces`, never by writing position or velocity every frame. [RigidBody3D](https://docs.godotengine.org/en/stable/classes/class_rigidbody3d.html)
- Rigid body contact signals need `contact_monitor` and `max_contacts_reported > 0`. Same source.

**Physics interpolation (on in `project.godot`)**
- Move interpolated nodes on physics ticks only (tweens too). After a teleport or spawn call `reset_physics_interpolation()`. [Interpolation](https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/using_physics_interpolation.html)
- A node moved in `_process` sets `physics_interpolation_mode = OFF` and reads its target with `get_global_transform_interpolated()`. `alien.gd` already does this for its visual.

**Code shape**
- Typed everywhere. Typed code also runs faster. Arrays cannot nest types. [Static typing](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/static_typing.html)
- `x as Foo` gives null on a mismatch. Use it when null is expected, otherwise check with `is` or assert. Same source.
- **An exported packed array starts as `PackedInt32Array()`, never as `[]`** (2026-12-25). With `= []` the editor plays fine, but the exported game reads an empty list from the `.tres`: on the big board nobody could walk. Only a test in a release build saw it (`run_net_flow.sh`), so new data files always get one step in there.
- Files snake_case, classes PascalCase, constants CONSTANT_CASE, signals past tense, private with `_`. Order: signals, enums, consts, exports, vars, onready, virtuals, methods. [Style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html)
- Scenes should work alone; the parent hands them what they need. Siblings talk through an ancestor. [Scene organisation](https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html)
- Autoload only a system that manages its own data (`Net`, `Perf`). For shared helpers use `static func` or `static var`. [Autoloads](https://docs.godotengine.org/en/stable/tutorials/best_practices/autoloads_versus_regular_nodes.html)
- Signals report what happened; call methods directly inside one feature. [Observer](https://gameprogrammingpatterns.com/observer.html)
- Tuning data that several scenes share can be a custom `Resource` saved as `.tres`. A loaded resource is shared by all users, so `duplicate()` before changing one instance. [Resources](https://docs.godotengine.org/en/stable/tutorials/scripting/resources.html)
- Read input through actions. Poll held movement; poll `is_action_just_pressed` in the same loop that consumes it. [Input](https://docs.godotengine.org/en/stable/tutorials/inputs/inputevent.html)

**Performance**
- Profile first, fix the biggest cost, measure again; check CPU and GPU. [Optimisation](https://docs.godotengine.org/en/stable/tutorials/performance/general_optimization.html)
- For 4 players and a few props, script cost is unlikely to matter. Do not allocate meshes or materials per frame.
- **`as` binds looser than `and`, `<` and `==`** (2026-12-25). `a and b as int < c` does not mean what it says: a swap of 8 tiles turned 54. Put the value in a typed variable first, then compare.
- **A test presses real buttons, so whatever reaches outside this PC checks `Options.use_file` first** (2026-12-25). A smoke test pressed Multiplayer, that opened a real lobby, and the real router let the port in (closed again the same hour). `FrontDoor._ask_router` now refuses in a test.
- **Tests must not know how fast things walk.** When the board got four times slower, tests with fixed waits broke. Wait for the thing itself ("has arrived"), with a limit.

## Recipes

**Which pattern fits where**

| Pattern | Verdict for this game |
| --- | --- |
| [State](https://gameprogrammingpatterns.com/state.html) | Keep the enum plus `match` in `Alien`. Move to state nodes only if states grow their own data or are reused; [GDQuest](https://www.gdquest.com/library/pattern_finite_state_machine) also prefers the single variable. |
| [Command](https://gameprogrammingpatterns.com/command.html) | Worth adding for netcode: one `PlayerCommand {seq, move, buttons}` fed by keyboard, bot or network. |
| [Observer](https://gameprogrammingpatterns.com/observer.html) | Already signals. Do not rely on listener order. |
| [Object Pool](https://gameprogrammingpatterns.com/object-pool.html) | Not needed yet. Consider for snowballs or effects if the profiler shows spikes; reset every field on reuse. |
| [Game Loop](https://gameprogrammingpatterns.com/game-loop.html) | The engine provides the fixed step. Rules go in `_physics_process`, pictures in `_process`. |
| [Update Method](https://gameprogrammingpatterns.com/update-method.html) | Order matters: resolve hits after everyone has acted (below). |

**Hits that are fair to all seats.** Aliens update in tree order, so an immediate stun lets the
earlier seat cancel the later one's shove. Defer the hit to the end of the step:

```gdscript
other.receive_shove.call_deferred(away * SHOVE_IMPULSE)  # in shove() and the lunge hit
```
A test that calls `shove()` directly must then `await` one physics frame before checking.
Tried on a copy of the project: both players get stunned, and the smoke test passes with that await.

**Headless testing** ([command line](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html))
- `godot --headless --path game --import` after adding scripts or scenes, then run a test scene (see `AGENTS.md`).
- `--script x.gd --check-only` parses one file. `--quit-after N` stops a hung run. `--fixed-fps 60` removes real-time pacing.
- Test a scene, not a `--script`, when autoloads are needed.
- Wait with `await get_tree().physics_frame`; for network waits poll a condition with a timeout, as `net_test.gd` does.
- Headless draws nothing, so it cannot catch visual jitter. Check that by eye at a low tick rate such as 10.

## Traps

**Godot 3 habits** ([upgrade guide](https://docs.godotengine.org/en/stable/tutorials/migrating/upgrading_to_godot_4.html); rows 1 to 3 are from general knowledge)

| Godot 3 | Godot 4 |
| --- | --- |
| `velocity = move_and_slide(velocity, Vector3.UP)` | set `velocity`, then `move_and_slide()` |
| `yield(...)`, `export`, `onready`, `setget` | `await`, `@export`, `@onready`, `set`/`get` blocks |
| `remote`, `master`, `puppet` | `@rpc(...)` |
| `instance()` | `instantiate()` |
| `connect("x", self, "_f")` | `x.connect(_f)` |
| `KinematicBody`, `Spatial` | `CharacterBody3D`, `Node3D` |

**Common 4.x mistakes**
- Changing a shared resource (material, shape) and seeing every instance change.
- Signal arguments are not type checked on `emit`. [Signals](https://docs.godotengine.org/en/stable/getting_started/step_by_step/signals.html)
- `NaN` passes through `limit_length()`; test `is_finite()` on anything from outside.
- `multiplayer_peer = null` makes `get_unique_id()` error (checked on 4.7.2).
- `add_collision_exception_with()` is counted by Jolt: add it twice and one remove is not enough. Only call it on a change.
- A countdown that uses "below 0" for "not started" must stop at 0, or it switches itself off at the end (Slipper Derby).
- `change_scene_to_file()` twice in one go: after the first the old scene has left the tree and `get_tree()` is null.
- `ui_accept` and `ui_cancel` have **no controller button** by default (4.7.2), and the menu directions only listen to controller 1. `PlayerInput._open_menus_to_pads()` fixes both. Found by the founder, not by our tests: test menus with a pad too.
- Removing items from an array while looping over it skips entries; loop over `duplicate()`.

**Tests that lie** (all happened here)
- Random maps make a test pass or fail by luck. Look for a map that fits, then test; repeat the run a few times.
- Test with two aliens and one of them out: the game is over at once and the other one is frozen.
- `-- --part=1` and `-- --part=2` split the smoke test into halves that can run side by side.

## Our code: gaps

Line numbers as read on 2026-12-22; files were being edited at the time, so match by function name.

Good: typed throughout with the warning set to error; one `Alien` class for local, remote and
bot control; `Minigame` base class with small override hooks; signals for shove, fall and grab;
alien visual correctly separated from the physics body; `queue_action` flags survive until the next tick.

| Where | Gap |
| --- | --- |
| `alien.gd` `shove()` ~208, lunge hit ~323 | **Fixed 2026-12-22:** Simultaneous shoves: only the later seat gets stunned (reproduced). Seat 0, the host, wins. |
| `menu.gd:88` | **Fixed 2026-12-22:** `reset_points()` runs only for CPU games. Host, join and local carry old totals, and clients can disagree with the host. |
| `battery_thieves.gd:152` | Siren moved in `_process` from the physics position while interpolation is on. Set its mode OFF and use the interpolated transform. |
| `slick_rink.gd` ~276, ~125 | New or re-shown snowball placed without `reset_physics_interpolation()`; may streak for a tick (not seen, headless). |
| `battery_thieves.gd` `_sync_nodes` | Empty `if is_authority(): pass` left over. |
| `net.gd` `leave()` | Assigns a null peer; `OfflineMultiplayerPeer.new()` is safer. |

## Sources

Linked inline. Also: [godot-demo-projects, networking](https://github.com/godotengine/godot-demo-projects/tree/master/networking)
(`multiplayer_bomber` is the closest reference; only the list of demos was read, not their code).
