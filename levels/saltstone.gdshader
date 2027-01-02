shader_type spatial;
render_mode cull_disabled;

uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D growth : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D marks : filter_linear_mipmap, repeat_disable;
uniform vec3 glow : source_color;
uniform float row;

void fragment() {
	vec3 grain = texture(rock, UV).rgb;
	vec3 base = grain * COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		base = grain * pow(COLOR.rgb, vec3(2.2));
	}
	vec3 moss = texture(growth, UV*0.81).rgb;
	float stain = smoothstep(0.18, 0.49, moss.g + 0.34*grain.r - 0.28);
	base = mix(base, moss*vec3(1.28,0.82,0.38), stain * (COLOR.g > COLOR.r ? 0.34 : 0.12));
	ALBEDO = base;
	ROUGHNESS = 0.95;
	if (UV2.x > 0.0) {
		// The same scratch crosses several fragments, but disappears at broken edges.
		vec2 p = UV2 + (grain.rg - 0.4) * 0.009 + vec2(0.0, row);
		vec4 cut = texture(marks, p);
		float lip = texture(marks, p - vec2(0.0, 0.003)).a;
		float halo = textureLod(marks, p, 5.0).a;
		float pulse = 0.58 + 0.32*sin(TIME*1.65 - p.x*8.0 + p.y*5.0);
		float remaining = smoothstep(0.12, 0.64, grain.r + 0.18 - stain*0.32);
		ALBEDO = base * (1.0 + lip*0.65*remaining) * (1.0 - 0.88*cut.a*remaining);
		EMISSION = glow * pulse * remaining * (cut.r*cut.a*1.85 + halo*halo*0.9);
	}
}
