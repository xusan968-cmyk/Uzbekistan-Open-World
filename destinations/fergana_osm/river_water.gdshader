shader_type spatial;
render_mode cull_disabled;

varying vec3 river_at;

void vertex() {
	river_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = river_at.xz;
	float surface = sin(dot(p, vec2(.97, .31)) + TIME * 1.24);
	float ripple = sin(dot(p, vec2(-2.1, 4.0)) - TIME * 2.16);
	float light_band = clamp(.50 + surface * .23 + ripple * .14, 0.0, 1.0);
	float horizon = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	vec3 current = mix(vec3(.038, .139, .158), vec3(.119, .267, .278), light_band);
	ALBEDO = mix(current, vec3(.30, .44, .47), horizon * .56);
	ROUGHNESS = .25 + ripple * .08;
	SPECULAR = .45;
}
