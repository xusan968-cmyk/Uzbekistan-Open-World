shader_type spatial;
uniform sampler2D wall_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float night_glow : hint_range(0.0,1.0) = 0.0;
varying vec3 world_position;
void vertex() { world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
float room_hash(vec3 p) { return fract(sin(dot(p,vec3(12.9898,78.233,39.425)))*43758.5453); }
void fragment() {
	vec3 tex=texture(wall_texture,UV).rgb;
	float window=smoothstep(.018,.055,min(tex.g-tex.r,tex.b-tex.r));
	float room=step(.40,room_hash(floor(world_position/vec3(3.6,3.90,3.6))));
	ALBEDO=COLOR.rgb*tex;
	ROUGHNESS=mix(.84,.27,window);
	SPECULAR=mix(.22,.58,window);
	EMISSION=vec3(1.0,.63,.30)*window*room*night_glow*.66;
}
