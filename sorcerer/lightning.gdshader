shader_type spatial;
// One strand of violet Numa: a pale core that fades to violet at the edges of the ribbon.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.5, 0.14, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.96, 0.85, 1.0, 1.0);

void fragment() {
	float edge = abs(UV.x * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.12, 0.38, edge);
	ALBEDO = mix(color.rgb, core_color.rgb, core);
	ALPHA = max(core, 0.7 * (1.0 - smoothstep(0.25, 1.0, edge))) * COLOR.a;
}
