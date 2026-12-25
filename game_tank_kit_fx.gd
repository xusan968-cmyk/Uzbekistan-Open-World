extends RefCounted
const Fx=preload("res://game_tank_fx.gd")
const Wreck=preload("res://game_tank_wreck.gd")
var kit:Node
var visuals={}
var pins:Array[Vector3]=[]
var headless=DisplayServer.get_name()=="headless"

func root(id:String)->Node3D:
	var obj=Node3D.new()
	obj.name=id
	kit.add_child(obj)
	obj.top_level=true
	visuals[id]=obj
	return obj

func remove(id:String):
	if visuals.has(id):
		visuals[id].queue_free()
		visuals.erase(id)

func clear():
	for id in visuals.keys():remove(id)
	pins.clear()

func primitive(parent,mesh,at,color,lit=false):
	var obj=MeshInstance3D.new()
	obj.mesh=mesh
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	if lit:mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	obj.material_override=mat
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	obj.position=at
	return obj

func box(parent,at,size,color,lit=false):
	var mesh=BoxMesh.new()
	mesh.size=size
	return primitive(parent,mesh,at,color,lit)

func sound(pitch,db):
	if headless:return
	var audio=AudioStreamPlayer3D.new()
	kit.tank.add_child(audio)
	audio.stream=Fx.report
	audio.pitch_scale=pitch
	audio.volume_db=db
	audio.max_distance=132
	audio.unit_size=10.
	audio.finished.connect(audio.queue_free)
	audio.play()

func blast(world,at):
	if headless or not is_instance_valid(world):return
	var flash=Node3D.new()
	world.add_child(flash)
	flash.global_position=at
	world.weapons.make_pulse(at,Color("ff9659"),.4,1.6,.26)
	Fx.cloud(flash,Vector3.UP*.22,Vector3.UP*.9,1.8,.36,Color("ffb535"))
	for i in 4:
		var dir=Vector3.RIGHT.rotated(Vector3.UP,i*PI*.5)
		Fx.cloud(flash,dir*.3,dir*1.7+Vector3.UP*1.4,1.2,.89,Color(.28,.25,.21,.8))
	var audio=AudioStreamPlayer3D.new()
	flash.add_child(audio)
	audio.stream=Fx.report
	audio.pitch_scale=1.15
	audio.max_distance=160.
	audio.unit_size=12.
	audio.volume_db=-6.
	audio.play()
	var timer=flash.create_tween()
	timer.tween_interval(1.7)
	timer.tween_callback(flash.queue_free)

func smoke_screen():
	if kit.smoke<=0.:
		remove("Screen")
		return
	if not visuals.has("Screen"):
		var cloud=root("Screen")
		cloud.global_position=kit.smoke_at
		for i in 12:
			var piece=Sprite3D.new()
			piece.texture=Wreck.plume.material.albedo_texture
			piece.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.pixel_size=.128
			piece.modulate=Color("acaaa2bb") if i%2 else Color("676869bb")
			cloud.add_child(piece)
			var v=Vector3.RIGHT.rotated(Vector3.UP,i*2.4)*(.85+i%4)
			piece.position=v+Vector3.UP*(i%3-.6)
			piece.create_tween().tween_property(piece,"position",piece.position+Vector3.UP*1.9+v*.24,kit.smoke)
	var obj=visuals.Screen
	obj.global_position=kit.smoke_at
	obj.scale=Vector3.ONE*clampf((7.-kit.smoke)*3.,.14,1.)
	if kit.smoke<1.:
		for piece in obj.get_children():piece.modulate.a=.733*kit.smoke

func projectile():
	if kit.rocket_left<=0.:
		remove("Missile")
		return
	if not visuals.has("Missile"):
		var missile=root("Missile")
		box(missile,Vector3.ZERO,Vector3(.19,.19,1.04),"4b5141")
		box(missile,Vector3(0,0,.88),Vector3(.17,.17,.8),"ffbf48",true)
		box(missile,Vector3(0,0,.39),Vector3(.5,.07,.24),"677668")
		var spark=Sprite3D.new()
		spark.texture=Fx.vapour
		spark.modulate=Color("ff9321")
		spark.pixel_size=.024
		spark.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		missile.add_child(spark)
		spark.position.z=.68
	var obj=visuals.Missile
	obj.global_position=kit.rocket_at
	if absf(kit.rocket_dir.y)<.99 and kit.rocket_dir.length_squared()>.01:obj.look_at(kit.rocket_at+kit.rocket_dir)

func cable():
	if kit.hook_left<=0. or not is_instance_valid(kit.hooked):
		remove("Cable")
		return
	if not visuals.has("Cable"):
		var rope=root("Cable")
		box(rope,Vector3.ZERO,Vector3(.059,.059,1.),"242c30")
		box(rope,Vector3(0,.026,0),Vector3(.019,.013,1.),"efb350",true)
	var a=kit.tank.global_position+kit.tank.turret.global_basis*Vector3(-.84,.81,-1.3)
	var b=kit.hooked.global_position+Vector3.UP
	if a.distance_squared_to(b)<.01:return
	visuals.Cable.global_transform=Transform3D(Basis.looking_at(a.direction_to(b))*Basis.from_scale(Vector3(1,1,a.distance_to(b))),a.lerp(b,.5))

func minefield():
	if pins==kit.mines:return
	pins.assign(kit.mines.duplicate())
	remove("Field")
	if pins.is_empty():return
	var field=root("Field")
	for at in pins:
		var base=CylinderMesh.new()
		base.top_radius=.38
		base.bottom_radius=.46
		base.height=.16
		base.radial_segments=12
		primitive(field,base,at,"353c2b")
		box(field,at+Vector3.UP*.106,Vector3(.2,.055,.2),"ff6537",true)

func sync():
	if headless:return
	if kit.smoke>0. or visuals.has("Screen"):smoke_screen()
	if kit.hook_left>0. or visuals.has("Cable"):cable()
	if kit.rocket_left>0. or visuals.has("Missile"):projectile()
	if not kit.mines.is_empty() or not pins.is_empty():minefield()
	if kit.repair>0.:
		if not visuals.has("Repair"):
			var cross=root("Repair")
			for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
				box(cross,Vector3.ZERO,Vector3.ONE*.19+axis*.63,"68ffab",true)
		visuals.Repair.global_position=kit.tank.global_position+Vector3.UP*(3.45+.16*sin(kit.repair*5.))
	else:remove("Repair")
