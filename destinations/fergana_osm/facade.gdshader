shader_type spatial;

uniform sampler2DArray facade_tiles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	// Wall vertices are baked in linear space. Compatibility shades in sRGB.
	if (OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb * 12.92, 1.055 * pow(COLOR.rgb, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), COLOR.rgb));
	}
}

void fragment() {
	// Adjacent windows vary without a second texture fetch or per-building materials.
	float variation = mod(floor(UV.x) + floor(UV.y), 2.0);
	vec4 detail = texture(facade_tiles, vec3(UV, 2.0 * UV2.x + variation));
	ALBEDO = detail.rgb * mix(vec3(1.0), COLOR.rgb, detail.a);
	ROUGHNESS = 0.86;
}
