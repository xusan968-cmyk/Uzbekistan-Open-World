extends RefCounted

var surface: SurfaceTool

func make(kind: String) -> ArrayMesh:
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind.begins_with("speed_"):
		disc(.36,.0,Color("d83a3f"))
		disc(.284,.008,Color("f3f1e8"))
	elif kind=="yield":
		polygon([Vector2(-.39,.29),Vector2(.39,.29),Vector2(0,-.38)],0,Color("d83a3f"))
		polygon([Vector2(-.285,.23),Vector2(.285,.23),Vector2(0,-.275)],.008,Color("f3f1e8"))
	elif kind=="priority":
		polygon([Vector2(0,.40),Vector2(.40,0),Vector2(0,-.40),Vector2(-.40,0)],0,Color("f2f1e8"))
		polygon([Vector2(0,.30),Vector2(.30,0),Vector2(0,-.30),Vector2(-.30,0)],.008,Color("edc83e"))
	elif kind=="school":
		polygon([Vector2(0,.42),Vector2(.4,-.30),Vector2(-.4,-.30)],0,Color("d83a3f"))
		polygon([Vector2(0,.31),Vector2(.29,-.24),Vector2(-.29,-.24)],.008,Color("f3f1e8"))
		walker(Vector2(-.06,-.03),.75)
		walker(Vector2(.12,-.09),.50)
	elif kind=="oneway":
		rect(Vector2.ZERO,Vector2(.56,.70),0,Color("236eb6"))
		polygon([Vector2(-.07,-.25),Vector2(.07,-.25),Vector2(.07,.06),Vector2(.19,.06),Vector2(0,.29),Vector2(-.19,.06),Vector2(-.07,.06)],.008,Color("f1f2e9"))
	else:
		rect(Vector2.ZERO,Vector2(.70,.70),0,Color("236eb6"))
		polygon([Vector2(0,.31),Vector2(.30,-.27),Vector2(-.30,-.27)],.008,Color("f3f1e8"))
		for i in range(4): rect(Vector2(-.15+i*.1,-.225),Vector2(.055,.018),.014,Color("172026"))
		walker(Vector2(0,-.035),.85)
	surface.generate_normals()
	return surface.commit()

func polygon(points: Array,z: float,color: Color) -> void:
	var packed := PackedVector2Array(points)
	var indices := Geometry2D.triangulate_polygon(packed)
	for index in indices:
		surface.set_color(color.srgb_to_linear())
		surface.add_vertex(Vector3(packed[index].x,packed[index].y,z))

func rect(center: Vector2,size: Vector2,z: float,color: Color) -> void:
	polygon([center-size*.5,center+Vector2(size.x,-size.y)*.5,center+size*.5,center+Vector2(-size.x,size.y)*.5],z,color)

func disc(radius: float,z: float,color: Color) -> void:
	var points: Array = []
	for i in 24: points.append(Vector2.from_angle(i*TAU/24)*radius)
	polygon(points,z,color)

func line(a: Vector2,b: Vector2,width: float) -> void:
	var side := (b-a).normalized().orthogonal()*width*.5
	polygon([a-side,b-side,b+side,a+side],.016,Color("172026"))

func walker(at: Vector2,size: float) -> void:
	var head: Array = []
	for i in 10: head.append(at+(Vector2(0,.135)+Vector2.from_angle(i*TAU/10)*.038)*size)
	polygon(head,.016,Color("172026"))
	line(at+Vector2(0,.09)*size,at+Vector2(-.025,-.06)*size,.045*size)
	line(at+Vector2(0,.06)*size,at+Vector2(.11,.01)*size,.03*size)
	line(at+Vector2(0,.06)*size,at+Vector2(-.10,-.015)*size,.03*size)
	line(at+Vector2(-.025,-.06)*size,at+Vector2(-.13,-.17)*size,.035*size)
	line(at+Vector2(-.025,-.06)*size,at+Vector2(.09,-.17)*size,.035*size)
