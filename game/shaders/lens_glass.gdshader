shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// The glass in a pair of glasses: tinted, clear in the middle and denser toward the edge, with a window mirrored in it.
// UV = its own x and height, in sizes of an eye (tools/studio/glasses.py).
uniform vec4 tint : source_color = vec4(0.75, 0.92, 1.0, 0.12); // a = how much of the eye it hides
uniform vec4 low_tint : source_color = vec4(0.75, 0.92, 1.0, 0.08); // the same at the bottom
uniform float mirror : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	float up = clamp(0.5 + (1.0 - UV.y) * 0.5, 0.0, 1.0); // 1 at the top (glTF counts down)
	vec4 body = mix(tint, low_tint, smoothstep(0.25, 0.85, 1.0 - up));
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(edge, 4.0);
	// Two slanted bars of light, as from a window. They slide a little when you walk round.
	float across = UV.x * 0.8 + (1.0 - UV.y) * -0.55 + VIEW.x * 0.9;
	float soft = fwidth(across) + 0.02;
	float bars = smoothstep(0.10 - soft, 0.10 + soft, across) * (1.0 - smoothstep(0.36 - soft, 0.36 + soft, across))
			+ smoothstep(0.46 - soft, 0.46 + soft, across) * (1.0 - smoothstep(0.54 - soft, 0.54 + soft, across));
	bars *= mirror * (0.35 + 0.65 * up);
	float shown = clamp(fresnel * 0.75 + bars * 0.42, 0.0, 0.9);
	ALBEDO = mix(body.rgb, vec3(1.0), shown * 0.7);
	EMISSION = vec3(0.92, 0.97, 1.0) * shown * 0.42;
	ALPHA = clamp(body.a + shown * (1.0 - body.a), 0.0, 0.97);
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
}
