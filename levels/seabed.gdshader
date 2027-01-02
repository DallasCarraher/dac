shader_type spatial;
render_mode unshaded;

void fragment() {
	vec2 p = UV * 180.0;
	float swell = sin(p.x * 1.1 + TIME) + cos(p.y * 1.6 - TIME * 0.8);
	float sand = sin(p.y * 10.0 + 1.2 * sin(p.x * 2.0) + sin(p.y * 0.8));
	float light = sin(p.x * 2.2 + swell) + cos(p.y * 2.8 + 0.75 * swell);
	float net = 1.0 - smoothstep(0.0, 0.19, abs(light));
	ALBEDO = vec3(0.18, 0.49, 0.42) + vec3(0.17, 0.22, 0.18) * net + 0.024*sand + 0.045*swell;
}
