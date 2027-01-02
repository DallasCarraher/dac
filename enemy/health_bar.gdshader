shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A flat bar that always faces the camera: red for health, pale for what was just lost, dark for the rest.

instance uniform float fill = 1.0;
instance uniform float lost = 1.0;
instance uniform float hits = 1.0;
uniform vec3 health_color : source_color = vec3(1.0, 0.1, 0.08);
uniform vec3 lost_color : source_color = vec3(1.0, 0.8, 0.7);
uniform vec3 back_color : source_color = vec3(0.1, 0.05, 0.08);
// The mesh's size and the width of its dark frame, in meters.
uniform vec2 size = vec2(1.1, 0.2);
uniform float frame = 0.03;

void vertex() {
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * scale.x, INV_VIEW_MATRIX[1] * scale.y, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 inside = (UV * size - frame) / (size - 2.0 * frame);
	vec3 color = back_color;
	if (inside.x > 0.0 && inside.x < 1.0 && inside.y > 0.0 && inside.y < 1.0) {
		if (inside.x < fill) {
			color = health_color * mix(1.15, 0.85, inside.y);
		} else if (inside.x < lost) {
			color = lost_color;
		}
		// A notch between hits, so the player can count how many are left.
		float notch = abs(fract(inside.x * hits + 0.5) - 0.5) / hits * size.x;
		if (notch < 0.01 && inside.x > 0.02 && inside.x < 0.98) {
			color = back_color;
		}
	}
	ALBEDO = color;
}
