shader_type canvas_item;
render_mode unshaded;
// Continuous full-resolution presentation; no pixel snapping or posterization.
uniform sampler2D source_texture : filter_linear;
uniform float vignette : hint_range(0.0,0.22) = 0.14;
uniform float tonal_balance : hint_range(0.0,1.0) = 0.55;
uniform float motion_accent : hint_range(0.0,1.0) = 0.0;
void fragment(){
	vec3 c=texture(source_texture,UV).rgb;
	// An original, deliberately gentle peripheral speed accent. The hero,
	// targets, controls and center of the view remain crisp.
	if(motion_accent>0.015){
		vec2 from_center=UV-0.5;
		float edge=smoothstep(0.24,0.67,length(from_center*vec2(1.0,0.85)));
		vec2 offset=from_center*(0.018*motion_accent*edge);
		vec3 streak=(texture(source_texture,clamp(UV-offset,vec2(0.0),vec2(1.0))).rgb+texture(source_texture,clamp(UV+offset,vec2(0.0),vec2(1.0))).rgb)*0.5;
		c=mix(c,streak,0.43*edge*motion_accent);
	}
	float y=dot(c,vec3(0.2126,0.7152,0.0722));
	// Subtle cool shadows and warm highlights keep ivory, gold, and slate
	// coordinated without clipping the authored character colors.
	vec3 grade=mix(vec3(0.964,0.985,1.040),vec3(1.035,1.009,0.965),smoothstep(0.22,0.85,y));
	c=mix(c,c*grade,tonal_balance);
	float peripheral=smoothstep(0.28,0.82,length((UV-vec2(0.5))*vec2(1.0,0.82)));
	COLOR=vec4(clamp(c*(1.0-vignette*peripheral),0.0,1.0),1.0);
}
