shader_type spatial;
render_mode blend_mix, depth_draw_never;

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float grazing = pow(1.0 - facing, 2.2);
	ALBEDO = mix(vec3(0.22, 0.43, 0.54), vec3(0.45, 0.67, 0.74), grazing);
	ROUGHNESS = 0.16;
	SPECULAR = 0.72;
	EMISSION = vec3(0.034, 0.082, 0.115) * (0.55 + grazing);
	ALPHA = mix(0.29, 0.48, grazing);
}
