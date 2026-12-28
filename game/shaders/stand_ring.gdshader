shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// The place to stand in front of a stand: a painted ring. `fill` = how much of it is taken (everybody here: all of it),
// `awake` = somebody stands on it.
uniform vec3 color : source_color = vec3(1.0);
uniform float fill = 0.0;
uniform float awake = 0.0;
uniform float wide = 2.0; // metres from the middle to the edge

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float px = max(fwidth(r), 0.0001);
	float line = 0.15 / wide;
	float edge = 0.05 / wide; // a dark line round the paint, so that yellow is seen on cream and blue on blue
	float ring = smoothstep(1.0 - edge, 1.0 - edge - px * 1.5, r) * smoothstep(1.0 - edge - line - px * 1.5, 1.0 - edge - line, r);
	float rim = smoothstep(1.0, 1.0 - px * 1.5, r) * smoothstep(1.0 - edge * 2.0 - line - px * 1.5, 1.0 - edge * 2.0 - line, r);
	float turn = atan(p.x, -p.y) / TAU + 0.5;
	float taken = step(turn, fill);
	float steps = smoothstep(0.40, 0.46, abs(fract(turn * floor(wide * 9.0) + TIME * 0.25 * awake) - 0.5) * 2.0 * 0.5 + 0.25);
	float inner = smoothstep(1.0 - line * 1.9 + px, 1.0 - line * 1.9, r);
	float haze = inner * (0.08 + 0.12 * awake) * (0.35 + 0.65 * smoothstep(0.2, 1.0, r));
	float full = step(0.999, fill);
	float beat = 0.5 + 0.5 * sin(TIME * 6.0);
	vec3 paint = mix(color * 0.95, mix(color, vec3(1.0), 0.35 + 0.25 * full * beat), max(taken, awake * 0.4));
	float gaps = mix(steps, 1.0, max(taken, awake));
	ALBEDO = mix(vec3(0.02, 0.008, 0.045), paint, max(ring, 1.0 - rim));
	ALPHA = max(max(ring, rim * 0.55) * gaps, haze + inner * taken * (0.10 + 0.14 * full * beat));
}
