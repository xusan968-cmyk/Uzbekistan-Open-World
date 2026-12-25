shader_type spatial;
uniform vec4 base_color : source_color = vec4(.25,.40,.46,1.0);
uniform float night_glow : hint_range(0.0,1.0) = 0.0;
varying vec3 at;
void vertex() { at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec3 room=floor(at/vec3(3.9,3.9,3.9));
	float occupied=step(.42,fract(sin(dot(room,vec3(12.9898,78.233,39.425)))*43758.5453));
	float rim=pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),3.0);
	ALBEDO=mix(base_color.rgb,vec3(.54,.66,.72),rim*.45);
	ROUGHNESS=.22; SPECULAR=.62; METALLIC=.12;
	EMISSION=vec3(1.0,.68,.36)*night_glow*occupied*.48;
}
