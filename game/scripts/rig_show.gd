class_name RigShow
extends Node3D
## Dev only: drives alien rigs through every action without physics, for checking animation.
## `--close --into=FOLDER` saves big pictures of every alien in a hat and glasses: from the front, half turned and from the side.
## `--looks --into=FOLDER` saves a picture per alien with every hat (with `--glasses`: every pair of glasses) instead, front and side (`--kind=3`: only that one).
## After `--`: --act=idle|run|air|shove|lunge|hit|carry|ghost|win|lose|tour, --kind=0..7 (or all), --from=4 leaves the first four out, --back shows their backs, --hat=3 puts one on.

var _act: String = "tour"
var _rigs: Array[AlienRig] = []
var _time: float = 0.0
var _count: int = 0


func _ready() -> void:
	var only: int = -1
	var first: int = 0
	var hat: int = 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--act="):
			_act = arg.substr(6)
		elif arg.begins_with("--kind="):
			only = int(arg.substr(7))
		elif arg.begins_with("--from="):
			first = int(arg.substr(7))
		elif arg.begins_with("--hat="):
			hat = int(arg.substr(6))
	Look.add_lighting(self, "wardrobe")
	Look.add_box(self, Vector3(40.0, 1.0, 40.0), Vector3(0.0, -0.5, 0.0), Color(0.86, 0.66, 0.46))
	if OS.get_cmdline_user_args().has("--close"):
		_show_close()
		return
	if OS.get_cmdline_user_args().has("--looks"):
		_show_looks(OS.get_cmdline_user_args().has("--glasses"))
		return
	for index: int in AlienRig.KINDS.size():
		if index < first or (only >= 0 and index != only):
			continue
		var holder := Node3D.new()
		add_child(holder)
		var rig := AlienRig.new()
		holder.add_child(rig)
		rig.set_kind(index)
		rig.set_color(Session.PALETTE[index if only >= 0 else index - first])
		rig.set_hat(hat)
		_rigs.append(rig)
	var camera := Camera3D.new()
	camera.fov = 26.0 if only < 0 else 10.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 3.2, 9.5) * (1.0 if _rigs.size() < 5 else 1.5), Vector3(0.0, 0.75, 0.0))


func _physics_process(delta: float) -> void:
	_time += delta
	var act: String = _act
	if act == "tour":
		var acts: PackedStringArray = ["idle", "run", "air", "shove", "lunge", "hit", "carry", "win", "lose"]
		act = acts[mini(int(_time / 1.6), acts.size() - 1)]
	for index: int in _rigs.size():
		var rig: AlienRig = _rigs[index]
		var holder := rig.get_parent() as Node3D
		var home := Vector3((float(index) - float(_rigs.size() - 1) / 2.0) * 1.9, 0.0, 0.0)
		var yaw: float = (0.0 if OS.get_cmdline_user_args().has("--back") else PI) + 0.45  # toward the camera, turned a little
		var at: Vector3 = home
		var state: Alien.State = Alien.State.NORMAL
		var grounded: bool = true
		rig.mood = AlienRig.Mood.PLAY
		var beat: float = fposmod(_time, 1.6)
		match act:
			"run":
				var angle: float = _time * 5.0
				at = home + Vector3(cos(angle), 0.0, sin(angle) * 0.8) * 0.75
				yaw = atan2(sin(angle), -cos(angle) * 0.8)
			"air":
				at.y = maxf(7.5 * fposmod(_time, 0.8) - 12.0 * pow(fposmod(_time, 0.8), 2.0), 0.0)
				grounded = at.y <= 0.0
			"shove":
				if int(_time / 0.8) != _count and index == _rigs.size() - 1:
					_count = int(_time / 0.8)
					for other: AlienRig in _rigs:
						other.play_shove()
			"lunge":
				if beat < 0.18:
					state = Alien.State.LUNGING
				at = home + Vector3(0.0, 0.2 if beat < 0.18 else 0.0, minf(beat, 0.18) * 6.0 - 0.5)
				yaw = PI
			"hit":
				if beat < 0.9:
					state = Alien.State.STUNNED
				at.y = maxf(4.0 * beat - 12.0 * beat * beat, 0.0)
				grounded = at.y <= 0.0
			"ghost":
				state = Alien.State.GHOST
				at.y = 0.6
			"win":
				rig.mood = AlienRig.Mood.WIN
			"lose":
				rig.mood = AlienRig.Mood.LOSE
		holder.position = at
		holder.rotation.y = yaw
		rig.tick(delta, at, yaw, state, grounded, act == "carry")


## One picture per alien: every hat (or every pair of glasses) from the front, and below it from the side.
func _show_looks(glasses: bool) -> void:
	var into: String = "user://"
	var only: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--into="):
			into = arg.substr(7)
		elif arg.begins_with("--kind="):
			only = arg.substr(7)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 5.4
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 4.4, 9.0), Vector3(0.0, 2.55, 0.0))
	var count: int = (AlienGlasses.FILES.size() if glasses else AlienHat.FILES.size()) - 1
	for kind: int in AlienRig.KINDS.size():
		if not only.is_empty() and int(only) != kind:
			continue
		var rigs: Array[Node3D] = []
		for index: int in count * 2:
			var item: int = index % count
			var row: int = (item / 6) * 2 + index / count
			var holder := Node3D.new()
			add_child(holder)
			holder.position = Vector3((float(item % 6) - 2.5) * 1.6, 3.55 - 1.36 * float(row), 0.0)
			holder.rotation.y = PI + (0.3 if index < count else 1.45)
			var rig := AlienRig.new()
			holder.add_child(rig)
			rig.set_kind(kind)
			rig.set_color(Session.PALETTE[(kind * 3 + item) % Session.PALETTE.size()])
			if glasses:
				rig.set_glasses(item + 1)
				rig.set_hat(AlienHat.FILES.find("cap") if item % 3 == 2 else 0)
			else:
				rig.set_hat(item + 1)
			for step: int in 40:
				rig.tick(1.0 / 60.0, holder.position, holder.rotation.y, Alien.State.NORMAL, true, false)
			rigs.append(holder)
		for frame: int in 8:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [into, "glasses" if glasses else "hats", AlienRig.KINDS[kind]], 0.92)
		for holder: Node3D in rigs:
			holder.queue_free()
		await get_tree().process_frame
	get_tree().quit()


const COMBOS: PackedStringArray = [
	"crown round flower stars", "party stars bow hearts", "cap shades plunger sticks", "duck monocle egg cat",
	"cupcake hearts cone round", "cone cinema crown shades", "cup cat party monocle", "sock goggles cup cinema"]


func _show_close() -> void:
	var into: String = "user://"
	var bare: bool = OS.get_cmdline_user_args().has("--bare")
	var only: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--into="):
			into = arg.substr(7)
		elif arg.begins_with("--kinds="):
			only = arg.substr(8).split(",")
	var camera := Camera3D.new()
	camera.fov = 17.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.55, 6.6), Vector3(0.0, 0.80, 0.0))
	for kind: int in AlienRig.KINDS.size():
		if not only.is_empty() and not only.has(AlienRig.KINDS[kind]):
			continue
		for set_of: int in (1 if bare else 2):
			var made: Array[Node3D] = []
			for view: int in 3:
				var holder := Node3D.new()
				add_child(holder)
				holder.position = Vector3((float(view) - 1.0) * 1.42, 0.0, 0.0)
				holder.rotation.y = PI + ([0.0, 0.75, 2.6 if bare else 1.5] as Array[float])[view]
				var rig := AlienRig.new()
				holder.add_child(rig)
				rig.set_kind(kind)
				rig.set_color(Session.PALETTE[kind])
				if not bare:
					rig.set_hat(AlienHat.FILES.find(COMBOS[kind].get_slice(" ", set_of * 2)))
					rig.set_glasses(AlienGlasses.FILES.find(COMBOS[kind].get_slice(" ", set_of * 2 + 1)))
				for step: int in 40:
					rig.tick(1.0 / 60.0, holder.position, holder.rotation.y, Alien.State.NORMAL, true, false)
				made.append(holder)
			for frame: int in 8:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [into, AlienRig.KINDS[kind], "_bare" if bare else ("" if set_of == 0 else "_2")])
			for holder: Node3D in made:
				holder.queue_free()
			await get_tree().process_frame
	get_tree().quit()
