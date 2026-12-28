shader_type spatial;
// Cartoon lava: dark plates of crust that drift and slowly melt, with fire in the cracks between them, and bubbles that swell and pop.
// Rises and falls a little. One look at the nine nearest plates per dot, so a weak graphics card can do it full screen.
render_mode specular_disabled;
#include "res://shaders/noise.gdshaderinc"

uniform vec3 fire : source_color = vec3(1.0, 0.72, 0.22); // the hottest line, in the middle of a crack
uniform vec3 hot : source_color = vec3(1.0, 0.38, 0.08);
uniform vec3 warm : source_color = vec3(0.70, 0.12, 0.07);
uniform vec3 crust : source_color = vec3(0.30, 0.07, 0.12);
uniform float plate = 1.9; // metres from one plate to the next
uniform float speed = 1.0;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += 0.07 * sin(place.x * 0.9 + TIME * 0.9) * sin(place.z * 1.1 - TIME * 0.7);
}

void fragment() {
	float t = TIME * speed;
	vec2 p = place.xz / plate + vec2(t * 0.035, -t * 0.02);
	float wander = vnoise(p * 1.7 + t * 0.10);
	float rough = vnoise(p * 6.0 - t * 0.05);
	p += (vec2(wander, 1.0 - wander) - 0.5) * 0.55 + (rough - 0.5) * 0.07; // crooked edges
	// The two nearest plates: between them runs the crack.
	vec2 at = floor(p);
	float near = 9.0;
	float next = 9.0;
	vec2 toward = vec2(0.0);
	float who = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = at + vec2(float(x), float(y));
			float own = hash(cell);
			vec2 spot = cell + 0.5 + 0.36 * vec2(sin(t * 0.23 + own * 6.3), cos(t * 0.19 + own * 17.0));
			vec2 way = spot - p;
			float far = dot(way, way);
			if (far < near) {
				next = near;
				near = far;
				toward = way;
				who = own;
			} else if (far < next) {
				next = far;
			}
		}
	}
	near = sqrt(near);
	next = sqrt(next);
	// Every plate melts and hardens in its own time.
	float melt = 0.10 + 0.22 * smoothstep(0.1, 1.0, 0.5 + 0.5 * sin(t * 0.45 + who * 40.0));
	float gap = next - near;
	float crack = 1.0 - smoothstep(melt * 0.45, melt + 0.10, gap + (rough - 0.5) * 0.10);
	float core = 1.0 - smoothstep(0.0, melt * 0.60, gap);
	float glow = 1.0 - smoothstep(melt, melt + 0.42, gap); // light from the crack on the edge of the plate

	// A plate is a little thicker at its upper edge: painted light, so it needs no lamp.
	float upper = clamp(dot(normalize(toward + 0.0001), vec2(0.35, 0.93)) * 0.5 + 0.5, 0.0, 1.0);
	vec3 rock = crust * (0.75 + 0.40 * who + 0.35 * rough);
	rock = mix(rock, crust * 2.1, upper * smoothstep(0.42, 0.24, gap) * 0.55);
	rock = mix(rock, warm, glow * 0.75);
	vec3 flow = mix(hot, fire, core * (0.65 + 0.35 * wander));
	vec3 color = mix(rock, flow, crack);

	// Bubbles: a glowing dome that swells, pops, and leaves a ring.
	vec2 b = place.xz / 1.7;
	vec2 home = floor(b);
	float seed = hash(home + 31.0);
	float age = fract(t * 0.16 + seed);
	vec2 off = fract(b) - 0.5 - 0.22 * (vec2(hash(home + 5.0), hash(home + 9.0)) - 0.5);
	float r = length(off);
	float some = step(0.62, seed);
	float dome = some * step(age, 0.62) * (1.0 - smoothstep(0.17, 0.20, r / max(smoothstep(0.0, 0.62, age), 0.05)));
	float ring = some * step(0.62, age) * (1.0 - smoothstep(0.0, 0.045, abs(r - 0.20 - (age - 0.62) * 0.55))) * (1.0 - smoothstep(0.62, 0.95, age));
	vec3 skin = mix(hot, fire, smoothstep(0.10, -0.16, off.y + off.x * 0.4));
	color = mix(color, skin, dome);
	color = mix(color, fire, ring);

	float heat = max(max(crack * (0.70 + 0.30 * core), dome * 0.85), ring);
	ALBEDO = color * 0.5;
	ROUGHNESS = 0.8;
	// Only the hottest line is bright enough to bloom.
	EMISSION = color * (mix(0.20, 0.82, heat) + 0.42 * crack * core * (0.8 + 0.2 * sin(t * 1.7 + who * 9.0))) + warm * glow * 0.10;
}
