class_name Phone
extends RefCounted
## What is different on a phone or tablet. Thumbs are in touch.gd, the picture in web_pace.gd (both also for browsers on a phone).
## Try the app's way on this PC: play.bat -- --phone [--notch=60], with --rendering-method gl_compatibility and --resolution 1560x720.

## Our own app, not the browser.
static var app: bool = not OS.has_feature("web") and (OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--phone"))
## Any phone or tablet: the app, or a browser that only knows fingers. Asked once, so it is right from the first moment.
static var here: bool = app or OS.has_feature("web") and str(JavaScriptBridge.eval("window.partyPhone ? 'yes' : ''", true)) == "yes"


## How much of the picture's left and right side the camera hole or the round corners take, in the units of the 1280 x 720 we draw in.
static func gaps(view: Viewport) -> Vector2:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--notch="):
			return Vector2(arg.substr(8).to_float(), 0.0)
	if not app or not OS.has_feature("mobile"):
		return Vector2.ZERO
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var screen: Vector2i = DisplayServer.window_get_size()
	if safe.size.x <= 0 or screen.x <= 0:
		return Vector2.ZERO
	var unit: float = view.get_visible_rect().size.x / float(screen.x)
	return Vector2(maxf(safe.position.x, 0.0), maxf(screen.x - safe.end.x, 0.0)) * unit


## The letters of a phone come up over the lower half of the screen: how far everything has to go up, so that a box whose
## lower edge is at `bottom` can still be seen. All in our own units.
static func lift(bottom: float, letters: float, high: float) -> float:
	return maxf(0.0, bottom + 14.0 - (high - letters)) if letters > 0.0 else 0.0
