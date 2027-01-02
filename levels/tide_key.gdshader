shader_type spatial;
uniform sampler2D cuts : filter_linear_mipmap, repeat_disable;
uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 light_color : source_color;
uniform int mark;
varying vec2 face;

void vertex() {
	face = VERTEX.xz;
}

void fragment() {
	vec3 grain = texture(rock, face * 0.86).rgb;
	float radius = length(face);
	// Cut the pictogram into a pitted face, leaving a worn channel around it.
	vec2 uv = face * 1.07 + 0.5 + (grain.rg - 0.5) * 0.022;
	uv.x = (uv.x + float(mark)) / 5.0;
	float line = texture(cuts, uv).a;
	float lip = texture(cuts, uv + vec2(0.0, 0.035)).a;
	float wear = texture(rock, face * 3.6).r;
	float r = radius + (wear - 0.5) * 0.009;
	float rim = smoothstep(0.423,0.435,r) + 0.62 * (1.0-smoothstep(0.004,0.012,abs(r-0.375)));
	float notches = smoothstep(0.77,0.89,cos(20.0*atan(face.y,face.x))) * smoothstep(0.382,0.402,r);
	vec3 jade = grain * vec3(0.24, 0.58, 0.48);
	vec3 brass = grain * vec3(1.5, 1.12, 0.67);
	ALBEDO = mix(jade, brass, rim) * (1.0 - lip * 0.82) * (1.0 - 0.82 * notches);
	EMISSION = light_color * line * (0.38 + 0.55*wear + 0.18*sin(TIME*2.0 - face.x*4.0));
	ROUGHNESS = 0.84;
}
