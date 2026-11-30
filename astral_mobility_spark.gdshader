shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

void fragment() {
	float along = UV.y;
	float center = UV.x*2.0-1.0 + 0.09*sin(along*7.1+TIME*4.4)*along;
	float width = mix(0.48,0.13,smoothstep(0.23,1.0,along));
	float taper = smoothstep(0.0,0.22,along)*(1.0-smoothstep(0.42,1.0,along));
	float halo = exp(-pow(center/width,2.0))*taper;
	float core = exp(-pow(center/(width*0.42),2.0))*taper;
	ALBEDO = mix(COLOR.rgb,vec3(1.0,0.96,0.86),core*0.46)*(1.0+core*0.28);
	ALPHA = COLOR.a*(halo*0.68+core*0.32);
}
