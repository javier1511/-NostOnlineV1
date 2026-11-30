shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float opacity : hint_range(0.0, 1.0) = 0.55;
uniform float variation = 0.0;
uniform vec4 dust_color : source_color = vec4(0.85, 0.76, 0.61, 1.0);
uniform float evolution : hint_range(0.0, 1.0) = 0.0;
uniform float airborne : hint_range(0.0, 1.0) = 0.0;
uniform float luminous : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1,311.7)))*43758.5453);
}
float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),f.x),
		mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0,1.0)),f.x),f.y);
}
float fbm(vec2 p) {
	return 0.55*cloud(p)+0.27*cloud(p*2.06+5.71)+0.12*cloud(p*4.1-3.1)+0.06*cloud(p*7.9+19.0);
}
void fragment() {
	vec2 p = UV*2.0-1.0;
	vec2 phase = vec2(variation*1.71,variation*2.29)+vec2(evolution*1.75,evolution*0.82);
	vec2 warp = vec2(fbm(p*3.5+phase),fbm(p*4.2-phase+8.7))-0.5;
	float eddy = fbm(p*(4.8-evolution*1.33)+warp*2.35+phase);
	float curl = fbm(p*3.2+warp*1.5-phase);
	// Noise changes the density well before the geometric billboard boundary.
	float silhouette = length(p*vec2(1.05,1.10) + warp*(0.18+evolution*0.16));
	float volume = pow(1.0-smoothstep(0.04,0.96,silhouette+(curl-0.53)*0.48),1.5);
	float lobe = smoothstep(0.10+evolution*0.18,0.74,eddy*0.65+curl*0.35);
	float billow = fbm(p*6.9+warp*2.8+phase*0.78);
	float core = volume*lobe*(0.75+0.25*billow);
	float sky_light = smoothstep(-0.92,0.82,p.y+warp.y*0.38);
	vec3 shade = dust_color.rgb * mix(0.67+eddy*0.23,1.07,sky_light*0.63 + airborne*0.25);
	float silver = smoothstep(0.34,0.78,eddy*0.7+billow*0.3)*luminous;
	vec3 tinted = mix(shade, dust_color.rgb*1.13, core*0.27 + airborne*0.13);
	ALBEDO = mix(tinted, mix(dust_color.rgb,vec3(0.91,0.96,1.0),silver*0.52)*(1.0+silver*0.39),luminous*0.72);
	ALPHA = opacity * core * (0.78+0.22*eddy) * (1.0-evolution*0.23);
}
