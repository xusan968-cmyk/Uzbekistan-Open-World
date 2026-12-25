extends Node3D

const WIDTH = 5.05
const LENGTH = 21.30
const TOP = 3.53

var glass: StandardMaterial3D
var navy: StandardMaterial3D
var white: StandardMaterial3D
var accent: StandardMaterial3D
var black: StandardMaterial3D
var interior: StandardMaterial3D
var glow: StandardMaterial3D
var wakes: Node3D
var board: Label3D

func build(color: Color,number: String,ship_name: String) -> void:
	white = finish(Color("e6eff1"),.34)
	navy = finish(Color("193854"),.47)
	accent = finish(color,.37)
	black = finish(Color("253740"),.54)
	interior = finish(Color("9cacb2"),.61)
	glow = finish(Color("d1eff8"),.32)
	glow.emission_enabled = true
	glow.emission = glow.albedo_color
	glow.emission_energy_multiplier = .95
	glass = finish(Color(.13,.32,.42,.38),.23)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var profiles := [
		Vector4(-10.65,.55,.52,-.29),Vector4(-9.6,1.54,.62,-.52),
		Vector4(-7.4,2.40,.73,-.71),Vector4(-5.7,2.525,.75,-.75),
		Vector4(6.9,2.525,.75,-.75),Vector4(9.4,2.15,.72,-.63),
		Vector4(10.65,1.62,.69,-.38),
	]
	var hull = SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strip = SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,profiles.size()):
		var a: Vector4 = profiles[i-1]
		var b: Vector4 = profiles[i]
		for side in [-1.0,1.0]:
			var top_a = Vector3(a.y*side,a.z,a.x)
			var top_b = Vector3(b.y*side,b.z,b.x)
			var low_a = Vector3(a.y*.66*side,a.w,a.x)
			var low_b = Vector3(b.y*.66*side,b.w,b.x)
			var belt_a = low_a.lerp(top_a,.65)
			var belt_b = low_b.lerp(top_b,.65)
			face(hull,low_a,low_b,belt_b,belt_a,side<0.0)
			face(strip,belt_a,belt_b,top_b,top_a,side<0.0)
		face(hull,Vector3(-a.y,a.z,a.x),Vector3(a.y,a.z,a.x),Vector3(b.y,b.z,b.x),Vector3(-b.y,b.z,b.x))
	for i in [0,profiles.size()-1]:
		var edge: Vector4 = profiles[i]
		face(hull,Vector3(-edge.y,edge.z,edge.x),Vector3(edge.y,edge.z,edge.x),
			Vector3(edge.y*.66,edge.w,edge.x),Vector3(-edge.y*.66,edge.w,edge.x),i>0)
	surface(hull,navy)
	surface(strip,accent)

	# Panoramic glazing, a split white roof and a simple visible passenger saloon.
	box(Vector3(0,.88,.22),Vector3(4.61,.19,15.70),white)
	box(Vector3(0,3.31,.30),Vector3(4.38,.18,14.80),white)
	box(Vector3(0,3.43,.46),Vector3(1.43,.061,10.8),navy)
	box(Vector3(0,3.47,.46),Vector3(1.32,.027,9.75),glass)
	box(Vector3(0,3.39,5.92),Vector3(2.35,.26,1.32),white)
	for side in [-1.0,1.0]:
		var x = side*2.255
		box(Vector3(x,1.04,.27),Vector3(.19,.26,15.85),white)
		box(Vector3(x,3.15,.27),Vector3(.17,.16,15.35),white)
		box(Vector3(x,1.92,.20),Vector3(.07,1.76,15.15),glass)
		for z in [-7.41,-5.10,-2.54,0.0,2.54,5.10,7.57]:
			box(Vector3(x,2.07,z),Vector3(.15,2.25,.14),white)
		for z in [-5.75,-4.02,-2.28,-.53,1.22,2.97,4.72,6.47]:
			box(Vector3(side*1.48,1.29,z),Vector3(1.23,.16,.58),interior)
			box(Vector3(side*1.48,1.57,z+.24),Vector3(1.23,.58,.14),navy)
		box(Vector3(x*1.033,.965,.44),Vector3(.05,.13,9.51),accent)
		var label = make_label(number+"  "+ship_name,Vector3(side*2.365,1.55,3.93),.0064,Color("e6f5ff"))
		label.rotation.y = side*PI*.5
		var nav = finish(Color("72ecc1") if side>0 else Color("ff5564"),.31)
		nav.emission_enabled = true
		nav.emission = nav.albedo_color
		nav.emission_energy_multiplier = 1.15
		box(Vector3(side*2.20,3.26,-5.45),Vector3(.22,.14,.22),nav)
	loft_window(-1.0)
	loft_window(1.0)
	box(Vector3(0,1.26,-6.55),Vector3(2.40,.51,.71),black)
	for x in [-1.27,1.27]:
		box(Vector3(x,1.03,-9.7),Vector3(.28,.18,.24),glow)
	box(Vector3(0,3.43,-5.77),Vector3(.24,.17,.69),glow)
	board = make_label("",Vector3(0,2.88,-8.03),.006,Color("adf5ff"))
	board.rotation.y = PI
	make_wake()
	batch_details()

func batch_details() -> void:
	var groups = {}
	for child in get_children():
		if not child is MeshInstance3D or not child.mesh is BoxMesh: continue
		var part = child.mesh as BoxMesh
		var material: Material = child.material_override
		if not groups.has(material): groups[material] = []
		groups[material].append(Transform3D(child.basis.scaled_local(part.size),child.position))
		child.free()
	var unit = BoxMesh.new()
	unit.size = Vector3.ONE
	for material in groups:
		var pieces: Array = groups[material]
		var group = MultiMesh.new()
		group.transform_format = MultiMesh.TRANSFORM_3D
		group.mesh = unit
		group.instance_count = pieces.size()
		for i in pieces.size(): group.set_instance_transform(i,pieces[i])
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = group
		batch.material_override = material
		batch.visibility_range_end = 260.0
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)

func loft_window(end: float) -> void:
	var upper = end*7.59+.28
	var lower = end*8.69+.28
	var wall = SurfaceTool.new()
	wall.begin(Mesh.PRIMITIVE_TRIANGLES)
	face(wall,Vector3(-2.18,3.215,upper),Vector3(2.18,3.215,upper),
		Vector3(2.06,1.11,lower),Vector3(-2.06,1.11,lower),end<0.0)
	surface(wall,glass)
	for x in [-2.16,0.0,2.16]:
		var rail = box(Vector3(x,2.16,(upper+lower)*.5),Vector3(.153,2.42,.134),white)
		rail.rotation.x = -end*.475
	box(Vector3(0,3.19,upper),Vector3(4.38,.145,.15),white)
	box(Vector3(0,1.10,lower),Vector3(4.30,.185,.14),white)

func make_wake() -> void:
	wakes = Node3D.new()
	add_child(wakes)
	var foam = finish(Color(.48,.83,.93,.41),.9)
	foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side in [-1.0,1.0]:
		var mesh = SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		face(mesh,Vector3(side*.87,.045,9.4),Vector3(side*1.48,.045,9.4),
			Vector3(side*8.10,.045,24.2),Vector3(side*7.83,.045,23.1))
		surface(mesh,foam,wakes)
	wakes.hide()

func underway(value: bool) -> void:
	wakes.visible = value

func set_destination(destination: String) -> void:
	board.text = destination.to_upper()

func face(mesh: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,reverse: bool = false) -> void:
	for point in ([a,c,b,a,d,c] if reverse else [a,b,c,a,c,d]):
		mesh.add_vertex(point)

func surface(maker: SurfaceTool,material: StandardMaterial3D,parent: Node3D = null) -> void:
	maker.generate_normals()
	var instance = MeshInstance3D.new()
	instance.mesh = maker.commit()
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = 460.0
	(parent if parent!=null else self).add_child(instance)

func box(at: Vector3,size: Vector3,material: StandardMaterial3D) -> MeshInstance3D:
	var mesh = BoxMesh.new()
	mesh.size = size
	var detail = MeshInstance3D.new()
	detail.mesh = mesh
	detail.material_override = material
	detail.position = at
	detail.visibility_range_end = 230.0
	detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(detail)
	return detail

func finish(color: Color,roughness: float) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

func make_label(text: String,at: Vector3,scale_hint: float,color: Color) -> Label3D:
	var label = Label3D.new()
	label.text = text
	label.position = at
	label.font_size = 40
	label.pixel_size = scale_hint
	label.modulate = color
	label.outline_size = 2
	label.outline_modulate = Color("142d3d")
	add_child(label)
	return label
