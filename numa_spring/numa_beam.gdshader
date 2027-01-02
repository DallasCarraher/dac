shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A faint column of light, so the player can find the spring from anywhere.

void fragment() {
	float middle = pow(abs(dot(normalize(NORMAL), VIEW)), 1.5);
	float fade = smoothstep(0.0, 0.9, UV.y * 2.0);
	ALBEDO = vec3(1.0, 0.97, 0.9) * middle * fade * (0.26 + 0.04 * sin(TIME * 5.0));
}
