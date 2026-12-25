class_name RigShow
extends Node3D
## Dev only: drives alien rigs through every action without physics, for checking animation.
## `--hats --into=FOLDER` saves a picture of every hat on every alien instead.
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
	Look.add_lighting(self)
	Look.add_box(self, Vector3(40.0, 1.0, 40.0), Vector3(0.0, -0.5, 0.0), Color(0.86, 0.66, 0.46))
	if OS.get_cmdline_user_args().has("--hats"):
		_show_hats()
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


func _show_hats() -> void:
	var into: String = "user://"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--into="):
			into = arg.substr(7)
	var half: int = AlienHat.FILES.size() / 2
	for hat: int in range(1, AlienHat.FILES.size()):
		for kind: int in AlienRig.KINDS.size():
			var holder := Node3D.new()
			add_child(holder)
			holder.position = Vector3((float((hat - 1) % half) - float(half - 1) / 2.0) * 1.9, 0.0, float(kind) * 1.9 + (0.0 if hat <= half else 100.0))
			holder.rotation.y = PI + 0.35 * (1.0 if kind % 2 == 0 else -1.0)
			var rig := AlienRig.new()
			holder.add_child(rig)
			rig.set_kind(kind)
			rig.set_color(Session.PALETTE[(kind + hat) % Session.PALETTE.size()])
			rig.set_hat(hat)
			for step: int in 30:
				rig.tick(1.0 / 60.0, holder.position, holder.rotation.y, Alien.State.NORMAL, true, false)
	var camera := Camera3D.new()
	camera.fov = 34.0
	add_child(camera)
	Look.add_box(self, Vector3(40.0, 1.0, 40.0), Vector3(0.0, -0.5, 100.0), Color(0.86, 0.66, 0.46))
	for side: int in 2:
		camera.look_at_from_position(Vector3(0.0, 16.0, 23.0 + 100.0 * side), Vector3(0.0, 0.6, 6.4 + 100.0 * side))
		for frame: int in 20:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/hats_%d.jpg" % [into, side + 1], 0.92)
	get_tree().quit()
