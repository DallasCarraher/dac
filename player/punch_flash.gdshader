shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.08, 1.0);
instance uniform float age = 0.0;

void vertex() {
	// Face the camera so the flash reads from behind Dac as well as in profile.
	MODELVIEW_MATRIX = mat4(vec4(1,0,0,0), vec4(0,1,0,0), vec4(0,0,1,0), MODELVIEW_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x) + 0.32;
	float spread = 1.0 - pow(1.0 - age, 3.0);
	float spike = pow(max(0.0, cos(9.0 * angle)), 6.0) * (0.78 + 0.22 * sin(4.0 * angle));
	float outer = (0.31 + 0.66 * spike) * (0.73 + 0.27 * spread);
	float rays = 1.0 - smoothstep(outer - 0.05, outer, r);
	float hollow = smoothstep(0.0, 0.04, r + 0.05 - 0.65 * spread);
	ALBEDO = mix(vec3(1.0, 1.0, 0.88), tint.rgb, smoothstep(0.16, 0.50, r));
	ALPHA = rays * hollow * (1.0 - smoothstep(0.3, 1.0, age)) * tint.a;
}
