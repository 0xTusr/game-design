# A friend's list of 2026-12-25: menu, hats, glasses

Built on 2026-12-25, waiting for the founder's word to release. Queued by the founder after 0.12.1 and the itch.io page. The founder's mail stopped in the middle of the last sentence (marked below).
Look at the menu, the rig and the Wardrobe (their "Customization Hub") before changing anything. Keep it modular, and give every offset and animation
value an `@export` or a Resource per alien, so the fit can be tuned in Godot.

**1. The aliens in the main menu**
- [x] They bounce one after the other (an own phase per alien), not all at once
- [x] Lower and calmer bounces
- [x] Smooth loops: gentle easing, soft blending between movements

**2. Hats that fit everybody**
- [x] Every hat on every playable alien, in the Wardrobe
- [x] No more one place for all heads: position, rotation and scale per alien (a socket on the head or a Resource), so no hat floats or cuts through

**3. New: glasses**
- [x] A Glasses choice in the Wardrobe, with "None", in our bright toy style
- [x] Fitted per alien to the eyes: position, rotation and scale, close to the face
- [x] The chosen glasses are kept, next to the body/alien, ... (**the text ends here**). Our reading until the founder says otherwise: next to alien, colour and hat, everywhere:
  saved for the next time, seen by friends online, in the lobby, in every minigame and on the boards

**Where to tune it in Godot**
- How a hat and glasses sit on one alien: `game/assets/characters/fit/<alien>.tres` (`AlienFit`: position, rotation, scale, and extra height or size for a single hat)
- The menu: the group "Showing off" on the root of `game/scenes/menu.tscn` (time between two aliens, length, rest, hops, height, turn, ease)
- Look at everybody at once: `rig_show`, see `knowledge/toy-sculpting.md`

A hat still replaces what the four medieval aliens wear on their head; with the fitted hats that looks right on all of them.
