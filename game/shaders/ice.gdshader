shader_type spatial;
#include "noise.gdshaderinc"
// Round ice sheet: cloudy depth under the surface, skate scratches, frosty edge.
uniform float radius = 6.5;
varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = NORMAL;
}

void fragment() {
	vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
	vec2 slide = eye.xz / max(-eye.y, 0.2) * 0.35;
	vec2 w = world.xz;
	float cloud = vnoise((w + slide * 2.0) * 0.6) * 0.6 + vnoise((w + slide) * 1.7) * 0.4;
	float marks[3];
	float angle[3] = {1.1, 0.3, 2.2};
	for (int i = 0; i < 3; i++) {
		vec2 at = i == 0 ? w + slide : w;
		vec2 r = mat2(vec2(cos(angle[i]), sin(angle[i])), vec2(-sin(angle[i]), cos(angle[i]))) * at;
		float n = vnoise(r * vec2(0.35, 6.0));
		marks[i] = (1.0 - smoothstep(0.0, fwidth(n) + 0.012, abs(n - 0.5))) * smoothstep(0.5, 0.8, vnoise(r * 0.7));
	}
	float top = marks[1] + marks[2];
	float out_there = length(w) / radius;
	float frost = smoothstep(0.80, 1.0, out_there + (vnoise(w * 2.5) - 0.5) * 0.22);
	vec3 color = mix(vec3(0.13, 0.38, 0.62), vec3(0.32, 0.60, 0.78), cloud) + vec3(marks[0] * 0.08);
	color = mix(color, vec3(0.74, 0.86, 0.96), clamp(top * 0.40 + frost * 0.8, 0.0, 1.0));
	color *= 1.0 + 0.10 * (0.6 - out_there);
	if (facing.y < 0.5) { color = mix(vec3(0.35, 0.62, 0.86), vec3(0.8, 0.92, 1.0), vnoise(vec2(atan(w.x, w.y) * 9.0, world.y * 1.5))); }
	ALBEDO = color;
	ROUGHNESS = mix(0.10, 0.65, clamp(frost + top, 0.0, 1.0));
	SPECULAR = 0.6;
}
