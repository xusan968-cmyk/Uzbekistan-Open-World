shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec4 paint : source_color = vec4(0.6,0.6,0.5,1.0);
uniform int pattern = 0;
varying vec3 world_at;
varying vec3 world_normal;
void vertex() {
	world_at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec2 p=world_at.xz;
	if(abs(world_normal.y)<0.6) p=vec2(abs(world_normal.x)>0.6 ? world_at.z : world_at.x,world_at.y);
	float variation=1.0;
	vec3 color=paint.rgb*variation;
	if(pattern==1) {
		float row=floor(p.y/0.42);
		vec2 brick=fract(vec2(p.x/0.9+mod(row,2.0)*0.5,p.y/0.42));
		float mortar=step(brick.x,0.025)+step(brick.y,0.055);
		color=mix(color,color*0.92,min(mortar,1.0));
	} else if(pattern==2) {
		float seam=step(fract(p.x*1.8),0.10);
		color*=1.0-seam*0.06;
	} else if(pattern==3) {
		vec2 paving=fract(p*0.55);
		color*=1.0-max(step(paving.x,0.025),step(paving.y,0.025))*0.05;
	} else if(pattern==4) {
		color*=0.98+0.02*sin(p.x*0.27+p.y*0.036)*sin(p.y*0.11);
	}
	ALBEDO=color;
	ROUGHNESS=pattern==2 ? 0.56 : 0.92;
}
