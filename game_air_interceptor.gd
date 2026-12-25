extends "res://game_aircraft.gd"

var landing_gear: Node3D
var heading := Vector3.FORWARD
var thinking := 0.0
var warning := 9.0
var firing := 0.0
var shots := 0
var beam: MeshInstance3D
var beam_time := 0.0
var pass_out = 0.0
var burst_left = 0
var round_in = 0.0
var missile_in = 8.0
var lock_time = 0.0
var lock_announced = false
var missile: Node3D
var gun_sound: AudioStreamPlayer3D
var collision_owner: CollisionObject3D

func assemble() -> void:
	# Visible portion of the user reference: white angular fuselage, blue
	# swept surfaces, red trim, dark canopy and tricycle landing gear.
	var paint = finish(Color("eef0ed"),.47)
	var blue = finish(Color("168ab5"),.45)
	var red = finish(Color("c93d38"),.48)
	var window = finish(Color("263641"),.27)
	var underside = finish(Color("6d7881"),.62)
	var tire = finish(Color("242a2d"),.82)
	var engine = finish(Color("df8a40"),.4)
	engine.emission_enabled = true; engine.emission = Color("d75c28")
	mesh_part(hull([Vector4(-7,.035,.05,0),Vector4(-4.2,.65,.40,0),Vector4(-2.5,.92,.65,0),Vector4(.6,1.0,.62,0),Vector4(4.2,.92,.55,0),Vector4(6,.62,.42,.12)]),paint,Vector3.ZERO)
	polygon(PackedVector3Array([Vector3(-.55,.45,-4.2),Vector3(.55,.45,-4.2),Vector3(.4,.95,-3.2),Vector3(-.4,.95,-3.2)]),window)
	polygon(PackedVector3Array([Vector3(-.4,.95,-3.2),Vector3(.4,.95,-3.2),Vector3(.48,.92,-1.3),Vector3(-.48,.92,-1.3)]),window)
	polygon(PackedVector3Array([Vector3(-.48,.92,-1.3),Vector3(.48,.92,-1.3),Vector3(.65,.48,-.8),Vector3(-.65,.48,-.8)]),window)
	var dorsal = [Vector4(-1.0,.99,.66,0),Vector4(.6,1.025,.645,0),Vector4(4.2,.945,.575,0),Vector4(6,.645,.445,.12)]
	var skin = SurfaceTool.new(); skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in dorsal.size()-1:
		for step in 12:
			var a=lerpf(.16,PI-.16,float(step)/12); var b=lerpf(.16,PI-.16,float(step+1)/12)
			for vertex in [section(dorsal[row],a),section(dorsal[row+1],a),section(dorsal[row],b),section(dorsal[row],b),section(dorsal[row+1],a),section(dorsal[row+1],b)]: skin.add_vertex(vertex)
	skin.generate_normals(); mesh_part(skin.commit(),blue,Vector3.ZERO)
	for side in [-1.0,1.0]:
		polygon(PackedVector3Array([Vector3(side*.55,.45,-4.2),Vector3(side*.4,.95,-3.2),Vector3(side*.48,.92,-1.3),Vector3(side*.65,.48,-.8)]),window)
		wing(side,[Vector4(.7,0,-1.3,4.3),Vector4(2.1,-.04,.3,3.0),Vector4(5.2,-.08,2.6,.9)],paint)
		polygon(PackedVector3Array([Vector3(side*.9,.25,-.8),Vector3(side*4.8,.06,2.65),Vector3(side*4.8,.01,3.25),Vector3(side*1.0,.16,2.8)]),blue)
		polygon(PackedVector3Array([Vector3(side*1.05,.27,-1.0),Vector3(side*5.0,.07,2.64),Vector3(side*4.82,.08,2.75),Vector3(side*1.0,.27,-.72)]),red)
		wing(side,[Vector4(.55,.2,3.25,2.15),Vector4(2.5,.3,5.1,.72)],blue)
		polygon(PackedVector3Array([Vector3(side*.76,.55,-1.65),Vector3(side*.99,.55,.0),Vector3(side*.98,.38,.3),Vector3(side*.7,.38,-1.6)]),red)
		box(Vector3(side*.85,-.32,.65),Vector3(.65,.42,1.9),underside)
		box(Vector3(side*.85,-.31,-.33),Vector3(.51,.29,.06),window)
		box(Vector3(side*2.35,-.21,1.65),Vector3(.12,.4,.8),underside)
		mesh_part(hull([Vector4(-1.35,.02,.02,0),Vector4(-.95,.20,.20,0),Vector4(.95,.20,.20,0),Vector4(1.35,.12,.12,0)]),paint,Vector3(side*2.35,-.50,1.65))
		mesh_part(hull([Vector4(1.8,.49,.46,-.18),Vector4(4.9,.48,.43,-.16),Vector4(6.1,.39,.36,-.12)]),underside,Vector3(side*.53,0,0))
		axial(Vector3(side*.53,-.12,6.12),.36,.17,window,Vector3.RIGHT,PI*.5)
		axial(Vector3(side*.53,-.12,6.23),.25,.08,engine,Vector3.RIGHT,PI*.5)
	polygon(PackedVector3Array([Vector3(0,.4,2.8),Vector3(0,3.0,4.5),Vector3(0,3.0,5.2),Vector3(0,.4,6)]),blue)
	for side in [-.03,.03]:
		polygon(PackedVector3Array([Vector3(side,1.65,3.65),Vector3(side,2.25,4.02),Vector3(side,2.25,5.45),Vector3(side,1.65,5.6)]),red)
		polygon(PackedVector3Array([Vector3(side,2.5,4.18),Vector3(side,3.0,4.5),Vector3(side,3.0,5.2),Vector3(side,2.5,5.34)]),paint)
	landing_gear = Node3D.new(); landing_gear.name="LandingGear"; add_child(landing_gear)
	for at in [Vector3(0,-.9,-3.6),Vector3(-1.0,-.9,1.1),Vector3(1.0,-.9,1.1)]:
		var before = get_child_count()
		box(at,Vector3(.1,.7,.13),underside)
		axial(at-Vector3.UP*.35,.26,.20,tire,Vector3.FORWARD,PI*.5)
		axial(at-Vector3.UP*.35+Vector3.RIGHT*.11,.12,.035,paint,Vector3.FORWARD,PI*.5)
		var parts = get_children().slice(before)
		for part in parts: part.reparent(landing_gear)
	beam = MeshInstance3D.new(); beam.mesh = CylinderMesh.new()
	beam.mesh.top_radius = .035; beam.mesh.bottom_radius = .035
	beam.material_override = engine; beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam); beam.top_level = true; beam.hide()
	for node in find_children("*","MeshInstance3D",true,false): node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func chase(delta: float,plane: CharacterBody3D,world: Node3D = null) -> int:
	thinking -= delta
	var target = plane.global_position+Vector3.UP
	var gap = global_position.distance_to(target)
	if gap<68 and pass_out<=0: pass_out = 3.4
	if thinking<=0:
		thinking = .20
		var destination = target+plane.velocity*1.2
		if pass_out>0: destination = global_position-global_basis.z*210+Vector3.UP*35
		var offset = destination-global_position
		if offset.length_squared()>1: heading = offset.normalized()
	var forward = -global_basis.z
	var angle = forward.angle_to(heading)
	forward = forward.slerp(heading,minf(1,delta*.95/maxf(.001,angle))).normalized()
	global_basis = Basis.looking_at(forward,Vector3.RIGHT if absf(forward.y)>.97 else Vector3.UP)
	global_position += forward*clampf(plane.velocity.length()+(18 if warning>0 else 37),80 if warning>0 else 95,118)*delta
	return advance_armament(delta,plane,world)

func advance_armament(delta: float,plane: CharacterBody3D,world: Node3D=null) -> int:
	var damage=0
	warning=maxf(0,warning-delta); firing-=delta; missile_in-=delta; round_in-=delta; pass_out=maxf(0,pass_out-delta)
	landing_gear.visible=warning>6.0; beam_time-=delta; beam.visible=beam_time>0
	var target=plane.global_position+Vector3.UP
	var gap=global_position.distance_to(target)
	var forward=-global_basis.z
	var aligned = forward.dot((target-global_position).normalized())>.94
	var attacking = warning<=0 and pass_out<=0 and gap>65 and gap<540 and aligned and not plane.grounded
	if world!=null and missile!=null:
		damage += missile.advance(delta,plane,world.weapons)
		if missile.finished: missile.queue_free(); missile = null
	if not attacking:
		lock_time = 0; lock_announced = false; burst_left = 0
		return damage
	if world!=null and gun_sound==null:
		gun_sound = AudioStreamPlayer3D.new(); add_child(gun_sound)
		gun_sound.stream = world.weapons.shot_sound.stream
		gun_sound.unit_size = 35; gun_sound.max_distance = 650; gun_sound.volume_db = -8; gun_sound.pitch_scale = .78
	if firing<=0 and gap<360:
		burst_left = 5; firing = 2.8
	if burst_left>0 and round_in<=0:
		burst_left -= 1; round_in = .13; shots += 1
		var origin = to_global(Vector3(.35,-.15,-5.5))
		var spread = Vector3(sin(shots*2.4),cos(shots*1.7),sin(shots*.9))*(.5+gap*.005)
		var aim = target+spread
		var query = PhysicsRayQueryParameters3D.create(origin,aim,1|8)
		if is_instance_valid(collision_owner): query.exclude=[collision_owner.get_rid()]
		var hit = get_world_3d().direct_space_state.intersect_ray(query)
		var end: Vector3 = hit.get("position",aim)
		beam.global_position = (origin+end)*.5
		beam.global_basis = Basis(Quaternion(Vector3.UP,(end-origin).normalized()))
		beam.scale = Vector3(1,origin.distance_to(end)*.5,1); beam_time = .09; beam.show()
		if world!=null: world.weapons.make_pulse(origin,Color("ffd99d"),.25,.65,.12)
		if world!=null and world.has_method("air_effect"): world.air_effect(origin,end)
		if gun_sound!=null: gun_sound.play()
		if hit.get("collider")==plane: damage += 18
	if world!=null and missile==null and missile_in<=0 and gap>130 and plane.global_position.y>18:
		var query=PhysicsRayQueryParameters3D.create(global_position,target,1|8)
		if is_instance_valid(collision_owner): query.exclude=[collision_owner.get_rid()]
		var sight = get_world_3d().direct_space_state.intersect_ray(query)
		if not sight.is_empty() and sight.get("collider")!=plane:
			lock_time = 0; return damage
		lock_time += delta
		if not lock_announced:
			world.show_notice("Ракетный захват! Резко измените курс")
			lock_announced = true
		if lock_time>2.0:
			missile = preload("res://game_air_missile.gd").new(); add_child(missile)
			missile.launch(to_global(Vector3(-2.35,-.5,1.5)),forward,collision_owner.get_rid() if is_instance_valid(collision_owner) else RID())
			missile_in = 13; lock_time = 0; lock_announced = false
			world.show_notice("Пуск ракеты · уклоняйтесь!")
	return damage
