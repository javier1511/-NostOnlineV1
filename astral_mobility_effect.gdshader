shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Mesh UVs from the Blender originals: U is width; V follows the light's path.
uniform vec4 energy_color : source_color = vec4(0.16, 0.82, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.7;
uniform float power : hint_range(0.0, 4.0) = 1.0;
uniform float tip_fade : hint_range(0.0, 1.0) = 1.0;
uniform float flow_rate = 1.6;
uniform float variation = 0.0;
uniform float flutter = 0.0;

void vertex() {
	float tail = sin(UV.y * 3.14159265);
	VERTEX.y += flutter * tail * sin(TIME * 6.0 + UV.y * 9.0 + variation);
}

void fragment() {
	float radial = abs(UV.x * 2.0 - 1.0);
	float halo = pow(max(0.0, 1.0 - radial), 1.75);
	float filament = pow(max(0.0, 1.0 - radial), 10.0);
	float edge = smoothstep(0.0, 0.13, UV.y) * smoothstep(0.0, 0.19, 1.0 - UV.y);
	float tips = mix(1.0, edge, tip_fade);
	float sweep = 0.72 + 0.28 * sin(UV.y * 19.0 - TIME * flow_rate * 6.2831853 + variation);
	float hot = filament * sweep;
	vec3 light_color = mix(energy_color.rgb, vec3(0.94, 0.99, 1.0), hot * 0.45);
	ALBEDO = light_color * (0.66 + power * 0.55 + hot * 0.42);
	ALPHA = clamp(opacity * (halo * 0.60 + filament * 0.38) * tips * sweep, 0.0, 0.93);
}
