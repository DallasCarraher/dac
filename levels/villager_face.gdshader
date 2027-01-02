shader_type spatial;

uniform sampler2D portrait : source_color, filter_linear_mipmap;
uniform sampler2D resting : source_color, filter_linear_mipmap;
uniform sampler2D eyes : filter_linear_mipmap;
uniform vec3 iris : source_color = vec3(0.44, 0.14, 0.019);
uniform vec2 gaze = vec2(0.0);
uniform float blink = 0.0;
uniform float grin = 0.0;
uniform float wink = 0.0;
uniform float brow = 0.0;

void fragment() {
	vec3 awake = texture(portrait, UV).rgb;
	vec4 relaxed = texture(resting, UV);
	// Red and green locate the iris across UV seams. Blue clips the moving
	// paint to the whites of the eyes, under the original lashes and lids.
	vec3 eye = texture(eyes, UV).rgb;
	vec2 p = (eye.rg - 0.5) * 6.0 - gaze;
	float radius = length(p);
	float edge = clamp(fwidth(radius), 0.035, 0.3);
	vec3 ink = vec3(0.009, 0.004, 0.012);
	vec3 color = iris * smoothstep(-1.3, 0.85, p.y);
	color = mix(ink, color, smoothstep(0.57 - edge, 0.57 + edge, radius));
	color = mix(color, ink, smoothstep(0.82, 0.99, radius));
	float shade = smoothstep(0.30, 0.48, eye.g);
	vec3 white = mix(vec3(0.53, 0.46, 0.49), vec3(0.95, 0.91, 0.86), shade);
	color = mix(color, white, smoothstep(1.0 - edge, 1.0 + edge, radius));
	float glint = length(p + vec2(0.28, 0.4));
	color = mix(color, vec3(1.0), 1.0 - smoothstep(0.14 - edge, 0.17 + edge, glint));
	// Keep the painted portrait when the eyes are only a few pixels wide.
	awake = mix(awake, color, eye.b * (1.0 - smoothstep(0.32, 0.65, fwidth(radius))));

	// Alpha identifies the painted feature. Only Miri's original portrait
	// already has an open smile, so her mouth blends in reverse.
	float weight = blink;
	if (relaxed.a < 0.375) {
		weight = relaxed.a < 0.125 ? 1.0 - grin : grin;
	} else if (relaxed.a > 0.875) {
		weight = brow;
	} else if (relaxed.a > 0.625) {
		weight = max(blink, wink);
	}
	ALBEDO = mix(awake, relaxed.rgb, weight);
	ROUGHNESS = 0.92;
}
