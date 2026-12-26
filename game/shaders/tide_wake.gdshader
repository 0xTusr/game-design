shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
#include "noise.gdshaderinc"
#include "tide_waves.gdshaderinc"
// The white trail behind a boat. The mesh is a strip of rows that knows no place of its own: the last places of the boat come in
// `path` (x, height of the still water, z, how strong), the newest first, and the strip lies down on the waves by itself.
const int ROWS = 22;
uniform vec4 path[22];
uniform float part = 0.0; // how far to the next row, so nothing jumps when one is added
uniform float wide = 2.1;
varying float strong;
varying float age;
varying vec3 world;

void vertex() {
	int row = int(round(UV.y * float(ROWS - 1)));
	vec4 here = path[row];
	vec2 ahead = path[max(row - 1, 0)].xz;
	vec2 behind = path[min(row + 1, ROWS - 1)].xz;
	vec2 way = ahead - behind;
	way = length(way) > 0.001 ? normalize(way) : vec2(1.0, 0.0);
	age = row == 0 ? 0.0 : (float(row - 1) + part) / float(ROWS - 1);
	float half_wide = mix(0.42, wide, sqrt(age));
	vec2 spot = here.xz + vec2(-way.y, way.x) * UV.x * half_wide;
	strong = here.w * (1.0 - age);
	world = vec3(spot.x, here.y + wave_at(spot) * swell * calm + 0.09, spot.y);
	VERTEX = world;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	float off = abs(UV.x);
	float n = vnoise(world.xz * 1.7);
	float m = vnoise(world.xz * 3.9 + 5.0);
	// Two arms that open, and churned water between them that breaks up.
	float arms = smoothstep(0.52, 0.80, off + (n - 0.5) * 0.25) * (1.0 - smoothstep(0.88, 1.0, off));
	float churn = (1.0 - smoothstep(0.25, 0.75, off)) * smoothstep(age * 1.1 + 0.18, age * 1.1 + 0.42, n * 0.5 + m * 0.5 + 0.10);
	ALBEDO = vec3(0.90, 0.99, 1.0);
	EMISSION = vec3(0.06);
	ROUGHNESS = 0.8;
	ALPHA = clamp(max(arms * 0.70, churn * 0.85), 0.0, 1.0) * smoothstep(0.0, 0.35, strong) * 0.92;
}
