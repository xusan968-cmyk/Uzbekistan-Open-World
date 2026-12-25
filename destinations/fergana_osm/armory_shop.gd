extends Node3D

func install(at: Vector3) -> void:
	name = "ArmoryShop"
	position = at
	basis = Basis.looking_at(Vector3(.61,0,-.79).normalized())
	var body = StaticBody3D.new()
	body.name = "ShopWalls"
	add_child(body)
	box(body,Vector3(0,2.1,4.4),Vector3(10.6,4.2,8),Color("c4c5b6"),true)
	box(body,Vector3(0,4.3,4.4),Vector3(11,.25,8.4),Color("30454d"),false)
	box(body,Vector3(0,3.4,.20),Vector3(10.2,.92,.24),Color("263f4e"),false)
	box(body,Vector3(0,1.48,.30),Vector3(1.8,2.95,.12),Color("244d60"),false)
	for side in [-1,1]:
		box(body,Vector3(side*3.25,1.65,.29),Vector3(3.7,2.1,.15),Color("203c4c"),false)
		for x in [-1.85,1.85]: box(body,Vector3(side*3.25+x,1.65,.18),Vector3(.08,2.2,.08),Color("e5e0c8"),false)
	box(body,Vector3(0,3.02,-.9),Vector3(3.4,.18,2.4),Color("405961"),false)
	var sign = Label3D.new()
	sign.text = "ОРУЖИЕ И ПАТРОНЫ"
	sign.position = Vector3(0,3.39,.035)
	sign.rotation.y = PI
	sign.font_size = 64
	sign.pixel_size = .0065
	sign.modulate = Color("ffe1a1")
	sign.visibility_range_end = 130
	add_child(sign)
	var door = Label3D.new()
	door.text = "МАГАЗИН · F"
	door.position = Vector3(0,2.3,.05)
	door.rotation.y = PI
	door.font_size = 36
	door.pixel_size = .005
	door.visibility_range_end = 25
	add_child(door)

func box(parent: Node3D,at: Vector3,size: Vector3,color: Color,solid: bool) -> void:
	var mesh = BoxMesh.new()
	mesh.size = size
	var view = MeshInstance3D.new()
	view.mesh = mesh
	view.position = at
	var finish = StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = .72
	view.material_override = finish
	view.visibility_range_end = 220
	parent.add_child(view)
	if solid:
		var shape = CollisionShape3D.new()
		shape.position = at
		var hull = BoxShape3D.new()
		hull.size = size
		shape.shape = hull
		parent.add_child(shape)
