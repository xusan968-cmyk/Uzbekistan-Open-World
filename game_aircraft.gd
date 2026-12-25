extends Node3D

var body_paint: StandardMaterial3D
var stripe: StandardMaterial3D
var metal: StandardMaterial3D
var dark: StandardMaterial3D
var glass: StandardMaterial3D

func build(accent: Color) -> void:
	body_paint = finish(Color("eff3f1"),.34)
	stripe = finish(accent,.38)
	metal = finish(Color("9eaeb3"),.38)
	dark = finish(Color("252e34"),.72)
	glass = finish(Color("132936"),.28)
	var fuselage = [
		Vector4(-18.785,.04,.04,4.00),Vector4(-18.4,.58,.53,3.96),
		Vector4(-17.55,1.22,1.05,4.08),Vector4(-16.35,1.70,1.51,4.15),
		Vector4(-14.65,1.91,1.81,4.24),Vector4(-12.8,1.975,1.975,4.27),
		Vector4(10.35,1.975,1.975,4.27),Vector4(13.1,1.73,1.69,4.42),
		Vector4(15.8,1.01,1.12,4.80),Vector4(17.9,.43,.51,5.12),Vector4(18.785,.12,.19,5.23)]
	mesh_part(hull(fuselage),body_paint,Vector3.ZERO)
	for side in [-1.0,1.0]:
		var cockpit = PackedVector3Array([
			Vector3(1.41*side,4.94,-16.85),Vector3(.65*side,4.92,-17.71),Vector3(.53*side,5.27,-17.40),
			Vector3(1.34*side,5.42,-16.36),Vector3(1.65*side,5.40,-15.33),Vector3(1.78*side,5.00,-15.23)])
		polygon(cockpit,glass)
		wing(side,[Vector4(1.1,3.22,-3.63,8.60),Vector4(5.0,3.40,-1.7,6.4),
			Vector4(12.8,3.87,3.20,3.35),Vector4(17.5,4.30,5.75,1.65),Vector4(17.9,5.92,6.12,.92)],metal)
		wing(side,[Vector4(.45,5.02,12.15,4.9),Vector4(2.6,5.15,13.65,3.5),
			Vector4(6.3,5.50,15.82,1.35)],body_paint)
		engine(side)
		var light = finish(Color("eb5360") if side<0 else Color("57eba9"),.35)
		light.emission_enabled = true
		light.emission = light.albedo_color
		box(Vector3(side*17.89,5.91,6.54),Vector3(.16,.15,.39),light)
		gear(side*3.65,2.0,false)
		for door in [-12.9,11.15]:
			box(Vector3(side*1.964,4.04,door),Vector3(.065,1.81,.77),metal)
			box(Vector3(side*2.003,4.07,door),Vector3(.065,1.71,.67),body_paint)
	tail()
	gear(0,-13.15,true)
	cabin_windows()
	var livery = Label3D.new()
	livery.text = "FERGANA AIR"
	livery.font_size = 64
	livery.pixel_size = .010
	livery.modulate = accent.darkened(.22)
	livery.outline_size = 0
	livery.double_sided = false
	livery.position = Vector3(1.897,5.34,-9.2)
	livery.rotation.y = PI*.5
	add_child(livery)
	var other = livery.duplicate() as Label3D
	other.position.x *= -1
	other.rotation.y *= -1
	add_child(other)

func hull(profile: Array) -> ArrayMesh:
	var strip = SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(profile.size()-1):
		var fore: Vector4 = profile[index]
		var aft: Vector4 = profile[index+1]
		for segment in range(24):
			var a = TAU*segment/24.0
			var b = TAU*(segment+1)/24.0
			var points = [section(fore,a),section(aft,a),section(fore,b),section(aft,b)]
			for vertex in [0,1,2,2,1,3]:
				strip.add_vertex(points[vertex])
	strip.index()
	strip.generate_normals()
	return strip.commit()

func section(ring: Vector4, angle: float) -> Vector3:
	return Vector3(cos(angle)*ring.y,ring.w+sin(angle)*ring.z,ring.x)

func polygon(points: PackedVector3Array,material: StandardMaterial3D) -> void:
	var contour = SurfaceTool.new()
	contour.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,points.size()-1):
		for vertex in [points[0],points[i],points[i+1]]:
			contour.add_vertex(vertex)
	contour.generate_normals()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_part(contour.commit(),material,Vector3.ZERO)

func wing(side: float, stations: Array, material: StandardMaterial3D) -> void:
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(stations.size()-1):
		var root: Vector4 = stations[i]
		var tip: Vector4 = stations[i+1]
		var a = Vector3(side*root.x,root.y,root.z)
		var b = Vector3(side*tip.x,tip.y,tip.z)
		var c = a+Vector3(0,-.08,root.w)
		var d = b+Vector3(0,-.05,tip.w)
		var ar = a+Vector3(0,.31 if i==0 else .14,root.w*.30)
		var br = b+Vector3(0,.10,tip.w*.30)
		for vertex in [a,ar,b,ar,br,b,ar,c,br,c,d,br,a,b,c,c,b,d]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_part(surface.commit(),material,Vector3.ZERO)

func tail() -> void:
	polygon(PackedVector3Array([Vector3(0,5.25,9.2),Vector3(0,7.2,10.2),
		Vector3(0,11.76,14.45),Vector3(0,11.60,16.5),Vector3(0,5.27,17.4)]),stripe)
	const COLOR_BAR = Color("e5f4e3")
	var trim = finish(COLOR_BAR,.42)
	for side in [-.028,.028]:
		polygon(PackedVector3Array([Vector3(side,8.42,11.54),Vector3(side,8.45,16.96),
			Vector3(side,8.85,16.90),Vector3(side,8.83,11.89)]),trim)

func engine(side: float) -> void:
	var nacelle = hull([Vector4(-2.55,1.26,1.26,0),Vector4(-2.25,1.41,1.41,0),
		Vector4(-1.40,1.46,1.46,0),Vector4(.86,1.31,1.26,0),Vector4(1.74,.80,.79,0)])
	var center = Vector3(side*5.31,2.04,-2.29)
	mesh_part(nacelle,stripe,center)
	axial(center+Vector3.FORWARD*2.42,1.25,.27,metal,Vector3.RIGHT,PI*.5)
	axial(center+Vector3.FORWARD*2.58,1.12,.12,dark,Vector3.RIGHT,PI*.5)
	axial(center+Vector3.FORWARD*2.66,.29,.19,metal,Vector3.RIGHT,PI*.5)
	box(center+Vector3(0,1.24,.72),Vector3(.56,1.21,2.12),metal)

func gear(x: float,z: float,nose: bool) -> void:
	var radius = .39 if nose else .52
	box(Vector3(x,1.44,z),Vector3(.21,2.12,.22),metal)
	for direction in [-1.0,1.0]:
		axial(Vector3(x+direction*.28,radius,z),radius,.30,dark,Vector3.BACK,PI*.5)
		axial(Vector3(x+direction*.446,radius,z),radius*.55,.048,metal,Vector3.BACK,PI*.5)

func cabin_windows() -> void:
	var source = BoxMesh.new()
	source.size = Vector3(.055,.30,.28)
	var multi = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = source
	multi.instance_count = 48
	for i in range(24):
		for side in [-1,1]:
			multi.set_instance_transform(i*2+int(side>0),Transform3D(Basis.IDENTITY,Vector3(side*1.95,4.65,-11.9+i*.93)))
	var node = MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = glass
	add_child(node)

func axial(at: Vector3, radius: float, width: float, material: Material, axis: Vector3, angle: float) -> void:
	var tire = CylinderMesh.new()
	tire.height = width
	tire.top_radius = radius
	tire.bottom_radius = radius
	tire.radial_segments = 20
	mesh_part(tire,material,at).rotate(axis,angle)

func box(at: Vector3,size: Vector3,material: Material) -> void:
	var shape = BoxMesh.new()
	shape.size = size
	mesh_part(shape,material,at)

func mesh_part(mesh: Mesh,material: Material,at: Vector3) -> MeshInstance3D:
	var part = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	add_child(part)
	return part

func finish(color: Color, roughness: float) -> StandardMaterial3D:
	var paint = StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = roughness
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return paint

