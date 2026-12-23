shader_type spatial;
// Cartoon lava: slow, thick, bright between dark drifting crusts. Rises and falls a little.
render_mode specular_disabled;
#include "res://shaders/noise.gdshaderinc"

uniform vec3 hot : source_color = vec3(1.0, 0.42, 0.10);
uniform vec3 warm : source_color = vec3(0.66, 0.13, 0.08);
uniform vec3 crust : source_color = vec3(0.30, 0.07, 0.10);
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.07 * sin(place.x * 0.9 + TIME * 0.9) * sin(place.z * 1.1 - TIME * 0.7);
}

void fragment() {
	vec2 p = place.xz * 0.42;
	vec2 bend = vec2(vnoise(p * 1.3 + TIME * 0.11), vnoise(p * 1.3 + 7.0 - TIME * 0.09)) * 1.6;
	float slow = vnoise(p + bend + vec2(TIME * 0.05, 0.0));
	float fine = vnoise(p * 3.0 + bend * 1.5 - vec2(0.0, TIME * 0.12));
	float heat = slow * 0.72 + fine * 0.28;
	vec3 color = mix(crust, warm, smoothstep(0.36, 0.50, heat));
	color = mix(color, hot, smoothstep(0.66, 0.84, heat));
	float glow = smoothstep(0.40, 0.76, heat);
	ALBEDO = color * 0.5;
	ROUGHNESS = 0.8;
	EMISSION = color * mix(0.16, 0.66, glow);
}
