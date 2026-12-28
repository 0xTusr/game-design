---
id: sound
title: Sound: buses, layered effects, ducking and music
use: Adding or changing a sound, the music, a volume, or hunting a sound problem in the browser
tags: [audio, sound, music, web, godot]
related: [game-feel, web-performance, godot-engineering]
updated: 2026-12-28
---
# Sound

## Use this when
A new thing needs a sound, a sound is too loud or gets lost, the music changes, or something is silent on one platform.

## How it is put together
- Buses (`game/default_bus_layout.tres`): Master, and under it Music, SFX, UI, Ambience. One slider each
  (`slider_row.gd`), kept in `Options` as `volume`, `music`, `effects`, `ui_sounds`, `ambience`.
- `sfx.gd` (autoload `Sfx`): `play(name, volume_db, pitch)`. `TABLE` gives every sound its bus, priority and how many
  at once. All 16 voices busy: the least important oldest one gives way. Takes (`VARIANTS`) never repeat.
- `tunes.gd` (autoload `Tunes`): looks at the scene twice a second and fades between `home`, `play` and `board`,
  with the room (`ambience.ogg`) under home and board. Silent headless, with `--bench` and while filming.
- Files: `python tools/audio/sfx.py` and `python tools/audio/music.py` (both use `tools/audio/synth.py`).

## Why volumes and never effects
In the browser Godot plays sounds as Web Audio *samples*. Samples follow bus volume and mute, but no bus effect works:
no compressor, sidechain or reverb. So ducking moves bus volumes in code (`Sfx.duck`), reverb is baked into the files,
and every platform sounds the same. Never add an effect to a bus. [ours, measured in headless Chrome]

## Ducking
Music and Ambience go down 5 to 9 dB within 40 ms and come back in 0.6 s, for the sounds in `Sfx.CRITICAL`
(count, go, win, trophy, turn, warn). Asking again during a duck only makes it longer, so it does not pump.

## A layered sound
1. Transient, 2 to 8 ms: a click of filtered noise. It starts at sample 0, so it lands on the frame of the hit stop.
2. Body: the weight, mostly a sine whose pitch drops, plus a struck thing (`wood`, `marimba`, `kalimba`, `modes`).
3. Tail: `room()`, the same sound off small-room walls, 80 to 300 ms.

The character is wooden and plastic toys on a bedroom floor. Never harsh, never 8-bit beeps.

## Adding one
1. A function in `tools/audio/sfx.py`, its name in `SOUNDS`; run the script.
2. `NAMES` and `TABLE` in `sfx.gd` (and `TUNED`, `VARIANTS`, `CRITICAL` if it is one).
3. `godot --headless --path game --import`, then `res://tests/sound_test.tscn`.
4. One line where it happens: `Sfx.play("name", -5.0)`, in the code that sees the change (so friends online hear it too).

## Loudness targets
| What | Target |
| --- | --- |
| Effects | peak -3 dBFS, loudest 100 ms about -12 dB (a long one peaks lower to stay there) |
| Small talk (tick, select, clack) | loudest 100 ms -17 to -19 dB |
| Music | -20 LUFS integrated |
| Room | -32 LUFS integrated |
| Above 8 kHz | never above 0.5 of full scale |

## Download size
Effects are imported as QOA (about a fifth of the wav), music is ogg at 40 kbit/s. Together about 1.2 MB; keep it under 1.6.

## In the browser
- Godot itself wakes the audio at the first click, key or tap. [measured with `document-user-activation-required`]
- Godot restarts a looping sample only after it ended (a gap each time round), so `boot.js` lets every sound longer
  than 15 s loop natively. **A new effect must stay under 15 s, a new loop over it.**
- `boot.js` also drops short sounds asked for before anybody clicked: they would all come out at once.
- The first time a track plays, the browser unpacks it in one go (about 0.1 s on this PC, during a scene change).

## Composing
Loops are drawn on a ring exactly as long as their bars (`Ring` in `music.py`): tails and echoes come in again at the
start, so there is no seam. Humanised by 6 ms and 12 %. The script prints the jump at the seam next to the usual jump.

## Not yet known
Nobody has listened to any of it. Numbers above are measured, taste is not.
