shader_type spatial;
render_mode unshaded;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 ocean : source_color = vec3(0.035, 0.33, 0.70);
uniform vec3 lagoon : source_color = vec3(0.0, 0.81, 0.81);
uniform vec3 shallows : source_color = vec3(0.36, 0.96, 0.79);
varying vec2 coast;

void vertex() {
	coast = VERTEX.xz;
}

void fragment() {
	// Project the solid scenery behind the surface back into view space.
	float z = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, z));
	vec4 bed = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float depth = max(0.0, (mat3(INV_VIEW_MATRIX) * (VERTEX - bed.xyz / max(bed.w, 0.00001))).y);
	float distance_to_eye = length(VERTEX);
	vec2 p = coast;
	float bars = sin(p.x * 0.067 + sin(p.y * 0.09)) + cos(p.y * 0.11 + p.x * 0.035);
	float shelf = length(p) + bars * 12.0 + sin(p.x * 0.14 - p.y * 0.19) * 4.0;
	vec3 sea = mix(shallows, lagoon, smoothstep(177.0, 222.0, shelf));
	sea = mix(sea, ocean, smoothstep(205.0, 355.0, shelf));
	sea = mix(shallows, sea, smoothstep(0.0, 5.0, depth));

	float drift = sin(p.y * 0.42 - p.x * 0.34 + TIME * 0.25);
	float chop = sin(p.x * 0.6 + bars + drift + TIME * 0.53) + cos(p.y * 1.3 + p.x * 0.41 - TIME * 0.81 - drift);
	float swell = sin(p.x * 1.5 + p.y * 0.63 + TIME + chop) + sin(p.y * 2.6 - TIME * 1.4);
	float glint = sin(p.y * 7.0 + swell * 1.9 + TIME) + cos(p.x * 2.9 - TIME + swell);
	float detail = 1.0 - smoothstep(18.0, 85.0, distance_to_eye);
	// The bright ridges of the shallows drift in opposite directions.
	float caustics = sin(p.x*3.6 + chop + TIME) + cos(p.y*4.6 + drift - TIME*0.65);
	float lace = 1.0 - smoothstep(0.03, 0.24, abs(caustics + 0.32*swell));
	sea += detail * (0.032 * swell + smoothstep(1.72, 2.0, glint) * smoothstep(-1.5, 0.5, chop) * 0.72);
	sea += vec3(0.08,0.21,0.14) * lace * detail * (1.0-smoothstep(200.0,247.0,shelf));
	sea = mix(sea, vec3(0.32,0.76,0.95), 0.48 * pow(1.0-abs(dot(VIEW,NORMAL)), 4.0));
	sea += (1.0 - smoothstep(160.0, 385.0, distance_to_eye)) * (0.008 * chop + 0.12 * smoothstep(2.25, 2.8, chop + drift));
	float surf = depth + 0.065 * swell + 0.09 * sin(TIME * 2.2);
	float foam = 1.0 - smoothstep(0.08, 0.23, surf);
	foam += (1.0 - smoothstep(0.012, 0.09, abs(surf - 0.4))) * smoothstep(-1.0, 0.5, swell);
	ALBEDO = mix(sea, vec3(0.90, 1.0, 0.99), foam);
}
