shader_type spatial;
render_mode cull_disabled;

uniform sampler2D sail : source_color, filter_linear_mipmap;
uniform float flutter_metres : hint_range(0.0, 0.15) = 0.085;
uniform float flutter_hz : hint_range(0.0, 5.0) = 2.3;
instance uniform float fold = 0.0;

void vertex() {
	// Only the ribbons extend behind the outer ties. The center scallop also
	// reaches past the ties in Z, so exclude it by wingspan.
	if (abs(VERTEX.x) > 0.9 && VERTEX.z > 0.45) {
		float along = (VERTEX.z - 0.45) / 0.68;
		float side = sign(VERTEX.x);
		float phase = TIME * TAU * flutter_hz - 5.0 * along + side;
		float swing = flutter_metres * along;
		float lift = swing * (sin(phase) + 0.25 * sin(phase * 1.6 + side));
		VERTEX.y += lift;
		VERTEX.z += lift * 0.35;
		VERTEX.x += swing * 0.44 * cos(phase * 0.7);
	}

	// Hinge the outer panels up along the two spars, leaving the grips in place.
	if (fold != 0.0 && abs(VERTEX.x) > 0.6) {
		vec2 hinge = vec2(sign(VERTEX.x) * 0.6, 0.52);
		float angle = sign(VERTEX.x) * fold * 1.38;
		mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		VERTEX.xy = hinge + turn * (VERTEX.xy - hinge);
		NORMAL.xy = turn * NORMAL.xy;
	}
}

void fragment() {
	ALBEDO = texture(sail, UV).rgb;
	ROUGHNESS = 0.95;
}
