---
id: game-feel
title: Game feel and juice for a tiny-alien party brawler
use: Making a move, hit or win feel better: shake, squash, timing, sound
tags: [game-feel, juice, controls, camera, audio, accessibility, godot]
related: [party-design, godot-engineering, environment-art, sound]
updated: 2026-12-22
---
# Game feel

## Use this when
Tuning `alien.gd`, adding feedback to a hit, jump, grab or fall, or building a new [[party-design]] minigame. For the sounds and music themselves: [[sound]].

Source tags: **[read]** page fetched (through a summarising fetch tool, so wording is not checked),
**[search]** search summary only, **[ours]** read from our code, **[judgement]** my own proposal, test it.

## Rules
1. Fix control first, then add juice. Excess juice wastes time and annoys. [read: [GameAnalytics](https://gamedeveloper.com/design/squeezing-more-juice-out-of-your-game-design-)]
2. Think in input, response, context. Attack and release time (to full speed, to stop) define the character of movement. [search: [Swink summaries](https://puccjogos.github.io/balanceamento-2017-1s/materiais/Caps12-13_Swink.pdf)]
3. Respond within about 100 ms; about 200 ms reads as sluggish. [search, secondary, not Swink's own text]
4. One event, many small channels: pose, particles, sound, camera, rumble. Each small, all on the same frame. [judgement, after [Juice It or Lose It](https://gdcvault.com/play/1016487/Juice-It-or-Lose), search]
5. Nijman's list: impact effects, hit reaction, knockback, camera lerp and kick, shake, hit pause, recoil, more bass, permanence (marks and debris stay). [read: [talk page](https://theengineeringofconsciousexperience.com/jan-willem-nijman-vlambeer-the-art-of-screenshake/), list comes from a viewer comment]
6. Kick the camera along or against the force of an event; random shake is for big impacts only. [read: [Nijman writeup](https://gamedeveloper.com/design/vlambeer-co-founder-shares-advice-on-building-better-action-games); "only" is judgement]
7. Ease everything; linear motion looks mechanical. [read: GameAnalytics]
8. Squash and stretch the picture, never the collision shape. [read: [Godot forum checklist](https://forum.godotengine.org/t/game-feel-checklist-for-godot-4-hit-stop-trauma-shake-coyote-time-and-more/145340)]
9. Forgive the player: coyote time and jump buffering. [read: [uhiyama-lab](https://uhiyama-lab.com/en/notes/godot/jump-feel-coyote-time-buffer/), [KidsCanCode](https://kidscancode.org/godot_recipes/4.x/2d/coyote_time/)]
10. Anticipation belongs before the hit lands: windup first, force on the contact pose. Keep it under 0.1 s for the attacker. [judgement]
11. Online, hitstop is visual only. `Engine.time_scale` freezes the whole host simulation and every player with it. [judgement]
12. Shake and flashes need an off switch or slider; vibration needs its own. [read: [XAG 117](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/117); search: Game Accessibility Guidelines]
13. No more than 3 flashes a second over a large area (20 to 25% of screen); saturated red is stricter. [read: [XAG 118](https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/118), [GAG](https://gameaccessibilityguidelines.com/avoid-flickering-images-and-repetitive-patterns/)]

## Numbers
| Thing | Start value | Basis |
| --- | --- | --- |
| Coyote time | 0.10 s (6 frames) | read |
| Jump buffer | 0.10 to 0.12 s | read |
| Variable jump | on early release multiply upward speed by 0.45 | judgement |
| Hitstop | 0.06 s; 0.10 s for a knock-out | read (0.06), judgement |
| Land squash | wide 1.3, tall 0.7, elastic return | read (2D sprite; use less in 3D) |
| Trauma decay | 0.8 to 1.5 per s, strength = trauma squared | read, ours |
| Trauma per event | shove 0.35, snowball 0.5, knock-out 0.7 | ours (0.35), judgement |
| Shake noise rate | about 15 noise cells per s | read (frequency 0.25 x 60 fps) |
| Sound pitch | random 0.92 to 1.08 | read |
| Rumble | shove weak 0.4, 0.10 s; knocked strong 0.8, 0.20 s | judgement |

Ours today [ours, measured in the smoke test]: top speed 6 m/s. A standing shove is 5 m/s plus 0.45 of your
running speed, 0.6 s stun: 3.1 m of travel on ice, on a rink 18 m across. A dive carries you 2.4 m.
The first version (11 m/s, 0.9 s stun, 13 m rink) was **too hard: the founder said so after one evening**.

## What made our actions feel physical [ours, 2026-12-22]
- **Speed is strength.** A fixed push feels canned; a push that grows with your run-up feels like yours.
- **The object obeys physics, the hands do not.** A loose battery is a real rigid body. A carried one is drawn on
  the alien's picture and closes the gap in about 0.1 s, so it never trails, also online.
- **One rule for everything loose:** a shove moves rivals, batteries and snowballs alike.
- **Pick up by touch.** Needing a button in range of a small thing felt like a fight with the controls.
- **Only the two aliens in a hit pause (0.06 s).** Never the whole game.
- **Feedback follows what is seen to change**, not the rule code, so friends online get the same sounds and dust.
- **Watch nine frames of a real match.** That showed a battery stacked on another that never counted; no test had.

## Godot 4 snippets
Forgiving, variable jump (inside `Alien`; needs a `jump_released` input, sent online too):
```gdscript
var _coyote: float = 0.0
var _buffer: float = 0.0

func _update_jump(delta: float, released: bool) -> void:
	_coyote = 0.1 if is_on_floor() else maxf(_coyote - delta, 0.0)
	_buffer = 0.12 if _want_jump else maxf(_buffer - delta, 0.0)
	if _buffer > 0.0 and _coyote > 0.0:
		velocity.y = JUMP_SPEED
		_buffer = 0.0
		_coyote = 0.0
	elif released and velocity.y > 0.0 and _state == State.NORMAL:
		velocity.y *= 0.45
```
Shake with a faster noise and a user scale:
```gdscript
var shake_scale: float = 1.0  # settings slider, 0 to 1

func _ready_noise() -> void:
	_noise.frequency = 0.25

func _shake_strength() -> float:
	return _trauma * _trauma * shake_scale
```
Rumble (local machine only; `device` is the alien's `input_player`):
```gdscript
func rumble(device: int, weak: float, strong: float, seconds: float) -> void:
	if rumble_enabled:
		Input.start_joy_vibration(device, weak, strong, seconds)
```
Signature and 0..1 motors: [read: [Input docs](https://docs.godotengine.org/en/stable/classes/class_input.html)].

## Cameras that do not tremble [ours, 2026-12-25]
- The physics runs 60 times a second, the picture up to 120. A camera moved in the physics steps, or one that follows `global_position` or anything else that only changes there, trembles. Follow `picture_position()` or work the place back with `Engine.get_physics_interpolation_fraction()`.
- A game only sets `_camera_home` (also `_camera_lean`, `_camera_roll`); `camera_hand.gd` places the camera after everything else, once a picture. Never add to `_camera.position` yourself: at 120 that counts twice.
- Glide with `Spring.smooth` or `Glide`, not with `lerp`: a lerp starts with a jerk.
- Measure: `godot --headless --path game --fixed-fps 120 res://tests/camera_probe.tscn` (a minute, must end `ALL PASSED`).

## Sound layering [judgement unless marked]
Each hit = a short click (timing) + a low thump (weight, "more bass" [read, rule 5]) + a squeaky alien voice
(comedy). Random pitch, 2 to 4 variants, limit voices per sound, duck music on knock-outs, and put music and
effects on separate buses with sliders. Every warning needs a sound and a picture.

## Gap list, ranked by value [ours]
Already there: acceleration tuning, rig squash and stretch, windup on shove, 0.07 s victim hitstop, lean,
loose-part springs, trauma shake, winner confetti, smooth per-frame visuals.
1. **Fixed 2026-12-22:** no audio. Now 18 short sounds made by `tools/audio/sfx.py`. No music yet.
2. **Fixed 2026-12-22:** **Online clients get no shake.** `was_shoved` is emitted only in `receive_shove` (host); puppets just copy
   the state. Trigger feedback from the state change to STUNNED in `apply_snapshot`.
3. **Fixed 2026-12-22:** **Shake is nearly invisible.** One shove gives 0.06 m offset for under 0.25 s, and the noise uses the
   default frequency (0.01), so it moves about 0.6 cells a second: a drift, not a shake.
4. **Partly fixed 2026-12-22** (attacker pause, recoil, burst added): **Hit timing.** Force applies on the press frame, the arms peak at 0.10 s. Delay force about 0.05 s or
   shorten the windup. Attacker gets no hitstop, no impact burst, no miss feedback.
5. **Fixed 2026-12-22** (`scripts/fx.gd`): **No impact or ground particles:** hit stars, landing and lunge dust, fall-off splash, ice trails.
6. **Fixed 2026-12-22:** **No coyote time, buffer or variable jump.** A press one frame early is dropped. Lunge and shove also
   lack a buffer: a press during cooldown or stun is lost.
7. **Fixed 2026-12-22:** **No rumble.**
8. **Fixed 2026-12-22** (`scripts/options.gd`): **No settings** for shake, rumble or volume (add them with items 1, 3 and 7).
9. **No camera kick or knock-out moment** (short push-in, name pop, sting when someone falls).
10. **No permanence:** nothing marks where things happened (skid marks, dropped sparks).
11. **Online input delay** is unmeasured: clients show host snapshots with no prediction. Measure press to
    motion against the 100 ms mark. See [[godot-engineering]].

## Sources
Linked inline. Not obtained: Swink's book itself, a transcript of either talk, a GDQuest page on hitstop.
[GDQuest coyote glossary](https://www.gdquest.com/library/glossary/coyote_time) [search].
[KidsCanCode shake](https://kidscancode.org/godot_recipes/4.x/2d/screen_shake/) [read; the fetch tool adapted its code to Godot 4].
Arena props that carry impact feedback: [[environment-art]].
