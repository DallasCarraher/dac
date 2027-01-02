shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Widens a ring mesh that is 1 m in radius without making its band any thicker.

instance uniform float radius = 1.0;
instance uniform float strength = 1.0;
uniform vec3 low_color : source_color = vec3(1.0, 0.93, 1.0);
uniform vec3 high_color : source_color = vec3(0.5, 0.16, 1.0);
// How tall the mesh is, in meters.
uniform float height = 0.45;

varying float rise;

void vertex() {
	vec2 outward = normalize(VERTEX.xz);
	VERTEX.xz += outward * (radius - 1.0);
	rise = clamp(VERTEX.y / height + 0.5, 0.0, 1.0);
}

void fragment() {
	ALBEDO = mix(low_color, high_color, smoothstep(0.0, 0.35, rise));
	ALPHA = strength * (1.0 - rise * rise);
}
