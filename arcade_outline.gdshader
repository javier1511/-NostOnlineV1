shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
uniform float thickness : hint_range(0.001, 0.04) = 0.015;
uniform vec4 ink : source_color = vec4(0.027,0.035,0.052,1.0);
void vertex() {
	// Retargeted models can use centimetres or non-uniform scales. Compute the
	// extrusion's metric along this vertex normal; the outline retains a single
	// consistent world-space thickness rather than varying between avatars.
	vec3 normal_dir = normalize(NORMAL);
	float normal_scale = max(length((MODEL_MATRIX * vec4(normal_dir,0.0)).xyz),0.0001);
	VERTEX += normal_dir * (thickness/normal_scale);
}
void fragment(){ ALBEDO = ink.rgb; }
