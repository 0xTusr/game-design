shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Soft vinyl-toy skin for characters. The mesh's vertex colours are paint masks:
// R = belly, G = accent, B = mouth inside, A = baked contact shadow.
// Two at once are the costume colours: R+G = kit 0, R+B = kit 1, G+B = kit 2. A model without a costume never has two at once,
// apart from the soft edge between two of them, so its kit colours are the accent, the mouth and the mouth.

uniform vec4 main_color : source_color = vec4(0.95, 0.35, 0.4, 1.0);
uniform vec4 belly_color : source_color = vec4(1.0, 0.86, 0.72, 1.0);
uniform vec4 accent_color : source_color = vec4(0.75, 0.15, 0.4, 1.0);
uniform vec4 mouth_color : source_color = vec4(0.33, 0.04, 0.12, 1.0);
uniform vec4 kit_0 : source_color = vec4(0.75, 0.15, 0.4, 1.0);
uniform vec4 kit_1 : source_color = vec4(0.33, 0.04, 0.12, 1.0);
uniform vec4 kit_2 : source_color = vec4(0.33, 0.04, 0.12, 1.0);
uniform vec4 shade_tint : source_color = vec4(0.62, 0.42, 0.85, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.88, 1.0);
uniform float height = 1.4;
uniform float gradient : hint_range(0.0, 1.0) = 0.30;
uniform float shadow_paint : hint_range(0.0, 1.0) = 0.65;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.35;
uniform float crisp : hint_range(0.0, 2.0) = 0.65; // the sharp line of light along the top of the outline
uniform float roughness : hint_range(0.0, 1.0) = 0.42;
uniform float flash : hint_range(0.0, 1.0) = 0.0; // just hit: blinks white, cannot be hit again
uniform float softness : hint_range(0.0, 1.0) = 0.45; // how far light wraps round the body

varying float v_height;

void vertex() {
	v_height = VERTEX.y / height;
}

void fragment() {
	vec3 color = mix(mix(main_color.rgb, belly_color.rgb, COLOR.r), mix(accent_color.rgb, kit_0.rgb, COLOR.r), COLOR.g);
	color = mix(color, mix(mix(mouth_color.rgb, kit_1.rgb, COLOR.r), mix(kit_2.rgb, mouth_color.rgb, COLOR.r), COLOR.g), COLOR.b);
	// Painted light: tinted (never grey) toward the feet and in the creases.
	float low = 1.0 - smoothstep(0.0, 0.85, v_height);
	color = mix(color, color * shade_tint.rgb, low * gradient);
	float crease = 1.0 - smoothstep(0.15, 0.95, COLOR.a);
	color = mix(color, color * shade_tint.rgb * 0.8, crease * shadow_paint);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float from_above = smoothstep(-0.2, 0.9, world_normal.y);
	ALBEDO = mix(color, vec3(1.0), flash);
	// A soft glow along the outline, and inside it a thin crisp line, as if a lamp stands behind the toy.
	float line = smoothstep(0.66, 0.80, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	EMISSION = mix(color, rim_color.rgb, 0.5) * (fresnel + line * crisp) * from_above * rim_strength + vec3(flash * 0.35);
	ROUGHNESS = roughness;
	SPECULAR = 0.45;
	AO = mix(1.0, COLOR.a, 0.5);
	AO_LIGHT_AFFECT = 0.15;
}

// Soft wrapped light plus a round vinyl highlight. (Godot's screen-space skin glow drew
// rings along the outline of small characters, so the softness is done here instead.)
void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrapped = clamp((facing + softness) / (1.0 + softness), 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * wrapped * ATTENUATION * LIGHT_COLOR / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	float shine = pow(max(dot(NORMAL, half_way), 0.0), mix(160.0, 12.0, ROUGHNESS));
	SPECULAR_LIGHT += shine * smoothstep(0.0, 0.2, facing) * ATTENUATION * LIGHT_COLOR / PI * 0.35 * SPECULAR_AMOUNT;
	// A thin coat of lacquer on top: a small, sharp glint that makes edges look crisp.
	float glint = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 220.0);
	SPECULAR_LIGHT += glint * smoothstep(0.0, 0.2, facing) * ATTENUATION * LIGHT_COLOR / PI * 0.55 * SPECULAR_AMOUNT * 0.7;
}
