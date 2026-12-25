shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 cloth : source_color=vec4(1.0);
uniform bool original_cloth=false;
uniform vec4 skin : source_color=vec4(0.6,0.4,0.28,1.0);
uniform vec4 hair : source_color=vec4(0.1,0.075,0.06,1.0);
void fragment() {
	vec3 original=COLOR.rgb;
	float shade=clamp(dot(original,vec3(0.30,0.58,0.12))*0.7+0.48,0.48,1.0);
	float kind=floor(UV.x+0.5);
	ALBEDO=kind<0.5 ? (original_cloth ? original : cloth.rgb*shade) : (kind<1.5 ? skin.rgb*shade : (kind<2.5 ? hair.rgb*shade : original));
	if (kind>3.5 && kind<4.5) { ALBEDO=vec3(0.88,0.89,0.84)*shade; }
	if (kind>4.5 && kind<5.5) { ALBEDO=vec3(0.025,0.042,0.060)*shade; }
	ROUGHNESS=0.85;
}
