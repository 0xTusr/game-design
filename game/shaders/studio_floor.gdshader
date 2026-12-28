shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// The floors of the wardrobe room. style 0 = foam mat (tools/studio/mat.py: corners carry shade in red, the piece in green), 1 = wooden boards from pictures.
// Both take their place from the room itself, in metres.
uniform int style = 0;
uniform vec4 color_a : source_color = vec4(0.81, 0.89, 0.82, 1.0);
uniform vec4 color_b : source_color = vec4(0.70, 0.82, 0.75, 1.0);
uniform vec4 shade_tint : source_color = vec4(0.62, 0.60, 0.80, 1.0);
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D foam_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float across = 4.0;      // metres one picture of the boards covers
uniform vec2 room = vec2(9.0, 7.2); // half of the mat: the boards are darker right beside it
uniform vec3 stand = vec3(0.0); // where the pedestal stands (x, z) and how wide it is
varying vec3 place;
varying vec3 up;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 7571.13); }
float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	place = VERTEX;
	up = NORMAL;
}

void fragment() {
	vec3 n = normalize(up);
	vec2 lean;
	if (style == 0) {
		vec3 grain = texture(foam_map, place.xz / 0.9).rgb;
		float worn = soft_noise(place.xz * 0.55 + 3.0) * 0.6 + soft_noise(place.xz * 1.9) * 0.4;
		vec3 color = mix(color_a.rgb, color_b.rgb, COLOR.g);
		color *= 0.955 + 0.075 * worn;
		color *= 0.93 + 0.10 * grain.b;
		// Soft shade along the blocks that stand round it, and under the pedestal.
		vec2 in_ = max(room - abs(place.xz), 0.0);
		float near = min(in_.x, in_.y);
		float round_ = max(length(place.xz - stand.xy) - stand.z, 0.0);
		float shade = COLOR.r * (1.0 - 0.34 * exp(-near * 3.2)) * (1.0 - 0.46 * exp(-round_ * 4.2) * step(0.01, stand.z));
		ALBEDO = mix(color * shade_tint.rgb * 0.62, color, smoothstep(0.25, 1.0, shade));
		ROUGHNESS = 0.90 - 0.10 * worn;
		SPECULAR = 0.22;
		AO = shade;
		AO_LIGHT_AFFECT = 0.5;
		lean = (grain.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.55 * step(0.6, n.y);
	} else {
		vec2 at = place.xz / across;
		vec3 color = texture(color_map, at).rgb;
		vec3 orm = texture(orm_map, at).rgb;
		// Large soft differences, so the picture does not show that it repeats.
		float far = soft_noise(place.xz * vec2(0.10, 0.31)) * 0.65 + soft_noise(place.xz * vec2(0.27, 0.06) + 9.0) * 0.35;
		color *= mix(color_a.rgb, color_b.rgb, far) * 2.0;
		vec2 out_ = max(abs(place.xz) - room - vec2(0.5), 0.0);
		float beside = 1.0 - 0.42 * exp(-dot(out_, out_) * 3.5);
		ALBEDO = mix(color * shade_tint.rgb, color, mix(1.0, orm.r, 0.8) * beside);
		ROUGHNESS = clamp(orm.g, 0.2, 1.0);
		SPECULAR = 0.4;
		AO = orm.r * beside;
		AO_LIGHT_AFFECT = 0.5;
		lean = (texture(normal_map, at).rg * 2.0 - 1.0) * vec2(1.0, -1.0);
	}
	n = normalize(n + vec3(lean.x, 0.0, lean.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
