class_name Brand
extends RefCounted
## The colours of Party Invaders, taken from the logo. Every button, panel and text gets its colour here, and every colour
## has one job. What each is for, and the rules: docs/design/12-brand.md. Player colours are Session.PALETTE.

# ---- the logo ------------------------------------------------------------------------------
const GOLD := Color("ffc93c")
const BLUE := Color("56b9f7")
const GREEN := Color("62cf7b")
const ORANGE := Color("ff914f")
const PINK := Color("ff8fbc")
const RED := Color("d03c4b")  # a little deeper than in the logo, so white letters can be read on it
const PURPLE := Color("7a5be0")  # the same
const INK := Color("2b2050")
const CREAM := Color("fff6e6")

# ---- jobs ----------------------------------------------------------------------------------
const GO := GOLD  # the one thing that starts the fun
const FRIENDS := BLUE  # everything online and with friends
const YES := GREEN  # done, agreed, keep playing, one more
const LEAVE := RED  # away from here, take away
const PICKED := PURPLE  # the one that is chosen, and what opens a choice
const CHOICE := Color("54469c")  # every ordinary button

# ---- surfaces ------------------------------------------------------------------------------
const PANEL := Color(0.169, 0.125, 0.314, 0.95)  # INK, hardly see-through, so it looks the same everywhere
const PLATE := Color(0.110, 0.071, 0.220, 0.80)  # small things over the game
const WELL := Color("1c1238")  # boxes to type in, prices
const SHADE := Color(0.110, 0.071, 0.220, 0.62)  # over the whole screen, behind a panel
const OUTLINE := Color("1c1238")  # round letters that stand on the picture

# ---- letters on dark -----------------------------------------------------------------------
const TITLE := Color("ffe08a")
const TEXT := Color.WHITE
const SOFT := Color("d9d2f3")
const GOOD := Color("9ff0a8")
const BAD := Color("ffa79d")


## Letters that can be read on this colour: ink on the bright ones, white on the deep ones.
static func on(color: Color) -> Color:
	return INK if contrast(INK, color) > contrast(TEXT, color) else TEXT


## The same colour in shade. Black would make gold and orange brown; turning towards red (or blue) keeps them fresh.
static func shade(color: Color, much: float = 0.3) -> Color:
	var hue: float = color.h * 360.0
	var goal: float = roundf(hue / 120.0) * 120.0  # red, green or blue, whichever is nearest
	return Color.from_hsv(fposmod(move_toward(hue, goal, 40.0 * much), 360.0) / 360.0, minf(color.s * (1.0 + 0.45 * much), 1.0), color.v * (1.0 - much), color.a)


## How well two colours can be told apart, 1 to 21 (WCAG). Small letters need 4.5, big ones and shapes 3.
static func contrast(one: Color, other: Color) -> float:
	var a: float = _light(one) + 0.05
	var b: float = _light(other) + 0.05
	return maxf(a, b) / minf(a, b)


static func _light(color: Color) -> float:
	var flat: Color = color.srgb_to_linear()
	return 0.2126 * flat.r + 0.7152 * flat.g + 0.0722 * flat.b
