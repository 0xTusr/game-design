class_name RigShow
extends Node3D
## Dev only: drives alien rigs through every action without physics, for checking animation.
## After `--`: --act=idle|run|air|shove|lunge|hit|carry|ghost|win|lose|tour, --kind=0..3 (or all).

var _act: String = "tour"
var _rigs: Array[AlienRig] = []
var _time: float = 0.0
var _count: int = 0


func _ready() -> void:
	var only: int = -1
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--act="):
			_act = arg.substr(6)
		elif arg.begins_with("--kind="):
			only = int(arg.substr(7))
	Look.add_lighting(self)
	Look.add_box(self, Vector3(40.0, 1.0, 40.0), Vector3(0.0, -0.5, 0.0), Color(0.86, 0.66, 0.46))
	for index: int in 4:
		if only >= 0 and index != only:
			continue
		var holder := Node3D.new()
		add_child(holder)
		var rig := AlienRig.new()
		holder.add_child(rig)
		rig.set_kind(index)
		rig.set_color(Session.PALETTE[index])
		_rigs.append(rig)
	var camera := Camera3D.new()
	camera.fov = 26.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 3.2, 9.5), Vector3(0.0, 0.75, 0.0))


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
		var yaw: float = PI + 0.45  # toward the camera, turned a little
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
