shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// A thin translucent shield, visible mainly at its curved rim. No hard grid.
uniform vec4 tint : source_color = vec4(0.45, 0.84, 0.79, 1.0);
uniform vec4 glint : source_color = vec4(0.86, 0.98, 0.94, 1.0);
uniform float phase : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float cohesion : hint_range(0.0, 1.0) = 1.0;

varying vec3 local_surface;

float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), f.x),
		mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), f.x),
		mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

void vertex() {
	local_surface = VERTEX;
}

void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.5);
	vec3 drift = vec3(phase * 2.0, -phase * 1.55, phase * 0.95);
	float cloud = noise3(local_surface * 3.7 + drift);
	float detail = noise3(local_surface * 8.9 - drift * 0.52);
	float vein = pow(0.5 + 0.5 * sin(local_surface.y * 11.0 + cloud * 8.4 + detail * 2.5 - phase * 6.0), 8.0);
	float coverage = smoothstep(0.55 * (1.0 - cohesion), 0.35 + 0.44 * (1.0 - cohesion), cloud);
	float top_fade = 1.0 - smoothstep(0.57, 1.0, local_surface.y);
	float edge_drift = 0.77 + 0.23 * noise3(local_surface * 13.0 + drift * 1.7);
	float body = rim * (0.055 + 0.29 * cloud + 0.30 * vein) * edge_drift + vein * 0.024;
	ALBEDO = mix(tint.rgb, glint.rgb, rim * vein * 0.74);
	ALPHA = clamp(body * intensity * coverage * (0.40 + 0.60 * top_fade), 0.0, 0.30);
}
