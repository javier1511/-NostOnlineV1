shader_type spatial;
render_mode unshaded,blend_mix,depth_draw_never,cull_disabled;
uniform vec4 pigment:source_color=vec4(0.67,0.52,0.28,1.0);
void fragment(){
	vec2 p=(floor(UV*80.0)+0.5)/80.0*2.0-1.0;
	float r=length(p);
	float a=atan(p.y,p.x);
	float rim=step(0.79,r)*(1.0-step(0.85,r));
	float inner=step(0.67,r)*(1.0-step(0.695,r))*step(0.30,abs(cos(a*10.0)));
	float sigil=step(0.73,r)*(1.0-step(0.79,r))*step(0.91,abs(cos(a*8.0)));
	ALBEDO=pigment.rgb;
	ALPHA=max(max(rim*0.65,inner*0.40),sigil*0.85)*pigment.a;
}
