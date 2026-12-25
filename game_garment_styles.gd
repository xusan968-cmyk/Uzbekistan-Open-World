extends RefCounted

const Shapes = preload("res://game_human_shapes.gd")
const Clothes = preload("res://game_human_clothes.gd")
const Outerwear = preload("res://game_human_outerwear.gd")
const Wardrobe = preload("res://game_wardrobe.gd")
const SHORT_SLEEVE = [0.0,.058,.089,0.0,0.0,0.0,0.0,0.0]
const ROOM = [1.0,1.0,.99,1.055,1.008,1.035,1.02,1.065]
static var cache: Dictionary = {}

static func top(feminine: bool, style: int, bodice: bool = false) -> ArrayMesh:
	var base = Clothes.meshes(feminine)[0]
	if style==0:
		return base
	var key = ["top",feminine,style,bodice]
	if cache.has(key):
		return cache[key]
	var arrays = base.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var shoulder = .193 if feminine else .220
	for i in range(points.size()):
		var point = points[i]
		var sleeve = smoothstep(shoulder-.074,shoulder-.025,absf(point.x))
		var cuff = 1.0-smoothstep(1.10,1.32,point.y)
		point.y += SHORT_SLEEVE[style]*sleeve*cuff
		point.x *= ROOM[style]
		point.z *= ROOM[style]
		if bodice:
			var tuck = 1.0-smoothstep(.935,1.043,point.y)
			point.y += tuck*.087
			point.x *= 1.0-tuck*.22
			point.z *= 1.0-tuck*.18
		if style in [1,2] and sleeve>.80:
			var edge = 1.0-smoothstep(1.11,1.128,points[i].y)
			colors[i] = colors[i].lerp(Color(.38,.40,.38),edge*.8)
		points[i] = point
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	cache[key] = mesh
	return mesh

static func torso_decor(feminine: bool, style: int, dress: int) -> Mesh:
	var key = ["details",feminine,style,dress]
	if cache.has(key):
		return cache[key]
	if style==0 and dress==0:
		return Outerwear.model(feminine,2)
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fabric: Color = Wardrobe.ITEMS[Wardrobe.DRESS][dress][2] if dress>0 else Wardrobe.ITEMS[Wardrobe.TOP][style][2]
	var collar_y = 1.426 if feminine else 1.436
	var collar = Vector2(.043,collar_y)
	var light = fabric.lightened(.42)
	var seam = fabric.darkened(.33)
	if dress>0:
		if dress==1:
			for side in [-1,1]:
				strap(surface,feminine,collar*Vector2(side,1),Vector2(.018*side,1.324),.015,light)
		elif dress==2:
			strap(surface,feminine,Vector2(-.058,collar_y),Vector2(.091,1.049),.022,seam)
			strap(surface,feminine,Vector2(.062,collar_y-.009),Vector2(-.078,1.205),.015,light)
		else:
			strap(surface,feminine,Vector2(-.100,collar_y-.023),Vector2(.092,1.235),.021,Color("d2a175"))
			strap(surface,feminine,Vector2(-.115,1.387),Vector2(-.038,1.348),.016,light)
	elif style in [1,4,5]:
		var formal = style==5
		if formal:
			panel(surface,feminine,Vector2(-.059,1.423),Vector2(.059,1.423),Vector2(0,1.125),Color("e1e8e4"))
			panel(surface,feminine,Vector2(-.013,1.378),Vector2(.013,1.378),Vector2(0,1.178),Color("a45556"),.003)
		else:
			strap(surface,feminine,Vector2(0,1.400),Vector2(0,.974),.012,seam)
		for side in [-1,1]:
			var tip = Vector2((.105 if formal else .055)*side,1.310 if formal else 1.335)
			panel(surface,feminine,collar*Vector2(side,1),Vector2(.019*side,1.378),tip,light if style!=5 else fabric.lightened(.17))
			if formal:
				panel(surface,feminine,tip,Vector2(.150*side,1.306),Vector2(.008*side,1.117),fabric.lightened(.12))
				strap(surface,feminine,Vector2(.047*side,1.070),Vector2(.133*side,1.090),.018,seam)
		if not formal:
			for i in range(5):
				var y = 1.035+i*.064
				strap(surface,feminine,Vector2(0,y),Vector2(0,y+.007),.008,Color("e0ded0"))
			strap(surface,feminine,Vector2(.059,1.235),Vector2(.119,1.241),.012,light)
	else:
		if style in [3,6]:
			strap(surface,feminine,Vector2(0,1.429),Vector2(0,.941),.011,light)
			for side in [-1,1]:
				strap(surface,feminine,Vector2(.047*side,1.036),Vector2(.129*side,1.102),.015,seam)
				if style==6:
					strap(surface,feminine,Vector2(.072*side,1.420),Vector2(.201*side,1.315),.017,Color("e0e7d4"))
		elif style==7:
			panel(surface,feminine,Vector2(-.115,1.023),Vector2(.115,1.023),Vector2(0,1.151),seam)
			for side in [-1,1]:
				strap(surface,feminine,collar*Vector2(side,1),Vector2(.029*side,1.247),.008,Color("e6dbde"))
		else:
			strap(surface,feminine,Vector2(-.068,1.407),Vector2(0,1.370),.020,light)
			strap(surface,feminine,Vector2(0,1.370),Vector2(.068,1.407),.020,light)
			strap(surface,feminine,Vector2(-.126,1.202),Vector2(-.054,1.202),.031,seam)
	surface.generate_normals()
	surface.index()
	var detail = surface.commit()
	if style==7 and dress==0:
		var hood = Shapes.loft([Vector4(1.290,.044,.033,-.107),Vector4(1.347,.091,.052,-.088),Vector4(1.411,.085,.061,-.073),Vector4(1.443,.061,.042,-.042)],22)
		detail = Shapes.merge([[detail,Transform3D.IDENTITY,Color.WHITE],[hood,Transform3D.IDENTITY,fabric]],true)
	cache[key] = Clothes.skin_mesh(detail,true,feminine)
	return cache[key]

static func sleeves(feminine: bool, style: int) -> Mesh:
	var key = ["sleeve",feminine,style]
	if cache.has(key):
		return cache[key]
	var scale = .91 if feminine else 1.0
	var cut: float = [.0,.0,.0,1.10,.96,1.01,1.04,1.18][style]*scale
	var cloth = Shapes.loft([
		Vector4(-.210,.035*cut,.035*cut,.004),
		Vector4(-.193,.037*cut,.037*cut,.003),
		Vector4(-.160,.041*cut,.042*cut,.002),
		Vector4(-.088,.050*cut,.047*cut,-.001),
		Vector4(-.031,.056*cut,.051*cut,-.001),
		Vector4(.025,.056*cut,.055*cut,0),
	],16)
	var fabric: Color = Wardrobe.ITEMS[Wardrobe.TOP][style][2]
	var parts = [[cloth,Transform3D.IDENTITY,fabric]]
	var cuff = Shapes.loft([Vector4(-.213,.035*cut,.036*cut,.004),Vector4(-.182,.039*cut,.040*cut,.003)],16)
	parts.append([cuff,Transform3D.IDENTITY,fabric.darkened(.27)])
	if style==6:
		var tape = Shapes.loft([Vector4(-.176,.010,.006,.040*scale),Vector4(-.094,.010,.006,.047*scale),Vector4(.018,.010,.007,.055*scale)],8)
		parts.append([tape,Transform3D.IDENTITY,Color("dce7d2")])
	cache[key] = Shapes.merge(parts,true)
	return cache[key]

static func skirt(style: int) -> ArrayMesh:
	var key = ["skirt",style]
	if cache.has(key):
		return cache[key]
	var hems = [.0,.550,.367,.179]
	var hem: float = hems[style]
	var width: float = [0.0,.254,.222,.306][style]
	var depth: float = [0.0,.183,.207,.270][style]
	var shell = Shapes.loft([
		Vector4(hem,width,depth,-.010),
		Vector4(hem+.019,width+.003,depth, -.010),
		Vector4(lerpf(hem,.89,.43),lerpf(width,.191,.44),lerpf(depth,.126,.42),-.012),
		Vector4(.884,.201,.127,-.012),
		Vector4(.974,.171,.106,-.010),
		Vector4(1.036,.157,.101,-.009),
		Vector4(1.066,.147,.092,-.008),
	],40)
	var arrays = shell.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors = PackedColorArray()
	for i in range(points.size()):
		var point = points[i]
		var angle = atan2(point.z+.010,point.x)
		var folds = cos(angle*(10 if style!=2 else 7))
		var flare = 1.0-smoothstep(hem,.88,point.y)
		point.x *= 1.0+.028*folds*flare
		point.z *= 1.0+.047*folds*flare
		points[i] = point
		var trim = point.y>=1.033 if style==2 else point.y<hem+.020
		var tint = (.63 if style==2 else .84) if trim else .93+.07*folds*flare
		colors.append(Color(tint,tint,tint))
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	var result = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	cache[key] = Clothes.skin_mesh(result,false,true,true)
	return cache[key]

static func face_of_cloth(point: Vector2, feminine: bool) -> Vector3:
	var rings = Outerwear.FEMALE if feminine else Outerwear.MALE
	var hi = 1
	while hi<rings.size()-1 and point.y>rings[hi].x:
		hi += 1
	var a: Vector4 = rings[hi-1]
	var b: Vector4 = rings[hi]
	var ring = a.lerp(b,clampf(inverse_lerp(a.x,b.x,point.y),0,1))
	var radius = clampf(point.x/(ring.y*1.02),-.99,.99)
	var depth = ring.w+ring.z*sqrt(1.0-radius*radius)
	if absf(point.x)>(.133 if feminine else .160) and point.y>1.253:
		depth = maxf(depth,.065)
	return Vector3(point.x,point.y,depth+.009)

static func strap(surface: SurfaceTool, feminine: bool, a: Vector2, b: Vector2, width: float, tint: Color) -> void:
	var edge = (b-a).normalized().orthogonal()*(width*.5)
	panel(surface,feminine,a-edge,a+edge,b-edge,tint)
	panel(surface,feminine,a+edge,b+edge,b-edge,tint)

static func panel(surface: SurfaceTool, feminine: bool, a: Vector2, b: Vector2, c: Vector2, tint: Color, lift: float = 0) -> void:
	if (b-a).cross(c-a)>0:
		var swap = b
		b = c
		c = swap
	var steps = maxi(2,ceili(maxf(a.distance_to(b),a.distance_to(c))/.035))
	for row in range(steps):
		for col in range(steps-row):
			var left = a+(b-a)*float(col)/steps+(c-a)*float(row)/steps
			var right = left+(b-a)/steps
			var upper = left+(c-a)/steps
			var vertices = [left,right,upper]
			if col+row+1<steps:
				vertices.append_array([right,right+(c-a)/steps,upper])
			for point in vertices:
				surface.set_color(tint)
				surface.add_vertex(face_of_cloth(point,feminine)+Vector3.BACK*lift)
