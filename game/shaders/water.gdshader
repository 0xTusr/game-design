shader_type spatial;
#include "noise.gdshaderinc"
// Bath water: two layers of soft light lines that drift, a pale edge, and (with `swirl`) a whirl round the plug hole.
uniform vec4 deep : source_color = vec4(0.16, 0.50, 0.74, 1.0);
uniform vec4 light : source_color = vec4(0.42, 0.78, 0.90, 1.0);
uniform float swirl = 0.0; // 0 calm, 1 the plug is out
uniform vec2 drain = vec2(0.0);

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float web(vec2 p, float t) { // the net of light on the floor of a pool
	float a = vnoise(p + vec2(t * 0.35, t * 0.2));
	float b = vnoise(p * 1.9 - vec2(t * 0.25, -t * 0.3) + a * 1.5);
	return 1.0 - smoothstep(0.0, 0.13, abs(b - 0.5));
}

void fragment() {
	vec2 p = world.xz - drain;
	float far = length(p);
	float turn = swirl * 5.0 / (1.0 + far) + swirl * TIME * 1.6 / (1.0 + far * 0.6);
	p = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float lines = web(p * 0.62, TIME) * 0.7 + web(p * 1.1 + 7.0, TIME * 1.3) * 0.3;
	vec3 color = mix(deep.rgb, light.rgb, 0.25 + 0.45 * vnoise(p * 0.35 + TIME * 0.08));
	color = mix(color, vec3(0.93, 0.99, 1.0), lines * 0.42);
	float hole = swirl * (1.0 - smoothstep(0.3, 1.5, far));
	color = mix(color, deep.rgb * 0.25, hole);
	float rings = swirl * (1.0 - smoothstep(1.0, 7.0, far)) * smoothstep(0.75, 1.0, sin(far * 5.0 + TIME * 9.0));
	color = mix(color, vec3(1.0), rings * 0.5);
	ALBEDO = color;
	ROUGHNESS = 0.16;
	SPECULAR = 0.55;
}
