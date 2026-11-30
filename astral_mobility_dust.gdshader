shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float opacity : hint_range(0.0, 1.0) = 0.55;
uniform float variation = 0.0;
uniform vec4 dust_color : source_color = vec4(0.85, 0.76, 0.61, 1.0);

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)))*43758.5453);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),f.x),
		mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0,1.0)),f.x),f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 drift = vec2(variation*2.3, TIME * 0.18);
	float density = 0.64*cloud(p*3.3+drift)+0.26*cloud(p*7.4-drift)+0.10*cloud(p*13.2+drift);
	float volume = 1.0-smoothstep(0.21,0.92,length(p) + (density-0.5)*0.37);
	ALBEDO = dust_color.rgb * (0.72+density*0.36);
	ALPHA = opacity * volume * smoothstep(0.08,0.52,density);
}