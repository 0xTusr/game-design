shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Wallpaper above the panelling of the wardrobe room: broad stripes in two close tones, a small pressed pattern of coat hangers' cousins (stars and dots),
// the fibre of the paper, and soft shade above the rail and toward the ceiling. Metres come from UV times `size`.
uniform vec4 color_a : source_color = vec4(0.32, 0.55, 0.50, 1.0);
uniform vec4 color_b : source_color = vec4(0.36, 0.60, 0.54, 1.0);
uniform vec4 mark : source_color = vec4(0.52, 0.74, 0.66, 1.0);
uniform vec2 size = vec2(60.0, 20.0);
uniform float rail = 3.7; // metres where the panelling ends
uniform sampler2D foam_map : filter_linear_mipmap_anisotropic, repeat_enable;

float star(vec2 p, float r) {
	float a = atan(p.x, p.y);
	float k = cos(floor(0.5 + a / 1.2566) * 1.2566 - a) * length(p);
	return smoothstep(0.018, -0.018, k - r * 0.62);
}

void fragment() {
	vec2 at = vec2(UV.x - 0.5, 1.0 - UV.y) * size;
	float stripe = smoothstep(-0.04, 0.04, sin(at.x * 3.14159 / 1.5) * 0.2);
	vec3 color = mix(color_a.rgb, color_b.rgb, stripe);
	vec2 cell = at / 1.5;
	cell.y += 0.5 * mod(floor(cell.x), 2.0);
	vec2 inside = (fract(cell) - 0.5) * 1.5;
	float sign_ = star(inside, 0.17);
	vec2 dots = abs(inside) - vec2(0.0, 0.52);
	sign_ = max(sign_, smoothstep(0.018, -0.018, length(dots) - 0.045));
	vec3 fibre = texture(foam_map, at / vec2(1.4, 2.1)).rgb;
	color = mix(color, mark.rgb, sign_ * 0.42);
	color *= 0.95 + 0.08 * fibre.b;
	float above = max(at.y - rail, 0.0);
	float shade = 1.0 - 0.34 * exp(-above * 2.6);
	ALBEDO = color * mix(vec3(0.72, 0.66, 0.84), vec3(1.0), shade);
	AO = shade;
	ROUGHNESS = mix(0.92, 0.55, sign_);
	SPECULAR = 0.25;
	vec2 lean = (fibre.rg * 2.0 - 1.0) * 0.28;
	NORMAL = normalize(NORMAL + TANGENT * lean.x + BINORMAL * lean.y);
}
