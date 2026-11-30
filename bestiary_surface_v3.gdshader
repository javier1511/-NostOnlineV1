shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Original vertex pigments remain the identity of each creature. Subtle
// object-space weathering gives its sculpted surface a continuous PBR response
// without textures, extra passes, screen reads or a proprietary material.
uniform int surface_family : hint_range(0,2) = 0;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 t = fract(p);
	t = t*t*(3.0-2.0*t);
	float z0 = mix(mix(hash31(i),hash31(i+vec3(1,0,0)),t.x),mix(hash31(i+vec3(0,1,0)),hash31(i+vec3(1,1,0)),t.x),t.y);
	float z1 = mix(mix(hash31(i+vec3(0,0,1)),hash31(i+vec3(1,0,1)),t.x),mix(hash31(i+vec3(0,1,1)),hash31(i+vec3(1,1,1)),t.x),t.y);
	return mix(z0,z1,t.z);
}

void fragment() {
	vec3 pigment = clamp(COLOR.rgb,vec3(0.0),vec3(1.0));
	// Match the existing authored sRGB vertex pigments in both Godot renderers.
	if (!OUTPUT_IS_SRGB) {
		pigment = mix(pigment / 12.92,pow((pigment + 0.055) / 1.055,vec3(2.4)),step(vec3(0.04045),pigment));
	}
	float broad = grain(local_position*vec3(5.4,8.2,6.1)+vec3(6.1,1.7,3.4));
	float footprint = max(length(dFdx(local_position)),length(dFdy(local_position)));
	float fine = (grain(local_position*27.0+vec3(17.0,2.0,8.0))-0.5)*(1.0-smoothstep(0.008,0.035,footprint));
	float mineral = (broad-0.5)*0.12+fine*0.065;
	float material_wear = smoothstep(0.32,0.76,broad);
	vec3 color = pigment*(1.0+mineral);
	color = mix(color,color*vec3(1.045,1.014,0.970),0.28*material_wear);
	// Distinct roughness and subtle metallic response for chitin, aged
	// alloys and crystalline regions. Glow inherits the creature's pigment.
	if (surface_family == 1) {
		ALBEDO = color;
		METALLIC = 0.36+0.12*material_wear;
		ROUGHNESS = 0.48+0.15*material_wear;
		SPECULAR = 0.40;
	} else if (surface_family == 2) {
		ALBEDO = color;
		METALLIC = 0.07;
		ROUGHNESS = 0.37+0.08*material_wear;
		SPECULAR = 0.48;
		EMISSION = pigment*(0.39+0.13*broad);
	} else {
		ALBEDO = color;
		METALLIC = 0.01;
		ROUGHNESS = 0.78+0.10*material_wear;
		SPECULAR = 0.26;
	}
}
