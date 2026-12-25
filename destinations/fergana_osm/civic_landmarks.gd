extends RefCounted

const WHITE := Color("e8e3d5")
const WINDOW := Color("34454c")
const STONE := Color("a39b8e")
const DARK_GREEN := Color("305b4e")

var g: RefCounted
var solid: SurfaceTool
var body: StaticBody3D

static func build(parent: Node3D, geometry: RefCounted, ring: PackedVector2Array, model: Dictionary) -> void:
	var landmark := new()
	landmark.install(parent,geometry,ring,model)

func install(parent: Node3D, geometry: RefCounted, ring: PackedVector2Array, model: Dictionary) -> void:
	g = geometry
	if Geometry2D.is_polygon_clockwise(ring):
		ring = ring.duplicate()
		ring.reverse()
	var direction := Vector2(model.front[0],model.front[1]).normalized()
	var edge := frontage(ring,direction)
	var a := ring[edge]
	var b := ring[(edge+1)%ring.size()]
	var tangent := (b-a).normalized()
	var normal := Vector2(tangent.y,-tangent.x)
	var width := a.distance_to(b)
	var anchor := (a+b)*.5
	body = StaticBody3D.new()
	body.name = model.node
	body.set_meta("osm_id",int(model.id))
	body.set_meta("frontage_width",width)
	body.set_meta("outline",ring)
	body.transform = Transform3D(
		Basis(Vector3(-tangent.x,0,-tangent.y),Vector3.UP,Vector3(normal.x,0,normal.y)),
		Vector3(anchor.x,0,anchor.y))
	parent.add_child(body)
	var inverse := body.transform.affine_inverse()
	var local := PackedVector2Array()
	for point in ring:
		var converted := inverse*Vector3(point.x,0,point.y)
		local.append(Vector2(converted.x,converted.z))
	var height := float(model.height)
	var wall := Color(model.wall)
	var roof := Color(model.roof)
	solid = SurfaceTool.new()
	solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	shell(local,edge,height,wall,roof)
	match model.kind:
		"cinema": cinema(width,height,wall,roof)
		"drama": drama(width,height,wall,roof)
		"puppet": puppet(width,height,local,wall)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.roughness = .87
	solid.generate_normals()
	solid.index()
	var visual := MeshInstance3D.new()
	visual.name = "Architecture"
	visual.mesh = solid.commit()
	visual.material_override = finish
	body.add_child(visual)

static func frontage(ring: PackedVector2Array,direction: Vector2) -> int:
	var best := -INF
	var index := 0
	for i in ring.size():
		var along := ring[(i+1)%ring.size()]-ring[i]
		var face := Vector2(along.y,-along.x).normalized().dot(direction)
		var score := along.length()*maxf(0.0,face)*maxf(0.0,face)
		if score>best:
			best = score
			index = i
	return index

func shell(ring: PackedVector2Array, front: int, height: float, wall: Color, roof: Color) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	g.footprint_collision(solid,ring,height)
	shape.set_faces(g.faces[solid])
	g.faces.erase(solid)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var length := a.distance_to(b)
		if length<.04: continue
		var along := (b-a)/length
		var side := Vector2(along.y,-along.x)
		var axis := Basis(Vector3(-along.x,0,-along.y),Vector3.UP,Vector3(side.x,0,side.y))
		g.quad(solid,Vector3(a.x,0,a.y),Vector3(b.x,0,b.y),Vector3(b.x,height,b.y),Vector3(a.x,height,a.y),wall)
		for band in [[.3,.60,wall.darkened(.29)],[height-.42,.18,WHITE],[height+.03,.27,roof]]:
			var center := (a+b)*.5
			g.solid_box(solid,Vector3(center.x,band[0],center.y),Vector3(length+.16,band[1],.25),axis,band[2])
		if i==front or length<8.0: continue
		var count := clampi(roundi(length/4.5),1,10)
		for window in count:
			var center := a.lerp(b,(window+.5)/count)+side*.12
			var at := Vector3(center.x,height*.48,center.y)
			g.solid_box(solid,at,Vector3(1.48,height*.46,.10),axis,WHITE.darkened(.10))
			g.solid_box(solid,at+axis.z*.07,Vector3(1.24,height*.42,.08),axis,WINDOW)
			g.solid_box(solid,at+axis.z*.12,Vector3(.045,height*.42,.025),axis,WHITE.darkened(.10))
	var indices := Geometry2D.triangulate_polygon(ring)
	for i in range(0,indices.size(),3):
		g.triangle(solid,g.point(ring[indices[i]],height),g.point(ring[indices[i+1]],height),g.point(ring[indices[i+2]],height),roof)

func panel(at: Vector3, size: Vector3, color: Color, collision := false) -> void:
	g.solid_box(solid,at,size,Basis.IDENTITY,color)
	if not collision: return
	var volume := BoxShape3D.new()
	volume.size = size
	var collider := CollisionShape3D.new()
	collider.shape = volume
	collider.position = at
	body.add_child(collider)

func steps(x: float,width: float, depth: float, color: Color) -> void:
	for i in 4:
		var rise := .17*(i+1)
		var reach := depth-.37*i
		panel(Vector3(x,rise*.5,reach*.5),Vector3(width-i*.26,rise,reach),color.lightened(i*.023),true)

func pilaster(x: float, z: float, height: float, radius: float, color: Color) -> void:
	panel(Vector3(x,.55,z),Vector3(radius*2.7,1.1,radius*2.7),STONE,true)
	frustum(Vector3(x,1.0,z),height-1.43,radius,radius*.78,color,14)
	panel(Vector3(x,height-.38,z),Vector3(radius*2.52,.48,radius*2.52),WHITE)
	panel(Vector3(x,height-.13,z),Vector3(radius*2.84,.18,radius*2.84),color.lightened(.10))
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height-1.0
	var collider := CollisionShape3D.new()
	collider.shape = cylinder
	collider.position = Vector3(x,(height+1.0)*.5,z)
	body.add_child(collider)

func frustum(at: Vector3,height: float,lower: float,upper: float,color: Color,segments: int) -> void:
	for side in segments:
		var alpha := Vector2.from_angle(side*TAU/segments)
		var beta := Vector2.from_angle((side+1)*TAU/segments)
		var a := Vector3(alpha.x,0,alpha.y)
		var b := Vector3(beta.x,0,beta.y)
		if upper<.0001:
			g.triangle(solid,at+a*lower,at+b*lower,at+Vector3.UP*height,color)
		else:
			g.quad(solid,at+a*lower,at+b*lower,at+b*upper+Vector3.UP*height,at+a*upper+Vector3.UP*height,color)

func dome(at: Vector3, radius: float, height: float) -> void:
	for layer in 5:
		var angle := float(layer)*PI/10.0
		var next := float(layer+1)*PI/10.0
		var start := sin(angle)*height
		frustum(at+Vector3.UP*start,sin(next)*height-start,cos(angle)*radius,cos(next)*radius,DARK_GREEN.lightened(layer*.024),20)
	frustum(at+Vector3.UP*height,.18,.15,.08,DARK_GREEN,12)

func arch(x: float,z: float,bottom: float,width: float,height: float,trim: Color, glass: Color,pointed := false) -> void:
	var r := width*.5
	var rise := minf(height*.45,width*(.75 if pointed else .5))
	var spring := bottom+height-rise
	var border := clampf(width*.060,.07,.19)
	var frame_z := z+.012
	panel(Vector3(x,(bottom+spring)*.5,z),Vector3(width,spring-bottom,.025),glass)
	for direction in [-1,1]:
		panel(Vector3(x+direction*(r+border*.5),(bottom+spring)*.5,frame_z),Vector3(border,spring-bottom,.052),trim)
	var spine := Vector3(x,spring,z+.014)
	for i in 12:
		var a := Vector2.from_angle(i*PI/12.0)
		var b := Vector2.from_angle((i+1)*PI/12.0)
		var ha := maxf(a.y,0.0)
		var hb := maxf(b.y,0.0)
		if pointed:
			ha = pow(ha,1.55)
			hb = pow(hb,1.55)
		var inner_a := spine+Vector3(a.x*r,ha*rise,0)
		var inner_b := spine+Vector3(b.x*r,hb*rise,0)
		var outer_a := spine+Vector3(a.x*(r+border),ha*(rise+border),.03)
		var outer_b := spine+Vector3(b.x*(r+border),hb*(rise+border),.03)
		g.triangle(solid,spine,inner_b,inner_a,glass)
		g.quad(solid,inner_a,inner_b,outer_b,outer_a,trim)
	panel(Vector3(x,(bottom+spring)*.5,z+.033),Vector3(.051,spring-bottom,.031),trim)
	panel(Vector3(x,spring-.06,z+.033),Vector3(width,.069,.033),trim)
	panel(Vector3(x,bottom+.02,z+.041),Vector3(width+.27,.12,.14),trim)

func pediment(x: float,z: float,width: float,base: float,height: float,wall: Color,roof: Color) -> void:
	var left := Vector3(x-width*.5,base,z)
	var right := Vector3(x+width*.5,base,z)
	var top := Vector3(x,base+height,z)
	var back := Vector3(0,0,-2.75)
	g.triangle(solid,left,top,right,wall)
	g.quad(solid,left,left+back,top+back,top,roof)
	g.quad(solid,top,top+back,right+back,right,roof)
	for corner in [left,right]:
		var edge: Vector3 = top-corner
		var basis := Basis(Vector3(0,0,1),edge.normalized(),Vector3(0,0,1).cross(edge.normalized())).orthonormalized()
		g.solid_box(solid,corner.lerp(top,.5)+Vector3(0,.055,.15),Vector3(.48,edge.length()+.20,.19),basis,WHITE)
	panel(Vector3(x,base-.11,z),Vector3(width+.26,.23,.53),WHITE)

func sign_text(value: String,at: Vector3,width: float,color := Color("234168")) -> void:
	var label := Label3D.new()
	label.text = value
	label.position = at
	label.font_size = 68
	label.pixel_size = width/maxf(280.0,value.length()*46.0)
	label.outline_size = 0
	label.modulate = color
	label.shaded = true
	label.double_sided = false
	label.visibility_range_end = 125.0
	label.visibility_range_end_margin = 10.0
	body.add_child(label)

func cinema(width: float,height: float,wall: Color,roof: Color) -> void:
	var pavilion_width := width*.49
	var offset := width*.22
	panel(Vector3(offset,height*.50,.26),Vector3(pavilion_width,height,.66),wall)
	pediment(offset,.83,pavilion_width+.50,height-.06,height*.27,wall,roof)
	steps(offset,pavilion_width*.83,3.0,WHITE.darkened(.17))
	arch(offset,.65,.66,pavilion_width*.24,height*.75,WHITE,Color("383636"))
	panel(Vector3(offset,height*.38,.72),Vector3(pavilion_width*.24,.19,.16),WHITE)
	for side in [-1,1]:
		var x: float = offset+side*pavilion_width*.425
		pilaster(x,.68,height-.18,.31,WHITE)
		arch(offset+side*pavilion_width*.316,.64,1.20,pavilion_width*.134,height*.48,WHITE,Color("414d51"))
		sign_text("ALISHER NAVOIY",Vector3(offset+side*pavilion_width*.33,height*.81,.69),pavilion_width*.30)
	for index in 3:
		var x := -width*.44+float(index)*width*.143
		arch(x,.051,.66,width*.072,height*.65,WHITE,wall.darkened(.075))
		panel(Vector3(x,1.17,.16),Vector3(width*.045,2.06,.076),Color("665547"))

func drama(width: float,height: float,wall: Color,roof: Color) -> void:
	var porch := width*.81
	var depth := clampf(width*.09,1.9,3.0)
	panel(Vector3(0,-.017,3.14),Vector3(porch+.82,.027,6.30),Color("9b9285"))
	panel(Vector3(0,height-.71,depth*.49),Vector3(porch+.36,.60,depth+.6),WHITE)
	pediment(0,depth+.20,porch+.48,height-.35,height*.235,wall,roof)
	steps(0,porch*.98,depth+1.6,Color("b3a291"))
	for x in [-.47,-.158,.158,.47]:
		pilaster(x*porch,depth-.07,height-.82,.36,WHITE)
	for x in [-.313,0.0,.313]:
		arch(x*porch,.06,.68,porch*.156,height*.67,WHITE,WINDOW)
		panel(Vector3(x*porch,1.56,.13),Vector3(porch*.104,1.90,.14),Color("5d6565"))
		panel(Vector3(x*porch,1.56,.226),Vector3(.082,1.90,.03),WHITE)
	sign_text("Т Е А Т Р",Vector3(0,height-.09,depth+.24),porch*.40)

func puppet(width: float,height: float,ring: PackedVector2Array,wall: Color) -> void:
	var depth := 0.0
	for point in ring: depth = maxf(depth,-point.y)
	var roof_width := minf(width*.88,13.5)
	var base := minf(width*.42,5.6)
	var tower_radius := clampf(width*.068,.71,1.38)
	for side in [-1,1]:
		var x: float = side*base
		for z in [.05,-maxf(4.6,depth-2.7)]:
			var tower_height := height+2.8
			frustum(Vector3(x,0,z),tower_height,tower_radius,tower_radius*.80,wall.darkened(.09),16)
			frustum(Vector3(x,tower_height-.25,z),.49,tower_radius*.82,tower_radius*1.24,WHITE,16)
			dome(Vector3(x,tower_height+.24,z),tower_radius*1.10,tower_radius*.54)
			for level in [1.7,4.5,tower_height-2.05]:
				arch(x,z+tower_radius*.95,level,.48,1.0,wall.darkened(.13),WINDOW,true)
	panel(Vector3(0,height-.51,.89),Vector3(roof_width,.23,2.34),DARK_GREEN)
	for side in [-1,1]:
		panel(Vector3(side*roof_width*.44,(height-.60)*.5,1.92),Vector3(.10,height-.60,.10),Color("38574b"),true)
	panel(Vector3(0,-.021,2.66),Vector3(roof_width+.82,.033,5.35),Color("a38072"))
	steps(0,roof_width*.81,2.67,Color("9a6e60"))
	for offset in [-.29,0.0,.29]:
		arch(roof_width*offset,.064,.67,roof_width*.16,height*.60,Color("9b7b5e"),Color("3e4c42"),true)
	var drum := Vector3(0,height-.20,-depth*.60)
	var dome_radius := roof_width*.34
	frustum(drum,1.82,dome_radius*.98,dome_radius*.97,wall,20)
	frustum(drum+Vector3.UP*1.80,.18,dome_radius*.97,dome_radius+.11,WHITE,20)
	dome(drum+Vector3.UP*1.96,dome_radius,height*.37)
	sign_text("QO‘G‘IRCHOQ TEATRI",Vector3(0,height-.37,2.10),roof_width*.66,WHITE)
