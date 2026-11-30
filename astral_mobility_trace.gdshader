shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Interpolated ribbon width coordinates remove the hard edges of immediate
// mesh strips. Very small filaments stay legible without solid outlines.
void fragment() {
	float meander = sin(UV.y*12.4-TIME*2.8)*0.06+sin(UV.y*28.4-TIME*5.1)*0.035;
	float r = abs(UV.x*2.0-1.0+meander);
	float envelope = pow(1.0-smoothstep(0.0,1.0,r),1.25);
	float fiber = exp(-pow(r*4.8,2.0));
	float pulse = 0.70+0.19*sin(UV.y*15.7 + UV.x*3.1-TIME*8.2)+0.11*sin(UV.y*31.2-TIME*4.3);
	// A fine pearlescent core improves contrast on pale paving without
	// reinstating a hard geometric outline.
	ALBEDO = mix(COLOR.rgb,vec3(0.92,0.98,1.0),fiber*0.32)*(0.87+fiber*0.43);
	ALPHA = COLOR.a * (envelope*0.68+fiber*0.35) * pulse;
}
