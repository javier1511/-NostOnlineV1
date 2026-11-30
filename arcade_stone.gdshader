shader_type spatial;
render_mode cull_back, diffuse_toon, specular_disabled;
// Original monastery masonry with broad stone colors and sparse pixel-scale accents.
uniform vec4 tone_a : source_color = vec4(0.38,0.43,0.43,1.0);
uniform vec4 tone_b : source_color = vec4(0.48,0.51,0.47,1.0);
uniform vec4 grout : source_color = vec4(0.20,0.24,0.26,1.0);
uniform float block_size : hint_range(0.25, 2.0) = 0.95;
uniform float detail_strength : hint_range(0.0, 1.0) =0.11;
uniform bool sanctuary_inlays = false;
uniform bool use_floor_texture=false;
uniform sampler2D floor_texture:source_color,filter_linear,repeat_enable;
uniform sampler2D soul_mandala_texture:source_color,filter_nearest,repeat_disable;
uniform bool soul_ground_active=false;
uniform vec2 soul_ground_center=vec2(0.0);
uniform float soul_ground_y=0.0;
uniform float soul_ground_opacity=1.0;
uniform float focus_weight : hint_range(0.0,1.0) = 0.0;
varying vec3 wpos;
varying vec3 wnorm;
// Match the clearance-tested stations in arena.gd (three staggered rows).
// Choose the nearest station by row/column rather than evaluating 18 distances
// per ground fragment. Inlays have a radius below 2 m, leaving all row and
// column boundaries outside the engraved arcs.
vec2 bestiary_inlay_local(vec2 p) {
	if (p.y < 16.0) {
		float x = -15.0 + clamp(floor((p.x+18.0)/6.0),0.0,5.0)*6.0;
		return p-vec2(x,13.5);
	}
	if (p.y < 20.75) {
		float x = p.x < -15.5 ? -18.0 : (p.x < -8.0 ? -13.0 : (p.x < 0.0 ? -3.0 : (p.x < 7.25 ? 3.0 : (p.x < 14.75 ? 11.5 : 18.0))));
		return p-vec2(x,18.5);
	}
	float x = p.x < -13.25 ? -19.0 : (p.x < -4.75 ? -7.5 : (p.x < 0.5 ? -2.0 : (p.x < 5.0 ? 3.0 : (p.x < 12.0 ? 7.0 : 17.0))));
	float z = (x == -7.5 || x == 7.0) ? 23.0 : 24.5;
	return p-vec2(x,z);
}
float hash21(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void vertex(){wpos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; wnorm=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
	vec3 nn=abs(wnorm);
	vec2 axes=wpos.xz;
	if(nn.y<0.6){ axes=vec2(nn.x>nn.z?wpos.z:wpos.x,wpos.y); }
	vec2 grid=axes/vec2(block_size,block_size*0.80);
	float row=floor(grid.y);
	grid.x += mod(row,2.0)*0.5;
	vec2 id=floor(grid); vec2 f=fract(grid);
	float v=hash21(id);
	bool horizontal=nn.y>0.8;
	// Broad, deliberately grouped tones. A few discrete values describe
	// full slabs instead of a continuously changing field of mineral noise.
	float palette=floor(v*5.0)/4.0;
	vec3 stone=mix(tone_a.rgb,tone_b.rgb,horizontal?0.40+palette*0.20:0.18+palette*0.58);
	float edge=min(min(f.x,1.0-f.x),min(f.y,1.0-f.y));
	// Subtle slab-scale illumination, with no large square noise blocks. The
	// handful of worn marks read as part of the stone instead of competing
	// against the silhouette of the avatar and its brief fantasy effects.
	float worn=smoothstep(0.05,0.62,f.x*0.58+(1.0-f.y)*0.42);
	float patch=max(0.0,1.0-length((f-vec2(0.25+0.35*v,0.72-0.31*v))*vec2(2.5,3.8)));
	stone*=1.0+detail_strength*((worn-0.45)*0.37+patch*0.12);
	if(use_floor_texture && horizontal && edge>0.056){
		// Retain the authored floor's character without an overlaid grid of
		// high-frequency value blocks. This is a quiet material, not a sprite.
		vec3 authored=texture(floor_texture,axes/4.5).rgb;
		float authored_value=dot(authored,vec3(0.299,0.587,0.114));
		stone*=0.992+authored_value*0.025;
	}
	// Thin, softened joints and a narrow directional bevel retain readable
	// paving without a dominant black checker pattern.
	float groove=1.0-smoothstep(0.013,0.033,edge);
	stone=mix(stone,grout.rgb,groove*(horizontal?0.64:0.88));
	float light_bevel=(1.0-smoothstep(0.025,0.055,min(f.x,1.0-f.y)))*(1.0-groove);
	float dark_bevel=(1.0-smoothstep(0.025,0.055,min(1.0-f.x,f.y)))*(1.0-groove);
	stone*=1.0+light_bevel*(horizontal?0.095:0.13)-dark_bevel*(horizontal?0.045:0.09);
	if(horizontal){
		float base_value=dot(stone,vec3(0.299,0.587,0.114));
		stone=mix(stone,vec3(base_value),0.18)*0.96;
	}
	// Original worn observatory inlays, engraved into the stone rather than
	// floating geometry. Coherent low contrast keeps the avatar and VFX readable.
	if(sanctuary_inlays && nn.y>0.8 && edge>=0.027){
		vec2 a=abs(axes);
		float r=length(axes);
		float district=hash21(floor(axes/vec2(4.0,4.0)));
		stone*=0.985+district*0.03;
		float outer_ring=1.0-smoothstep(0.035,0.058,abs(r-3.22));
		float inner_ring=1.0-smoothstep(0.022,0.041,abs(r-3.02));
		float azimuth=max(a.x,a.y);
		float cross_axis=min(a.x,a.y);
		float diamond=(1.0-step(0.036,abs((azimuth-3.2)*0.8)+cross_axis-0.11)) * step(2.9,azimuth) * (1.0-step(3.45,azimuth));
		float lane=(1.0-step(0.027,abs(a.x-3.85)))*step(4.5,a.y)*(1.0-step(42.0,a.y));
		float lane_small=(1.0-step(0.022,abs(a.x-4.02)))*step(4.5,a.y)*(1.0-step(42.0,a.y))*step(0.26,fract(a.y*0.50));
		float cardinal=(1.0-smoothstep(0.03,0.055,cross_axis))*step(2.65,azimuth)*(1.0-step(3.22,azimuth));
		float engraving=max(max(outer_ring,inner_ring*.68),max(max(lane,lane_small),max(diamond,cardinal)));
		vec3 pigment=mix(stone,vec3(0.48,0.37,0.23),0.51);
		stone=mix(stone,pigment,engraving*0.85*(1.0-focus_weight*0.64));
		float inner_lawn=1.0-smoothstep(2.87,3.02,r);
		stone=mix(stone,stone*vec3(1.05,1.025,0.96),inner_lawn*0.35);
		// The bestiary court is carved with ground-level medallions, not floating rings.
		float court=step(11.2,axes.y)*(1.0-step(26.8,axes.y))*step(-21.2,axes.x)*(1.0-step(20.2,axes.x));
		vec2 local=bestiary_inlay_local(axes);
		float rr=length(local);
		float ring1=1.0-smoothstep(0.022,0.036,abs(rr-1.78));
		float ring2=1.0-smoothstep(0.017,0.029,abs(rr-1.96));
		float angle=atan(local.y,local.x);
		float rune=step(0.91,abs(cos(angle*8.0)))*step(1.64,rr)*(1.0-step(1.82,rr));
		float inner=1.0-smoothstep(1.62,1.80,rr);
		stone=mix(stone,stone*vec3(0.79,0.89,0.94),inner*court*0.20);
		stone=mix(stone,vec3(0.49,0.40,0.25),max(max(ring1,ring2*0.65),rune)*court*0.47);
	}
	float l=dot(normalize(wnorm),normalize(vec3(-0.53,0.82,0.34)));
	float face=l>0.35?1.0:(l>0.0?0.84:0.65);
	// Keep the environment present while reducing peripheral visual noise
	// during a local focus sequence. No light or gameplay changes.
	stone=mix(stone,stone*vec3(0.88,0.90,0.94),focus_weight*0.70);
	vec3 rune_glow=vec3(0.0);
	if(soul_ground_active && nn.y>0.85 && abs(wpos.y-soul_ground_y)<0.08){
		vec2 glyph_uv=(axes-soul_ground_center)/2.02+vec2(0.5);
		if(all(greaterThanEqual(glyph_uv,vec2(0.0))) && all(lessThanEqual(glyph_uv,vec2(1.0)))){
			vec4 rune=texture(soul_mandala_texture,glyph_uv);
			float strength=rune.a*soul_ground_opacity;
			stone=mix(stone,rune.rgb,strength*0.80);
			rune_glow=rune.rgb*strength*0.18;
		}
	}
	ALBEDO=stone*face;
	EMISSION=rune_glow;
	ROUGHNESS=1.0;
}
