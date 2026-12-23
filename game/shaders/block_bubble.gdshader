shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;
// The bubble around an alien that blocks: clear in the middle, bright at the edge.
uniform vec4 main_color : source_color = vec4(0.6, 0.9, 1.0, 1.0);
uniform float power : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.7);
	ALBEDO = mix(main_color.rgb, vec3(1.0), 0.10 + 0.45 * edge);
	ALPHA = (0.20 + 0.78 * edge) * power;
}
