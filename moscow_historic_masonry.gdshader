shader_type spatial;

uniform vec4 brick_tint : source_color = vec4(.57,.27,.21,1.0);
uniform vec2 brick_size = vec2(.39,.19);
varying vec3 wall_point;
varying vec3 wall_normal;

void vertex() {
	wall_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wall_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 normal_world = normalize(wall_normal);
	vec2 front = abs(normal_world.x) > abs(normal_world.z) ? wall_point.zy : wall_point.xy;
	vec2 brick = (abs(normal_world.y) > .75 ? wall_point.xz : front) / brick_size;
	vec2 pixel = fwidth(brick);
	brick.x += mod(floor(brick.y), 2.0) * .5;
	vec2 cell = floor(brick);
	vec2 facet = fract(brick);
	vec2 edge = min(facet, 1.0 - facet);
	float seam_x = smoothstep(.022, .022 + max(pixel.x, .016), edge.x);
	float seam_y = smoothstep(.050, .050 + max(pixel.y, .029), edge.y);
	float coverage = 1.0 - smoothstep(.22, .66, max(pixel.x, pixel.y));
	float variation = fract(sin(dot(cell,vec2(37.13,68.31))) * 10431.719);
	float grain = fract(sin(dot(floor(front * 39.0),vec2(12.83,49.14))) * 17331.71);
	vec3 clay = brick_tint.rgb * mix(.79,1.19,variation) * mix(.95,1.05,grain);
	vec3 mortar = mix(brick_tint.rgb * .68, vec3(.23,.17,.13), .36);
	ALBEDO = mix(brick_tint.rgb,mix(mortar,clay,seam_x * seam_y),coverage);
	ROUGHNESS = .88;
	SPECULAR = .25;
}
