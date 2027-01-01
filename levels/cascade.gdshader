shader_type spatial;
render_mode unshaded;
uniform float splash_height;
varying float height;
void vertex() {
	height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y - splash_height;
}
void fragment() {
	float fall = height + TIME * 5.0;
	float x = UV.x*55.0 + 0.35*sin(fall*1.7 + UV.x*13.0);
	float thread = sin(x + fall*0.63) + sin(x*2.3 - fall*0.29) + sin(x*0.43 + fall*1.2);
	float mist = 1.0 - smoothstep(0.1, 1.25, abs(height) - thread*0.16);
	vec3 water = mix(vec3(0.015,0.32,0.69), vec3(0.13,0.91,0.94), 0.5 + thread*0.17);
	ALBEDO = mix(water, vec3(0.87,1.0,1.0), max(mist,smoothstep(1.4,2.1,thread)));
}
