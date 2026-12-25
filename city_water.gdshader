shader_type spatial;

uniform vec4 deep_color : source_color = vec4(0.08, 0.35, 0.52, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.17, 0.63, 0.61, 1.0);
varying vec2 coast_plane;

void vertex() {
	coast_plane = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float shore = max(coast_plane.x - 265.0, 0.0);
	float a = coast_plane.x*.51 + coast_plane.y*.23 - TIME*1.11;
	float b = -coast_plane.x*.36 + coast_plane.y*.71 + TIME*1.48;
	float c = coast_plane.x*1.30 - coast_plane.y*.84 - TIME*.81;
	float ripple = sin(a) * .061 + sin(b) * .042 + sin(c) * .020;
	vec3 wave = vec3(cos(a)*.050 - cos(b)*.028, 0, cos(b)*.056 - cos(c)*.026);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * wave);
	float swell = coast_plane.x - (266.8 + sin(coast_plane.y*.16 + TIME*1.8)*1.03);
	float foam = (1.0 - smoothstep(.10, .62, abs(swell))) * (.58 + .42*sin(b+c));
	vec3 water = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.0, 82.0, shore));
	ALBEDO = mix(water * (1.0 + ripple), vec3(.69,.86,.82), foam*.75);
	ROUGHNESS = .29 - ripple*.60;
	METALLIC = .12;
	SPECULAR = .63;
}
