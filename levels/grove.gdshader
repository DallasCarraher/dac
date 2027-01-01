shader_type spatial;
render_mode cull_disabled;
uniform sampler2D canopy : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;
uniform float wind_strength : hint_range(0.0, 0.5) = 0.23;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
	// All leaves in a batch share a gust, with a smaller ripple at the tips.
	float phase = dot(pos.xz, vec2(0.39, 0.18)) - TIME*2.1;
	float gust = sin(phase) + 0.26*sin(phase*2.7 + pos.y*1.3);
	VERTEX.xz += vec2(0.85, 0.48)*gust*wind_strength*UV.x;
}

void fragment() {
	// World projection keeps the daubs at the same scale across batched objects.
	vec3 tint = COLOR.rgb;
	vec2 uv = vec2(pos.x - 0.61*pos.z, pos.z*0.58 - pos.y);
	if (tint.g > tint.r) {
		vec3 leaf = texture(canopy, uv*0.31).rgb;
		ALBEDO = mix(tint*tint, leaf*(0.60 + tint.g), 0.68);
	} else {
		vec3 rock = texture(stone, uv*0.235).rgb;
		ALBEDO = tint*tint * (0.46 + rock * vec3(1.5, 2.5, 3.2));
	}
	ROUGHNESS = 0.89;
}
