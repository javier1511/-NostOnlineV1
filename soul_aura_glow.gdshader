shader_type spatial;
render_mode unshaded,blend_add,depth_draw_never,cull_disabled;
uniform vec4 tone:source_color=vec4(0.28,0.82,0.75,1.0);
uniform float intensity=1.0;
void fragment(){
	vec2 p=(UV-0.5)*2.0;
	float r=length(p);
	float rim=exp(-abs(r-0.82)*12.0);
	float accent=exp(-abs(r-0.75)*25.0)*0.30;
	float soft=exp(-r*r*7.0)*0.025;
	ALBEDO=tone.rgb;
	ALPHA=(rim*0.23+accent*0.65+soft)*intensity;
}
