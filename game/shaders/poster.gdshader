shader_type spatial;
#include "noise.gdshaderinc"
// Posters on the bedroom wall, drawn in code: 0 = a planet with rings, 1 = a road into the evening sun, 2 = lightning, 3 = waves.
uniform int design = 0;
uniform vec4 paper : source_color = vec4(0.13, 0.12, 0.27, 1.0);
uniform vec4 ink_a : source_color = vec4(1.0, 0.44, 0.38, 1.0);
uniform vec4 ink_b : source_color = vec4(0.96, 0.76, 0.32, 1.0);

float soft(float d) {
	float w = fwidth(d);
	return 1.0 - smoothstep(-w, w, d);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.0, -1.4);
	vec3 color = paper.rgb;
	if (design == 0) {
		vec2 cell = floor(p * 26.0);
		color = mix(color, vec3(1.0), step(0.965, hash(cell)) * soft(length(fract(p * 26.0) - 0.5) - 0.16));
		vec2 q = p - vec2(0.02, 0.08);
		float ball = length(q) - 0.25;
		vec2 r = mat2(vec2(0.94, -0.34), vec2(0.34, 0.94)) * q;
		float halo = abs(length(r * vec2(1.0, 3.6)) - 0.41) - 0.045;
		float band = step(0.5, fract(r.y * 9.0));
		if (r.y > 0.0) { color = mix(color, ink_b.rgb, soft(halo)); }
		color = mix(color, mix(ink_a.rgb, ink_a.rgb * 0.78, band), soft(ball));
		if (r.y <= 0.0) { color = mix(color, ink_b.rgb, soft(halo)); }
	} else if (design == 1) {
		vec2 q = p - vec2(0.0, 0.08);
		float gaps = q.y < 0.06 ? step(0.32 + q.y * 1.2, fract(q.y * 17.0)) : 1.0;
		color = mix(paper.rgb, ink_a.rgb * 0.55, smoothstep(0.7, -0.1, p.y));
		color = mix(color, mix(ink_a.rgb, ink_b.rgb, smoothstep(-0.25, 0.25, q.y)), soft(length(q) - 0.29) * gaps);
		if (p.y < -0.18) {
			float depth = -0.13 - p.y;
			float lines = max(soft(abs(fract(p.x / depth * 0.55) - 0.5) - 0.045), soft(abs(fract(0.09 / depth) - 0.5) - 0.07));
			color = mix(paper.rgb * 0.8, ink_b.rgb, lines);
		}
	} else if (design == 2) {
		color = mix(ink_b.rgb, ink_a.rgb, step(0.5, fract((p.x + p.y) * 5.0)) * 0.25);
		vec2 q = p;
		q.x -= 0.10 * sign(q.y) * -1.0 - q.y * 0.28;
		float bolt = max(abs(q.x) - 0.15 + abs(q.y) * 0.30, abs(q.y) - 0.50);
		color = mix(color, paper.rgb, soft(bolt - 0.035));
		color = mix(color, vec3(1.0, 0.98, 0.92), soft(bolt));
	} else {
		float row = floor((p.y + 0.7) * 9.0 + 0.45 * sin(p.x * 11.0 + floor((p.y + 0.7) * 9.0)));
		color = mix(paper.rgb, mod(row, 3.0) < 1.0 ? ink_a.rgb : ink_b.rgb, mod(row, 3.0) < 2.0 ? 1.0 : 0.0);
		color = mix(color, vec3(0.98, 0.95, 0.88), soft(length(p - vec2(0.2, 0.42)) - 0.12));
	}
	vec2 edge = 0.5 - abs(UV - 0.5);
	color = mix(vec3(0.97, 0.95, 0.90), color, step(0.035, min(edge.x, edge.y * 1.4)));
	ALBEDO = color;
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
}
