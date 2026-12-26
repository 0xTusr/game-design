extends Node
## Autoload "Guard": the game would rather look worse, or stop, than work this PC hard.
##
## Hard limits, always on:
##   - never above 120 frames per second (checked every second, whatever other code does)
##   - at most 4 worker threads (project setting), so most of the processor always stays free
##   - more than 3 GB of memory in use means something is broken: stop
## Watched every 5 seconds on NVIDIA cards (through nvidia-smi, which comes with the driver):
##   - 78 degrees, or a graphics card over 85% busy for 15 seconds: one step calmer
##     (60 FPS, then low graphics, then 30 FPS)
##   - 84 degrees twice in a row, or 87 once: stop the game
## The card's own protection starts later than ours (89 on the RTX 4070 Laptop, off at 99).
## Everything it does is written to logs/performance.csv.

const CHECK_SECONDS: float = 5.0
const WARM: int = 78
const HOT: int = 84
const TOO_HOT: int = 87
const BUSY_PERCENT: int = 85
const BUSY_CHECKS: int = 3
const MAX_MEMORY: int = 3 * 1024 * 1024 * 1024
## Give a calmer step this many checks to cool the card before taking the next one.
const REST_CHECKS: int = 4
const LAST_STEP: int = 3

var step: int = 0
var temperature: int = -1  # -1: this card does not tell

var _clock: float = 0.0
var _second: float = 0.0
var _busy_checks: int = 0
var _hot_checks: int = 0
var _rest: int = 0
var _task: int = -1
var _answer: PackedInt32Array = PackedInt32Array()
var _can_ask: bool = true
var _stopping: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless" or OS.has_feature("movie"):
		set_process(false)
	if OS.has_feature("web") or OS.has_feature("macos") or Phone.app:
		_can_ask = false  # neither tells the temperature; the cap of 60 and the lighter picture do the work


func _process(delta: float) -> void:
	_second += delta
	if _second >= 1.0:
		_second = 0.0
		if Engine.max_fps <= 0 or Engine.max_fps > Perf.HIGH_FPS:
			Engine.max_fps = Perf.HIGH_FPS
		if OS.get_static_memory_usage() > MAX_MEMORY:
			_stop("it was using too much memory")
	_clock += delta
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _answer.size() == 2:
			judge(_answer[0], _answer[1])
		else:
			_can_ask = false  # no NVIDIA card or driver tool: the fixed limits still hold
	if _clock >= CHECK_SECONDS and _can_ask and _task < 0:
		_clock = 0.0
		_task = WorkerThreadPool.add_task(_ask_card)


## On a worker thread, because asking takes a moment.
func _ask_card() -> void:
	var output: Array = []
	_answer = PackedInt32Array()
	var code: int = OS.execute("nvidia-smi", ["--query-gpu=temperature.gpu,utilization.gpu", "--format=csv,noheader,nounits"], output)
	if code == 0 and not output.is_empty():
		var parts: PackedStringArray = (output[0] as String).strip_edges().get_slice("\n", 0).split(",")
		if parts.size() == 2 and parts[0].strip_edges().is_valid_int() and parts[1].strip_edges().is_valid_int():
			_answer = PackedInt32Array([parts[0].to_int(), parts[1].to_int()])


## Decide what to do with one reading (tests call this with made-up numbers).
func judge(degrees: int, busy: int) -> void:
	temperature = degrees
	_hot_checks = _hot_checks + 1 if degrees >= HOT else 0
	_busy_checks = _busy_checks + 1 if busy >= BUSY_PERCENT else 0
	_rest = maxi(_rest - 1, 0)
	if degrees >= TOO_HOT or _hot_checks >= 2:
		_stop("the graphics card reached %d degrees" % degrees)
	elif _rest == 0 and step < LAST_STEP and (degrees >= WARM or _busy_checks >= BUSY_CHECKS):
		step += 1
		_rest = REST_CHECKS
		_busy_checks = 0
		_calm_down("graphics card at %d degrees, %d%% busy" % [degrees, busy])


func _calm_down(why: String) -> void:
	match step:
		1:
			Perf.limit(Perf.SAFE_FPS)
		2:
			Look.quality = 0
			Look.apply_quality(get_viewport())
		3:
			Perf.limit(30)
	Perf.note("guard", "step %d of %d: %s" % [step, LAST_STEP, why])


func _stop(why: String) -> void:
	if _stopping:
		return
	_stopping = true
	Perf.note("guard", "stopped the game: " + why)
	if is_processing():  # not in tests
		Engine.max_fps = 5
		# Nothing is drawn while this message is open, so the card cools down right away.
		OS.alert("The game stopped to protect your PC: %s.\nLet it cool down for a few minutes." % why, "Party Invaders")
		get_tree().quit()
