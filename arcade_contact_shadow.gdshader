shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float opacity : hint_range(0.0,1.0) = 0.70;
void fragment(){
	vec2 v=UV*2.0-1.0;
	float r=length(v);
	float core=1.0-smoothstep(0.45,0.54,r);
	float middle=1.0-smoothstep(0.73,0.82,r);
	float edge=1.0-smoothstep(0.94,1.0,r);
	ALBEDO=vec3(0.019,0.027,0.038);
	ALPHA=(core*0.43+middle*0.22+edge*0.12)*opacity;
}
