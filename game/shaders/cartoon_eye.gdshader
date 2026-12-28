shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;
// A glossy cartoon eye on a plain sphere facing +Z: white, iris, pupil, two highlights and
// skin-coloured eyelids. Everything is a number, so code can blink, look around and emote.

uniform vec4 white_color : source_color = vec4(0.99, 0.985, 0.97, 1.0);
uniform vec4 iris_color : source_color = vec4(0.25, 0.16, 0.42, 1.0);
uniform vec4 pupil_color : source_color = vec4(0.05, 0.03, 0.09, 1.0);
uniform vec4 lid_color : source_color = vec4(0.95, 0.35, 0.4, 1.0);
uniform vec2 look = vec2(0.0, 0.0); // -1..1 left/right, down/up
uniform float iris_size = 0.60;
uniform float pupil_size = 0.40;
uniform float lid_top : hint_range(-1.2, 1.2) = 0.80;    // height the upper lid reaches down to
uniform float lid_bottom : hint_range(-1.2, 1.2) = -0.95;
uniform float hood : hint_range(-1.1, 1.0) = -1.1;        // eyes on stalks: skin covers everything behind this depth
uniform float lid_tilt : hint_range(-1.0, 1.0) = 0.0;    // plus = angry, minus = sad (mirrored per eye)

varying vec3 v_dir;

void vertex() {
	v_dir = normalize(VERTEX);
}

float disc(vec2 p, vec2 c, float r) {
	float d = length(p - c) - r;
	return 1.0 - smoothstep(-fwidth(d), fwidth(d), d);
}

void fragment() {
	vec3 d = normalize(v_dir);
	float front = step(0.0, d.z);
	vec2 c = look * 0.35;
	vec3 color = white_color.rgb;
	float iris = disc(d.xy, c, iris_size) * front;
	float pupil = disc(d.xy, c, pupil_size) * front;
	vec3 iris_paint = mix(iris_color.rgb * 1.9, iris_color.rgb * 0.7, smoothstep(-iris_size, iris_size, d.y - c.y));
	// Threads that run out from the pupil, lighter near it, and a dark ring where the iris ends. They fade before they are finer than a point of the screen.
	vec2 from_middle = d.xy - c;
	float out_there = length(from_middle);
	float angle = atan(from_middle.y, from_middle.x);
	float threads = sin(angle * 19.0 + 1.7 * sin(angle * 5.0)) * 0.6 + sin(angle * 43.0 + 2.0) * 0.4;
	iris_paint *= 1.0 + 0.20 * threads * (1.0 - smoothstep(0.01, 0.045, fwidth(out_there)));
	iris_paint = mix(iris_paint, iris_color.rgb * 2.4 + 0.05, 0.35 * (1.0 - smoothstep(pupil_size, pupil_size + 0.10, out_there)));
	iris_paint *= mix(1.0, 0.42, smoothstep(iris_size - 0.10, iris_size - 0.01, out_there));
	color = mix(color, iris_paint, iris);
	color = mix(color, pupil_color.rgb, pupil);
	float shine = max(disc(d.xy, c + vec2(-0.17, 0.24), 0.155), disc(d.xy, c + vec2(0.16, -0.20), 0.07)) * front;
	color = mix(color, vec3(1.0), shine);
	// Shade under the upper lid so the eye sits in the head.
	float top = lid_top + d.x * lid_tilt;
	float under = smoothstep(top - 0.35, top, d.y);
	color *= mix(vec3(1.0), vec3(0.66, 0.60, 0.76), under * (1.0 - shine));
	// The white turns a little warm and dark toward the edge of the ball.
	color *= mix(vec3(1.0), vec3(0.86, 0.78, 0.84), smoothstep(0.55, 1.0, length(d.xy)) * (1.0 - iris) * front);
	float lid = max(smoothstep(top - 0.02, top + 0.02, d.y), 1.0 - smoothstep(lid_bottom - 0.02, lid_bottom + 0.02, d.y));
	lid = max(lid, 1.0 - smoothstep(hood - 0.02, hood + 0.02, d.z));
	// The lid is thick: a dark line where it touches the eye, its lit edge above that, and two folds in the skin.
	float height = d.y - top;
	float touch = (1.0 - smoothstep(0.0, 0.035, abs(height + 0.012))) * front * step(-1.0, top - 1.0) * (1.0 - step(1.05, top));
	vec3 skin = lid_color.rgb;
	float rim = smoothstep(0.0, 0.03, height) * (1.0 - smoothstep(0.05, 0.10, height));
	float fold = (1.0 - smoothstep(0.0, 0.028, abs(height - 0.17))) * step(0.0, d.z);
	skin *= 1.0 + 0.16 * rim - 0.16 * fold;
	color = mix(color, skin, lid);
	color *= 1.0 - 0.45 * touch;
	ALBEDO = color;
	EMISSION = vec3(1.0) * shine * (1.0 - lid) * 0.6;
	ROUGHNESS = mix(0.08, 0.45, lid);
	SPECULAR = 0.6;
}
