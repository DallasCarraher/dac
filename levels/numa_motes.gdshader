shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec3 tint : source_color;
uniform bool dust;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= size;
	if (!dust) {
		VERTEX.x += 0.18*sin(TIME*1.7 + MODEL_MATRIX[3].y*2.0 + float(INSTANCE_ID));
	}
}

void fragment() {
	float r = length(UV - 0.5)*2.0;
	float haze = pow(max(0.0, 1.0-r), 2.5);
	float core = dust ? 0.0 : 1.0-smoothstep(0.08,0.19,r);
	ALBEDO = mix(tint, vec3(1.0,1.0,0.83), core);
	ALPHA = COLOR.a * (haze*0.62 + core*0.65) * smoothstep(0.45,1.4,-VERTEX.z);
}
