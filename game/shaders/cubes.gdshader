shader_type spatial;
// The painted cubes of Trace Race. COLOR = the owner's paint, INSTANCE_CUSTOM.r = how fresh it is (glows).
varying float fresh;
varying float top;

void vertex() {
	fresh = INSTANCE_CUSTOM.r;
	top = NORMAL.y;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));  // colours of a MultiMesh arrive as they are typed
	ALBEDO = paint * mix(0.62, 1.0, smoothstep(0.2, 0.9, top));
	ROUGHNESS = 0.55;
	EMISSION = paint * (0.16 * COLOR.a + 1.5 * fresh);
}
