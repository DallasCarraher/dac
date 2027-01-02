shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled;
// Lies over the commander's skin: a violet rim while his shield is up, and a white flash when he is hurt.

uniform float shield = 0.0;
uniform float flash = 0.0;
uniform vec3 shield_color : source_color = vec3(0.55, 0.2, 1.0);

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	float ripple = 0.75 + 0.25 * sin(TIME * 9.0 + UV.y * 40.0);
	ALBEDO = shield_color * shield * (0.03 + rim * ripple * 0.55) + vec3(flash * 0.7);
}
