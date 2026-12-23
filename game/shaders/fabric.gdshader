shader_type spatial;
#include "noise.gdshaderinc"
// Soft woven cloth with a fuzzy edge, for cushions.
uniform vec4 color : source_color = vec4(0.5, 0.4, 0.8, 1.0);
varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = NORMAL;
}

void fragment() {
	vec2 p = (abs(facing.y) > 0.6 ? world.xz : vec2(world.x + world.z, world.y)) * 13.0;
	float fade = clamp(1.0 - max(fwidth(p.x), fwidth(p.y)) * 1.5, 0.0, 1.0);
	float weave = mix(sin(fract(p.x) * PI), sin(fract(p.y) * PI), step(0.5, fract((floor(p.x) + floor(p.y)) * 0.5)));
	ALBEDO = color.rgb * mix(1.0, 0.80 + 0.30 * weave, fade) * (0.94 + 0.12 * vnoise(p * 0.15));
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
	EMISSION = color.rgb * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0) * 0.20;
}
