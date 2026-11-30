shader_type spatial;
// Original role-aware PBR presentation. Textured avatars retain their own
// UVs and albedos; independent material data controls fabric, skin, leather
// and metal response. No screen reads, palette steps or extra outline pass.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D albedo_map : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform vec4 demo_class_tint : source_color = vec4(1.0);
uniform float asset_brightness : hint_range(0.7,1.7) = 1.0;
uniform float wardrobe_strength : hint_range(0.0,1.0) = 1.0;
uniform vec4 wardrobe_cloth : source_color = vec4(0.08,0.16,0.29,1.0);
uniform vec4 wardrobe_trim : source_color = vec4(0.74,0.54,0.27,1.0);
uniform float contrast : hint_range(0.0,1.0) = 0.68;
uniform float silhouette_rim : hint_range(0.0,1.0) = 0.32;
uniform float texture_smoothing : hint_range(0.0,3.5) = 0.18;

// Optional parameters for geometric wardrobe pieces. Textured assets retain
// the original UVs, dyes, skin, hair and painted surface details.
uniform bool use_vertex_color = false;
uniform float material_detail : hint_range(0.0,1.0) = 0.82;
uniform float ambient_fill : hint_range(0.0,0.4) = 0.13;
uniform bool use_normal_map = false;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;
uniform float normal_strength : hint_range(0.0,1.5) = 0.82;
// All maps here are raw data. Roles: R skin / G textile / B metal.
// ORM: R microcavity AO / G roughness / B metallic.
uniform bool use_surface_maps = false;
uniform sampler2D surface_roles : filter_linear_mipmap;
uniform sampler2D surface_orm : filter_linear_mipmap;
uniform sampler2D surface_detail_normal : hint_normal, filter_linear_mipmap;
uniform float detail_normal_strength : hint_range(0.0,1.5) = 0.78;
uniform bool use_authored_orm = false;
uniform sampler2D authored_orm : filter_linear_mipmap;
uniform float authored_roughness_factor : hint_range(0.0,1.0) = 1.0;
uniform float authored_metallic_factor : hint_range(0.0,1.0) = 1.0;
uniform bool vertex_color_srgb = true;
// 0 automatic, 1 explicitly metal for existing ornamental geometry.
uniform int material_role_override : hint_range(0,1) = 0;
uniform float attached_detail_scale : hint_range(0.05,4.0) = 0.64;
varying vec3 material_position;

float max_chroma(vec3 color) {
	return max(max(color.r,color.g),color.b);
}

vec3 srgb_to_linear_rgb(vec3 c) {
	return mix(c/12.92,pow(max((c+0.055)/1.055,vec3(0.0)),vec3(2.4)),step(vec3(0.04045),c));
}
vec3 linear_to_srgb_rgb(vec3 c) {
	return mix(c*12.92,1.055*pow(max(c,vec3(0.0)),vec3(1.0/2.4))-0.055,step(vec3(0.0031308),c));
}
vec3 display_rgb(vec3 c) {
	return OUTPUT_IS_SRGB?c:linear_to_srgb_rgb(c);
}
vec3 unit_hue(vec3 c) {
	return c/max(max_chroma(c),0.001);
}
float hash31(vec3 p) {
	p=fract(p*0.1031);
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
float smooth_grain(vec3 p) {
	vec3 a=floor(p);
	vec3 f=fract(p);
	f=f*f*(3.0-2.0*f);
	float k0=mix(mix(hash31(a),hash31(a+vec3(1,0,0)),f.x),mix(hash31(a+vec3(0,1,0)),hash31(a+vec3(1,1,0)),f.x),f.y);
	float k1=mix(mix(hash31(a+vec3(0,0,1)),hash31(a+vec3(1,0,1)),f.x),mix(hash31(a+vec3(0,1,1)),hash31(a+vec3(1,1,1)),f.x),f.y);
	return mix(k0,k1,f.z);
}

void vertex() {
	// Rig-attached geometric wardrobe has no reliable UVs. Its detail follows
	// local mesh positions (never moving with the world-space camera/light).
	material_position=VERTEX;
}

void fragment() {
	vec3 original = texture(albedo_map,UV,texture_smoothing).rgb * albedo_tint.rgb;
	if (use_vertex_color) {
		vec3 tint=COLOR.rgb;
		if(vertex_color_srgb && !OUTPUT_IS_SRGB)tint=srgb_to_linear_rgb(tint);
		original *= tint;
	}
	vec3 pigment=display_rgb(original);
	float value=max_chroma(original);
	float display_value=max_chroma(pigment);
	float skin=0.0;
	float fabric=0.0;
	float metal_role=0.0;
	float roughness=0.82;
	float metalness=0.0;
	float cavity=1.0;
	if(use_surface_maps){
		vec3 role=texture(surface_roles,UV).rgb;
		skin=clamp(role.r,0.0,1.0);
		fabric=clamp(role.g,0.0,1.0);
		metal_role=clamp(role.b,0.0,1.0);
		vec3 orm=texture(surface_orm,UV).rgb;
		cavity=orm.r;
		roughness=orm.g;
		metalness=orm.b;
		if(use_authored_orm){
			// The base character already ships real metallic+roughness data.
			// Keep its fine roughness variations while the role estimate adds
			// conservative identity for the painted trim and dielectric skin.
			vec3 source=texture(authored_orm,UV).rgb;
			roughness=mix(roughness,clamp(source.g*authored_roughness_factor,0.28,0.98),0.61);
			metalness=max(metalness,source.b*authored_metallic_factor);
		}
	}else{
		// Compatible fallback for old materials and UV-less attachments.
		float warm=smoothstep(0.025,0.105,pigment.g-pigment.b)*smoothstep(0.07,0.19,pigment.r-pigment.b)*smoothstep(0.34,0.72,display_value);
		float pale=smoothstep(0.28,0.48,pigment.b)*smoothstep(0.38,0.62,pigment.r);
		skin=warm*pale*(1.0-smoothstep(0.22,0.38,pigment.r-pigment.b));
		metal_role=warm*(1.0-skin)*0.6;
		if(use_vertex_color){
			vec3 hue=unit_hue(pigment);
			vec3 trim=unit_hue(display_rgb(wardrobe_trim.rgb));
			vec3 cloth=unit_hue(display_rgb(wardrobe_cloth.rgb));
			float trim_match=1.0-smoothstep(0.035,0.17,length(hue-trim));
			float cloth_match=1.0-smoothstep(0.05,0.19,length(hue-cloth));
			metal_role=max(metal_role,trim_match*(1.0-cloth_match*0.85)*smoothstep(0.27,0.55,display_value)*0.91);
			skin=0.0;
		}
		if(material_role_override==1){metal_role=0.92;skin=0.0;}
		fabric=max(0.0,1.0-skin-metal_role);
		roughness=mix(mix(0.81,0.62,skin),0.41,metal_role);
		metalness=metal_role*0.67;
	}
	metal_role*=material_detail;
	metalness*=material_detail*(1.0-skin*0.92);
	vec3 authored=original;
	// All class dyes are applied in the renderer's native color space, using
	// the same sRGB pigment thresholds in Vulkan and Compatibility. Keep
	// genuine skin out of the palette dye.
	float cloth_dye=smoothstep(0.025,0.13,pigment.b-pigment.r)*smoothstep(0.0,0.075,pigment.b-pigment.g)*(1.0-skin);
	float sash_dye=smoothstep(0.16,0.37,pigment.r-pigment.g)*smoothstep(0.12,0.25,pigment.r-pigment.b)*(1.0-skin);
	vec3 cloth_color = wardrobe_cloth.rgb * (value/max(max_chroma(wardrobe_cloth.rgb),0.001));
	vec3 trim_color = wardrobe_trim.rgb * (value/max(max_chroma(wardrobe_trim.rgb),0.001));
	authored = mix(authored,cloth_color,cloth_dye*0.86*wardrobe_strength);
	authored = mix(authored,trim_color,sash_dye*0.85*wardrobe_strength);
	authored *= asset_brightness*mix(vec3(1.0),demo_class_tint.rgb,0.14);
	float luminance=dot(authored,vec3(0.2126,0.7152,0.0722));
	vec3 color=mix(vec3(luminance),authored,mix(0.985,1.055,contrast));
	// A quiet shadow-value floor (not a bright emission) preserves the
	// silhouette in an isometric camera without washing out dark fabric.
	color=max(color,vec3(OUTPUT_IS_SRGB?0.022:0.0025));
	color*=mix(1.0,0.87,smoothstep(0.57,1.0,display_value));
	if(use_vertex_color){
		// Fine irregular grain on the actual attached mesh coordinates.
		// It fades with screen footprint instead of producing pixel speckle.
		vec3 p=material_position*attached_detail_scale;
		float footprint=max(length(dFdx(p)),length(dFdy(p)));
		float visible_grain=1.0-smoothstep(0.40,1.55,footprint);
		float grain=smooth_grain(p*0.72)-0.5;
		float fibre=sin(p.y*3.7+sin(p.x*1.12))*sin(p.x*3.2+p.z*0.9);
		float modulation=visible_grain*material_detail*(grain*(0.075+metal_role*0.055)+fibre*fabric*0.022);
		color*=1.0+modulation;
		roughness=clamp(roughness+visible_grain*grain*0.085,0.34,0.96);
	}
	ALBEDO=max(color,vec3(0.0));
	METALLIC=clamp(metalness,0.0,0.82);
	ROUGHNESS=clamp(roughness,0.34,0.96);
	SPECULAR=mix(mix(0.30,0.43,skin),0.50,metal_role);
	AO=clamp(cavity,0.86,1.0);
	AO_LIGHT_AFFECT=0.30;
	// XY-driven reconstruction also works with BC5-imported normal maps.
	vec2 slope=vec2(0.0);
	if(use_normal_map)slope+=(texture(normal_map,UV).rg*2.0-1.0)*normal_strength;
	if(use_surface_maps)slope+=(texture(surface_detail_normal,UV).rg*2.0-1.0)*detail_normal_strength*(1.0-skin*0.75);
	float mag=dot(slope,slope);
	if(mag>0.92)slope*=sqrt(0.92/max(mag,0.00001));
	vec3 nmap=vec3(slope,sqrt(max(0.001,1.0-dot(slope,slope))));
	NORMAL_MAP=nmap*0.5+0.5;
	NORMAL_MAP_DEPTH=(use_surface_maps || use_normal_map)?1.0:0.0;

	// A very broad soft fill keeps the unlit side readable. The rim is a
	// material-space gradient (not a silhouette extrusion or a black outline).
	float facing=clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0);
	float rim=pow(1.0-facing,2.7)*silhouette_rim;
	// Soft cloth/skin fill and a whisper of material-dependent rim. Metallic
	// highlights remain reflected light, not glowing golden paint.
	vec3 fill=color*vec3(0.93,0.99,1.055)*ambient_fill*(0.74+skin*0.32+fabric*0.16)*(1.0-metal_role*0.40);
	vec3 cloth_edge=(color*0.16+vec3(0.011,0.016,0.022))*rim*(0.70+fabric*0.37);
	vec3 skin_wrap=color*vec3(0.095,0.038,0.020)*rim*skin;
	EMISSION=fill+cloth_edge*(1.0-metal_role*0.55)+skin_wrap;
}
