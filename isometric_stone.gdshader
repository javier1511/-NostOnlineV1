shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Original quiet, worked slate: real-time light across broad stone surfaces,
// restrained mineral coloration and shallow bevel normals. Parameter names
// and world-space engraving/projection coordinates match the arcade material.
uniform vec4 tone_a : source_color = vec4(0.38,0.43,0.43,1.0);
uniform vec4 tone_b : source_color = vec4(0.48,0.51,0.47,1.0);
uniform vec4 grout : source_color = vec4(0.20,0.24,0.26,1.0);
uniform float block_size : hint_range(0.25, 2.0) = 0.95;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.11;
uniform bool sanctuary_inlays = false;
uniform bool use_floor_texture = false;
uniform sampler2D floor_texture : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D soul_mandala_texture : source_color,filter_linear,repeat_disable;
uniform bool soul_ground_active = false;
uniform vec2 soul_ground_center = vec2(0.0);
uniform float soul_ground_y = 0.0;
uniform float soul_ground_opacity = 1.0;
uniform float focus_weight : hint_range(0.0,1.0) = 0.0;
// Authored, seamless PBR surface set for the refined sanctuary.
uniform bool pbr_enabled=false;
// The central ceremonial terrace merges into loam and moss gardens. This is
// world-space surfacing only; the existing traversable ground stays flat.
uniform bool nature_blend_enabled=false;
uniform sampler2D slate_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D slate_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D slate_orm : filter_linear_mipmap, repeat_enable;
uniform sampler2D inlay_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D inlay_orm : filter_linear_mipmap, repeat_enable;
uniform float pbr_tile_m=1.25;
uniform float pbr_strength : hint_range(0.0,1.0)=0.65;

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

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q,q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Smoothed, band-limited mineral variation, never discrete blocks of pixels.
// A rotated sampling basis removes a visible square alignment to the joints.
float mineral_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*f*(f*(f*6.0-15.0)+10.0);
	return mix(mix(hash21(cell),hash21(cell+vec2(1.0,0.0)),f.x),
		mix(hash21(cell+vec2(0.0,1.0)),hash21(cell+vec2(1.0,1.0)),f.x),f.y);
}

float engraved_line(float distance_to_line, float half_width, float aa) {
	return 1.0-smoothstep(max(0.0,half_width-aa),half_width+aa,distance_to_line);
}

void vertex() {
	wpos = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wnorm = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	vec3 world_normal = normalize(wnorm);
	vec3 nn = abs(world_normal);
	bool horizontal = nn.y>0.8;
	// Same world projection and brick alignment as the retained material.
	vec2 axes = wpos.xz;
	vec3 axis_u = vec3(1.0,0.0,0.0);
	vec3 axis_v = vec3(0.0,0.0,1.0);
	if(nn.y<0.6) {
		axes = vec2(nn.x>nn.z?wpos.z:wpos.x,wpos.y);
		axis_u = nn.x>nn.z?vec3(0.0,0.0,1.0):vec3(1.0,0.0,0.0);
		axis_v = vec3(0.0,1.0,0.0);
	}
	vec2 dimensions = vec2(block_size,block_size*0.80);
	vec2 grid = axes / dimensions;
	float pixel_width = max(fwidth(grid.x),fwidth(grid.y));
	float aa = clamp(pixel_width*0.66,0.0015,0.045);
	float world_aa = clamp(max(fwidth(axes.x),fwidth(axes.y))*0.65,0.0015,0.035);
	grid.x += mod(floor(grid.y),2.0)*0.5;
	vec2 id = floor(grid);
	vec2 f = fract(grid);
	float v = hash21(id);
	vec2 side = min(f,1.0-f);
	float edge = min(side.x,side.y);

	// Each slab has its own muted lithology, with no quantized five-color
	// steps. Main color is continuous and deliberately more even on paving.
	float color_step = horizontal?mix(0.31,0.68,v):mix(0.19,0.83,v);
	vec3 stone = mix(tone_a.rgb,tone_b.rgb,color_step);
	vec2 pbr_uv=axes/pbr_tile_m+vec2(v,hash21(id+vec2(12.3,7.5)))*1.65;
	vec3 surface_orm=vec3(1.0,0.92,0.0);
	vec3 metal_orm=vec3(1.0,0.60,0.65);
	float metal_mask=0.0;
	if(pbr_enabled) {
		vec3 authored=texture(slate_albedo,pbr_uv).rgb;
		stone=mix(stone,mix(vec3(0.092,0.126,0.137),authored,0.55)*mix(0.86,1.03,v),pbr_strength);
		surface_orm=texture(slate_orm,pbr_uv).rgb;
	}
	mat2 rotate_pattern = mat2(vec2(0.83,0.56),vec2(-0.56,0.83));
	vec2 grain_space = rotate_pattern * (axes / max(block_size,0.25));
	float cloudy = mineral_noise(grain_space*vec2(1.45,2.10)+vec2(3.17,5.41));
	float mineral_grain = mineral_noise(grain_space*9.0+vec2(8.07,-2.60));
	float soften_grain = 1.0-smoothstep(0.016,0.085,pixel_width);
	// Broad blended slate mineral marks and a very quiet, smooth fine layer.
	// Filtering the finer layer by footprint avoids shimmer in motion/zoom.
	float gentle_variation = (cloudy-0.5)*0.75+(mineral_grain-0.5)*0.23*soften_grain;
	float patina = smoothstep(0.22,0.82,cloudy);
	float stone_detail = min(detail_strength*1.9,0.85)*(1.0-focus_weight*0.45);
	stone *= 1.0 + stone_detail*gentle_variation;
	stone = mix(stone,stone*vec3(1.032,1.018,0.969),patina*stone_detail*0.8);
	float worn = sin((f.x*0.33+f.y*0.22+v)*6.2831853);
	stone *= 1.0+worn*stone_detail*0.09;
	if(use_floor_texture && horizontal) {
		vec3 authored = texture(floor_texture,axes/4.5).rgb;
		float authored_value = dot(authored,vec3(0.299,0.587,0.114));
		// The original surface texture is retained as tonal patina, not an
		// overlay of repeated texels at the material's visible scale.
		stone *= 0.990+authored_value*0.026;
	}

	// Soft, narrow recess and shoulder. The surface is not displaced: true
	// procedural bevel normals respond to scene lighting without changing
	// gameplay collision, world positions, or the slab silhouettes.
	float joint = 1.0-smoothstep(max(0.0,0.012-aa),0.025+aa,edge);
	float shoulder = (1.0-smoothstep(0.025,0.070+aa,edge))*(1.0-joint);
	stone = mix(stone,grout.rgb,joint*(horizontal?0.70:0.86));
	stone *= 1.0-shoulder*(horizontal?0.032:0.065);
	vec2 b = clamp((side-vec2(0.015))/vec2(0.046),vec2(0.0),vec2(1.0));
	vec2 height = b*b*(3.0-2.0*b);
	vec2 slope = (6.0*b*(1.0-b))/0.046;
	float relief = (horizontal?0.0085:0.0100)*(1.0-smoothstep(0.025,0.105,pixel_width));
	vec3 gradient = axis_u*((f.x<0.5?1.0:-1.0)*slope.x*height.y/dimensions.x)
		+axis_v*((f.y<0.5?1.0:-1.0)*slope.y*height.x/dimensions.y);
	gradient -= world_normal*dot(world_normal,gradient);
	vec3 lit_normal = normalize(world_normal-relief*gradient);
	if(pbr_enabled){
		vec3 detail_n=texture(slate_normal,pbr_uv).rgb*2.0-1.0;
		vec3 tangent_n=(axis_u*detail_n.x+axis_v*detail_n.y);
		tangent_n-=world_normal*dot(world_normal,tangent_n);
		lit_normal=normalize(lit_normal+tangent_n*0.24*(1.0-joint)*(1.0-focus_weight*0.45));
	}
	NORMAL = normalize(mat3(VIEW_MATRIX)*lit_normal);
	if(horizontal) {
		float base_value = dot(stone,vec3(0.299,0.587,0.114));
		stone = mix(stone,vec3(base_value),0.13);
	}

	// The engraved observatory rings, lane and court medallions are kept at
	// their original world locations/widths. Edge AA improves their read at
	// the isometric camera's different zoom levels.
	if(sanctuary_inlays && horizontal) {
		float slab_mask = smoothstep(max(0.0,0.027-aa),0.027+aa,edge);
		vec2 a = abs(axes);
		float r = length(axes);
		float district = hash21(floor(axes/vec2(4.0,4.0)));
		stone *= 0.989+district*0.022;
		float outer_ring = engraved_line(abs(r-3.22),0.047,world_aa);
		float inner_ring = engraved_line(abs(r-3.02),0.032,world_aa);
		float azimuth = max(a.x,a.y);
		float cross_axis = min(a.x,a.y);
		// abs() preserves the narrow central diamond stroke at its source coordinates.
		float diamond = engraved_line(abs(abs((azimuth-3.2)*0.8)+cross_axis-0.11),0.036,world_aa)
			*step(2.9,azimuth)*(1.0-step(3.45,azimuth));
		float lane = engraved_line(abs(a.x-3.85),0.027,world_aa)*step(4.5,a.y)*(1.0-step(42.0,a.y));
		float lane_small = engraved_line(abs(a.x-4.02),0.022,world_aa)*step(4.5,a.y)
			*(1.0-step(42.0,a.y))*step(0.26,fract(a.y*0.50));
		float cardinal = engraved_line(cross_axis,0.043,world_aa)*step(2.65,azimuth)*(1.0-step(3.22,azimuth));
		float engraving = max(max(outer_ring,inner_ring*0.68),max(max(lane,lane_small),max(diamond,cardinal)));
		vec3 pigment = mix(stone,vec3(0.20,0.15,0.085),0.42);
		stone = mix(stone,pigment,engraving*slab_mask*0.85*(1.0-focus_weight*0.64));
		metal_mask=max(metal_mask,engraving*slab_mask*0.86);
		float inner_lawn = 1.0-smoothstep(2.87,3.02,r);
		stone = mix(stone,stone*vec3(1.05,1.025,0.96),inner_lawn*0.35*slab_mask);

		float court = step(11.2,axes.y)*(1.0-step(26.8,axes.y))*step(-21.2,axes.x)*(1.0-step(20.2,axes.x));
		vec2 local = bestiary_inlay_local(axes);
		float rr = length(local);
		float ring1 = engraved_line(abs(rr-1.78),0.027,world_aa);
		float ring2 = engraved_line(abs(rr-1.96),0.022,world_aa);
		float angle = atan(local.y,local.x);
		float rune = smoothstep(0.89,0.94,abs(cos(angle*8.0)))*step(1.64,rr)*(1.0-step(1.82,rr));
		float inner = 1.0-smoothstep(1.62,1.80,rr);
		stone = mix(stone,stone*vec3(0.79,0.89,0.94),inner*court*0.20*slab_mask);
		stone = mix(stone,vec3(0.24,0.18,0.10),max(max(ring1,ring2*0.65),rune)*court*0.47*slab_mask);
		metal_mask=max(metal_mask,max(max(ring1,ring2*0.65),rune)*court*slab_mask*0.52);
		if(pbr_enabled){
			vec2 muv=axes/0.75;
			metal_orm=texture(inlay_orm,muv).rgb;
			stone=mix(stone,mix(vec3(0.24,0.17,0.08),texture(inlay_albedo,muv).rgb,0.32)*0.70,metal_mask*0.55*(1.0-focus_weight*0.64));
		}
	}

	float nature_mix=0.0;
	if(nature_blend_enabled && sanctuary_inlays && horizontal && abs(wpos.y)<0.08){
		float boundary=(mineral_noise(axes*0.7)-0.5)*1.08;
		float r=length(axes);
		float ring_edge=smoothstep(4.6+boundary,6.3+boundary,r);
		float north_lane=smoothstep(3.65+boundary,4.7+boundary,abs(axes.x));
		float east_lane=smoothstep(2.15+boundary,3.2+boundary,abs(axes.y));
		float court=smoothstep(7.2,10.4,axes.y)*(1.0-smoothstep(25.7,29.3,axes.y))*(1.0-smoothstep(16.0,19.2,abs(axes.x)));
		nature_mix=ring_edge*north_lane*east_lane*(1.0-court*0.95);
		// Irregular moss, rich earth and muted green grass avoid a tile/grid
		// rhythm, with fine variation weighted down as the camera zooms out.
		float broad=mineral_noise(axes*vec2(0.66,0.89)+vec2(13.1,4.2));
		float moss=mineral_noise(axes*2.6+vec2(8.4,9.7));
		float fleck=mineral_noise(axes*17.0)*soften_grain;
		float undergrowth=mineral_noise(axes*7.5+vec2(1.2,17.3));
		float coverage=smoothstep(0.21,0.61,broad*0.36+moss*0.40+undergrowth*0.24);
		vec3 soil=mix(vec3(0.063,0.046,0.024),vec3(0.146,0.10,0.047),moss);
		vec3 turf=mix(vec3(0.045,0.095,0.030),vec3(0.11,0.19,0.05),broad);
		vec3 terrain=mix(soil,turf,coverage);
		terrain*=0.86+0.25*fleck+0.08*undergrowth;
		stone=mix(stone,terrain,nature_mix);
		metal_mask*=1.0-nature_mix;
		lit_normal=normalize(mix(lit_normal,world_normal,nature_mix*0.96));
		NORMAL=normalize(mat3(VIEW_MATRIX)*lit_normal);
	}
	stone = mix(stone,stone*vec3(0.88,0.90,0.94),focus_weight*0.70);
	vec3 rune_glow = vec3(0.0);
	// Exact source ground projection: no new floating plane or geometry.
	if(soul_ground_active && nn.y>0.85 && abs(wpos.y-soul_ground_y)<0.08) {
		vec2 glyph_uv = (axes-soul_ground_center)/2.02+vec2(0.5);
		if(all(greaterThanEqual(glyph_uv,vec2(0.0))) && all(lessThanEqual(glyph_uv,vec2(1.0)))) {
			vec4 rune = texture(soul_mandala_texture,glyph_uv);
			float strength = rune.a*soul_ground_opacity;
			stone = mix(stone,rune.rgb,strength*0.80);
			rune_glow = rune.rgb*strength*0.18;
		}
	}
	ALBEDO = max(stone,vec3(0.0));
	EMISSION = rune_glow;
	METALLIC = pbr_enabled?clamp(metal_mask*metal_orm.b,0.0,0.72):0.0;
	SPECULAR = pbr_enabled?mix(0.24,0.44,metal_mask):0.18;
	float old_rough=clamp(0.92+(cloudy-0.5)*stone_detail*0.13+joint*0.05,0.84,0.99);
	ROUGHNESS = pbr_enabled?clamp(mix(mix(mix(old_rough,surface_orm.g,0.50),metal_orm.g,metal_mask),0.95,nature_mix),0.36,0.99):old_rough;
	AO = pbr_enabled?mix(1.0,mix(surface_orm.r,metal_orm.r,metal_mask),0.35):1.0;
}
