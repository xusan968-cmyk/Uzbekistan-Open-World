shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 cloth_tint : source_color = vec4(1.0);
uniform float tint_strength : hint_range(0.0,1.0) = 0.0;
void fragment() {
	vec3 original=COLOR.rgb;
	float lightness=clamp(dot(original,vec3(0.30,0.58,0.12))*0.9+0.23,0.23,0.9);
	ALBEDO=mix(original,cloth_tint.rgb*lightness,clamp(UV.x,0.0,1.0)*tint_strength);
	ROUGHNESS=0.87;
}
