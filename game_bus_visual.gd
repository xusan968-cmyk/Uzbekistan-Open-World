extends Node3D

const WIDTH = 2.46
const WHEEL_RADIUS = .455
const TRIM = Color("28343d")
const GLASS = Color("233643")
const TITANIUM = Color("bdc7c9")
var wheel_pivots: Array[Node3D] = []
var door_leaves: Array[Node3D] = []
var door_centers: Array[float] = []
var wheel_angle = 0.0
var door_blend = 0.0
var painters: Dictionary = {}
var destination_panel: Label3D

func build(route_number: int, line: Array, destination: String) -> void:
	var main = Color(line[1])
	var accent = Color(line[2])
	var length: float = line[3]
	var height: float = line[4]
	var half = length*.5
	var corner = .28 if route_number in [3,4,8,10] else .42
	band(length,.37,1.46,0,corner,main)
	band(length,1.46,height-.22,.018,corner,TRIM)
	band(length,height-.22,height,.045,corner,accent)
	band(length,.28,.56,.028,corner,TRIM)
	band(length,.55,.92,.013,corner,accent)
	var glass_height = height-1.96
	for sign in [-1.0,1.0]:
		var windows = 4 if length<9.8 else (6 if length>11.4 else 5)
		var gap=(length-2.5)/windows
		for index in range(windows):
			var z = (index-(windows-1)*.5)*gap+.28
			box(Vector3(sign*1.219,2.03+glass_height*.12,z),Vector3(.052,glass_height*.81,gap-.082),GLASS)
		box(Vector3(sign*1.21,1.34,.18),Vector3(.052,.16,length-1.16),accent)
		for index in range(4):
			if (route_number+index)%3==0:
				box(Vector3(sign*1.224,1.12,half-.79-index*.46),Vector3(.054,.28,.30),main.darkened(.26))
		for end in [-1.0,1.0]:
			var axle = end*(half-1.77)
			wheel_arch(sign,axle)
			add_wheel(sign,axle)
		box(Vector3(sign*.99,.695,-half+.017),Vector3(.28,.092,.058),Color("fff1d1"))
		box(Vector3(sign*.94,.877,half-.018),Vector3(.165,.298,.063),Color("e94848"))
		box(Vector3(sign*.85,2.37,half-.014),Vector3(.082,.11,.047),Color("ffc66b"))
		box(Vector3(sign*1.28,2.54,-half+.34),Vector3(.13,.088,.46),TRIM)
		box(Vector3(sign*1.35,2.52,-half+.51),Vector3(.186,.35,.15),TRIM)
	box(Vector3(0,2.18,-half+.025),Vector3(2.18,1.15,.065),GLASS)
	box(Vector3(0,2.78,-half+.012),Vector3(2.0,.35,.072),Color("19222a"))
	box(Vector3(0,1.05,-half+.001),Vector3(1.38,.135,.07),TITANIUM)
	box(Vector3(0,.63,-half+.009),Vector3(1.14,.132,.081),TRIM)
	box(Vector3(0,2.22,half-.018),Vector3(1.93,.77,.067),GLASS)
	box(Vector3(0,.60,half),Vector3(.68,.13,.06),TITANIUM)
	box(Vector3(0,height+.073,.03),Vector3(1.45,.146,1.52+(route_number%4)*.53),accent)
	if route_number in [2,5,8,9]:
		box(Vector3(0,height+.10,half-1.76),Vector3(1.63,.196,1.12),main)
	else:
		for side in [-1.0,1.0]:
			box(Vector3(side*.69,height+.049,.12),Vector3(.122,.098,2.5),TRIM)
	var body = MeshInstance3D.new()
	var mesh = ArrayMesh.new()
	for builder in painters.values():
		builder.commit(mesh)
	body.mesh = mesh
	body.visibility_range_end = 245
	add_child(body)
	painters.clear()
	add_doors(-half+1.03)
	if length>9.0:
		add_doors(.67)
	destination_panel = label("",Vector3(0,2.80,-half-.037),.0098,PI)
	set_destination(route_number,destination)
	destination_panel.modulate = Color("ffd66e")
	label("%02d" % route_number,Vector3(0,2.72,half+.043),.010)
	var side_panel = label("%02d   %s" % [route_number,line[0]],Vector3(1.265,1.34,.12),.0095,PI*.5)
	side_panel.modulate = TRIM if accent.get_luminance()>.45 else Color.WHITE

func set_destination(route_number: int,destination: String) -> void:
	var title := "%02d  %s" % [route_number,destination]
	if destination_panel.text==title: return
	destination_panel.text = title
	destination_panel.pixel_size = minf(.0098,1.99/(title.length()*22.0))

func animate_motion(meters: float,opening: bool,delta: float) -> void:
	wheel_angle=fposmod(wheel_angle-meters/WHEEL_RADIUS,TAU)
	for pivot in wheel_pivots:
		pivot.rotation.x=wheel_angle
	door_blend=move_toward(door_blend,1.0 if opening else 0.0,delta*2.8)
	for index in range(door_leaves.size()):
		var sign = -1.0 if index%2==0 else 1.0
		door_leaves[index].position.z=door_centers[index]+sign*door_blend*.37

func add_wheel(side: float,axle: float) -> void:
	var pivot = Node3D.new()
	pivot.position = Vector3(side*1.112,WHEEL_RADIUS,axle)
	add_child(pivot)
	wheel_pivots.append(pivot)
	for cap in [false,true]:
		var wheel = CylinderMesh.new()
		wheel.top_radius = .242 if cap else WHEEL_RADIUS
		wheel.bottom_radius = wheel.top_radius
		wheel.height = .028 if cap else .238
		wheel.radial_segments = 14
		var node = MeshInstance3D.new()
		node.mesh=wheel
		node.rotation.z=PI*.5
		node.position.x=side*.121 if cap else 0.0
		node.material_override=material(TITANIUM if cap else Color("171c20"))
		node.visibility_range_end=100 if cap else 245
		pivot.add_child(node)

func add_doors(center: float) -> void:
	for side in [-1.0,1.0]:
		var pivot = Node3D.new()
		pivot.position=Vector3(1.25,0,center+side*.266)
		add_child(pivot)
		door_leaves.append(pivot)
		door_centers.append(pivot.position.z)
		door_piece(pivot,Vector3(0,1.53,0),Vector3(.043,1.98,.52),TRIM)
		door_piece(pivot,Vector3(.023,1.77,0),Vector3(.014,1.38,.439),GLASS.lightened(.14))
		door_piece(pivot,Vector3(.034,1.32,0),Vector3(.022,.050,.45),Color("e8bf45"))

func door_piece(parent: Node3D,at: Vector3,size: Vector3,tint: Color) -> void:
	var mesh = BoxMesh.new()
	mesh.size=size
	var node = MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=material(tint)
	node.position=at
	node.visibility_range_end=125
	parent.add_child(node)

func label(text: String,at: Vector3,pixel: float,yaw: float = 0.0) -> Label3D:
	var node = Label3D.new()
	node.text=text
	node.font_size=36
	node.pixel_size=pixel
	node.position=at
	node.rotation.y=yaw
	node.outline_size=2
	node.double_sided=false
	node.visibility_range_end=95
	add_child(node)
	return node

static func material(tint: Color) -> StandardMaterial3D:
	var finish = StandardMaterial3D.new()
	finish.albedo_color=tint
	finish.roughness=.36 if tint==GLASS else .59
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	return finish

func painter(tint: Color) -> SurfaceTool:
	if not painters.has(tint):
		var builder = SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		builder.set_material(material(tint))
		painters[tint]=builder
	return painters[tint]

func box(center: Vector3,size: Vector3,tint: Color) -> void:
	var p=size*.5
	var ring=PackedVector2Array([Vector2(-p.x,-p.z),Vector2(p.x,-p.z),Vector2(p.x,p.z),Vector2(-p.x,p.z)])
	prism(ring,center,-p.y,p.y,tint)

func band(length: float,low: float,high: float,inset: float,corner: float,tint: Color) -> void:
	var x=WIDTH*.5-inset
	var z=length*.5-inset
	var ring=PackedVector2Array([
		Vector2(-x+corner,-z),Vector2(x-corner,-z),Vector2(x-corner*.25,-z+corner*.25),
		Vector2(x,-z+corner),Vector2(x,z-corner),Vector2(x-corner*.25,z-corner*.25),
		Vector2(x-corner,z),Vector2(-x+corner,z),Vector2(-x+corner*.25,z-corner*.25),
		Vector2(-x,z-corner),Vector2(-x,-z+corner),Vector2(-x+corner*.25,-z+corner*.25)])
	prism(ring,Vector3.ZERO,low,high,tint,length*.5-1.77 if low<.98 else -1.0)

func prism(ring: PackedVector2Array,center: Vector3,low: float,high: float,tint: Color,axle: float = -1.0) -> void:
	var builder=painter(tint)
	for index in range(ring.size()):
		var a=ring[index]
		var b=ring[(index+1)%ring.size()]
		var bottom_a=center+Vector3(a.x,low,a.y)
		var bottom_b=center+Vector3(b.x,low,b.y)
		var top_a=center+Vector3(a.x,high,a.y)
		var top_b=center+Vector3(b.x,high,b.y)
		var normal=Vector3(b.y-a.y,0,a.x-b.x).normalized()
		if axle>0 and absf(a.x-b.x)<.01 and absf(a.x)>1.10:
			bus_side(builder,a.x,a.y,b.y,low,high,axle,normal)
		else:
			triangle(builder,bottom_a,bottom_b,top_b,normal)
			triangle(builder,bottom_a,top_b,top_a,normal)
		triangle(builder,center+Vector3.UP*high,top_a,top_b,Vector3.UP)
		triangle(builder,center+Vector3.UP*low,bottom_b,bottom_a,Vector3.DOWN)

func bus_side(builder: SurfaceTool,x: float,z0: float,z1: float,low: float,high: float,axle: float,normal: Vector3) -> void:
	var samples: Array[float] = [minf(z0,z1),maxf(z0,z1)]
	for center in [-axle,axle]:
		samples.append_array([center-.558,center+.558])
		for index in range(13):
			samples.append(center+cos(PI*index/12.0)*.527)
	samples.sort()
	for index in range(samples.size()-1):
		var a=samples[index]
		var b=samples[index+1]
		var bottom_a=Vector3(x,clampf(arch_height(a,axle),low,high),a)
		var bottom_b=Vector3(x,clampf(arch_height(b,axle),low,high),b)
		var top_a=Vector3(x,high,a)
		var top_b=Vector3(x,high,b)
		triangle(builder,bottom_a,bottom_b,top_b,normal)
		triangle(builder,bottom_a,top_b,top_a,normal)

func arch_height(z: float,axle: float) -> float:
	var offset=minf(absf(z-axle),absf(z+axle))
	if offset>.527:
		return 0.0
	return WHEEL_RADIUS+sqrt(maxf(0.0,.527*.527-offset*offset))

func wheel_arch(side: float,axle: float) -> void:
	var builder=painter(TRIM)
	var normal=Vector3(side,0,0)
	for index in range(12):
		var angle_a=PI*index/12.0
		var angle_b=PI*(index+1)/12.0
		var a=Vector3(side*1.24,WHEEL_RADIUS+sin(angle_a)*.515,axle+cos(angle_a)*.515)
		var b=Vector3(side*1.24,WHEEL_RADIUS+sin(angle_b)*.515,axle+cos(angle_b)*.515)
		var outer_a=Vector3(side*1.24,WHEEL_RADIUS+sin(angle_a)*.578,axle+cos(angle_a)*.578)
		var outer_b=Vector3(side*1.24,WHEEL_RADIUS+sin(angle_b)*.578,axle+cos(angle_b)*.578)
		triangle(builder,a,b,outer_b,normal)
		triangle(builder,a,outer_b,outer_a,normal)

func triangle(builder: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,normal: Vector3) -> void:
	for vertex in [a,b,c]:
		builder.set_normal(normal)
		builder.add_vertex(vertex)
