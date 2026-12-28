extends Node
## Autoload "Perf": keeps the frame rate steady and writes down every drop.
##
## Cap: 120 FPS when the monitor can show it, otherwise 60. If a machine cannot hold 120
## (two bad 5-second stretches in a row) the cap goes to a constant 60 for the session.
## The cap is never above 120, from the first frame on (project setting run/max_fps), and drops to
## 20 while the window is in the background, so the GPU and CPU rest (60 when playing online,
## because a host at 20 would send friends their updates in clumps).
## Log: logs/performance.csv next to the project (user:// in an exported build).
## F3 shows the frame rate on screen.

const HIGH_FPS: int = 120
const SAFE_FPS: int = 60
const BACKGROUND_FPS: int = 20
const WINDOW_SECONDS: float = 5.0
## Loading and first-time shader work is logged, but never counts against the cap.
const SETTLE_SECONDS: float = 3.0
## A frame is late when it takes this much longer than its share of time.
const LATE_FACTOR: float = 1.5
const BAD_WINDOW_SHARE: float = 0.05
const MAX_HITCH_ROWS: int = 200

var target_fps: int = HIGH_FPS
## Lowered by the Guard when the PC gets warm; nothing goes above it again this session.
var ceiling: int = HIGH_FPS

var _active: bool = true
var _scene_name: String = ""
var _scene_time: float = 0.0
var _last_tick: int = 0
var _frames: int = 0
var _late: int = 0
var _worst: float = 0.0
var _elapsed: float = 0.0
var _bad_windows: int = 0
var _hitch_rows: int = 0
const USUAL_STEPS: int = 8
var _heavy: int = 0
var _breath: int = 0
var _since_breath: float = 0.0
var _path: String = ""
var _label: Label
var _refresh: float = 0.0
var _gave_up: bool = false
var _benchmark: bool = false
var _in_front: bool = true
var _letters: FontFile  # kept, so the fallback is not forgotten


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bring_symbols()
	# Nothing to pace or measure in tests (no screen) or while recording a movie.
	_active = DisplayServer.get_name() != "headless" and not OS.has_feature("movie")
	if not _active:
		set_process(false)
		return
	if OS.get_cmdline_user_args().has("--bench"):
		_run_benchmark()
		return
	if OS.has_feature("macos"):  # a MacBook never tells how warm it is, and some have no fan: always 60
		ceiling = SAFE_FPS
	if Phone.app:  # no fan at all: never above 60, and the picture follows what this phone can hold
		ceiling = SAFE_FPS
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		set_target(SAFE_FPS)
		WebPace.begin()
		get_tree().root.size_changed.connect(func() -> void: Look.apply_quality(get_tree().root))
		_open_log()
		_write("start", "%s | %s | cap %d" % [RenderingServer.get_video_adapter_name(), OS.get_model_name(), target_fps], 0.0)
		_build_label()
		return
	_follow_screen()
	if OS.has_feature("web"):  # the page keeps the beat (game/web/boot.js), WebPace the level of the picture
		WebPace.begin()
		get_tree().root.size_changed.connect(func() -> void:
			Look.apply_quality(get_tree().root))
		_build_label()
		return
	# Mailbox: no tearing, and unlike plain V-Sync a 144 Hz screen does not fight a 120 cap.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if OS.has_feature("macos") else DisplayServer.VSYNC_MAILBOX)
	# The 3D picture is limited on big screens, so tell it when the window changes size.
	get_tree().root.size_changed.connect(func() -> void: Look.apply_quality(get_tree().root))
	_open_log()
	_write("start", "%s | %s | screen %.0f Hz | cap %d" % [
			RenderingServer.get_video_adapter_name(), OS.get_processor_name(), _refresh, target_fps], 0.0)
	_build_label()


## Symbols like the dots for your lives and the shapes of the players (Marks) are our own on every machine, so they look the same.
func _bring_symbols() -> void:
	_letters = load("res://assets/fonts/Fredoka.ttf")
	_letters.fallbacks = [load("res://assets/fonts/symbols.ttf") as Font]
	# Bold words in a text with [b] have a font of their own, made from ours before this.
	for called: String in ["bold_font", "italics_font", "bold_italics_font"]:
		var made := ThemeDB.get_default_theme().get_font(called, "RichTextLabel") as FontVariation
		if made != null:
			made.fallbacks = _letters.fallbacks


## Speed test: `--bench` runs one scene at the normal 120 cap and reports how much work each
## frame was for the GPU, on high and on low graphics. The cap stays on, so it never overworks the PC.
func _run_benchmark() -> void:
	_benchmark = true
	set_process(false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = HIGH_FPS
	var view: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	await get_tree().create_timer(6.0).timeout
	for level: int in [1, 0]:
		Look.quality = level
		Look.apply_quality(get_viewport())
		await get_tree().create_timer(0.7).timeout
		var gpu: float = 0.0
		var count: int = 0
		var worst: float = 0.0
		var from: int = Time.get_ticks_usec()
		var last: int = from
		while last - from < 4000000:
			await get_tree().process_frame
			var now: int = Time.get_ticks_usec()
			worst = maxf(worst, float(now - last) / 1000.0)
			last = now
			count += 1
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view)
		print("BENCH %s %s: %.0f FPS (cap 120), GPU busy %.1f of every 8.3 ms, worst frame %.1f ms" % [
				get_tree().current_scene.name, "high" if level == 1 else "low",
				float(count) / (float(last - from) / 1000000.0), gpu / count, worst])
	get_tree().quit()


## The cap follows whichever monitor the window is on.
func _follow_screen() -> void:
	if OS.has_feature("web"):
		# The page keeps the beat, at most 84 (game/web/boot.js). A second cap close to it waits by asking for the time thousands of
		# times and then misses the screen's beat, so here only the 120 that nothing ever goes above.
		if _refresh == 0.0:
			_refresh = 60.0
			set_target(HIGH_FPS)
		return
	var refresh: float = DisplayServer.screen_get_refresh_rate(DisplayServer.window_get_current_screen())
	if is_equal_approx(refresh, _refresh):
		return
	var moved: bool = _refresh != 0.0
	_refresh = refresh
	# -1 means the system would not say; then assume the common 60 Hz.
	set_target(HIGH_FPS if refresh >= HIGH_FPS - 2.0 and not _gave_up else SAFE_FPS)
	if moved:
		_write("cap", "window moved to a %.0f Hz screen, cap %d" % [refresh, target_fps], 0.0)


func set_target(fps: int) -> void:
	target_fps = mini(fps, ceiling)
	_apply_cap()


func _apply_cap() -> void:
	var background: int = BACKGROUND_FPS if Net.mode == Net.Mode.LOCAL else SAFE_FPS
	Engine.max_fps = target_fps if _in_front else mini(background, target_fps)


## A lower cap for the rest of the session.
func limit(fps: int) -> void:
	ceiling = mini(ceiling, fps)
	set_target(target_fps)


## Let other parts of the game write to the same log.
func note(event: String, detail: String) -> void:
	if not _path.is_empty():
		_write(event, detail, 0.0)


## Nobody is looking: idle along.
func _notification(what: int) -> void:
	if not _active or _benchmark:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_in_front = false
		_apply_cap()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_in_front = true
		_apply_cap()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and (key.keycode == KEY_F11 or key.keycode == KEY_ENTER and key.alt_pressed):
		Options.fullscreen = not Options.fullscreen
		Options.save()
		get_viewport().set_input_as_handled()
	if _label != null and key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		_label.visible = not _label.visible


## A slow computer has to work out as many steps of the world as went by since the last picture. After one hitch that can be four at once,
## which takes so long that the next picture needs four again: it stays at half the speed for ever, though it could do better.
## So after a few such pictures in a row we do only two steps, for a moment. That costs a tenth of a second of the game and frees it.
func _take_a_breath(ms: float) -> void:
	_since_breath += ms / 1000.0
	if _breath > 0:
		_breath -= 1
		if _breath == 0:
			Engine.max_physics_steps_per_frame = USUAL_STEPS
		return
	_heavy = _heavy + 1 if ms > 45.0 else 0
	if _heavy >= 5 and _since_breath > 1.5:
		_heavy = 0
		_since_breath = 0.0
		_breath = 4
		Engine.max_physics_steps_per_frame = 2


func _process(_delta: float) -> void:
	if OS.has_feature("web"):
		Options.follow_window()  # the page goes full screen at the first click, and Esc ends it, both without asking us
	var now: int = Time.get_ticks_usec()
	var ms: float = float(now - _last_tick) / 1000.0
	var first: bool = _last_tick == 0
	_last_tick = now
	if first:
		return
	if OS.has_feature("web") or Phone.app:
		_take_a_breath(ms)
	var scene: Node = get_tree().current_scene
	var scene_name: String = scene.name if scene != null else "loading"
	if scene_name != _scene_name:
		_scene_name = scene_name
		_scene_time = 0.0
		_reset_window()
	_scene_time += ms / 1000.0
	var budget: float = 1000.0 / (WebPace.rate if OS.has_feature("web") or Phone.app else float(target_fps))
	var late: bool = ms > budget * LATE_FACTOR
	if late and _in_front and ms > 1000.0 / 30.0 and _hitch_rows < MAX_HITCH_ROWS:
		_hitch_rows += 1
		_write("loading" if _scene_time < SETTLE_SECONDS else "hitch", "one frame took %.0f ms" % ms, ms)
	if _scene_time < SETTLE_SECONDS or not (_in_front if Phone.app else DisplayServer.window_is_focused()):
		_reset_window()
		return
	_frames += 1
	_late += int(late)
	_worst = maxf(_worst, ms)
	_elapsed += ms / 1000.0
	if _elapsed >= (WebPace.WINDOW_SECONDS if OS.has_feature("web") or Phone.app else WINDOW_SECONDS):
		_close_window()


func _close_window() -> void:
	var fps: float = float(_frames) / _elapsed
	var share: float = float(_late) / float(_frames)
	if _label != null:
		_label.text = "%.0f FPS  (cap %d)   worst frame %.1f ms   late %.1f%%" % [fps, target_fps, _worst, share * 100.0]
		if Guard.temperature >= 0:
			_label.text += "   graphics card %d C" % Guard.temperature
	if OS.has_feature("web") or Phone.app:
		if WebPace.judge(fps, share):
			Look.apply_quality(get_viewport())
			note("picture", "%.0f fps, now %s" % [fps, WebPace.describe(get_viewport())])
		if _label != null:
			_label.text += "   " + WebPace.describe(get_viewport())
		_reset_window()
		return
	if _late > 0:
		_write("drop", "%.0f fps average, %d of %d frames late" % [fps, _late, _frames], _worst)
	_bad_windows = _bad_windows + 1 if share > BAD_WINDOW_SHARE else 0
	if _bad_windows >= 2 and target_fps > SAFE_FPS:
		_gave_up = true
		set_target(SAFE_FPS)
		_bad_windows = 0
		_write("cap", "could not hold %d, now a constant %d" % [HIGH_FPS, SAFE_FPS], _worst)
	elif _bad_windows >= 3 and Look.quality > 0:
		Look.quality = 0
		Look.apply_quality(get_viewport())
		_bad_windows = 0
		_write("quality", "could not hold %d, switched to low graphics" % SAFE_FPS, _worst)
	_reset_window()
	_follow_screen()


func _reset_window() -> void:
	_frames = 0
	_late = 0
	_worst = 0.0
	_elapsed = 0.0


func _open_log() -> void:
	var folder: String = "user://logs"
	if OS.has_feature("editor"):  # running from the project, not an exported game
		folder = ProjectSettings.globalize_path("res://").path_join("../logs").simplify_path()
	DirAccess.make_dir_recursive_absolute(folder)
	_path = folder.path_join("performance.csv")
	if not FileAccess.file_exists(_path):
		var file := FileAccess.open(_path, FileAccess.WRITE)
		if file != null:
			file.store_csv_line(["time", "event", "scene", "cap", "worst_ms", "detail"])


func _write(event: String, detail: String, worst: float) -> void:
	if _path.is_empty():
		return
	var file := FileAccess.open(_path, FileAccess.READ_WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_csv_line([Time.get_datetime_string_from_system(), event, _scene_name, str(target_fps), "%.1f" % worst, detail])


func _build_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 10)
	_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_constant_override("outline_size", 5)
	_label.add_theme_color_override("font_outline_color", Brand.OUTLINE)
	_label.text = "measuring..."
	_label.visible = false
	layer.add_child(_label)
	Phone.keep_clear(_label)
