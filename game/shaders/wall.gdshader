shader_type spatial;
#include "noise.gdshaderinc"
// Room walls (facing +Z). style 0 = paint: a dark band below, big mountains above it, a thin line between; 1 = pegboard, 2 = hanging blanket with folds.
uniform vec4 color_a : source_color = vec4(0.42, 0.55, 0.74, 1.0);
uniform vec4 color_b : source_color = vec4(0.47, 0.61, 0.79, 1.0);
uniform vec4 mark_color : source_color = vec4(0.94, 0.86, 0.66, 1.0);
uniform int style = 0;
uniform float glow = 0.0;
// For a room that grows round the players (Paper Pilots): the pattern grows with it.
uniform float grown = 1.0;
uniform vec3 grown_at = vec3(0.0);
uniform bool sideways = false; // a wall along the z axis
varying vec3 world;

void vertex() {
	if (style == 2) {
		float fold = sin(VERTEX.x * 1.9 + sin(VERTEX.x * 0.7) * 1.5);
		float slope = cos(VERTEX.x * 1.9 + sin(VERTEX.x * 0.7) * 1.5) * 1.9;
		VERTEX.z += fold * 0.32 + 0.03 * sin(TIME * 0.7 + VERTEX.x);
		NORMAL = normalize(vec3(-slope * 0.32, 0.0, 1.0));
	}
	world = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - grown_at) / grown;
}

float star5(vec2 p, float r) {
	float a = atan(p.x, p.y);
	float s = TAU / 5.0;
	a = abs(mod(a + s * 0.5, s) - s * 0.5);
	vec2 q = length(p) * vec2(cos(a), sin(a));
	vec2 n = normalize(vec2(0.32, 0.52));
	return dot(q - vec2(r, 0.0), n);
}

void fragment() {
	vec2 w = sideways ? world.zy : world.xy;
	float px = max(fwidth(w.x), fwidth(w.y));
	vec3 color;
	if (style == 1) {
		vec2 q = fract(w / 0.62) - 0.5;
		float hole = 1.0 - smoothstep(0.10 - px, 0.10 + px, length(q));
		color = mix(color_a.rgb, color_b.rgb, vnoise(w * vec2(0.6, 5.0)));
		color = mix(color, mark_color.rgb, hole);
		ROUGHNESS = 0.8;
	} else if (style == 0) {
		// The darker colour stands on the floor, its upper edge goes up and down like a row of hills.
		float hills = 5.4 + 1.5 * (abs(fract(w.x / 15.0 + 0.2) - 0.5) * 2.0 - 0.5) + 0.8 * (abs(fract(w.x / 6.3) - 0.5) * 2.0 - 0.5);
		float d = w.y - hills;
		color = mix(color_a.rgb * 0.80, color_b.rgb, smoothstep(-px, px, d));
		color = mix(color, mix(color_a.rgb, color_b.rgb, 0.35), smoothstep(-px, px, d) * (1.0 - smoothstep(1.3 - px, 1.3 + px, d)));
		color = mix(color, mark_color.rgb, (1.0 - smoothstep(0.045 - px, 0.045 + px, abs(d - 1.75))) * 0.75);
		color *= 0.985 + 0.03 * vnoise(w * 9.0);
		ROUGHNESS = 0.9;
	} else {
		float stripe = smoothstep(0.25 - px, 0.25 + px, abs(fract(w.x / 2.4) - 0.5));
		color = mix(color_a.rgb, color_b.rgb, stripe);
		vec2 g = w / 1.2;
		g.y += 0.5 * mod(floor(g.x), 2.0);
		vec2 id = floor(g);
		float size = (style == 2 ? 0.17 : 0.13) * (0.75 + 0.5 * hash(id));
		float d = star5((fract(g) - 0.5) * mat2(vec2(0.95, 0.3), vec2(-0.3, 0.95)), size);
		float mark = 1.0 - smoothstep(-px, px, d);
		color = mix(color, mark_color.rgb, mark * 0.8);
		EMISSION = mark_color.rgb * mark * glow * (0.7 + 0.3 * sin(TIME * 1.2 + hash(id) * 20.0));
		if (style == 2) { color *= 0.9 + 0.12 * vnoise(w * 22.0); }
		ROUGHNESS = 0.92;
	}
	SPECULAR = 0.2;
	ALBEDO = color;
}
