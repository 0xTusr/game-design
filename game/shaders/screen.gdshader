shader_type spatial;
// A picture behind glass: arcade machines, the monitor, and the pictures on the stands. It shines by itself, but never brighter than
// the room, so it does not wash out; the glass in front catches a soft light along its edge.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float power = 0.72; // how bright it shines
uniform float glass = 1.0; // 0: paper instead of glass
uniform float round_corner = 0.05;
uniform float shape = 1.7778; // width : height

void fragment() {
	vec3 color = texture(picture, UV).rgb;
	vec2 p = (abs(UV - 0.5) * 2.0) * vec2(shape, 1.0);
	vec2 inside = p - vec2(shape, 1.0) + round_corner * 2.0;
	float edge = length(max(inside, vec2(0.0))) + min(max(inside.x, inside.y), 0.0) - round_corner * 2.0; // 0 at the edge, below it inside
	color *= mix(1.0, 0.55 + 0.45 * smoothstep(0.0, 0.30, -edge), glass * 0.6); // a tube is darker in its corners
	float seen = smoothstep(0.012, -0.012, edge);
	color = mix(vec3(0.02, 0.015, 0.05), color, seen);
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(color * 0.45, vec3(0.03), glass);
	EMISSION = color * power + vec3(0.55, 0.6, 0.8) * glance * 0.18 * glass;
	ROUGHNESS = mix(0.9, 0.34, glass);
	SPECULAR = mix(0.2, 0.45, glass);
}
