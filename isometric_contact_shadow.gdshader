shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float opacity : hint_range(0,1) = 0.3;
void fragment(){
	vec2 p=(UV-vec2(0.5))*2.0;
	float r=dot(p,p);
	ALBEDO=vec3(0.025,0.038,0.051);
	ALPHA=max(0.0,(exp(-r*4.2)-exp(-4.2)))*opacity;
}
