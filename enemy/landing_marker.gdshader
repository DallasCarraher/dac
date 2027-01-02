shader_type spatial;
render_mode unshaded, shadows_disabled;
// A ring on the floor where a glob will land. The inside fills from the middle and reaches the ring on impact.

instance uniform float progress = 0.0;
instance uniform float strength = 1.0;
uniform vec3 ring_color : source_color = vec3(1.0, 0.85, 1.0);
uniform vec3 fill_color : source_color = vec3(0.55, 0.12, 1.0);

void fragment() {
	float from_middle = length(UV - 0.5) * 2.0;
	float soft = fwidth(from_middle) * 1.5;
	float ring = smoothstep(0.86 - soft, 0.86, from_middle) * (1.0 - smoothstep(1.0 - soft, 1.0, from_middle));
	float fill = 1.0 - smoothstep(progress * 0.9 - soft, progress * 0.9, from_middle);
	float inside = 1.0 - smoothstep(1.0 - soft, 1.0, from_middle);
	ALBEDO = mix(fill_color, ring_color, ring);
	ALPHA = strength * inside * max(ring, mix(0.25, 0.75, fill));
}
