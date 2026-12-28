shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Soft vinyl-toy skin for characters. The mesh's vertex colours are paint masks:
// R = belly, G = accent, B = mouth inside, A = baked contact shadow.
// With pictures the same masks come crisp from paint_map, and the folds, seams and stitches from normal_map.
// orm_map: red = soft shade, green = roughness, blue = 0 skin, half = cloth, full = metal. Made by tools/characters/skin.py.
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
uniform sampler2D paint_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float pictures : hint_range(0.0, 1.0) = 0.0; // 1 = this model has its three pictures
uniform float bumpy : hint_range(0.0, 2.0) = 1.0;
uniform float height = 1.4;
uniform float gradient : hint_range(0.0, 1.0) = 0.30;
uniform float shadow_paint : hint_range(0.0, 1.0) = 0.65;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.35;
uniform float crisp : hint_range(0.0, 2.0) = 0.65; // the sharp line of light along the top of the outline
uniform float roughness : hint_range(0.0, 1.0) = 0.42;
uniform float flash : hint_range(0.0, 1.0) = 0.0; // just hit: blinks white, cannot be hit again
uniform float softness : hint_range(0.0, 1.0) = 0.45; // how far light wraps round the body

varying float v_height;
varying float cloth;
varying float metal;

void vertex() {
	v_height = VERTEX.y / height;
}

void fragment() {
	vec4 mask = COLOR;
	float rough = roughness;
	cloth = 0.0;
	metal = 0.0;
	if (pictures > 0.5) {
		vec3 orm = texture(orm_map, UV).rgb;
		mask = vec4(texture(paint_map, UV).rgb, orm.r);
		rough = orm.g;
		cloth = 1.0 - clamp(abs(orm.b * 2.0 - 1.0) * 1.6, 0.0, 1.0);
		metal = smoothstep(0.7, 0.95, orm.b);
		vec3 bump = texture(normal_map, UV).xyz * 2.0 - 1.0;
		bump.xy *= bumpy;
		NORMAL = normalize(TANGENT * bump.x + BINORMAL * bump.y + NORMAL * sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.05)));
	}
	vec3 color = mix(mix(main_color.rgb, belly_color.rgb, mask.r), mix(accent_color.rgb, kit_0.rgb, mask.r), mask.g);
	color = mix(color, mix(mix(mouth_color.rgb, kit_1.rgb, mask.r), mix(kit_2.rgb, mouth_color.rgb, mask.r), mask.g), mask.b);
	// Painted light: tinted (never grey) toward the feet and in the creases.
	float low = 1.0 - smoothstep(0.0, 0.85, v_height);
	color = mix(color, color * shade_tint.rgb, low * gradient);
	float crease = 1.0 - smoothstep(0.15, 0.95, mask.a);
	color = mix(color, color * shade_tint.rgb * 0.8, crease * shadow_paint);
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(edge, 3.0);
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float from_above = smoothstep(-0.2, 0.9, world_normal.y);
	ALBEDO = mix(color, vec3(1.0), flash);
	// A soft glow along the outline, and inside it a thin crisp line, as if a lamp stands behind the toy. Cloth has a soft fuzz instead.
	float line = smoothstep(0.66, 0.80, edge) * (1.0 - cloth);
	float fuzz = pow(edge, 2.0) * cloth * 0.30;
	EMISSION = (mix(color, rim_color.rgb, 0.5) * (fresnel + line * crisp) * from_above * rim_strength + mix(color, vec3(1.0), 0.2) * fuzz * (0.4 + 0.6 * from_above)) * mix(1.0, mask.a, pictures) + vec3(flash * 0.35);
	ROUGHNESS = rough;
	METALLIC = metal * 0.45; // toy metal: it keeps its colour in a room without much to mirror
	SPECULAR = mix(0.45, 0.2, cloth);
	AO = mix(1.0, mask.a, mix(0.5, 0.85, pictures));
	AO_LIGHT_AFFECT = mix(0.15, 0.35, pictures);
}

// Soft wrapped light plus a round vinyl highlight. (Godot's screen-space skin glow drew
// rings along the outline of small characters, so the softness is done here instead.)
void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrapped = clamp((facing + softness) / (1.0 + softness), 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * wrapped * ATTENUATION * LIGHT_COLOR / PI;
	float half_way = max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0);
	float lit = smoothstep(0.0, 0.2, facing);
	vec3 paint = mix(vec3(1.0), ALBEDO * 3.2, metal) * (1.0 - cloth * 0.85);
	float shine = pow(half_way, mix(160.0, 12.0, ROUGHNESS));
	SPECULAR_LIGHT += shine * lit * ATTENUATION * LIGHT_COLOR / PI * mix(0.35, 0.9, metal) * SPECULAR_AMOUNT * paint;
	// A thin coat of lacquer on top: a small, sharp glint that makes edges look crisp.
	float glint = pow(half_way, 220.0) * smoothstep(0.62, 0.30, ROUGHNESS);
	SPECULAR_LIGHT += glint * lit * ATTENUATION * LIGHT_COLOR / PI * mix(0.385, 1.2, metal) * SPECULAR_AMOUNT * paint;
}
