extends RefCounted

static var models: Dictionary = {}

static func mesh(kind: String="iphone") -> ArrayMesh:
	if models.has(kind): return models[kind]
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline = rim(.080,.157,.004 if kind=="samsung" else .010)
	var front = -.005
	var back = .005
	cap(surface,outline,Vector2.ZERO,back,Color("60566b") if kind=="samsung" else Color("344457"))
	cap(surface,outline,Vector2.ZERO,front,Color("151c24"))
	for i in range(outline.size()):
		var a = outline[i]
		var b = outline[(i+1)%outline.size()]
		var af = Vector3(a.x,a.y,front)
		var bf = Vector3(b.x,b.y,front)
		var ab = Vector3(a.x,a.y,back)
		var bb = Vector3(b.x,b.y,back)
		tri(surface,af,ab,bb,Color("778594"))
		tri(surface,af,bb,bf,Color("778594"))
	cap(surface,rim(.073,.146,.008),Vector2.ZERO,front-.0004,Color("24596b"))
	cap(surface,rim(.006,.006,.003) if kind=="samsung" else rim(.017,.003,.001),Vector2(0,.067),front-.0008,Color("101a20"))
	cap(surface,rim(.044,.004,.001),Vector2(-.006,.045),front-.0008,Color("e8f6ef"))
	for i in range(6):
		var pos = Vector2(-.020+(i%3)*.020,.018-floorf(i/3.0)*.023)
		var inks = [Color("8ddbb7"),Color("f3cb83"),Color("89b7e7")]
		cap(surface,rim(.013,.014,.003),pos,front-.0008,inks[i%3])
	if kind=="samsung":
		for y in [.064,.048,.032]: cap(surface,rim(.010,.010,.005),Vector2(.024,y),back+.001,Color("17222d"))
	else:
		cap(surface,rim(.018,.026,.005),Vector2(.023,.056),back+.0005,Color("17222d"))
		cap(surface,rim(.009,.009,.004),Vector2(.023,.061),back+.001,Color("63859a"))
	var finish = StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	finish.roughness = .40
	surface.set_material(finish)
	models[kind] = surface.commit()
	return models[kind]

static func rim(width: float,height: float,radius: float) -> PackedVector2Array:
	var ring = PackedVector2Array()
	for corner in range(4):
		var direction = Vector2.from_angle((corner+.5)*PI*.5).sign()
		var center = direction*(Vector2(width,height)*.5-Vector2.ONE*radius)
		for step in range(5):
			ring.append(center+Vector2.from_angle((corner+step*.25)*PI*.5)*radius)
	return ring

static func cap(surface: SurfaceTool,ring: PackedVector2Array,center: Vector2,z: float,ink: Color) -> void:
	var middle = Vector3(center.x,center.y,z)
	for i in range(ring.size()):
		var a = ring[i]+center
		var b = ring[(i+1)%ring.size()]+center
		var v = Vector3(a.x,a.y,z)
		var w = Vector3(b.x,b.y,z)
		tri(surface,middle,v if z<0 else w,w if z<0 else v,ink)

static func tri(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,ink: Color) -> void:
	var normal = (c-a).cross(b-a).normalized()
	for v in [a,b,c]:
		surface.set_color(ink)
		surface.set_normal(normal)
		surface.add_vertex(v)
