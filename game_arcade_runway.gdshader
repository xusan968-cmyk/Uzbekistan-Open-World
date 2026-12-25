shader_type spatial;
render_mode cull_back;
void fragment() {
	vec2 metres = UV * vec2(32.0, 700.0);
	float stripe = (1.0 - step(0.3, abs(metres.x - 16.0))) * (1.0 - step(9.0, mod(metres.y, 22.0)));
	ALBEDO = mix(vec3(0.045, 0.060, 0.075), vec3(0.82, 0.81, 0.71), stripe);
	ROUGHNESS = 0.95;
}
