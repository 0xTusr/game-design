shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// Models from the studio (tools/studio): colour, bumps and roughness baked from a much finer copy, in three pictures.
// orm: red = soft shade, green = roughness, blue = what it is: 0 plain, a quarter = leaf (light shines through), half = cloth (a soft fuzzy edge and a weave), 1 = metal.
// UV = the place on those pictures, UV2 = metres along the surface, for the grain that repeats. The same soft light as every other toy.
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 shade_tint : source_color = vec4(0.72, 0.52, 0.80, 1.0);
uniform vec4 haze : source_color = vec4(0.62, 0.66, 0.80, 1.0);
uniform float quiet : hint_range(0.0, 1.0) = 0.0; // background toys: calmer, closer to the room's haze
uniform float bumpy : hint_range(0.0, 2.0) = 1.0;
uniform float grain_size = 0.42;   // metres one repeat of the weave covers
uniform float grain_strength : hint_range(0.0, 2.0) = 0.8;
uniform float sheen : hint_range(0.0, 1.0) = 0.35; // the light fuzz along the outline of cloth
uniform vec4 through : source_color = vec4(0.0); // leaves: the colour of light that shines through, a = how much
uniform float softness : hint_range(0.0, 1.0) = 0.35;
uniform float glow : hint_range(0.0, 4.0) = 0.0;

varying float cloth;
varying float metal;
varying float leaf;

void fragment() {
	vec3 orm = texture(orm_map, UV).rgb;
	cloth = 1.0 - clamp(abs(orm.b * 2.0 - 1.0) * 2.4, 0.0, 1.0);
	leaf = 1.0 - clamp(abs(orm.b * 4.0 - 1.0) * 1.3, 0.0, 1.0);
	metal = smoothstep(0.75, 0.95, orm.b);
	vec3 bump = texture(normal_map, UV).xyz * 2.0 - 1.0;
	vec3 normal = normalize(TANGENT * bump.x * bumpy + BINORMAL * bump.y * bumpy + NORMAL * sqrt(max(1.0 - dot(bump.xy, bump.xy), 0.05)));
	vec3 color = texture(color_map, UV).rgb * tint.rgb;
	// The weave, laid out in metres: its own two directions, worked out from the picture on the screen.
	vec2 at = UV2 / grain_size;
	vec3 grain = texture(grain_map, at).rgb;
	vec2 lean = (grain.rg * 2.0 - 1.0) * grain_strength * cloth;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec2 ux = dFdx(at);
	vec2 uy = dFdy(at);
	vec3 across = cross(py, normal) * ux.x + cross(normal, px) * uy.x;
	vec3 along = cross(py, normal) * ux.y + cross(normal, px) * uy.y;
	float size = inversesqrt(max(max(dot(across, across), dot(along, along)), 1e-20));
	normal = normalize(normal + (across * lean.x + along * lean.y) * size);
	NORMAL = normal;
	color *= 1.0 - cloth * grain_strength * 0.30 * (0.62 - grain.b);

	float grey = dot(color, vec3(0.3, 0.59, 0.11));
	color = mix(color, mix(vec3(grey), haze.rgb, 0.55), quiet * 0.6);
	color = mix(color, color * shade_tint.rgb, (1.0 - orm.r) * 0.55);
	ALBEDO = color * (1.0 - 0.25 * metal);
	ROUGHNESS = clamp(orm.g, 0.06, 1.0);
	METALLIC = metal * 0.55; // toys: brass that still shows its colour without a room to mirror
	SPECULAR = mix(0.45, 0.18, cloth);
	float edge = 1.0 - clamp(dot(normal, VIEW), 0.0, 1.0);
	float from_above = smoothstep(-0.3, 0.9, (INV_VIEW_MATRIX * vec4(normal, 0.0)).y);
	float rim = pow(edge, 3.0) * from_above * mix(0.20, 0.10, cloth);
	float fuzz = pow(edge, 2.0) * cloth * sheen * (0.35 + 0.65 * from_above);
	EMISSION = (mix(color, vec3(1.0, 0.95, 0.88), 0.45) * rim + mix(color, vec3(1.0), 0.18) * fuzz * 0.55) * orm.r * (1.0 - quiet * 0.6) + color * glow;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.45;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrapped = clamp((facing + softness) / (1.0 + softness), 0.0, 1.0);
	DIFFUSE_LIGHT += wrapped * wrapped * ATTENUATION * LIGHT_COLOR / PI;
	// Light from behind that comes through a leaf.
	float behind = clamp(-facing * 0.8 + 0.25, 0.0, 1.0) * (0.45 + 0.55 * pow(max(dot(VIEW, -LIGHT), 0.0), 3.0));
	DIFFUSE_LIGHT += through.rgb * through.a * leaf * behind * mix(0.35, 1.0, ATTENUATION) * LIGHT_COLOR / PI;
	float rough = max(ROUGHNESS, 0.06);
	float power = 2.0 / (rough * rough * rough * rough + 0.0008);
	float shine = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), min(power, 900.0)) * min(power, 900.0) * 0.045;
	SPECULAR_LIGHT += min(shine, 9.0) * smoothstep(0.0, 0.2, facing) * ATTENUATION * LIGHT_COLOR / PI * SPECULAR_AMOUNT * mix(vec3(0.22), ALBEDO * 1.6, metal) * (1.0 - cloth * 0.8);
}
