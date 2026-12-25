class_name FloorTrail
extends MeshInstance3D
## A glowing ribbon on the floor behind somebody, that fades away: where you ran in the last seconds.
## Give it a place every drawn frame with add(). Only a picture, every machine draws its own.

const STEP: float = 0.16  # metres between two points
const JUMP: float = 2.5  # further than this at once is no running: start again

var seconds: float = 5.0
var wide: float = 0.34
var color: Color = Color.WHITE

var _points: PackedVector3Array = []
var _ages: PackedFloat32Array = []
var _drawing := ImmediateMesh.new()


static func make(paint: Color, lasts: float, width: float = 0.34) -> FloorTrail:
	var trail := FloorTrail.new()
	trail.color = paint
	trail.seconds = lasts
	trail.wide = width
	return trail


func _ready() -> void:
	mesh = _drawing
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 100.0
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = paint


func clear() -> void:
	_points.clear()
	_ages.clear()


func add(at: Vector3, delta: float) -> void:
	for index: int in _ages.size():
		_ages[index] += delta
	while not _ages.is_empty() and _ages[0] > seconds:
		_ages.remove_at(0)
		_points.remove_at(0)
	if not _points.is_empty() and _points[_points.size() - 1].distance_to(at) > JUMP:
		clear()
	if _points.is_empty() or _points[_points.size() - 1].distance_to(at) > STEP:
		_points.append(at)
		_ages.append(0.0)
	_draw_ribbon(at)


func _draw_ribbon(head: Vector3) -> void:
	_drawing.clear_surfaces()
	var count: int = _points.size()
	if count < 3:
		return
	_drawing.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index: int in count:
		var before: Vector3 = _points[maxi(index - 1, 0)]
		var after: Vector3 = _points[index + 1] if index + 1 < count else head
		var way: Vector3 = (after - before) * Vector3(1.0, 0.0, 1.0)
		var aside: Vector3 = (way.normalized() if way.length() > 0.001 else Vector3.FORWARD).cross(Vector3.UP)
		var fresh: float = clampf(1.0 - _ages[index] / seconds, 0.0, 1.0)
		var shade := Color(color, color.a * fresh)
		for side: float in [-0.5, 0.5]:
			_drawing.surface_set_color(shade)
			_drawing.surface_add_vertex(_points[index] + aside * side * wide * (0.45 + 0.55 * fresh))
	_drawing.surface_end()
