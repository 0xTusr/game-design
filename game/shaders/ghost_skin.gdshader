shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, unshaded, shadows_disabled;
// Knocked-out aliens: a see-through glowing shell, brightest at the edges.
uniform vec4 main_color : source_color = vec4(0.95, 0.35, 0.4, 1.0);

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = mix(main_color.rgb, vec3(1.0), 0.10 + 0.45 * edge);
	ALPHA = 0.42 + 0.5 * edge;
}
