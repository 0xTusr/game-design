shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_back;
// The glow round a laser: bright in the middle, soft at the rim, with pulses that run outwards.
// On a cylinder that lies along its own y axis.

uniform vec3 tint : source_color = vec3(1.0, 0.2, 0.15);
uniform float power = 1.0;
uniform float pace = 16.0;

varying float along;

void vertex() {
	along = VERTEX.y;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float soft = facing * facing;
	float pulse = 0.72 + 0.28 * sin(along * 5.5 - TIME * pace);
	ALBEDO = mix(tint, vec3(1.0), soft * soft * 0.45) * soft * pulse * power;
}
