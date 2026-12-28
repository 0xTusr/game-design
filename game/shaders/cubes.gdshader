shader_type spatial;
// The painted cubes of Trace Race. COLOR = the owner's paint, INSTANCE_CUSTOM.r = how fresh it is (glows),
// INSTANCE_CUSTOM.g = the owner's shape on top (Marks.SHAPES, counted from 1; 0 = none), so nobody needs the colour.
varying float fresh;
varying float top;
varying flat float shape;
varying vec2 on_top;

void vertex() {
	fresh = INSTANCE_CUSTOM.r;
	shape = INSTANCE_CUSTOM.g;
	top = NORMAL.y;
	on_top = VERTEX.xz;
}

float box(vec2 p, vec2 half_size) {
	vec2 d = abs(p) - half_size;
	return max(d.x, d.y);
}

// Below 0 inside the shape. p is -1 to 1 across it, y toward the camera.
float shape_at(vec2 p, int which) {
	vec2 a = vec2(abs(p.x), p.y);
	if (which == 1) { // dot
		return length(p) - 0.85;
	} else if (which == 2) { // square
		return box(p, vec2(0.75));
	} else if (which == 3) { // triangle, point away from the camera
		return max(a.x * 0.866 - a.y * 0.5 - 0.45, a.y - 0.65);
	} else if (which == 4) { // star
		float turn = atan(p.x, -p.y);
		float part = abs(mod(turn + 0.6283, 1.2566) - 0.6283);
		vec2 q = length(p) * vec2(cos(part), sin(part));
		return dot(q - vec2(1.0, 0.0), normalize(vec2(0.588, 0.573)));
	} else if (which == 5) { // diamond
		return (a.x * 1.25 + abs(a.y) - 1.0) * 0.62;
	} else if (which == 6) { // heart
		float lobes = length(vec2(a.x - 0.4, p.y + 0.3)) - 0.48;
		float point = max(a.x * 0.74 + p.y * 0.67 - 0.57, -p.y - 0.3);
		return min(lobes, point);
	} else if (which == 7) { // plus
		return min(box(p, vec2(0.9, 0.3)), box(p, vec2(0.3, 0.9)));
	} else if (which == 8) { // moon
		return max(length(p) - 0.9, 0.72 - length(p - vec2(0.45, -0.3)));
	} else if (which == 9) { // six corners
		return max(a.x * 0.866 + abs(a.y) * 0.5, abs(a.y)) - 0.8;
	}
	// hourglass
	return max(abs(p.y) - 0.85, a.x - abs(p.y) * 0.75 - 0.08);
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));  // colours of a MultiMesh arrive as they are typed
	ALBEDO = paint * mix(0.62, 1.0, smoothstep(0.2, 0.9, top));
	if (shape > 0.5 && top > 0.9) {
		float edge = shape_at(on_top / 0.24, int(shape + 0.5));
		float inside = 1.0 - smoothstep(-0.06, 0.06, edge);
		// Light on a dark paint, dark on a light one.
		vec3 ink = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11)) > 0.45 ? paint * 0.28 : mix(paint, vec3(1.0), 0.6);
		ALBEDO = mix(ALBEDO, ink, inside);
	}
	ROUGHNESS = 0.55;
	EMISSION = paint * (0.16 * COLOR.a + 1.5 * fresh);
}
