shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.9, 1.0, 1.0, 0.94);
uniform float speed = 1.35;
uniform float width = 0.052;
uniform float trail_length : hint_range(1.4, 3.0) = 2.4;
instance uniform float airflow = 0.0;
varying float fade;

// Skim the fabric between the spars, then curl out over the trailing edge.
vec3 path(float t, float side) {
	float distance_back = trail_length * t;
	float wake = smoothstep(0.7, 1.9, distance_back);
	float phase = TAU * (0.7 * distance_back - TIME * speed + side * 0.12);
	float x = 0.83 + 0.29 * distance_back + (0.035 + 0.09 * wake) * sin(phase);
	float y = 0.59 - 0.22 * distance_back - 0.11 * wake + 0.075 * wake * cos(phase);
	return vec3(side * x, y, -0.43 + distance_back);
}

void vertex() {
	float side = INSTANCE_ID == 0 ? -1.0 : 1.0;
	float t = UV.y;
	// Move the bright crest along the strip without detaching it from the wing.
	float crest = smoothstep(-0.8, 1.0, cos(TAU * (TIME * speed - 0.55 * trail_length * t + side * 0.11)));
	fade = (0.32 + 0.68 * crest) * smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.46, 1.0, t));
	vec3 center = path(t, side);
	vec3 tangent = path(t + 0.01, side) - center;
	vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 across = normalize(cross(tangent, eye - center));
	float taper = smoothstep(0.0, 0.22, t) * (1.0 - smoothstep(0.35, 1.0, t));
	VERTEX = center + across * (UV.x - 0.5) * width * (0.62 + 0.38 * crest) * taper;
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a * airflow * fade * (1.0 - smoothstep(0.0, 0.5, abs(UV.x - 0.5)));
}
