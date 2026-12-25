shader_type spatial;

uniform float wetness : hint_range(0.0,1.0) = 0.0;
uniform float snow_cover : hint_range(0.0,1.0) = 0.0;
uniform float detail_strength : hint_range(0.0,1.0) = 1.0;
varying vec3 world_position;
varying float upward;

void vertex() {
	world_position = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	upward = abs((MODEL_NORMAL_MATRIX*NORMAL).y);
}

float grain(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*.1031); q+=dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

void fragment() {
	float horizontal = smoothstep(.65,.95,upward);
	float pooling = .5+.5*sin(world_position.x*.71)*sin(world_position.z*.63);
	float damp = wetness*horizontal;
	float detail=(1.0-smoothstep(12.0,55.0,distance(CAMERA_POSITION_WORLD,world_position)))*detail_strength*horizontal;
	float green=smoothstep(.012,.065,COLOR.g-max(COLOR.r,COLOR.b));
	float value=dot(COLOR.rgb,vec3(.2126,.7152,.0722));
	float asphalt=(1.0-smoothstep(.32,.42,value))*(1.0-green);
	float stone=smoothstep(.52,.72,value)*(1.0-green);
	vec2 p=world_position.xz;
	float fine=grain(floor(p*32.0))-.5;
	vec2 grid=p/.65; grid.x+=mod(floor(grid.y),2.0)*.5;
	vec2 seam=min(fract(grid),1.0-fract(grid));
	float grout=1.0-smoothstep(.012,.035,min(seam.x,seam.y));
	float shade=1.0+detail*(fine*(.11+asphalt*.09)-stone*grout*.10+green*(grain(floor(p*2.0))-.5)*.10);
	vec3 base=COLOR.rgb*mix(vec3(1.0),vec3(.81,.91,.78),green*.65)*shade;
	ALBEDO = mix(base*(1.0-damp*(.18+.10*pooling)),vec3(.76,.84,.91),snow_cover*horizontal*.65);
	ROUGHNESS = mix(.92,.22,damp*(.65+.35*pooling));
	SPECULAR = mix(.24,.70,damp);
}
