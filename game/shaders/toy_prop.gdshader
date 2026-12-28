shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
#include "noise.gdshaderinc"
// Sculpted toys (tools/props/toybox.py). Vertex colour = paint, alpha = baked soft shadow.
// Same soft light as the aliens, so everything looks made of the same stuff.
uniform vec4 shade_tint : source_color = vec4(0.62, 0.45, 0.80, 1.0);
uniform vec4 haze : source_color = vec4(0.62, 0.66, 0.80, 1.0);
uniform float quiet : hint_range(0.0, 1.0) = 0.0; // background toys: calmer, closer to the room's haze
uniform float roughness : hint_range(0.0, 1.0) = 0.38;
uniform float glow : hint_range(0.0, 4.0) = 0.0;
uniform float softness : hint_range(0.0, 1.0) = 0.4;
uniform float crisp : hint_range(0.0, 2.0) = 0.6; // the sharp line of light along the top of the outline
uniform float brush : hint_range(0.0, 0.5) = 0.10; // painted by hand: long soft strokes, a little lighter and darker

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 color = COLOR.rgb;
	color *= 1.0 + brush * (vnoise(vec2(spot.y * 11.0 + spot.z * 3.0, (spot.x + spot.z) * 2.4)) - 0.5);
	float grey = dot(color, vec3(0.3, 0.59, 0.11));
	color = mix(color, mix(vec3(grey), haze.rgb, 0.55), quiet * 0.6);
	float crease = 1.0 - smoothstep(0.1, 0.95, COLOR.a);
	color = mix(color, color * shade_tint.rgb * 0.75, crease * 0.75);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float from_above = smoothstep(-0.2, 0.9, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	ALBEDO = color;
	float line = smoothstep(0.68, 0.82, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	EMISSION = color * glow + mix(color, vec3(1.0, 0.95, 0.88), 0.4) * (fresnel + line * crisp * (1.0 - quiet)) * from_above * 0.22;
	// Not one even shine: finer and coarser places, as if hands had been there.
	float touched = vnoise(vec2(spot.x * 3.1 + spot.y * 1.3, spot.z * 3.1 - spot.y * 2.2)) * 0.7 + vnoise(vec2(spot.x + spot.z, spot.y) * 19.0) * 0.3;
	ROUGHNESS = clamp(roughness + 0.26 * (touched - 0.42), 0.08, 1.0);
	SPECULAR = 0.45;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.2;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrapped = clamp((facing + softness) / (1.0 + softness), 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * wrapped * ATTENUATION * LIGHT_COLOR / PI;
	float shine = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), mix(160.0, 12.0, ROUGHNESS));
	SPECULAR_LIGHT += shine * smoothstep(0.0, 0.2, facing) * ATTENUATION * LIGHT_COLOR / PI * 0.35 * SPECULAR_AMOUNT * (1.0 - ROUGHNESS);
	// A thin coat of lacquer on top: a small, sharp glint that makes edges look crisp.
	float glint = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 220.0);
	SPECULAR_LIGHT += glint * smoothstep(0.0, 0.2, facing) * ATTENUATION * LIGHT_COLOR / PI * 0.55 * SPECULAR_AMOUNT * (1.0 - ROUGHNESS);
}
