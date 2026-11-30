shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Blend the two adjacent animation frames at each of the two adjacent
// view directions. Every mask is aligned in the same untrimmed cell.
// The sprite itself remains strictly nearest-neighbor; only shadow coverage
// changes continuously, avoiding a flashing silhouette on the floor.
uniform sampler2D silhouette_0 : filter_linear;
uniform sampler2D silhouette_1 : filter_linear;
uniform sampler2D silhouette_2 : filter_linear;
uniform sampler2D silhouette_3 : filter_linear;
uniform vec4 atlas_0=vec4(0.0);
uniform vec4 atlas_1=vec4(0.0);
uniform vec4 atlas_2=vec4(0.0);
uniform vec4 atlas_3=vec4(0.0);
uniform vec4 crop_0=vec4(0.0);
uniform vec4 crop_1=vec4(0.0);
uniform vec4 crop_2=vec4(0.0);
uniform vec4 crop_3=vec4(0.0);
uniform vec2 blend_amount=vec2(0.0);
uniform float strength:hint_range(0.0,1.0)=0.88;
float mask_at(sampler2D tex,vec4 rect,vec4 crop,vec2 p){
	if(any(lessThan(p,crop.xy)) || any(greaterThanEqual(p,crop.xy+crop.zw)))return 0.0;
	vec2 local=(p-crop.xy)/max(crop.zw,vec2(0.000001));
	return texture(tex,rect.xy+local*rect.zw).a;
}
void fragment(){
	float a=mix(mask_at(silhouette_0,atlas_0,crop_0,UV),mask_at(silhouette_1,atlas_1,crop_1,UV),blend_amount.x);
	float b=mix(mask_at(silhouette_2,atlas_2,crop_2,UV),mask_at(silhouette_3,atlas_3,crop_3,UV),blend_amount.x);
	float coverage=mix(a,b,blend_amount.y);
	float solid=smoothstep(0.23,0.77,coverage);
	ALBEDO=vec3(0.018,0.024,0.034);
	ALPHA=(coverage*0.12+solid*0.28)*strength;
}
