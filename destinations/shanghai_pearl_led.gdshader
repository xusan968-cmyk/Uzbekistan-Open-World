shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float phase = 0.0;
uniform float strength = 0.0;
uniform vec4 primary : source_color = vec4(1.0, 0.25, 0.55, 1.0);
uniform vec4 accent : source_color = vec4(0.16, 0.85, 1.0, 1.0);
varying vec3 tower_position;

void vertex() {
	tower_position = VERTEX;
}

void fragment() {
	float angle = atan(tower_position.z, tower_position.x);
	float wave = sin(tower_position.y * 0.032 - phase * 1.6 + angle * 2.0) * 0.5 + 0.5;
	float sweep = pow(sin(angle * 3.0 + tower_position.y * 0.016 - phase * 2.4) * 0.5 + 0.5, 5.0);
	vec3 color = mix(primary.rgb, accent.rgb, smoothstep(0.05, 0.95, wave));
	color = mix(color, vec3(1.0), 0.55 * sweep);
	ALBEDO = color * (0.28 + 0.72 * strength);
	EMISSION = color * strength * (0.6 + sweep * 1.4);
}
