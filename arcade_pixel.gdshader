shader_type canvas_item;
render_mode unshaded;
uniform vec2 logical_size=vec2(640.0,360.0);
uniform sampler2D source_texture : filter_nearest;
uniform float bands : hint_range(12.0,32.0) = 32.0;
uniform float edge_strength : hint_range(0.0,1.0) = 0.045;
uniform float stage_vignette : hint_range(0.0,0.25) = 0.0;
uniform bool baked_sprite_palette=false;
uniform sampler2D baked_sprite_mask : filter_nearest;
uniform vec4 sprite_screen_rect=vec4(0.0);
uniform vec4 sprite_atlas_rect=vec4(0.0);
float luma(vec3 c){return dot(c,vec3(0.299,0.587,0.114));}
vec3 pixel_sample(vec2 p,vec2 px){
	vec2 d=px*0.25;
	vec2 lo=px*0.25;
	vec2 hi=vec2(1.0)-lo;
	vec3 a=texture(source_texture,clamp(p+vec2(-d.x,-d.y),lo,hi)).rgb;
	vec3 b=texture(source_texture,clamp(p+vec2(d.x,-d.y),lo,hi)).rgb;
	vec3 c=texture(source_texture,clamp(p+vec2(-d.x,d.y),lo,hi)).rgb;
	vec3 e=texture(source_texture,clamp(p+vec2(d.x,d.y),lo,hi)).rgb;
	// Resolve each logical pixel from a small source footprint. On a flat
	// material use the mean to calm microtexture. At a silhouette or crease
	// select a real source color rather than creating a muddy blended edge.
	vec3 mean=(a+b+c+e)*0.25;
	vec3 representative=texture(source_texture,clamp(p,lo,hi)).rgb;
	float best=dot(representative-mean,representative-mean);
	float da=dot(a-mean,a-mean);if(da<best){representative=a;best=da;}
	float db=dot(b-mean,b-mean);if(db<best){representative=b;best=db;}
	float dc=dot(c-mean,c-mean);if(dc<best){representative=c;best=dc;}
	float de=dot(e-mean,e-mean);if(de<best){representative=e;}
	float spread=max(max(length(a-b),length(a-c)),max(length(b-e),length(c-e)));
	return mix(mean,representative,smoothstep(0.075,0.19,spread));
}
void fragment(){
	vec2 px=1.0/logical_size;
	vec2 uv=(floor(UV/px)+0.5)*px;
	bool on_sprite=false;
	if(baked_sprite_palette && all(greaterThanEqual(uv,sprite_screen_rect.xy)) && all(lessThan(uv,sprite_screen_rect.xy+sprite_screen_rect.zw))){
		vec2 local=(uv-sprite_screen_rect.xy)/max(sprite_screen_rect.zw,vec2(0.000001));
		on_sprite=texture(baked_sprite_mask,sprite_atlas_rect.xy+local*sprite_atlas_rect.zw).a>0.5;
	}
	if(on_sprite){
		// Pre-baked artwork already has a shared palette and authored
		// one-pixel contours. Do not average or posterize it a second time.
		COLOR=vec4(texture(source_texture,uv).rgb,1.0);
	}else{
	vec3 c=pixel_sample(uv,px);
	float y=luma(c);
	float ramp=floor(y*bands+0.5)/bands;
	vec3 q=clamp(c+(ramp-y),0.0,1.0);
	float right=luma(texture(source_texture,clamp(uv+vec2(px.x,0.0),px*0.5,vec2(1.0)-px*0.5)).rgb);
	float below=luma(texture(source_texture,clamp(uv+vec2(0.0,px.y),px*0.5,vec2(1.0)-px*0.5)).rgb);
	float edge=smoothstep(0.20,0.45,max(right-y,below-y));
	q=mix(q,q*0.64,edge*edge_strength);
	COLOR=vec4(q,1.0);
	}
	// Sample on the very same logical grid so this quiet edge falloff does
	// not introduce subpixel seams or affect the native HUD/laboratory text.
	float peripheral=smoothstep(0.20,0.67,length((uv-vec2(0.5))*vec2(1.0,0.85)));
	COLOR.rgb*=1.0-stage_vignette*peripheral;
}
