shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled, cull_disabled;
// A soft glow that always faces the camera. Up close it fades, because the lamp itself is enough.
uniform vec3 color : source_color = vec3(1.0);
uniform float strength = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// Nudge it toward the camera, so the lamp doesn't cut it in half.
	MODELVIEW_MATRIX[3].z += 1.5;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float glow = pow(max(0.0, 1.0 - r), 2.5) + 0.8 * smoothstep(0.16, 0.0, r);
	ALBEDO = color;
	ALPHA = clamp(glow * strength * smoothstep(12.0, 60.0, -VERTEX.z), 0.0, 1.0);
}
