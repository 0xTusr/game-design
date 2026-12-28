shader_type spatial;
#include "noise.gdshaderinc"
// Bath water: deep and shallow places, a soft net of light that drifts, ripples that tip the light, glitter, the colour of the room
// where you look along it, and (with `swirl`) a whirl round the plug hole.
uniform vec4 deep : source_color = vec4(0.10, 0.42, 0.70, 1.0);
uniform vec4 light : source_color = vec4(0.38, 0.79, 0.88, 1.0);
uniform vec4 room : source_color = vec4(0.86, 0.95, 0.98, 1.0); // what it mirrors
uniform float swirl = 0.0; // 0 calm, 1 the plug is out
uniform vec2 drain = vec2(0.0);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz - drain;
	float far = length(p);
	float turn = swirl * 5.0 / (1.0 + far) + swirl * TIME * 1.6 / (1.0 + far * 0.6);
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float broad = vnoise(p * 0.30 + TIME * 0.07);
	float fine = vnoise(p * 1.25 + vec2(TIME * 0.34, -TIME * 0.21));
	// The net of light on the floor of a pool: broad lines with soft edges, thicker where it is shallow.
	float bent = vnoise(p * 0.72 - vec2(TIME * 0.20, -TIME * 0.15) + fine * 0.95);
	float second = vnoise(p * 1.35 + vec2(TIME * 0.16, TIME * 0.22) - fine * 0.8);
	// Divided by how steep the noise is here: lines of the same width everywhere, instead of white puddles where it is flat.
	float dot_size = max(fwidth(p.x) + fwidth(p.y), 0.0001);
	float net = 1.0 - smoothstep(0.03, 0.10 + 0.07 * broad, abs(bent - 0.5) / max(fwidth(bent) / dot_size, 0.55));
	float thin = 1.0 - smoothstep(0.0, 0.05, abs(second - 0.5) / max(fwidth(second) / dot_size, 0.8));
	vec3 color = mix(deep.rgb, light.rgb, smoothstep(0.12, 0.95, broad * 0.85 + fine * 0.15));
	color = mix(color, light.rgb * 1.10 + 0.08, thin * 0.22);
	color = mix(color, vec3(0.90, 0.99, 1.0), net * (0.26 + 0.30 * broad));
	color.r += 0.05 * net * smoothstep(0.42, 0.5, bent); // light through water splits a little: warmer on one side of each line
	color.b += 0.05 * net * smoothstep(0.58, 0.5, bent);
	float hole = swirl * (1.0 - smoothstep(0.3, 1.5, far));
	color = mix(color, deep.rgb * 0.25, hole);
	float rings = swirl * (1.0 - smoothstep(1.0, 7.0, far)) * smoothstep(0.75, 1.0, sin(far * 5.0 + TIME * 9.0));
	color = mix(color, vec3(1.0), rings * 0.5);

	// Ripples only tip the light: the surface itself stays flat, so nobody stands in it.
	vec2 q = p + fine * 0.6;
	vec2 tip = 0.050 * vec2(0.8, 0.6) * cos(dot(q, vec2(0.8, 0.6)) * 3.3 + TIME * 1.9)
			+ 0.040 * vec2(-0.6, 0.8) * cos(dot(q, vec2(-0.6, 0.8)) * 4.7 + TIME * 2.4);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tip.x, 0.0, tip.y, 0.0)).xyz * (1.0 - hole));
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	color = mix(color, room.rgb, glance * 0.42 * (1.0 - hole));
	float glitter = vnoise(p * 4.6 + vec2(TIME * 0.8, 0.0)) * vnoise(p * 3.9 - vec2(0.0, TIME * 0.7));
	EMISSION = vec3(0.9, 0.98, 1.0) * smoothstep(0.62, 0.70, glitter) * 0.45 * (1.0 - hole);
	ALBEDO = color;
	ROUGHNESS = 0.12;
	SPECULAR = 0.55;
}
