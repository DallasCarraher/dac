shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.35, 0.88, 1.0, 0.88);
uniform float arc_length : hint_range(0.5, 3.5) = 2.55;
uniform float width : hint_range(0.05, 0.6) = 0.31;
instance uniform float phase = 0.0;

void vertex() {
	// Sweep back from the toe. The trailing edge rides lower as the foot lifts.
	float t = UV.y;
	float span = smoothstep(0.16, 0.44, phase);
	float angle = t * arc_length * span - 0.10;
	float lift = sin(PI * phase);
	float taper = sin(PI * pow(t, 0.66));
	vec3 center = vec3(cos(angle) * 1.56, 0.18 + 0.72 * lift - 0.24 * t, sin(angle) * 1.56);
	vec3 across = vec3(cos(angle), 0.70, sin(angle));
	VERTEX = center + across * (UV.x - 0.5) * width * taper;
}

void fragment() {
	float edge = smoothstep(0.55, 0.83, UV.x);
	float fade = smoothstep(0.16, 0.28, phase) * (1.0 - smoothstep(0.72, 0.94, phase));
	ALBEDO = mix(tint.rgb, vec3(1.0), edge);
	ALPHA = tint.a * fade * smoothstep(0.0, 0.72, UV.x) * (1.0 - smoothstep(0.45, 1.0, UV.y));
}
