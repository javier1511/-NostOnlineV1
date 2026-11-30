shader_type spatial;
render_mode unshaded, cull_back;
uniform vec4 leaf_tone : source_color = vec4(0.34,0.52,0.27,1.0);
varying vec3 wpos;
varying vec3 wnormal;
float hash_leaf(vec3 p){ return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453); }
void vertex(){
	wpos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wnormal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	float light = dot(normalize(wnormal),normalize(vec3(-0.5,0.82,0.3)));
	float tone = light>0.65?1.15:light>0.15?0.96:light>-0.3?0.76:0.55;
	// Canopies use large authored-looking color groups. The silhouette and
	// the lighting ramp carry the detail instead of speckled high-frequency noise.
	vec3 cell=floor(wpos*vec3(2.5,3.5,2.5));
	float cluster=hash_leaf(cell);
	float var_tone = cluster>0.80?1.055:cluster<0.17?0.92:1.0;
	ALBEDO=clamp(leaf_tone.rgb*tone*var_tone,vec3(0.025),vec3(0.82));
}
