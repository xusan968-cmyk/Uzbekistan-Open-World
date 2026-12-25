extends Node3D
## Per-hull state. Imported meshes and their materials are shared by live tanks.
const Fx=preload("res://game_tank_fx.gd")
static var carbon:ShaderMaterial
static var plume:QuadMesh
var finishes={}
var mark:MeshInstance3D
var initial_elevation:float

static func prepare():
	if carbon!=null:return
	var shader=Shader.new()
	shader.code="""
shader_type spatial;
render_mode cull_disabled;
varying vec3 panel;
void vertex() { panel = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
void fragment() {
	vec3 p = floor(panel*26.0);
	float grit=fract(dot(fract(p*vec3(.1031,.11369,.13787)),vec3(37.3,47.1,11.7)));
	float scale=0.5+0.5*sin(panel.x*3.8+sin(panel.y*5.7))*sin(panel.z*4.3+panel.y*2.8);
	ALBEDO=mix(vec3(.009,.010,.012),vec3(.052,.042,.033),scale*scale*.69+grit*.26);
	METALLIC=.28;
	ROUGHNESS=.71+grit*.23;
	SPECULAR=.32;
}
"""
	carbon=ShaderMaterial.new()
	carbon.shader=shader
	if DisplayServer.get_name()=="headless":return
	# One soft irregular puff shared by fire, smoke and the initial explosion.
	var noise=FastNoiseLite.new()
	noise.frequency=.087
	noise.fractal_octaves=3
	var image=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d=Vector2(x-31.5,y-31.5).length()/31.5
			var n=noise.get_noise_2d(x,y)
			var alpha=(1.-smoothstep(.16,1.,d-.32*n))*(1.-smoothstep(.8,1.,d))
			var tint=.84+.26*n
			image.set_pixel(x,y,Color(tint,tint,tint,alpha))
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=ImageTexture.create_from_image(image)
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale=true
	plume=QuadMesh.new()
	plume.size=Vector2.ONE
	plume.material=mat

func install(tank:Node3D,explode:bool):
	name="BurntHull"
	tank.add_child(self)
	prepare()
	for mesh in tank.shell_model.find_children("*","MeshInstance3D",true,false):
		finishes[mesh]=mesh.material_override
		mesh.material_override=carbon
	mark=tank.get("stripe")
	if is_instance_valid(mark):mark.hide()
	initial_elevation=tank.gun.rotation.x
	tank.gun.rotation.x=-.12
	if not explode or DisplayServer.get_name()=="headless":return
	Fx.prepare()
	position=tank.shell_model.transform*Vector3(0,1.37,2.05)
	var sound=AudioStreamPlayer3D.new()
	add_child(sound)
	sound.stream=Fx.report
	sound.pitch_scale=.57
	sound.unit_size=24
	sound.volume_db=-3.0
	sound.max_distance=285
	sound.finished.connect(sound.queue_free)
	sound.play()
	var flash=Node3D.new()
	add_child(flash)
	flash.position.z=-.78
	var light=OmniLight3D.new()
	flash.add_child(light)
	light.position.y=1.
	light.light_color=Color("ff9739")
	light.omni_range=10.
	light.light_energy=9.
	light.shadow_enabled=false
	light.create_tween().tween_property(light,"light_energy",0.,.43).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	Fx.cloud(flash,Vector3.UP*.5,Vector3.UP,3.7,.31,Color(1.,.94,.66))
	for i in 7:
		var lateral=Vector3.RIGHT.rotated(Vector3.UP,TAU*i/7.)
		Fx.cloud(flash,lateral*.94,lateral*1.9+Vector3.UP*(1.6+i%3),2.05,.48+.06*(i%4),Color(1.,.23+.145*(i%4),.055,.89))
		Fx.cloud(flash,lateral*1.1-Vector3.UP,lateral*4.1+Vector3.UP*.37,1.84,1.3,Color(.37,.29,.2,.72))
	for cloud in flash.get_children():
		if cloud is Sprite3D:cloud.texture=plume.material.albedo_texture
	var core=emitter(16,.63,5.2,2.7,1.4,[Color(1.,1.,.96),Color(1.,.9,.48),Color(1.,.39,.056,.91),Color(.25,.105,.047,0.)])
	core.spread=66.
	core.explosiveness=.98
	core.one_shot=true
	core.finished.connect(core.queue_free)
	var timer=flash.create_tween()
	timer.tween_interval(1.36)
	timer.tween_callback(flash.queue_free)
	var smoke=emitter(24,4.2,2.8,1.25,6.6,[Color(.07,.06,.055,0),Color(.07,.067,.062,.97),Color(.125,.12,.116,.86),Color(.26,.25,.245,0)])
	smoke.position.y=.67
	smoke.gravity=Vector3(.54,.04,-.12)
	smoke.spread=14.
	smoke.angular_velocity_min=-58.
	smoke.angular_velocity_max=58.
	expire(smoke,17.)
	var flames=emitter(19,.86,3.2,1.32,.35,[Color(1.,.98,.59,.99),Color(1.,.64,.095,.98),Color(1.,.19,.02,.78),Color(.58,.047,.01,0)])
	flames.spread=21.
	flames.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	flames.emission_box_extents=Vector3(.57,.14,.36)
	flames.preprocess=.25
	expire(flames,8.)
	var sparks=emitter(25,1.28,14.,.153,.036,[Color(1.,.99,.87),Color(1.,.67,.085),Color(1.,.28,.034),Color(1.,.24,.01,0)])
	sparks.spread=64.
	sparks.gravity=Vector3(0,-12.,0)
	sparks.explosiveness=.94
	sparks.one_shot=true
	sparks.finished.connect(sparks.queue_free)

func emitter(count:int,life:float,rise:float,start:float,end:float,colors:PackedColorArray)->CPUParticles3D:
	var p=CPUParticles3D.new()
	p.emitting=false
	p.mesh=plume
	p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount=count
	p.lifetime=life
	p.direction=Vector3.UP
	p.gravity=Vector3.ZERO
	p.initial_velocity_min=rise*.69
	p.initial_velocity_max=rise*1.2
	p.scale_amount_min=maxf(start,end)*.8
	p.scale_amount_max=maxf(start,end)*1.16
	var curve=Curve.new()
	curve.add_point(Vector2(0,start/maxf(start,end)))
	curve.add_point(Vector2(1,end/maxf(start,end)))
	p.scale_amount_curve=curve
	var gradient=Gradient.new()
	gradient.offsets=PackedFloat32Array([0.,.22,.58,1.])
	gradient.colors=colors
	p.color_ramp=gradient
	p.draw_order=CPUParticles3D.DRAW_ORDER_LIFETIME
	add_child(p)
	p.emitting=true
	return p

func expire(p:CPUParticles3D,seconds:float):
	var timer=p.create_tween()
	timer.tween_interval(seconds)
	timer.tween_callback(p.set_emitting.bind(false))
	timer.tween_interval(p.lifetime+.1)
	timer.tween_callback(p.queue_free)

func restore(tank:Node3D):
	for mesh in finishes:
		if is_instance_valid(mesh):mesh.material_override=finishes[mesh]
	if is_instance_valid(mark):mark.show()
	tank.gun.rotation.x=initial_elevation
	hide()
	queue_free()
