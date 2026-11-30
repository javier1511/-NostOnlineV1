shader_type spatial;
render_mode cull_back,diffuse_burley,specular_schlick_ggx;
// Original mineral patina and weathered wood evaluated in object space.
uniform vec4 base_color:source_color=vec4(0.18,0.23,0.27,1.0);
uniform float surface_roughness:hint_range(0,1)=0.78;
uniform float surface_metal:hint_range(0,1)=0.0;
uniform int family=0; // stone / bronze / bark
varying vec3 local_position;
float h(vec3 p){p=fract(p*0.1031);p+=dot(p,p.yxz+33.33);return fract((p.x+p.y)*p.z);}
float n3(vec3 p){
	vec3 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
	float a=mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y);
	float b=mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y);
	return mix(a,b,f.z);
}
void vertex(){local_position=VERTEX;}
void fragment(){
	vec3 p=local_position;float broad=n3(p*6.0),fine=n3(p*39.0);float ridge=n3(p*17.0);
	vec3 c=base_color.rgb;float rough=surface_roughness;float metal=surface_metal;
	if(family==2){
		float channel=n3(p*vec3(42.0,3.4,42.0));
		float streak=pow(channel,2.0);
		c*=0.70+0.46*streak+0.24*broad+0.10*fine;
		rough=clamp(0.88+0.09*streak,0.85,0.99);
	}else if(family==1){
		float patina=smoothstep(0.58,0.88,broad*0.45+ridge*0.55);
		c=mix(c*(0.86+0.20*fine),c*vec3(0.48,0.70,0.75),patina*0.45);
		rough=clamp(rough+patina*0.25+(fine-0.5)*0.14,0.24,0.96);
		metal=mix(metal,metal*0.62,patina);
	}else{
		float mineral=0.77+0.30*broad+0.16*ridge+0.14*fine;
		c*=mineral;
		rough=clamp(rough+(ridge-0.5)*0.14,0.52,0.96);
	}
	ALBEDO=c;ROUGHNESS=rough;METALLIC=metal;AO=mix(0.83,1.0,ridge);
}
