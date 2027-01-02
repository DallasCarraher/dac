shader_type spatial;
render_mode cull_disabled;

uniform sampler2D skin : source_color, filter_linear_mipmap;
uniform float blink;
uniform float laugh;
uniform float surprise;

void fragment() {
	ALBEDO = texture(skin, UV).rgb;
	ROUGHNESS = 1.0;
	// Vertex colors carry bind-space coordinates. Both eyes share a curved lid.
	float x = abs(COLOR.r - 0.5);
	float y = COLOR.g - 0.5;
	float joy = smoothstep(0.45, 0.95, laugh);
	if (COLOR.b > 0.55 && (blink > 0.0 || joy > 0.0)) {
		vec2 eye = (vec2(x, y) - vec2(0.19, 0.14)) / vec2(0.101, 0.119);
		float edge = 0.14 - 0.47 * eye.x * eye.x + joy * (0.19 - 0.28 * eye.x * eye.x);
		float gap = abs(eye.y - edge) - (1.0 - max(blink, joy)) * 1.55;
		float lid = 1.0 - smoothstep(0.95, 1.08, length(eye));
		lid *= smoothstep(0.045, 0.068, y) * smoothstep(-0.12, 0.0, gap);
		vec3 peach = vec3(1.0, 0.53, 0.24) * (0.9 + 0.1 * eye.y);
		vec3 lid_color = mix(vec3(0.055, 0.018, 0.01), peach, smoothstep(0.05, 0.18, gap - 0.06 * joy));
		ALBEDO = mix(ALBEDO, lid_color, lid);
		vec2 cheek = (vec2(x, y) - vec2(0.24, 0.014)) / vec2(0.082, 0.04);
		ALBEDO = mix(ALBEDO, vec3(1.0, 0.14, 0.08), joy * 0.75 * (1.0 - smoothstep(0.3, 1.0, length(cheek))));
	}
	if (COLOR.b > 0.65 && (laugh > 0.0 || surprise > 0.0) && x < 0.26) {
		float u = x / (0.24 + 0.02 * laugh);
		float smile = -0.078 + 0.065 * pow(u, 3.4);
		float opening = laugh * max(0.0, 1.0 - u * u);
		float top = smile + 0.042 * opening;
		float inside = min(y - smile + 0.128 * opening, top - y);
		// A round gasp in flight opens into a toothy grin on landing.
		float gasp = 0.092 * surprise - length(vec2(x * 0.85, y + 0.111));
		float mask = max(smoothstep(-0.009, 0.004, inside) * smoothstep(0.0, 0.09, opening), smoothstep(-0.006, 0.006, gasp));
		vec3 mouth = mix(vec3(1.0, 0.12, 0.18), vec3(0.065, 0.005, 0.014), smoothstep(-0.14, -0.126, y + x * x * 2.5));
		float teeth = smoothstep(0.002, 0.012, y - top + 0.046 * opening);
		mouth = mix(mouth, vec3(1.0, 0.96, 0.8), teeth * smoothstep(0.0, 0.3, opening));
		ALBEDO = mix(ALBEDO, mouth, mask);
	}
}
