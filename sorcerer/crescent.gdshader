shader_type spatial;
// The crescent of a Numa wave: pale at the floor, violet and see-through toward the top.
render_mode unshaded, cull_disabled, shadows_disabled;

instance uniform float strength = 1.0;
uniform vec3 low_color : source_color = vec3(1.0, 0.93, 1.0);
uniform vec3 high_color : source_color = vec3(0.5, 0.16, 1.0);

varying float rise;

void vertex() {
	rise = clamp((VERTEX.y + 0.225) / 0.81, 0.0, 1.0);
}

void fragment() {
	ALBEDO = mix(low_color, high_color, smoothstep(0.0, 0.3, rise));
	ALPHA = strength * (1.0 - rise * rise * 0.9);
}
