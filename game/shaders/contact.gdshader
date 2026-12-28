shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// The dark right under something that stands on a floor, where light can hardly come (RoomKit.contact). One flat square, the same
// material for all, so it costs next to nothing, also in the browser, which has no real shade in corners.
uniform float strength = 0.42;
varying float dark;

void vertex() {
	// A hair closer to the camera, so it never flickers with the floor it lies on.
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	seen.xyz -= normalize(seen.xyz) * 0.05;
	POSITION = PROJECTION_MATRIX * seen;
	dark = strength;
}

void fragment() {
	vec2 p = abs(UV - 0.5) * 2.0;
	float r = pow(pow(p.x, 3.0) + pow(p.y, 3.0), 0.3333);
	float a = 1.0 - smoothstep(0.35, 1.0, r);
	ALBEDO = vec3(0.075, 0.035, 0.115);
	ALPHA = a * a * dark;
}
