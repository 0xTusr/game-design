// One sum of three long waves. TideCourse.wave() in game/scripts/tide_course.gd is the same sum: the boats float on it,
// so water, wake and everything afloat always agree. Change both or none.
uniform float clock = 0.0; // seconds, the same as in the physics
uniform float swell = 0.3; // how high the waves are, in metres
uniform float calm = 1.0; // 0: this piece of water lies still

const vec3 WAVE_ONE = vec3(0.86, 0.51, 0.42); // where it goes (x, z), and how short it is
const vec3 WAVE_TWO = vec3(-0.53, 0.85, 0.71);
const vec3 WAVE_THREE = vec3(0.20, -0.98, 1.15);

float wave_at(vec2 p) {
	return 0.55 * sin(dot(p, WAVE_ONE.xy) * WAVE_ONE.z + clock * 1.1) + 0.30 * sin(dot(p, WAVE_TWO.xy) * WAVE_TWO.z + clock * 1.6)
			+ 0.15 * sin(dot(p, WAVE_THREE.xy) * WAVE_THREE.z + clock * 2.3);
}

vec2 wave_slope(vec2 p) {
	return 0.55 * WAVE_ONE.z * WAVE_ONE.xy * cos(dot(p, WAVE_ONE.xy) * WAVE_ONE.z + clock * 1.1)
			+ 0.30 * WAVE_TWO.z * WAVE_TWO.xy * cos(dot(p, WAVE_TWO.xy) * WAVE_TWO.z + clock * 1.6)
			+ 0.15 * WAVE_THREE.z * WAVE_THREE.xy * cos(dot(p, WAVE_THREE.xy) * WAVE_THREE.z + clock * 2.3);
}
