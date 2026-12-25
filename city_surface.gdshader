shader_type spatial;

uniform vec4 base_color : source_color = vec4(1.0);
uniform int finish = 0;
uniform float wetness : hint_range(0, 1) = 0.0;
uniform float snow_cover : hint_range(0, 1) = 0.0;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grain(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec2 p = world_position.xz;
	float detail = 1.0 - smoothstep(17.0, 62.0, distance(CAMERA_POSITION_WORLD, world_position));
	float broad = sin(p.x*1.1 + sin(p.y*.35)) * sin(p.y*.95 + p.x*.13);
	float fine = (grain(floor(p * 22.0)) - .5) * detail;
	float shade = 1.0 + broad * .035 + fine * .12;
	if (finish == 1) {
		vec2 grid = p / .60;
		grid.x += mod(floor(grid.y), 2.0) * .5;
		vec2 seam = min(fract(grid), 1.0 - fract(grid));
		float grout = 1.0 - smoothstep(.009, .027, min(seam.x, seam.y));
		shade += ((grain(floor(grid)) - .5) * .10 - grout * .18) * detail;
	} else if (finish == 2) {
		// Restrained mottling avoids visible bright stripes across large lawns.
		shade = .84 + broad*.015 + (grain(floor(p*.37))-.5)*.04*detail;
	}
	float damp = wetness * (finish == 0 ? 1.0 : finish == 1 ? .64 : .28);
	float pooling = smoothstep(-.36,.54,broad);
	float snow_mask = clamp(snow_cover * (finish == 0 ? .38 : .62) * (.72 + pooling*.28),0.0,1.0);
	ALBEDO = mix(base_color.rgb * shade * (1.0 - damp * (.19 + .15 * pooling)),vec3(.76,.84,.91)*shade,snow_mask);
	ROUGHNESS = mix(.88,.19,damp * (.53 + pooling * .47));
	SPECULAR = mix(.24,.76,damp);
}
