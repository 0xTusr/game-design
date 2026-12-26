shader_type spatial;
#include "tide_waves.gdshaderinc"
// Painted plastic that floats: every copy in a MultiMesh rides up and down on the waves, and leans with them. The paint is the
// colour of the mesh times the colour of the copy. In the mesh, y = 0 is where the water stands.
uniform vec4 shade_tint : source_color = vec4(0.62, 0.45, 0.80, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.32;

void vertex() {
	vec2 home = MODEL_MATRIX[3].xz;
	vec2 slope = wave_slope(home) * swell * calm;
	vec3 out_there = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
	out_there.xz -= slope * out_there.y;
	out_there.y += dot(slope, out_there.xz) + wave_at(home) * swell * calm;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(out_there + MODEL_MATRIX[3].xyz, 1.0)).xyz;
}

void fragment() {
	vec3 color = COLOR.rgb;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = color;
	EMISSION = mix(color, vec3(1.0, 0.95, 0.88), 0.4) * fresnel * 0.2;
	ROUGHNESS = roughness;
	SPECULAR = 0.45;
}

void light() {
	float wrapped = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * wrapped * ATTENUATION * LIGHT_COLOR / PI;
	float shine = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 90.0);
	SPECULAR_LIGHT += shine * ATTENUATION * LIGHT_COLOR / PI * 0.4 * SPECULAR_AMOUNT;
}
