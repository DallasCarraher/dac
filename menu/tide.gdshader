shader_type canvas_item;
// A wave cut from five sheets of painted paper. It covers everything below its crest.

// Height of the crest: 0 is the bottom edge, 1 is the top.
uniform float level = -0.3;
uniform float aspect = 1.778;

float crest(float s, float layer) {
	return 0.030 * sin(s * 6.0 + TIME * (1.1 + layer * 0.23) + layer * 1.9)
		+ 0.014 * sin(s * 13.0 - TIME * (1.6 - layer * 0.2) + layer * 4.0);
}

void fragment() {
	float rise = 1.0 - UV.y;
	float along = UV.x * aspect;
	vec3 sheets[5] = {vec3(0.97, 1.0, 0.95), vec3(0.45, 0.93, 0.86), vec3(0.07, 0.74, 0.77), vec3(0.02, 0.50, 0.66), vec3(0.03, 0.27, 0.46)};
	float depth[5] = {0.0, 0.028, 0.075, 0.14, 0.23};
	vec4 color = vec4(0.0);
	float soft = fwidth(rise) * 1.2;
	for (int i = 0; i < 5; i++) {
		float inside = level - depth[i] - rise + crest(along, float(i));
		// Each sheet drops a thin shadow on the one behind it.
		if (i > 0) color.rgb *= 1.0 - 0.28 * smoothstep(-0.018, 0.0, inside);
		else color.a = 0.25 * smoothstep(-0.02, 0.0, inside);
		float cover = smoothstep(0.0, soft, inside);
		color = mix(color, vec4(sheets[i], 1.0), cover);
	}
	// Brushed ripples on the deepest sheet.
	float deep = level - depth[4] - rise;
	float stroke = sin(along * 9.0 + 2.0 * sin(rise * 14.0 + TIME * 0.4) + TIME * 0.5) * sin(rise * 46.0 + 3.0 * sin(along * 4.0));
	color.rgb += vec3(0.0, 0.05, 0.06) * smoothstep(0.55, 0.75, stroke) * smoothstep(0.02, 0.1, deep);
	COLOR = color;
}
