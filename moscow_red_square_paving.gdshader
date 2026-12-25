shader_type spatial;

uniform float snow_cover : hint_range(0.0,1.0) = 0.0;
varying vec2 paving_position;

float variation(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7))) * 43758.5453);
}

void vertex() {
	paving_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec2 grid = paving_position / vec2(.43,.285);
	vec2 pixel = fwidth(grid);
	grid.x += mod(floor(grid.y),2.0) * .5;
	vec2 cell = floor(grid);
	vec2 p = abs(fract(grid) - .5);
	float profile = length(p * p);
	float coverage = 1.0 - smoothstep(.21,.69,max(pixel.x,pixel.y));
	float stone_face = 1.0 - smoothstep(.221,.245 + max(pixel.x,pixel.y) * .31,profile);
	float seam = 1.0 - smoothstep(.250,.278 + max(pixel.x,pixel.y) * .23,profile);
	float tint = variation(cell);
	float grain = variation(floor(paving_position * 41.0));
	vec3 rock = mix(vec3(.27,.251,.245),vec3(.381,.365,.344),tint) * mix(.94,1.06,grain);
	rock *= mix(.68,1.0,stone_face);
	vec3 stone = mix(vec3(.17,.164,.164),rock,seam);
	float frost = snow_cover * mix(.13,.29,(1.0-seam)*coverage);
	ALBEDO = mix(mix(vec3(.311,.294,.282),stone,coverage),vec3(.73,.79,.82),frost);
	ROUGHNESS = mix(.95,.79,seam * coverage);
	SPECULAR = .26;
}
