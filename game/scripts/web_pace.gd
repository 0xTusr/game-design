class_name WebPace
extends RefCounted
## In the browser and in the app for phones: picks how fine the picture is, so that every PC gets the best one it can hold.
##
## It starts at a guess from the name of the graphics card, or where it ended last time. When pictures come late it
## goes one level down (Look.WEB_LEVELS); after a quiet while it tries one up again, and if that does not hold, it
## stays below for the rest of the session. The beat itself is kept by the page (game/web/boot.js, "Rhythm").

const WINDOW_SECONDS: float = 2.5
## This many pictures too late in a stretch of 2.5 s is a bad one.
const BAD_SHARE: float = 0.12
const BAD_WINDOWS: int = 2
## The last level is only for strong cards on a screen of more than Look.WEB_LINES lines (on others it is the same picture as
## the one below), and only after everything went well for a while (GOOD_WINDOWS).
const FINEST: int = 5
const GOOD_WINDOWS: int = 8
const WEAK_CARDS: String = "(?i)intel|uhd|iris|mali|adreno|powervr|radeon\\(tm\\) graphics|vega|geforce (gt|mx)"
## Where phones and tablets begin; it goes up by itself when there is room.
const PHONE: int = 1
const NO_CARD: String = "(?i)swiftshader|llvmpipe|basic render|software"

## Pictures a second the page aims for on this screen.
static var rate: float = 60.0
static var big_screen: bool = true
static var _work: float = 0.0
static var _best: int = FINEST
static var _bad: int = 0
static var _good: int = 0
## Below this we do not believe that the screen itself is so slow, until lowering the picture did not help.
static var _slowest: float = 58.0
## Pictures a second just before the last step down.
static var _before: float = 0.0


static func begin() -> void:
	Look.web_level = guess(RenderingServer.get_video_adapter_name() if Phone.app else str(JavaScriptBridge.eval("window.partyCard ? partyCard() : ''", true)))
	_best = FINEST if Look.web_level == FINEST - 1 else FINEST - 1
	if Options.picture == Options.Picture.AUTO and Options.web_level >= 0:
		Look.web_level = mini(Options.web_level, _best)
	for arg: String in OS.get_cmdline_user_args():  # only on this PC, for the tests
		if arg.begins_with("--level="):
			Look.web_level = clampi(int(arg.substr(8)), 0, FINEST)
			_best = Look.web_level
	follow_setting()


static func guess(card: String) -> int:
	if Phone.here:
		return PHONE  # its own screen is fine enough to hide it, and it stays cool
	if RegEx.create_from_string(NO_CARD).search(card) != null:
		return 0
	return 2 if RegEx.create_from_string(WEAK_CARDS).search(card) != null and not card.contains("Arc") else FINEST - 1


## The player's own choice in the settings wins.
static func follow_setting() -> void:
	if Options.picture == Options.Picture.SHARP:
		Look.web_level = FINEST
	elif Options.picture == Options.Picture.FAST:
		Look.web_level = 1
	Look.quality = 1 if Look.web_level > 0 else 0


## After every stretch of play. True when the level changed.
static func judge(fps: float, late: float) -> bool:
	var told: Variant = "" if Phone.app else JavaScriptBridge.eval("window.partyRhythm ? [partyRhythm.rate / partyRhythm.every, partyRhythm.work].join() : ''", true)
	var parts: PackedStringArray = str(told).split(",")
	if parts.size() == 2:
		rate = clampf(parts[0].to_float(), _slowest, 120.0)
		_work = parts[1].to_float()
	# A fast screen, and the game itself (not the picture) is what takes too long: a calmer beat, the same fine picture.
	if rate > 62.0 and _work > 700.0 / rate and is_bad(fps, late):
		JavaScriptBridge.eval("partyRhythm.most = 60", true)
		_bad = 0
		return false
	big_screen = DisplayServer.window_get_size().y > Look.WEB_LINES
	var next: int = weigh(Look.web_level, fps, late)
	if next == Look.web_level:
		return false
	Look.web_level = next
	Look.quality = 1 if next > 0 else 0
	Options.web_level = next
	Options.save()
	return true


static func is_bad(fps: float, late: float) -> bool:
	return late > BAD_SHARE or fps < rate * 0.88


## Forget what this session taught us (tests).
static func reset(best: int = FINEST) -> void:
	_best = best
	_bad = 0
	_good = 0
	_slowest = 58.0
	_before = 0.0
	rate = 60.0


## One level down after two bad stretches in a row, one up after eight good ones.
static func weigh(level: int, fps: float, late: float) -> int:
	if Options.picture != Options.Picture.AUTO:
		return level
	var bad: bool = is_bad(fps, late)
	_bad = _bad + 1 if bad else 0
	_good = 0 if bad else _good + 1
	if _bad >= BAD_WINDOWS and level > 0:
		_bad = 0
		if _before > 0.0 and (late <= BAD_SHARE or late > 0.95) and fps < _before * 1.05:
			# A coarser picture changed nothing, and all pictures take equally long: the screen or the browser itself is this slow.
			_slowest = fps
			rate = fps
			_before = 0.0
			_best = level + 1
			return level + 1
		_before = fps
		_best = level - 1
		return level - 1
	if not bad:
		_before = 0.0
	if _good >= GOOD_WINDOWS and level < _best and (level + 1 < FINEST or big_screen):
		_good = 0
		return level + 1
	return level


static func describe(viewport: Viewport) -> String:
	return "picture level %d of %d, %d lines   code %.1f ms" % [Look.web_level, Look.WEB_LEVELS.size() - 1,
			roundi(viewport.get_window().size.y * viewport.scaling_3d_scale), _work]
