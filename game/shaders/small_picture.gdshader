shader_type canvas_item;
// A picture shown much smaller than it is. Without its in-between sizes (mipmaps) pixels are skipped and it looks rough,
// with them it looks soft. This takes a slightly larger in-between size: smooth and sharp.

void fragment() {
	COLOR = texture(TEXTURE, UV, -0.6);
}
