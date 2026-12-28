shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_front, shadows_disabled, fog_disabled;
// A beam of light in dusty air: strongest where you look through the middle, gone at the rim, thinner toward the floor.
uniform vec3 color : source_color = vec3(1.0, 0.86, 0.60);
uniform float power = 0.085;
varying float down;

void vertex() {
	down = UV.y * 2.0; // the side of a cylinder has the upper half of the picture
}

void fragment() {
	float middle = pow(clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 2.2);
	float along = smoothstep(0.0, 0.35, down) * (1.0 - smoothstep(0.55, 1.0, down));
	ALBEDO = color * power * middle * along;
}
