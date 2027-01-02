shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 ocean : source_color = vec3(0.035, 0.33, 0.70);
uniform vec3 lagoon : source_color = vec3(0.0, 0.81, 0.81);
uniform vec3 shallows : source_color = vec3(0.36, 0.96, 0.79);
uniform float surge_height : hint_range(0.0, 0.25) = 0.14;
uniform float immersion = 0.0;
// Surface position and horizontal velocity as a fraction of swim speed.
uniform vec4 swimmer = vec4(10000.0, 10000.0, 0.0, 0.0);
uniform vec4 palms;
uniform float palm_contact = 0.0;
uniform vec4 catch_points;
uniform float ripple_age = 1.0;
// Darkens or warms the unshaded water to match the time of day.
uniform vec3 tint = vec3(1.0);
varying vec2 coast;

void vertex() {
	coast = VERTEX.xz;
	// A rising surface moves the actual intersection up the sloping beach.
	VERTEX.y += surge_height * (sin(TIME*1.85) + 0.28*sin(TIME*3.7 + 0.7));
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
	float surf = depth + 0.045*swell + 0.025*chop;
	float foam = 1.0 - smoothstep(0.04, 0.18, surf);
	// Broken crests advance from shallow water, then dissolve into lace.
	float phase = fract(TIME*0.295 + surf*1.35 + 0.035*bars);
	float crest = 1.0 - smoothstep(0.02, 0.15, abs(phase - 0.28));
	foam += (crest + 0.4*lace) * (1.0 - smoothstep(0.1, 0.8, depth)) * smoothstep(-1.8, 0.6, chop);
	vec2 offset = p - swimmer.xy;
	float radius = length(offset) + 0.035*swell;
	float ripple = 1.0 - smoothstep(0.02, 0.13, abs(fract(radius*1.4 - TIME*1.7) - 0.5));
	float pace = length(swimmer.zw);
	float speed = min(pace, 1.0);
	foam += ripple * (1.0 - smoothstep(0.35, 1.65, radius)) * (1.0 - 0.7*speed);
	if (radius < 6.0 && speed > 0.01) {
		vec2 forward = normalize(swimmer.zw);
		float behind = -dot(offset, forward);
		float across = abs(dot(offset, vec2(-forward.y, forward.x)));
		float edge = across - (0.42 + 0.36*behind + 0.07*swell);
		float wake = smoothstep(-0.24, 0.55, behind) * (1.0 - smoothstep(0.8, 3.2 + 2.0*speed, behind));
		float ridge = 1.0 - smoothstep(0.035, 0.19, abs(edge));
		float wash = (1.0 - smoothstep(-0.35, 0.0, edge)) * (0.16 + 0.42*lace);
		foam += speed * wake * (ridge * (0.83 + 0.17*glint) + wash);
		// The sea is opaque. Draw rising air pockets through it, anchored to the
		// water rather than the swimmer so the kicks leave them behind.
		if (behind > 0.2 && across < 1.25) {
			vec2 grid = p * 3.0;
			vec2 cell = floor(grid);
			vec2 seed = fract(sin(vec2(dot(cell, vec2(37.1, 83.7)), dot(cell, vec2(17.3, 39.1)))) * 4375.5);
			float rise = fract(TIME * 1.4 + seed.x);
			vec2 center = 0.24 + 0.52 * seed + vec2(0.04*sin(TIME*7.0 + cell.y), 0.16*(rise - 0.5));
			vec2 bubble = (fract(grid) - center) / (0.09 + 0.14 * rise);
			float ring = 1.0 - smoothstep(0.07, 0.32, abs(length(bubble) - 0.8));
			float gleam = 1.0 - smoothstep(0.08, 0.42, length(bubble + vec2(0.32, 0.38)));
			float trail = smoothstep(0.2, 0.9, behind) * (1.0 - smoothstep(1.0, 1.2 + 1.8*pace, behind));
			trail *= (1.0 - smoothstep(0.25, 0.55 + 0.35*pace, across)) * sin(PI * rise);
			foam += (0.74*ring + gleam) * trail * speed;
		}
	}
	// A narrow lip follows each palm. Clear the water just inside it to show the pull.
	float clear_water = 0.0;
	if (palm_contact > 0.0 && radius < 2.0) {
		vec2 palm = distance(p, palms.xy) < distance(p, palms.zw) ? palms.xy : palms.zw;
		float hand = distance(p, palm) + 0.018*glint;
		float rim = 1.0 - smoothstep(0.01, 0.075, abs(hand - 0.16));
		float leading = smoothstep(-0.06, 0.12, dot(p - palm, palm - swimmer.xy));
		float flecks = sin(p.x*37.0 + swell) * cos(p.y*31.0 + drift);
		foam += rim * palm_contact * leading * (0.52 + 0.35*flecks);
		clear_water = palm_contact * (1.0 - smoothstep(0.1, 0.24, hand)) * (1.0 - smoothstep(0.16, 0.52, depth));
	}
	if (ripple_age < 1.0 && distance_to_eye < 18.0) {
		float wave = min(distance(p, catch_points.xy), distance(p, catch_points.zw)) + 0.024*glint;
		float front = wave - (0.16 + 0.74*ripple_age);
		float rings = 1.0 - smoothstep(0.01, 0.075, abs(front));
		rings += 0.55 * (1.0 - smoothstep(0.01, 0.05, abs(front + 0.16)));
		foam += rings * (1.0 - smoothstep(0.12, 1.0, ripple_age)) * (0.84 + 0.16*glint);
	}
	ALBEDO = mix(sea, vec3(0.90, 1.0, 0.99), clamp(foam, 0.0, 1.0));
	// Let the camera follow a dive through the surface without hiding Dac.
	float clarity = 1.0 - smoothstep(2.4, 7.0, depth);
	ALPHA = 1.0 - 0.88 * immersion * clarity * (1.0 - smoothstep(2.0, 9.0, distance_to_eye));
	ALPHA *= 1.0 - 0.65 * clear_water;
	if (!FRONT_FACING) {
		ALBEDO = mix(vec3(0.04, 0.56, 0.65) + 0.13*swell + 0.2*lace, vec3(0.0, 0.18, 0.3), smoothstep(1.0, 14.0, distance_to_eye));
		ALPHA = 1.0;
	}
	ALBEDO *= tint;
}
