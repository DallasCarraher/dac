shader_type spatial;
render_mode unshaded, shadows_disabled;
// Lies over Dac's skin while raw Numa fills him: his hair turns white and shines, and his outline lights up.

uniform sampler2D albedo : source_color, hint_default_black;
// 0 on meshes without hair, 1 on the head.
uniform float hair = 0.0;
instance uniform float glow = 0.0;

void fragment() {
	vec3 skin = texture(albedo, UV).rgb;
	// His hair is pure orange and red. Skin and eyes have blue in them, so blue tells the two apart.
	float strand = hair * smoothstep(0.03, 0.08, skin.r) * (1.0 - smoothstep(0.02, 0.06, skin.b));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	// The light and dark locks stay a little apart, so the hair keeps its shape.
	float shade = 0.62 + 0.55 * smoothstep(0.0, 0.3, skin.g);
	float wander = TIME * 1.6 + UV.x * 14.0 + UV.y * 9.0;
	vec3 pearl = vec3(1.0) + 0.1 * cos(vec3(wander, wander + 2.1, wander + 4.2));
	ALBEDO = mix(vec3(1.3), pearl * shade * (1.12 + 0.1 * sin(TIME * 7.0)), strand);
	ALPHA = clamp(max(strand * smoothstep(0.0, 0.6, glow), rim * 0.55 * glow), 0.0, 1.0);
}
