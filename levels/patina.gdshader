shader_type spatial;
render_mode cull_disabled;

uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D moss : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	// Project across seams so stains run from one arch stone onto the next.
	vec2 uv = abs(face.x) > abs(face.z) ? world.zy : world.xy;
	if (abs(face.y) > max(abs(face.x), abs(face.z))) {
		uv = world.xz;
	}
	vec3 mineral = texture(stone, uv * 0.24).rgb;
	vec3 lichen = texture(moss, uv * 0.42).rgb;
	float grain = texture(stone, uv * 1.16).r;
	float damp = texture(moss, uv * 0.14).g;
	vec3 base = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		base = pow(base, vec3(2.2));
	}
	float wear = mineral.r + grain * 0.32;
	float growth = damp + lichen.g * 0.48 + max(face.y, 0.0) * 0.34;
	vec3 aged = base * clamp(0.42 + wear, 0.48, 1.17);
	aged = mix(aged, vec3(0.74, 0.56, 0.29), smoothstep(0.84, 0.98, wear) * 0.5);
	ALBEDO = mix(aged, lichen * vec3(1.35, 1.07, 0.48), smoothstep(0.72, 0.92, growth) * 0.76);
	ROUGHNESS = 0.94;
}
