shader_type spatial;
render_mode cull_disabled;
uniform sampler2D dirt : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 pos;

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	vec4 n = dot(cell, vec2(1., 137.)) + vec4(0., 1., 137., 138.);
	vec4 h = fract(sin(n) * 16371.7);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

void vertex() {
	pos = VERTEX;
}

void fragment() {
	vec2 p = pos.xz + pos.y * vec2(0.43, 0.73);
	float broad = noise2(p * 0.52);
	float grain = noise2(p * 11.2);
	float fleck = noise2(p * 3.3);
	vec3 base = COLOR.rgb;
	if (UV.y > 0.5) {
		float beach = 1.0 - smoothstep(0.5, 4.0, pos.y);
		float sway = 0.37*sin(p.x*0.37 + p.y*0.31);
		float d = abs(UV.x + sway);
		if (abs(UV2.y) > 0.01) {
			float fork = min(abs(UV2.x * 0.5 + sway), abs((UV2.x - UV2.y)*0.58 - sway));
			d = mix(d, fork, smoothstep(0.0, 2.0, abs(UV2.y)));
		}
		float edge = d + 0.7*broad + 0.32*fleck + 0.13*grain;
		vec3 turf = texture(grass, p*0.25 + 0.04*broad).rgb * (0.62 + 0.55*base);
		vec3 dust = texture(dirt, p*0.19 + 0.025*broad).rgb;
		dust = mix(dust*vec3(0.85,0.84,0.94), vec3(0.99,0.72,0.41), beach*0.5);
		base = mix(dust,turf,smoothstep(1.28,1.62,edge-1.35*beach));
		base *= 1.0 - smoothstep(2.25,3.1,d)*0.29;
		// Damp sand follows the waterline rather than the edges of the path.
		float wet = 1.0 - smoothstep(-0.56, -0.19, pos.y + 0.1*broad + 0.045*fleck);
		base *= mix(vec3(1.0), vec3(0.56, 0.62, 0.68), wet);
		base += 0.115 * smoothstep(0.79,0.87,grain) * smoothstep(0.5,0.7,fleck);
	} else {
		vec2 face = vec2(pos.x + pos.z, -pos.y + 0.53*pos.x - 0.27*pos.z);
		vec3 mineral = texture(stone, face * 0.18 + 0.07*broad).rgb;
		base *= 0.42 + mineral * vec3(1.1, 2.2, 3.8);
	}
	ALBEDO = base * (0.77 + 0.26*broad + 0.14*fleck + 0.08*grain);
	ROUGHNESS = 0.94;
}
