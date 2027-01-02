shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Ribbons of pearly light that curl upward. The quad turns to face the camera but stays upright.

const int RIBBONS = 5;

void vertex() {
	vec3 toward = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	float angle = atan(toward.x, toward.z);
	float c = cos(angle);
	float s = sin(angle);
	VERTEX = vec3(VERTEX.x * c, VERTEX.y, -VERTEX.x * s);
}

void fragment() {
	float height = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float body = 0.0;
	float shine = 0.0;
	for (int i = 0; i < RIBBONS; i++) {
		float n = float(i);
		float top = 0.62 + 0.38 * fract(n * 0.618 + 0.4);
		float up = height / top;
		float middle = (n - 2.0) * 0.16 * (1.0 - up * 0.5) + sin(up * 5.0 - TIME * 3.2 + n * 1.9) * 0.26 * up;
		// Fat at the foot, pointed at the tip.
		float width = 0.36 * (1.0 - up) * (0.6 + 0.4 * sin(up * 9.0 - TIME * 4.0 + n)) + 0.02;
		float inside = (1.0 - smoothstep(width * 0.75, width, abs(x - middle))) * step(up, 1.0);
		body = max(body, inside);
		shine = max(shine, inside * (1.0 - smoothstep(0.0, width * 0.6, abs(x - middle))));
	}
	// Mother of pearl: almost white, with a hint of all four Numa colors drifting through.
	float drift = height * 5.0 + x * 2.0 - TIME * 1.3;
	vec3 pearl = vec3(0.93, 0.9, 0.9) + 0.13 * cos(vec3(drift, drift + 2.1, drift + 4.2));
	ALBEDO = mix(pearl, vec3(1.45), shine * 0.8);
	ALPHA = body * (0.72 + 0.28 * shine);
}
