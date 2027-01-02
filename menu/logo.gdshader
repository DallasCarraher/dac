shader_type canvas_item;
// Fills each letter with the tide. The outline and the shadow keep their own dark color.

uniform float height = 300.0;
uniform float half_width = 330.0;
// Where this letter starts in the word, so one waterline runs through all three.
uniform float offset_x = 0.0;
varying vec4 ink;
varying vec2 at;

void vertex() {
	ink = COLOR;
	at = VERTEX;
}

void fragment() {
	float h = at.y / height;
	float x = (at.x + offset_x) / half_width;
	float line = 0.55 + 0.022 * sin(x * 9.0 + TIME * 2.1) + 0.014 * sin(x * 17.0 - TIME * 3.0);
	vec3 dry = mix(vec3(1.0, 0.98, 0.86), vec3(1.0, 0.83, 0.36), smoothstep(0.2, 0.55, h));
	vec3 wet = mix(vec3(0.2, 0.9, 0.84), vec3(0.02, 0.43, 0.68), smoothstep(line, 0.86, h));
	wet += 0.12 * smoothstep(0.86, 1.0, sin(x * 13.0 + h * 21.0 + TIME) * sin(h * 33.0 - x * 7.0 - TIME * 0.7));
	vec3 tide = mix(dry, wet, smoothstep(line, line + 0.006, h));
	tide = mix(tide, vec3(1.0), smoothstep(0.022, 0.012, abs(h - line)));
	// A glint crosses every few seconds.
	float glint = fract(TIME * 0.16) * 9.0 - 2.0;
	tide += 0.45 * smoothstep(0.16, 0.0, abs(x + h * 0.35 - glint));
	COLOR.rgb = mix(ink.rgb, tide, step(0.9, ink.r));
}
