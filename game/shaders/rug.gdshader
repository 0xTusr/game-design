shader_type spatial;
render_mode cull_back;
#include "noise.gdshaderinc"
// Fluffy round rug: a stack of thin layers with strands cut out (see RoomKit.rug).
uniform vec4 color_a : source_color = vec4(0.92, 0.70, 0.62, 1.0);
uniform vec4 color_b : source_color = vec4(0.97, 0.90, 0.80, 1.0);
uniform float radius = 4.0;
uniform float layers = 20.0;
uniform float pile = 0.22;
varying float h;
varying vec2 at;

void vertex() {
	h = float(INSTANCE_ID) / (layers - 1.0);
	at = VERTEX.xz;
	VERTEX.y += h * pile;
	VERTEX.xz += h * h * 0.05 * vec2(sin(at.y * 2.1), cos(at.x * 1.7));
}

void fragment() {
	vec2 p = at * 13.0;
	vec2 id = floor(p);
	float len = 0.45 + 0.55 * hash(id);
	float r = length(at) + (hash(id + 3.0) - 0.5) * 0.12;
	if (r > radius || (h > 0.0 && (h > len || length(fract(p) - 0.5) > 0.75 * (1.0 - h / len * 0.55)))) { discard; }
	float band = smoothstep(0.45, 0.55, abs(fract(r / radius * 2.5) - 0.5) * 2.0);
	vec3 color = mix(color_a.rgb, color_b.rgb, band);
	ALBEDO = color * mix(0.45, 1.05, h) * (0.88 + 0.24 * hash(id + 7.0));
	AO = mix(0.4, 1.0, h);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
