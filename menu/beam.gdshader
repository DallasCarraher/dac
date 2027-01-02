shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Bright at the lamp, gone at the far end, with soft sides.
uniform float strength = 0.0;
varying float far;

void vertex() {
	far = 0.5 - VERTEX.y / 130.0;
}

void fragment() {
	float side = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = vec3(1.0, 0.84, 0.52);
	ALPHA = strength * pow(1.0 - far, 1.8) * smoothstep(0.0, 0.8, side);
}
