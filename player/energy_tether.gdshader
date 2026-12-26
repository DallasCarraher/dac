shader_type spatial;
// The ribbon of energy between his hand and a ring. The mesh is a flat strip, 1 m tall, that the script
// stretches from the hand (top) to the ring (bottom). This bends it and turns it to face the camera.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform vec4 color : source_color = vec4(0.247, 0.616, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.749, 0.902, 1.0, 1.0);
// Half the ribbon's width at each end, in meters.
uniform float hand_width = 0.05;
uniform float ring_width = 0.2;
// How far the ripple swings to each side, in meters. 0 keeps the ribbon straight.
uniform float ripple = 0.09;
uniform float ripple_speed = 14.0;

// A point on the middle of the ribbon, in world space.
vec3 middle(mat4 model, float y, float time) {
	float along = 0.5 - y;
	vec3 wave = normalize(model[0].xyz) * sin(along * 9.0 - time * ripple_speed);
	wave += normalize(model[2].xyz) * cos(along * 7.0 - time * ripple_speed * 0.8) * 0.65;
	// Both ends stay still, so the ribbon never slips off the hand or the ring.
	return (model * vec4(0.0, y, 0.0, 1.0)).xyz + wave * ripple * sin(along * PI);
}

void vertex() {
	vec3 point = middle(MODEL_MATRIX, VERTEX.y, TIME);
	vec3 direction = middle(MODEL_MATRIX, VERTEX.y - 0.01, TIME) - middle(MODEL_MATRIX, VERTEX.y + 0.01, TIME);
	vec3 side = normalize(cross(direction, CAMERA_POSITION_WORLD - point));
	point += side * VERTEX.x * 2.0 * mix(hand_width, ring_width, 0.5 - VERTEX.y);
	VERTEX = (VIEW_MATRIX * vec4(point, 1.0)).xyz;
}

void fragment() {
	float edge = abs(UV.x * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.2, 0.45, edge);
	ALBEDO = mix(color.rgb, core_color.rgb, core);
	ALPHA = max(core, 0.85 * (1.0 - smoothstep(0.45, 1.0, edge)));
}
