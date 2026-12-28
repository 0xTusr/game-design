class_name Phone
extends RefCounted
## What is different on a phone or tablet. Thumbs are in touch.gd, the picture in web_pace.gd (both also for browsers on a phone).
## Try the app's way on this PC: play.bat -- --phone [--notch=60], with --rendering-method gl_compatibility and --resolution 1560x720.

## Our own app, not the browser.
static var app: bool = not OS.has_feature("web") and (OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--phone"))
## Any phone or tablet: the app, or a browser that only knows fingers. Asked once, so it is right from the first moment.
static var here: bool = app or OS.has_feature("web") and str(JavaScriptBridge.eval("window.partyPhone ? 'yes' : ''", true)) == "yes"


## The corner for the pause button, while somebody plays with thumbs.
const PAUSE_ROOM: float = 72.0

static var _edges: Vector2 = Vector2.ZERO


## How much of the picture's left and right side the camera hole or the round corners take, in the units of the 1280 x 720 we draw in.
static func gaps(_view: Viewport) -> Vector2:
	return _edges


## Asked once a second by Touch. True when it is different from last time.
static func look_at_edges(view: Viewport) -> bool:
	var now: Vector2 = _measure(view)
	var other: bool = not now.is_equal_approx(_edges)
	_edges = now
	return other


static func _measure(view: Viewport) -> Vector2:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--notch="):
			return Vector2(arg.substr(8).to_float(), 0.0)
	var wide: float = view.get_visible_rect().size.x
	if OS.has_feature("web"):  # boot.js measures it: "left,right" as a part of the width of the page
		if not here:
			return Vector2.ZERO
		var said: PackedStringArray = str(JavaScriptBridge.eval("window.partyEdges ? window.partyEdges() : '0,0'", true)).split(",")
		return Vector2(said[0].to_float(), said[1].to_float()) * wide if said.size() == 2 else Vector2.ZERO
	if not app or not OS.has_feature("mobile"):
		return Vector2.ZERO
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var screen: Vector2i = DisplayServer.window_get_size()
	if safe.size.x <= 0 or screen.x <= 0:
		return Vector2.ZERO
	return Vector2(maxf(safe.position.x, 0.0), maxf(screen.x - safe.end.x, 0.0)) * wide / float(screen.x)


## Anything that sits at the left or right side of the screen: it moves in by what the camera hole takes, and out of the corner of the
## pause button while somebody plays with thumbs. Call it once, after the thing has its place.
static func keep_clear(thing: Control) -> void:
	var home := Vector2(thing.offset_left, thing.offset_right)
	var move := func() -> void:
		var left: bool = is_zero_approx(thing.anchor_left)
		var right: bool = is_equal_approx(thing.anchor_right, 1.0)
		var room: float = PAUSE_ROOM if Touch.on and right and not left and is_zero_approx(thing.anchor_top) else 0.0
		var by := Vector2(_edges.x if left else 0.0, -(_edges.y + room) if right else 0.0)
		if left and not right:
			by.y = by.x  # it moves as a whole
		elif right and not left:
			by.x = by.y
		thing.offset_left = home.x + by.x
		thing.offset_right = home.y + by.y
	move.call()
	Touch.edges_changed.connect(move)
	Touch.changed.connect(move)
	thing.tree_exiting.connect(func() -> void:
		if Touch.edges_changed.is_connected(move):
			Touch.edges_changed.disconnect(move)
			Touch.changed.disconnect(move))


## The letters of a phone come up over the lower half of the screen: how far everything has to go up, so that a box whose
## lower edge is at `bottom` can still be seen. All in our own units.
static func lift(bottom: float, letters: float, high: float) -> float:
	return maxf(0.0, bottom + 14.0 - (high - letters)) if letters > 0.0 else 0.0
