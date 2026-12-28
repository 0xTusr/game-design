shader_type spatial;
#include "noise.gdshaderinc"
// Floors drawn in world space. style 0 = jigsaw foam mat, 1 = waxed wooden planks, 2 = printed cutting mat.
// Contrast is low on purpose, so the aliens are always the clearest thing on it.
uniform vec4 color_a : source_color = vec4(0.93, 0.84, 0.70, 1.0);
uniform vec4 color_b : source_color = vec4(0.89, 0.78, 0.62, 1.0);
uniform vec4 groove_color : source_color = vec4(0.62, 0.45, 0.42, 1.0);
uniform float cell = 1.75;
uniform int style = 0;
uniform float bright_centre = 0.10; // lifts the middle of the arena, dims its edge
uniform float arena = 7.0;
// Only in the browser, where a lamp cannot throw a pattern: the panes of the window (Look._add_window), painted on the floor. a = how strong.
uniform vec4 window_light : source_color = vec4(0.0);

// For a room that grows round the players (Paper Pilots): the pattern grows with it.
uniform float grown = 1.0;
uniform vec3 grown_at = vec3(0.0);
// The middle of the room this floor is in, for rooms that are not at the middle of the world (the lobby's).
uniform vec3 home = vec3(0.0);
varying vec3 world;

void vertex() {
	world = ((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - home - grown_at) / grown;
}

// Signed distance to a jigsaw edge: a straight cut with a round knob in the middle.
float jigsaw(float across, float along) {
	float knob = length(vec2(across - 0.075, along)) - 0.095;
	float neck = max(abs(along) - 0.045, abs(across) - 0.08);
	return min(across, min(knob, neck));
}

vec3 tilt(vec3 normal, vec3 vertex, float h) { // bump from height, no tangents needed
	vec3 px = dFdx(vertex);
	vec3 py = dFdy(vertex);
	vec3 r1 = cross(py, normal);
	vec3 r2 = cross(normal, px);
	float det = dot(px, r1);
	return normalize(abs(det) * normal - sign(det) * (dFdx(h) * r1 + dFdy(h) * r2));
}

// The same frame and bars as Look._window_cookie, seen from the place of the window lamp.
float window_panes(vec3 at) {
	const vec3 lamp = vec3(15.0, 15.0, -9.0);
	vec3 ahead = normalize(vec3(-0.5, 0.0, 0.6) - lamp);
	vec3 side = normalize(cross(ahead, vec3(0.0, 1.0, 0.0)));
	vec3 ray = at - lamp;
	vec2 p = abs(vec2(dot(ray, side), dot(ray, cross(side, ahead))) / (dot(ray, ahead) * 0.5095)); // tan 27 degrees
	return smoothstep(0.66, 0.54, p.x) * smoothstep(0.76, 0.64, p.y) * smoothstep(0.015, 0.065, p.x) * smoothstep(0.015, 0.065, p.y);
}

void fragment() {
	vec2 w = world.xz;
	float px = max(fwidth(w.x), fwidth(w.y));
	vec3 color;
	float h = 0.0;
	if (style == 0) {
		vec2 p = w / cell;
		vec2 near = round(p);
		vec2 id = floor(p);
		float sx = hash(vec2(near.x, floor(p.y)) + 11.0) > 0.5 ? 1.0 : -1.0;
		float sy = hash(vec2(floor(p.x), near.y) + 47.0) > 0.5 ? 1.0 : -1.0;
		float dx = jigsaw((p.x - near.x) * sx, fract(p.y) - 0.5);
		float dy = jigsaw((p.y - near.y) * sy, fract(p.x) - 0.5);
		if (abs(p.x - near.x) < 0.22) { id.x = (dx < 0.0) == (sx > 0.0) ? near.x - 1.0 : near.x; }
		if (abs(p.y - near.y) < 0.22) { id.y = (dy < 0.0) == (sy > 0.0) ? near.y - 1.0 : near.y; }
		float d = min(abs(dx), abs(dy)) * cell;
		color = mix(color_a.rgb, color_b.rgb, mod(id.x + id.y, 2.0));
		// Foam, not plastic: no two tiles are quite the same colour, worn a little where feet go, with fine closed pores and hardly any shine.
		float piece = hash(id + 3.7);
		float worn = vnoise(w * 0.55 + 7.0);
		float pores = vnoise(w * 26.0);
		float near_enough = clamp(1.0 - px * 14.0, 0.0, 1.0);
		color *= 0.955 + 0.05 * piece + 0.045 * worn + 0.05 * (pores - 0.4) * near_enough;
		float soft = 1.0 - smoothstep(0.0, 0.13, d); // the pressed-in edge of a tile: wide and soft, so it catches no hard line of light
		float line = 1.0 - smoothstep(0.008, 0.026 + px, d);
		h = (-0.013 * soft * soft + 0.0035 * pores * near_enough) * clamp(1.0 - px * 7.0, 0.0, 1.0);
		color *= 1.0 - 0.10 * soft * soft;
		color = mix(color, groove_color.rgb, line * 0.55);
		ROUGHNESS = 0.90 + 0.08 * worn;
		SPECULAR = 0.12;
	} else if (style == 1) {
		vec2 size = vec2(cell * 5.0, cell);
		vec2 p = w;
		p.x += hash(vec2(floor(p.y / size.y), 3.0)) * size.x;
		vec2 id = floor(p / size);
		vec2 edge = size * 0.5 - abs((fract(p / size) - 0.5) * size);
		float d = min(edge.x, edge.y);
		float tone = hash(id + 5.0);
		vec2 g = vec2(p.x * 0.35 + tone * 40.0, p.y * 3.2);
		float warp = vnoise(g * vec2(1.0, 0.5)) * 2.2;
		float grain = vnoise(vec2(g.x, g.y * 2.0 + warp * 2.0));
		float fine = vnoise(vec2(g.x * 6.0, g.y * 11.0));
		color = mix(color_a.rgb, color_b.rgb, tone);
		color *= 0.86 + 0.20 * grain + 0.07 * fine * clamp(1.0 - px * 6.0, 0.0, 1.0);
		// A knot in every third board, with the grain running round it.
		vec2 knot = (fract(p / size) - vec2(0.2 + 0.6 * hash(id + 9.0), 0.5)) * size * vec2(0.55, 1.0);
		float eye = length(knot) / (0.13 * cell) + 0.25 * grain;
		float has = step(0.66, hash(id + 21.0));
		color *= 1.0 - has * (0.34 * (1.0 - smoothstep(0.35, 0.6, eye)) + 0.13 * (1.0 - smoothstep(0.6, 1.9, eye)) * (0.5 + 0.5 * sin(eye * 17.0)));
		float line = 1.0 - smoothstep(0.012, 0.03 + px, d);
		float soft = 1.0 - smoothstep(0.0, 0.10, d);
		h = (-0.022 * soft + 0.0025 * grain) * clamp(1.0 - px * 7.0, 0.0, 1.0);
		color *= 1.0 - 0.12 * soft;
		color = mix(color, groove_color.rgb * 0.7, line * 0.85);
		ROUGHNESS = 0.44 + 0.26 * grain + 0.10 * tone; // the wax is worn off here and there
		SPECULAR = 0.36;
	} else {
		vec2 small = abs(fract(w / 0.5 + 0.5) - 0.5) * 0.5;
		vec2 large = abs(fract(w / 2.0 + 0.5) - 0.5) * 2.0;
		float thin = 1.0 - smoothstep(0.008, 0.012 + px, min(small.x, small.y));
		float thick = 1.0 - smoothstep(0.025, 0.03 + px, min(large.x, large.y));
		float ring = abs(length(w) - 3.0);
		thick = max(thick, 1.0 - smoothstep(0.03, 0.035 + px, ring));
		float speck = vnoise(w * 18.0);
		color = mix(color_a.rgb, color_b.rgb, 0.5 + 0.5 * (vnoise(w * 0.4) - 0.5)) * (0.97 + 0.05 * speck);
		color = mix(color, groove_color.rgb, max(thin * 0.22, thick * 0.60));
		ROUGHNESS = 0.6;
		SPECULAR = 0.35;
	}
	if (style != 1) {
		float out_there = length(w) / arena;
		color *= 1.0 + bright_centre * (0.6 - out_there);
	}
	if (window_light.a > 0.0) {
		color *= 1.0 + window_light.a * (0.36 * window_light.rgb * window_panes(world * grown + grown_at) - 0.27); // darker beside the panes
	}
	ALBEDO = color;
	NORMAL = tilt(NORMAL, VERTEX, h);
}
