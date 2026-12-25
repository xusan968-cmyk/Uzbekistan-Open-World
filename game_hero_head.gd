extends RefCounted
# Only the principal cast uses these meshes. Coordinates match the shared rig.
const Base = preload("res://game_human_head.gd")
const Shapes = preload("res://game_human_shapes.gd")
static var cache: Dictionary = {}
const BAKHTIYOR = 4
# An individual oval face, broader cheeks, softer jaw and a short dark crop.
static func profile_at(y: float,female: bool,identity: int) -> Vector4:
	var ring = Base.profile_at(y,female,1 if identity==BAKHTIYOR else identity)
	if identity==BAKHTIYOR:
		ring.y *= 1.015+.045*exp(-pow((y-1.59)/.042,2))
		ring.y *= 1-.09*exp(-pow((y-1.51)/.025,2))
		ring.z += .003*exp(-pow((y-1.575)/.035,2))
	return ring

static func bump(x: float,y: float,cx: float,cy: float,rx: float,ry: float) -> float:
	return exp(-pow((x-cx)/rx,2)-pow((y-cy)/ry,2))

static func front(x: float,y: float,female: bool,identity: int) -> float:
	var ring = profile_at(y,female,identity)
	var arc = sqrt(maxf(0,1-pow(x/ring.y,2)))
	var z = lerpf(-.015,ring.z,pow(arc,.83))
	# Smooth anatomical relief; no separate floating nose or sharp face polygons.
	z += .009*bump(x,y,0,1.613,.010,.031)
	z += (.018 if female or identity==BAKHTIYOR else .022)*bump(x,y,0,1.591,.012,.011)
	z += .004*bump(x,y,-.038,1.594,.023,.022)+.004*bump(x,y,.038,1.594,.023,.022)
	z += .004*bump(x,y,0,1.554,.028,.014)
	return z

static func skull(female: bool,identity: int) -> Mesh:
	var key = ["skull",female,identity]
	if cache.has(key): return cache[key]
	var points = PackedVector3Array()
	var colors = PackedColorArray()
	var rows = 43
	var sides = 48
	for row in rows:
		var y = lerpf(Base.PROFILE[0].x,Base.PROFILE[-1].x,float(row)/(rows-1))
		var ring = profile_at(y,female,identity)
		for col in sides:
			var angle = TAU*col/sides
			var x = sin(angle)*ring.y
			var z = front(x,y,female,identity) if cos(angle)>=0 else lerpf(-.015,ring.w,-cos(angle))
			var chin_lift = .024*(1-smoothstep(1.48,1.557,y))
			points.append(Vector3(x,y+chin_lift,z))
			var beard = (1-smoothstep(1.55,1.584,y))*smoothstep(.05,.65,cos(angle)) if not female and identity!=BAKHTIYOR else 0.0
			colors.append(Color.WHITE.lerp(Color(.91,.89,.87),beard))
	var parts = [[Base.grid(points,colors,rows,sides),Transform3D.IDENTITY,Color.WHITE]]
	var width = .045 if female else .052
	parts.append([Shapes.loft([Vector4(1.370,width+.010,.047,-.018),Vector4(1.433,width,.046,-.018),Vector4(1.48,width,.045,-.020),Vector4(1.515,width,.047,-.022)],20),Transform3D.IDENTITY,Color.WHITE])
	for side in [-1,1]:
		parts.append(Shapes.lump(Vector3(side*(.074 if female else .079),1.599,-.021),Vector3(.025,.052,.031),Color(.99,.91,.87),side*.17))
	cache[key] = Shapes.merge(parts,true)
	return cache[key]

# Flat curved ribbons lie on the skin, avoiding dark spheres embedded in the face.
static func ribbon(points: Array, widths: Array, color: Color, female: bool,identity: int,offset: float=.001) -> Array:
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var indices = PackedInt32Array()
	for i in points.size():
		var point: Vector2 = points[i]
		for side in [-1,1]:
			var y = point.y+widths[i]*side
			vertices.append(Vector3(point.x,y,front(point.x,y,female,identity)+offset))
			normals.append(Vector3.BACK)
		if i>0:
			var n = i*2
			indices.append_array([n-2,n,n-1,n-1,n,n+1])
	return [Shapes.from_arrays(vertices,normals,indices),Transform3D.IDENTITY,color]

static func details(female: bool,identity: int,skin: Color,hair: Color) -> Mesh:
	var key = ["details",female,identity,skin,hair]
	if cache.has(key): return cache[key]
	var parts = []
	for side in [-1,1]:
		var cx = side*.031
		var brow = []
		var widths = []
		for i in 9:
			var t = float(i)/8
			brow.append(Vector2(cx+lerpf(-.016,.016,t),1.643+(.002 if identity==BAKHTIYOR else .003)*sin(t*PI)))
			widths.append(lerpf(.0017,.0007,t) if female else (.0027 if identity==BAKHTIYOR else .0020))
		parts.append(ribbon(brow,widths,hair,female,identity))
		var rim = []
		for i in 13:
			var t = float(i)/12
			rim.append(Vector2(cx+lerpf(-.014,.014,t),1.623+sin(PI*t)*.006))
		parts.append(ribbon(rim,[.0007,.0008,.0008,.0008,.0008,.0008,.0008,.0008,.0008,.0008,.0008,.0008,.0007],skin.darkened(.32),female,identity,.0016))
	var mouth = []
	var lips = []
	var seam = []
	for i in 17:
		var t = float(i)/16
		var x = lerpf(-.021,.021,t)
		var y = 1.556-.0016*cos(x/.021*PI)
		if identity==BAKHTIYOR: y = 1.556+.006*pow(absf(x/.021),1.7)
		mouth.append(Vector2(x,y))
		lips.append(.0004+.0022*pow(sin(t*PI),.7))
		seam.append(.00025+.0003*sin(t*PI))
	parts.append(ribbon(mouth,lips,skin.lerp(Color("a65753"),.40 if female else .25),female,identity,.0013))
	parts.append(ribbon(mouth,seam,skin.darkened(.39),female,identity,.0018))
	if identity==BAKHTIYOR:
		var smile = []
		var opening = []
		for i in 17:
			var t = float(i)/16
			var x = lerpf(-.023,.023,t)
			smile.append(Vector2(x,1.557+.006*pow(absf(x/.023),1.7)))
			opening.append(.0002+.0032*sin(PI*t))
		parts.append(ribbon(smile,opening,Color("724438"),female,identity,.0022))
		var teeth = []
		var tooth_width = []
		for i in 13:
			var t = float(i)/12
			var x = lerpf(-.018,.018,t)
			teeth.append(Vector2(x,1.558+.004*pow(absf(x/.018),1.7)))
			tooth_width.append(.0003+.0014*sin(PI*t))
		parts.append(ribbon(teeth,tooth_width,Color("dfd5bd"),female,identity,.0028))
	for side in [-1,1]:
		var x = side*.008
		parts.append(Shapes.lump(Vector3(x,1.583,front(x,1.583,female,identity)+.0009),Vector3(.005,.0019,.0018),skin.darkened(.40)))
	cache[key] = Shapes.merge(parts,true)
	return cache[key]

static func eyes(female: bool,identity: int) -> Mesh:
	var key = ["eyes",female,identity]
	if cache.has(key): return cache[key]
	var parts = []
	for side in [-1,1]:
		var cx = side*.031
		var line = []
		var widths = []
		for i in 17:
			var t = float(i)/16
			line.append(Vector2(cx+lerpf(-.014,.014,t),1.623))
			widths.append(.0002+.0054*pow(sin(PI*t),.8))
		parts.append(ribbon(line,widths,Color("d8d4c5"),female,identity,.0011))
		var z = front(cx,1.623,female,identity)
		parts.append(Shapes.lump(Vector3(cx,1.623,z+.0022),Vector3(.0076,.0082,.0018) if identity==BAKHTIYOR else Vector3(.0093,.0101,.0018),Color("352c23") if identity==BAKHTIYOR else Color("634a32")))
		parts.append(Shapes.lump(Vector3(cx,1.623,z+.0032),Vector3(.0046,.0057,.0011),Color("171c21")))
		parts.append(Shapes.lump(Vector3(cx-.0014,1.625,z+.0040),Vector3(.0017,.0017,.0006),Color("f4eddc")))
	cache[key] = Shapes.merge(parts,true)
	return cache[key]

static func short_crop() -> Mesh:
	if cache.has("bakhtiyor_crop"): return cache["bakhtiyor_crop"]
	var points = PackedVector3Array()
	var colors = PackedColorArray()
	for row in 27:
		var t = float(row)/26
		for col in 64:
			var a = TAU*col/64
			var front_weight = smoothstep(.05,.95,cos(a))
			var line = 1.625+.060*front_weight
			line += .002*sin(3*a)+.001*sin(31*a)
			var y = lerpf(line,1.748,t)
			var ring = profile_at(clampf(y-.006,1.48,1.738),false,BAKHTIYOR)
			var padding = .002+.002*sin(PI*t)+.0007*sin(a*26+t*9)
			var taper = 1-.98*smoothstep(.91,1,t)
			var x = sin(a)*(ring.y+padding)*taper
			var z = lerpf(-.015,ring.z+padding,pow(maxf(0,cos(a)),.83)) if cos(a)>=0 else lerpf(-.015,ring.w-padding,-cos(a))
			z = lerpf(z,-.020,1-taper)
			y += .004*sin(PI*t)*front_weight
			points.append(Vector3(x,y,z))
			var shade = .86+.08*sin(a*29+t*12)
			colors.append(Color(shade,shade,shade))
	cache["bakhtiyor_crop"] = Base.grid(points,colors,27,64)
	return cache["bakhtiyor_crop"]
