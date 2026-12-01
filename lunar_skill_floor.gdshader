shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

// Flowing astral mist rather than a flat magic circle. An eroded boundary
// retains the readable expansion of the eclipse wave.
uniform float phase = 0.0;
uniform float opacity = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.13, 311.17));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float mist(vec2 p) {
	float n = 0.0;
	float weight = 0.57;
	for (int i = 0; i < 4; i++) {
		n += noise2(p) * weight;
		p = mat2(vec2(0.78, -0.63), vec2(0.63, 0.78)) * p * 2.13 + vec2(4.7, -3.1);
		weight *= 0.48;
	}
	return n;
}

void fragment() {
	vec2 v = (UV - 0.5) * 2.0;
	float r = length(v);
	float a = atan(v.y, v.x);
	float charge = smoothstep(0.04, 0.51, phase);
	float release = smoothstep(0.54, 0.90, phase);
	float burst = exp(-pow((phase - 0.60) / 0.055, 2.0));
	float radius = mix(0.18, 0.43, charge) + release * 0.38;
	// Continuous drift and breakup; no regular radial ticks.
	float rotation = -phase * 2.2 + r * 1.9;
	vec2 q = mat2(vec2(cos(rotation), -sin(rotation)), vec2(sin(rotation), cos(rotation))) * v;
	q += 0.13 * vec2(mist(v * 3.7 + vec2(phase * 1.5, 3.0)), mist(v * 3.4 - vec2(2.0, phase * 2.1)));
	float clouds = mist(q * 5.7 + vec2(-phase * 1.4, phase * 0.7));
	float grain = mist(q * 16.0 + vec2(phase * 2.5, -phase));
	float variation = noise2(vec2(cos(a), sin(a)) * 3.2 + vec2(phase * 1.9, 1.8));
	float edge = radius + (clouds - 0.43) * (0.16 + release * 0.12) + (variation - 0.5) * 0.10;
	float plume = exp(-pow((r - edge) / (0.12 + 0.055 * release), 2.0));
	float ragged = smoothstep(0.32, 0.68, clouds + 0.19 * grain);
	float filament = exp(-pow((r - edge - (grain - 0.46) * 0.06) / 0.026, 2.0)) * smoothstep(0.48, 0.88, clouds + grain * 0.28);
	float fog = smoothstep(0.36, 0.70, clouds) * (1.0 - smoothstep(radius * 0.8, radius + 0.24, r));
	// Preserve the hero silhouette and leave the centre near the feet clear.
	float clear_core = smoothstep(0.09, 0.30, r);
	float soft_boundary = 1.0 - smoothstep(0.86, 1.0, r);
	float fading = (1.0 - smoothstep(0.78, 1.0, phase)) * soft_boundary;
	float haze = fog * charge * (0.17 + 0.12 * ragged);
	float ribbons = plume * ragged * (0.33 + 0.28 * charge);
	float accents = filament * (0.25 + 0.58 * burst);
	float ember = smoothstep(0.66, 0.88, grain) * plume * burst * 0.24;
	vec3 deep = vec3(0.28, 0.07, 0.76);
	vec3 aqua = mix(vec3(0.34, 0.24, 0.94), vec3(0.48, 0.16, 0.96), smoothstep(0.44, 0.64, phase));
	vec3 silver = vec3(0.76, 0.60, 1.0);
	vec3 gold = vec3(1.0, 0.68, 0.22);
	vec3 glow = deep * (haze + ribbons * 0.62) + aqua * ribbons * 0.68 + silver * accents * 0.72 + gold * ember * 1.25;
	ALBEDO = glow * (1.04 + burst * 0.24);
	EMISSION = glow * 0.20;
	ALPHA = clamp((haze + ribbons + accents + ember) * clear_core * fading * opacity, 0.0, 0.64);
}
