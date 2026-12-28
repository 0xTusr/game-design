class_name Marks
extends RefCounted
## A shape that belongs to every player colour, so nobody has to tell colours apart: on the name over a head, in lists,
## and on everything on the floor that belongs to somebody. Teams have shapes of their own (Teams.SIGNS).
## As a letter: Marks.of_seat(2). Flat on something in the world: Marks.decal("★", 0.4, Brand.CREAM).

## One for each colour of Session.PALETTE, in the same order.
const SHAPES: PackedStringArray = ["●", "■", "▲", "★", "◆", "♥", "✚", "☾", "⬢", "⧗"]


## The plain white signs for buttons and stands (tools/icons/signs.py).
const SIGNS: String = "res://assets/icons/ui/%s.svg"


static func of_color(index: int) -> String:
	return SHAPES[posmod(index, SHAPES.size())]


static func of_seat(seat: int) -> String:
	if Net.mode == Net.Mode.LOCAL:
		return of_color(Session.color_indices[seat] if seat >= 0 and seat < Session.color_indices.size() else 0)
	for entry: Array in Net.players.values():
		if (entry[0] as int) == seat:
			return of_color(entry[1] as int)
	return of_color(seat)


## The shape lying flat (or, turned by you, standing up): for tiles, circles, balls, cards.
static func decal(shape: String, size: float, color: Color) -> Label3D:
	var made := Label3D.new()
	made.text = shape
	made.font = load("res://assets/fonts/symbols.ttf")
	made.font_size = 96
	made.pixel_size = size / 58.0  # so that the shape is about `size` metres wide
	made.outline_size = 0
	made.modulate = color
	made.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	made.rotation_degrees.x = -90.0
	return made


## A small shape in a list, in the player's colour.
static func label(shape: String, size: int, color: Color) -> Label:
	var made: Label = UiKit.label(shape, size, color)
	made.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 0.55) if color.get_luminance() < 0.2 else Brand.OUTLINE)
	made.add_theme_constant_override("outline_size", 3)
	return made
