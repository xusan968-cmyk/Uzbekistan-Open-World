extends "res://game_aircraft.gd"

var propeller: Node3D

func build_light(accent: Color,high_wing: bool) -> void:
	body_paint = finish(Color("f5f6f1"),.32)
	stripe = finish(accent,.40)
	metal = finish(Color("a6b1b3"),.46)
	dark = finish(Color("242e34"),.76)
	glass = finish(Color("243d49"),.23)
	var profile = [
		Vector4(-3.46,.25,.27,1.09),Vector4(-3.18,.45,.45,1.11),
		Vector4(-1.99,.57,.49,1.13),Vector4(-1.40,.65,.60,1.27),
		Vector4(-.56,.66,.66,1.28),Vector4(.65,.56,.57,1.26),
		Vector4(1.55,.43,.42,1.22),Vector4(2.75,.27,.26,1.26),
		Vector4(3.54,.14,.15,1.41),Vector4(3.65,.05,.05,1.41)
	]
	mesh_part(hull(profile),body_paint,Vector3.ZERO)
	skin_panel(profile,[-1.99,-1.78,-1.59,-1.37],.96,PI-.96,glass,9)
	var wing_y = 1.88 if high_wing else .83
	for side in [-1.0,1.0]:
		var side_glass = Vector2(.43,.98) if side>0 else Vector2(PI-.98,PI-.43)
		skin_panel(profile,[-1.45,-1.4,-.94,-.43],side_glass.x,side_glass.y,glass,4)
		skin_panel(profile,[-.33,-.08,.25,.65],side_glass.x,side_glass.y,glass,4)
		var paint = Vector2(-.31,-.11) if side>0 else Vector2(PI+.11,PI+.31)
		skin_panel(profile,[-2.90,-2.54,-1.99,-1.40,-.56,.65,1.55,2.20,2.75,3.35],paint.x,paint.y,stripe,2)
		wing(side,[
			Vector4(.56,wing_y,-1.03,1.86),Vector4(3.45,wing_y+.04,-.88,1.47),
			Vector4(4.93,wing_y+.13,-.75,1.02),Vector4(5.14,wing_y+.17,-.62,.65)],body_paint)
		wing(side,[Vector4(.13,1.47,2.30,1.18),Vector4(1.77,1.55,2.56,.69)],body_paint)
		var tip = finish(Color("e6615f") if side<0 else Color("67dcac"),.32)
		tip.emission_enabled = true
		tip.emission = tip.albedo_color
		small_box(Vector3(side*5.14,wing_y+.17,-.40),Vector3(.11,.13,.30),tip)
		var leg = small_box(Vector3(side*.94,.49,.28),Vector3(.075,.55,.11),metal)
		leg.rotation.z = side*.44
		axial(Vector3(side*1.08,.27,.32),.27,.17,dark,Vector3.FORWARD,PI*.5)
		axial(Vector3(side*1.19,.27,.32),.127,.056,metal,Vector3.FORWARD,PI*.5)
		if high_wing:
			var strut = small_box(Vector3(side*1.50,1.35,-.08),Vector3(.11,2.26,.16),body_paint)
			strut.rotation.z = -side*1.10
	polygon(PackedVector3Array([Vector3(0,1.36,1.80),Vector3(0,2.76,3.00),Vector3(0,2.72,3.55),Vector3(0,1.32,3.65)]),stripe)
	small_box(Vector3(0,.52,-2.60),Vector3(.09,.60,.10),metal)
	axial(Vector3(0,.20,-2.60),.20,.135,dark,Vector3.FORWARD,PI*.5)
	propeller = Node3D.new()
	propeller.position = Vector3(0,1.10,-3.51)
	add_child(propeller)
	small_box(Vector3.ZERO,Vector3(.135,1.83,.066),dark).reparent(propeller,false)
	for side in [-1.0,1.0]:
		small_box(Vector3(0,side*.85,0),Vector3(.132,.14,.071),stripe).reparent(propeller,false)
	axial(Vector3(0,1.10,-3.57),.16,.20,stripe,Vector3.RIGHT,PI*.5)

func skin_panel(profile: Array,stations: Array,from_angle: float,to_angle: float,material: Material,segments: int) -> void:
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(stations.size()-1):
		var first = skin_ring(profile,stations[i])
		var second = skin_ring(profile,stations[i+1])
		for segment in range(segments):
			var a = lerpf(from_angle,to_angle,float(segment)/segments)
			var b = lerpf(from_angle,to_angle,float(segment+1)/segments)
			var corners = [section(first,a),section(second,a),section(first,b),section(second,b)]
			for index in [0,1,2,2,1,3]: surface.add_vertex(corners[index])
	surface.index()
	surface.generate_normals()
	mesh_part(surface.commit(),material,Vector3.ZERO)

func skin_ring(profile: Array,station: float) -> Vector4:
	for i in range(profile.size()-1):
		var fore: Vector4 = profile[i]
		var aft: Vector4 = profile[i+1]
		if station<=aft.x:
			var ring = fore.lerp(aft,inverse_lerp(fore.x,aft.x,station))
			ring.y += .023
			ring.z += .023
			return ring
	return profile[-1]

func small_box(at: Vector3,size: Vector3,material: Material) -> MeshInstance3D:
	var mesh = BoxMesh.new()
	mesh.size = size
	return mesh_part(mesh,material,at)
