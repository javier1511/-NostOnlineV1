shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Analytic, phase-locked magical residue. No screen-space sampling or textures.
uniform vec4 tint : source_color = vec4(0.53, 0.87, 0.79, 1.0);
uniform vec4 glint : source_color = vec4(0.87, 0.98, 1.0, 1.0);
uniform float phase : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float opening : hint_range(0.0, 1.0) = 0.0;
uniform float flow_mode : hint_range(0.0, 3.0) = 0.0;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(cell), hash2(cell + vec2(1.0, 0.0)), f.x),
		mix(hash2(cell + vec2(0.0, 1.0)), hash2(cell + 1.0), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.56 * noise2(p);
	p = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80)) * p * 2.07;
	v += 0.28 * noise2(p);
	v += 0.16 * noise2(p * 2.13 + vec2(9.1, -4.8));
	return v;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float travel = flow_mode > 2.5 ? 0.0 : phase;
	vec2 drift = vec2(travel * 0.82, -travel * 0.59);
	float turbulent = fbm(p * 4.8 + drift);
	float fine = fbm(p * 10.4 - drift * 1.3 + vec2(4.0, turbulent * 2.7));
	float uneven = r + 0.105 * (turbulent - 0.45) + 0.037 * sin(angle * 3.0 + fine * 4.2 + travel * 3.2);
	float edge = 0.35 + opening * 0.42;
	float band = exp(-pow((uneven - edge) / 0.123, 2.0));
	float strand = exp(-pow((uneven - edge + 0.052 * sin(angle * 4.0 + fine * 5.1)) / 0.022, 2.0));
	float gaps = smoothstep(0.22, 0.74, turbulent * 0.70 + 0.30 * fine);
	float splinter = pow(max(0.0, fine), 6.1) * band;
	float cloud = exp(-r * r * 5.8) * smoothstep(0.25, 0.79, turbulent);
	float spiral = pow(0.5 + 0.5 * sin(angle * 2.0 + r * 8.5 + turbulent * 5.0 - travel * 5.2), 5.0);
	float curl = spiral * cloud * (1.0 - smoothstep(0.52, 0.87, r));
	float field = 0.16 * cloud + (0.2 * band + 0.26 * strand) * gaps + 0.38 * splinter;
	field += flow_mode < 0.5 ? 0.27 * curl : (flow_mode < 1.5 ? 0.14 * curl : 0.09 * curl);
	// Only the finite release is accented. Holding a guard or a time field
	// never grows into a persistent blinding floor print.
	float pulse = flow_mode > 0.5 && flow_mode < 1.5 ? exp(-pow((phase - 0.48) / 0.14, 2.0)) : 0.0;
	field += pulse * (0.27 * band + 0.45 * strand) * gaps;
	float fade = 1.0 - smoothstep(0.78, 1.0, r);
	float highlight = clamp(strand * gaps * 0.66 + splinter * 4.0, 0.0, 1.0);
	ALBEDO = mix(tint.rgb, glint.rgb, highlight);
	ALPHA = clamp(field * intensity * fade, 0.0, 0.56);
}
