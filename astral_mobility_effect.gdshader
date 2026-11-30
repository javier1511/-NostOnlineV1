shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// U is the strip cross section, V its path. Each original Blender strip
// brings local-space variation, so neighboring wisps do not pulse in lockstep.
uniform vec4 energy_color : source_color = vec4(0.16, 0.82, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.7;
uniform float power : hint_range(0.0, 4.0) = 1.0;
uniform float tip_fade : hint_range(0.0, 1.0) = 1.0;
uniform float flow_rate = 1.6;
uniform float variation = 0.0;
uniform float flutter = 0.0;
uniform float turbulence : hint_range(0.0, 1.0) = 0.72;
uniform float age : hint_range(0.0, 1.0) = 0.0;
uniform float vapor : hint_range(0.0, 1.0) = 0.3;
uniform float attachment_fade : hint_range(0.0, 1.0) = 0.0;
uniform vec4 secondary_color : source_color = vec4(1.0,0.83,0.56,1.0);
uniform float secondary_mix : hint_range(0.0, 1.0) = 0.0;
varying vec3 rest_local;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i), hash21(i+vec2(1.0,0.0)), f.x),
		mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0,1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	return 0.57*noise2(p) + 0.28*noise2(p*2.08+19.3) + 0.15*noise2(p*4.17-7.4);
}

void vertex() {
	rest_local = VERTEX;
	float tail = pow(max(0.0,sin(UV.y*3.14159265)), 0.81);
	float seed = VERTEX.x*2.1 + VERTEX.y*3.6 + variation;
	float moving = TIME*flow_rate;
	VERTEX.y += flutter * tail * (sin(moving*4.7+UV.y*8.2+seed) * 0.69 + sin(moving*7.1+UV.y*15.0-seed)*0.31);
	VERTEX.x += flutter * tail * 0.66 * sin(moving*3.2+UV.y*6.9+seed*1.2);
}

void fragment() {
	float seed = dot(rest_local, vec3(2.21,1.31,0.27)) + variation*2.43;
	float advect = TIME * flow_rate;
	vec2 p = vec2(UV.x*3.6 + seed, UV.y*7.4 - advect*1.4 + seed*0.43);
	vec2 distortion = vec2(fbm(p*0.66+7.6), fbm(p*0.82-9.2))-0.5;
	float density = fbm(p+distortion*1.85);
	float eddy = fbm(vec2(seed*0.73+UV.y*4.2, UV.y*3.2-advect*0.72));
	float center_offset = (eddy-0.5) * turbulence * 0.66;
	float r = abs(UV.x*2.0-1.0+center_offset);
	float soft_width = clamp(0.91 + (density-0.5)*0.50*turbulence, 0.66, 1.04);
	float halo = pow(1.0-smoothstep(0.02, soft_width, r), 1.55);
	float fiber = exp(-pow(r / (0.17+0.09*density), 2.0));
	float strands = 0.5+0.5*sin((UV.x+0.07*eddy)*27.0+seed+UV.y*6.0);
	float filament = fiber * smoothstep(0.26,0.73,density*0.78+0.22*strands);
	float tip_front = smoothstep(0.0, 0.18 + eddy*0.13, UV.y);
	float tip_tail = smoothstep(0.0, 0.32 + eddy*0.16 + age*0.12, 1.0-UV.y);
	float tips = mix(1.0, tip_front*tip_tail, tip_fade);
	// Blender's exported V coordinate equals 1 at the attached end: keep
	// the near-body energy translucent and concentrate it in the free wake.
	float detached = smoothstep(0.03,0.50,1.0-UV.y);
	tips *= mix(1.0,0.27+0.73*detached,attachment_fade);
	float broken = mix(1.0, smoothstep(0.24+age*0.23,0.69,density), turbulence);
	float stream = 0.48 + 0.52*density;
	float broad_vapor = pow(1.0-smoothstep(0.0,1.05,r),1.1)*smoothstep(0.21,0.61,eddy+distortion.y*0.48);
	float glow = halo * (0.49 + 0.20*eddy) + filament*0.29 + broad_vapor*vapor*0.54;
	float accent = smoothstep(0.24,0.75,fbm(vec2(seed*0.82+UV.y*1.1,UV.y*2.2-advect*0.25))+(eddy-0.5)*0.4);
	vec3 base_tint = mix(energy_color.rgb,secondary_color.rgb,accent*secondary_mix);
	vec3 deep_color = base_tint * (0.77+0.37*eddy);
	vec3 pearl = mix(base_tint, vec3(0.94,0.99,1.0), filament*0.56);
	ALBEDO = mix(deep_color, pearl, filament) * (0.75+power*0.52+filament*0.31);
	float veil = mix(broken, 0.43+0.57*broken, vapor*0.45);
	ALPHA = clamp(opacity * glow * tips * veil * stream, 0.0, 0.86);
}
