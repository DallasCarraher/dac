shader_type spatial;
render_mode cull_disabled;

uniform sampler2D paint : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 axis;

void vertex() {
	local = VERTEX;
	axis = abs(NORMAL);
}

void fragment() {
	vec2 uv = axis.x > axis.z ? local.zy : local.xy;
	if (axis.y > max(axis.x, axis.z)) {
		uv = local.xz;
	}
	vec3 tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		tint = pow(tint, vec3(2.2));
	}
	vec3 grain = texture(paint,uv*0.44).rgb;
	float warp = grain.g*0.18 + sin(uv.x*3.2+uv.y)*0.024;
	float wood = texture(paint,vec2(uv.x*0.42,uv.y*3.2+warp)).r;
	float dark = smoothstep(0.22,0.66,grain.g*0.6+wood*0.55);
	ALBEDO = tint * (0.53 + 0.57*dark) + grain * vec3(0.09,0.068,0.042);
	ROUGHNESS = 0.9;
}
