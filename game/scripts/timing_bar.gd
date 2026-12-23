class_name TimingBar
extends Node3D
## A bar over somebody's head with a marker running back and forth: press while it is in the lit zone.
## Also used as a power meter (no zone, the bar fills up to the marker). It always faces the camera.

const WIDTH: float = 2.2
const HEIGHT: float = 0.34

var _back: MeshInstance3D
var _zone: MeshInstance3D
var _heart: MeshInstance3D
var _marker: MeshInstance3D
var _pips: Label3D


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var frame: MeshInstance3D = _quad(Vector2(WIDTH + 0.16, HEIGHT + 0.16), Color("1d1536"), 10)
	frame.name = "Frame"
	_back = _quad(Vector2(WIDTH, HEIGHT), Color("4a3f7c"), 11)
	_zone = _quad(Vector2(1.0, HEIGHT), Color("6fe07a"), 12)
	_heart = _quad(Vector2(1.0, HEIGHT), Color("fff2a0"), 13)
	_marker = _quad(Vector2(0.10, HEIGHT + 0.24), Color("ffffff"), 14)
	_pips = Label3D.new()
	_pips.font = load("res://assets/fonts/fredoka_bold.tres")
	_pips.font_size = 60
	_pips.outline_size = 20
	_pips.pixel_size = 0.0062
	_pips.no_depth_test = true
	_pips.render_priority = 15
	_pips.outline_render_priority = 14
	_pips.outline_modulate = Color(0.12, 0.08, 0.22)
	_pips.position.y = 0.42
	add_child(_pips)


## `marker` 0 to 1. `zone` = where it starts and ends (0 to 1). `perfect` = the share of it that counts as dead centre.
func show_zone(marker: float, zone: Vector2, perfect: float, text: String = "") -> void:
	_place(_zone, zone.x, zone.y)
	var middle: float = (zone.x + zone.y) / 2.0
	var half: float = (zone.y - zone.x) / 2.0 * perfect
	_place(_heart, middle - half, middle + half)
	_heart.visible = perfect > 0.0
	_marker.position.x = (marker - 0.5) * WIDTH
	_pips.text = text


func show_power(power: float, text: String = "") -> void:
	_place(_zone, 0.0, maxf(power, 0.01))
	(_zone.material_override as StandardMaterial3D).albedo_color = Color("6fe07a").lerp(Color("ff5a4a"), power)
	_heart.visible = false
	_marker.position.x = (power - 0.5) * WIDTH
	_pips.text = text


func _place(node: MeshInstance3D, from: float, to: float) -> void:
	node.position.x = ((from + to) / 2.0 - 0.5) * WIDTH
	node.scale.x = maxf(to - from, 0.001) * WIDTH


func _quad(size: Vector2, color: Color, order: int) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.no_depth_test = true
	paint.albedo_color = color
	paint.render_priority = order
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
