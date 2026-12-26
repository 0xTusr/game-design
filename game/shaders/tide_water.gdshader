shader_type spatial;
#include "noise.gdshaderinc"
#include "tide_waves.gdshaderinc"
// Water you can ride on, for every map that wants some. Long waves lift it, foam lies along everything that stands in it, the way
// to go is a lighter blue, and running water (`flow`) has streaks. No depth picture is read, so it is cheap in a browser: how near
// the next thing is comes from a small painted map (`mapped`), or from the colour of the mesh: red = near a bank, green = shallow, blue = how much of
// the waves gets there.
uniform vec4 deep : source_color = vec4(0.02, 0.24, 0.52, 1.0);
uniform vec4 middle : source_color = vec4(0.03, 0.47, 0.74, 1.0);
uniform vec4 shallow : source_color = vec4(0.12, 0.76, 0.84, 1.0);
uniform vec4 foam : source_color = vec4(0.95, 1.0, 1.0, 1.0);
uniform bool mapped = false;
uniform sampler2D shore : hint_default_black, filter_linear, repeat_disable;
uniform vec2 shore_size = vec2(100.0); // the map covers this many metres, round the middle of the world
uniform float flow = 0.0; // metres a second along UV.x (UV in metres)
uniform float fall = 0.0; // 1: it falls, mostly white
uniform float detail = 1.0; // 0: fewer small things (weak PCs)

varying vec3 world;
varying float lifted;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float here = calm * (mapped ? textureLod(shore, world.xz / shore_size + 0.5, 0.0).b : COLOR.b);
	float high = wave_at(world.xz) * here;
	lifted = high;
	VERTEX.y += high * swell;
	vec2 slope = wave_slope(world.xz) * swell * here;
	NORMAL = normalize(NORMAL + vec3(-slope.x, 0.0, -slope.y));
}

void fragment() {
	vec2 p = world.xz;
	vec2 shape = mapped ? texture(shore, world.xz / shore_size + 0.5).rg : COLOR.rg;
	float run = flow > 0.0 ? 1.0 : 0.0;
	vec2 q = mix(p, UV - vec2(TIME * flow, 0.0), run);
	float broad = vnoise(q * 0.13 + TIME * 0.05);
	float fine = vnoise(q * vec2(1.05, mix(1.05, 2.2, run)) + vec2(TIME * 0.35, -TIME * 0.22));

	// How deep it looks.
	float light = clamp(shape.g * 0.85 + (broad - 0.5) * 0.7 + lifted * 0.16, 0.0, 1.0);
	vec3 color = mix(deep.rgb, middle.rgb, smoothstep(0.0, 0.5, light));
	color = mix(color, shallow.rgb, smoothstep(0.42, 1.0, light));

	// The net of light, large and soft.
	float bent = vnoise(q * 0.42 - vec2(TIME * 0.16, -TIME * 0.12) + fine * 0.9);
	float net = 1.0 - smoothstep(0.0, 0.055 + 0.05 * light, abs(bent - 0.5));
	color = mix(color, shallow.rgb * 1.12 + 0.06, net * (0.16 + 0.34 * light));

	// Foam: a line right at the edge, and paler ones that wander out from it.
	float away = 1.0 - shape.r;
	float edge = smoothstep(0.0, 0.05, shape.r - (0.80 + 0.13 * fine));
	float band = fract(away * 2.6 - TIME * 0.22 + fine * 0.55);
	float lines = smoothstep(0.80, 0.86, band) * (1.0 - smoothstep(0.93, 0.99, band)) * smoothstep(0.12, 0.65, shape.r);
	// White caps on the highest waves.
	float caps = smoothstep(0.62, 0.95, lifted + (fine - 0.5) * 0.9) * smoothstep(0.30, 0.55, swell) * smoothstep(0.55, 0.8, bent);
	float white = max(max(edge, lines * 0.72), caps * 0.7);

	// Running water: long streaks, and arrows that show where it goes.
	float streak = vnoise(vec2(q.x * 0.35, UV.y * 2.6)) * 0.65 + vnoise(vec2(q.x * 0.9, UV.y * 5.5)) * 0.35;
	float arrow = fract((q.x + abs(UV.y) * 0.9) / 5.5);
	arrow = smoothstep(0.0, 0.03, arrow) * (1.0 - smoothstep(0.15, 0.20, arrow)) * (1.0 - smoothstep(1.7, 1.9, abs(UV.y)));
	white = mix(white, max(white, max(smoothstep(0.60, 0.70, streak) * 0.75, arrow * 0.85 * (1.0 - fall))), run);
	white = mix(white, max(white, smoothstep(0.34, 0.60, streak)), fall);
	color = mix(color, foam.rgb, white);

	// Small ripples only tip the light, they are not in the mesh.
	vec2 r = q + fine * 0.5;
	vec2 tip = 0.055 * vec2(0.8, 0.6) * cos(dot(r, vec2(0.8, 0.6)) * 3.1 + TIME * 2.1)
			+ 0.045 * vec2(-0.6, 0.8) * cos(dot(r, vec2(-0.6, 0.8)) * 4.3 + TIME * 2.6)
			+ 0.035 * vec2(0.1, -1.0) * cos(dot(r, vec2(0.1, -1.0)) * 6.1 + TIME * 3.3) * detail;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tip.x, 0.0, tip.y, 0.0)).xyz * (1.0 - white) * (1.0 - smoothstep(10.0, 45.0, -VERTEX.z)));

	// Looking along the water it takes on the colour of the room.
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	color = mix(color, vec3(0.42, 0.82, 0.94), glance * 0.35 * (1.0 - white));
	// Glitter, only close by.
	float glitter = vnoise(q * 4.3 + vec2(TIME * 0.9, 0.0)) * vnoise(q * 3.7 - vec2(0.0, TIME * 0.8));
	float close_by = 1.0 - smoothstep(18.0, 42.0, -VERTEX.z);
	EMISSION = vec3(1.0) * smoothstep(0.66, 0.74, glitter) * close_by * detail * (0.35 + 0.5 * light) + foam.rgb * white * 0.10;
	ALBEDO = color;
	ROUGHNESS = mix(0.16, 0.75, white);
	SPECULAR = mix(0.28, 0.10, white);
}
