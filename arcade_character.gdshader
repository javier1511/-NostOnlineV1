shader_type spatial;
render_mode unshaded, cull_disabled;

// Keep the original painted texture, but simplify the *interior* of the silhouette
// before the screen-space pixel grid. A tiny amount of mip filtering removes isolated
// texels without blending across the silhouette of the mesh.
uniform sampler2D albedo_map : source_color, filter_linear_mipmap;
uniform vec4 albedo_tint : source_color = vec4(1.0);
uniform vec4 demo_class_tint : source_color = vec4(1.0);
uniform float asset_brightness: hint_range(0.7,1.7) = 1.0;
uniform float wardrobe_strength: hint_range(0.0,1.0) = 1.0;
uniform vec4 wardrobe_cloth : source_color = vec4(0.08,0.16,0.29,1.0);
uniform vec4 wardrobe_trim : source_color = vec4(0.74,0.54,0.27,1.0);
uniform float contrast : hint_range(0.0, 1.0) = 0.68;
uniform float silhouette_rim : hint_range(0.0, 1.0) = 0.50;
uniform float texture_smoothing : hint_range(0.0,3.5) = 1.75;
varying vec3 world_normal;

void vertex() {
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec4 tex = texture(albedo_map, UV, texture_smoothing) * albedo_tint;
	vec3 authored = tex.rgb;
	// Color only the dyed fabric, retaining skin, hair, shadow and surface detail.
	float blue_dye = smoothstep(0.025,0.12,authored.b-authored.r) * smoothstep(0.0,0.07,authored.b-authored.g);
	float sash_dye = smoothstep(0.18,0.40,authored.r-authored.g) * smoothstep(0.12,0.25,authored.r-authored.b);
	float val = max(max(authored.r,authored.g),authored.b);
	vec3 cloth_color = wardrobe_cloth.rgb * (val / max(max(wardrobe_cloth.r,wardrobe_cloth.g),wardrobe_cloth.b));
	vec3 embroidery = wardrobe_trim.rgb * (val / max(max(wardrobe_trim.r,wardrobe_trim.g),wardrobe_trim.b));
	authored = mix(authored,cloth_color,blue_dye*0.86*wardrobe_strength);
	authored = mix(authored,embroidery,sash_dye*0.85*wardrobe_strength);
	vec3 c = clamp(authored*asset_brightness*mix(vec3(1.0),demo_class_tint.rgb,0.16), vec3(0.0), vec3(1.0));
	// Group light and dark shapes in four broad directional bands instead of many
	// little lighting gradients. Preserve the painted differences between fabrics,
	// gold, skin and hair, including the authored dark strokes.
	float y = dot(c, vec3(0.299, 0.587, 0.114));
	c = clamp(mix(vec3(y), c, 1.08),vec3(0.0),vec3(1.0));
	float l = dot(normalize(world_normal), normalize(vec3(-0.53,0.82,0.34)));
	float n = l * 0.5 + 0.5;
	float low=smoothstep(0.29,0.35,n);
	float mid=smoothstep(0.51,0.57,n);
	float high=smoothstep(0.74,0.80,n);
	// Lift deep cloth shadows a little and keep the gold surfaces warm;
	// these broad value planes are easier to read against quiet slate.
	float shade = 0.64+0.14*low+0.21*mid+0.13*high;
	vec3 tint=mix(vec3(0.90,0.95,1.04),vec3(0.96,0.98,1.025),low);
	tint=mix(tint,vec3(1.02,1.00,0.97),mid);
	tint=mix(tint,vec3(1.05,1.01,0.94),high);
	float cel_contrast = mix(0.52,1.0,contrast);
	vec3 shaded = c * mix(1.0,shade,cel_contrast) * tint;
	// The ink pass does most of the work at the silhouette. A very slight rim
	// on the lit side keeps the interior strokes distinct without grey halos.
	float rim = smoothstep(0.68,0.91,1.0-abs(dot(normalize(NORMAL),normalize(VIEW)))) * smoothstep(0.36,0.58,n);
	shaded += (shaded*0.30+vec3(0.045,0.052,0.064))*rim*silhouette_rim;
	// Quantize in approximate display space along VALUE bands. Grouping each
	// RGB channel independently creates speckled hue: quantize normalized hue
	// separately and more finely, preserving the texture's colour identity.
	vec3 display_color = sqrt(clamp(shaded,vec3(0.0),vec3(0.91,0.90,0.88)));
	float value = max(max(display_color.r,display_color.g),display_color.b);
	vec3 hue = display_color / max(value,0.001);
	hue = floor(hue * 16.0 + 0.5) / 16.0;
	// Ease the medium values out of the deep ink range, especially on black
	// leather and worn cloth, so fine modelling remains legible at gameplay size.
	value = pow(value,0.76);
	float grouped = floor(value*12.0+0.5)/12.0;
	display_color = hue*grouped;
	shaded = display_color*display_color;
	ALBEDO = max(vec3(0.007,0.008,0.012), shaded);
}
