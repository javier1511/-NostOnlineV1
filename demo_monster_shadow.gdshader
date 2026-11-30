shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never;
uniform sampler2D silhouette : source_color,filter_nearest;
uniform vec4 shade : source_color = vec4(0.04,0.065,0.085,0.58);
uniform vec2 source_px=vec2(0.008);
uniform float hover=0.0;
void fragment(){
	float center=texture(silhouette,UV).a;
	float far=1.0-UV.y;
	vec2 d=source_px*(0.28+far*0.72+hover*4.0);
	float soft=(texture(silhouette,UV+vec2(d.x,0.0)).a+texture(silhouette,UV-vec2(d.x,0.0)).a+texture(silhouette,UV+vec2(0.0,d.y)).a+texture(silhouette,UV-vec2(0.0,d.y)).a)*0.25;
	float alpha=mix(center,soft,0.12+far*0.33);
	float fade=mix(0.54,1.0,UV.y);
	ALBEDO=shade.rgb;
	ALPHA=alpha*shade.a*fade*(1.0-hover*0.8);
}
