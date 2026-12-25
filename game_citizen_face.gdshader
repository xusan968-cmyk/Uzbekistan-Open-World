shader_type spatial;
uniform vec4 skin_color : source_color = vec4(.62,.41,.29,1.0);
uniform float identity = 0.0;
varying vec3 head_position;
void vertex() { head_position=VERTEX; }
float oval(vec2 p,vec2 radius) { return 1.0-smoothstep(.82,1.0,length(p/radius)); }
void fragment() {
	vec2 p=head_position.xy;
	float front=smoothstep(.025,.063,head_position.z);
	float blink=1.0-.87*smoothstep(.94,.975,fract(TIME*.155+identity*.137));
	vec3 color=skin_color.rgb*COLOR.rgb;
	for(int side=-1;side<=1;side+=2) {
		vec2 eye=p-vec2(float(side)*.029,1.640);
		float white=oval(eye,vec2(.013,.0075*blink))*front;
		float pupil=oval(eye-vec2(.001,0),vec2(.0045,.0055*blink))*front;
		float brow=oval(p-vec2(float(side)*.030,1.661),vec2(.017,.0038))*front;
		color=mix(color,vec3(.86,.84,.77),white*.92);
		color=mix(color,vec3(.075,.055,.039),max(pupil,brow));
	}
	float smile=oval(vec2(p.x,p.y-1.558+pow(abs(p.x)*16.0,2.0)*.007),vec2(.022,.0030))*front;
	color=mix(color,skin_color.rgb*vec3(.58,.45,.41),smile*.75);
	ALBEDO=color; ROUGHNESS=.76; SPECULAR=.26;
}
