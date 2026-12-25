extends RefCounted

const Shapes = preload("res://game_human_shapes.gd")
const SKIN_TONES = [Color("c18462"), Color("c99573"), Color("995e47"), Color("af7457")]
# Height, half width, frontal depth, and rear depth in metres.
const PROFILE = [
	Vector4(1.480,.027,.043,-.039), Vector4(1.489,.041,.063,-.054),
	Vector4(1.506,.051,.069,-.066), Vector4(1.530,.061,.065,-.078),
	Vector4(1.551,.067,.068,-.088), Vector4(1.573,.072,.071,-.095),
	Vector4(1.593,.078,.071,-.100), Vector4(1.615,.079,.070,-.103),
	Vector4(1.638,.078,.076,-.104), Vector4(1.659,.076,.078,-.105),
	Vector4(1.681,.071,.073,-.102), Vector4(1.704,.062,.061,-.093),
	Vector4(1.722,.046,.043,-.077), Vector4(1.736,.023,.022,-.053),
	Vector4(1.741,.002,-.014,-.020),
]
static var meshes: Dictionary = {}

static func head(feminine: bool, identity: int) -> Mesh:
	var key = "head_%d_%d" % [int(feminine), identity]
	if meshes.has(key):
		return meshes[key]
	var rows = 29
	var sides = 40
	var points = PackedVector3Array()
	var colors = PackedColorArray()
	for row in range(rows):
		var y = lerpf(PROFILE[0].x, PROFILE[-1].x, float(row) / (rows - 1))
		var section = profile_at(y, feminine, identity)
		for column in range(sides):
			var angle = TAU * float(column) / sides
			var x = sin(angle) * section.y
			var z = lerpf(-.015, section.z, pow(cos(angle),.83)) if cos(angle) >= 0 else lerpf(-.015, section.w, -cos(angle))
			points.append(Vector3(x, y, z))
			colors.append(Color.WHITE)
	var skull = grid(points,colors,rows,sides)
	var neck_width = .045 if feminine else .052
	var neck = Shapes.loft([
		Vector4(1.370, neck_width + .010, .047, -.018),
		Vector4(1.433, neck_width, .046, -.018),
		Vector4(1.47, neck_width - .002, .044, -.020),
		Vector4(1.52, neck_width + .002, .049, -.025),
	], 18)
	var parts = [[skull, Transform3D.IDENTITY, Color.WHITE], [neck, Transform3D.IDENTITY, Color(.98,.96,.94)]]
	var ear_x = .074 if feminine else .079
	for side in [-1,1]:
		var x = ear_x * side
		parts.append(Shapes.lump(Vector3(x,1.599,-.021),Vector3(.025,.052,.031),Color(1,.90,.84),side*.17))
		parts.append(Shapes.lump(Vector3(x+side*.006,1.602,-.010),Vector3(.008,.028,.014),Color(.77,.63,.57),side*.18))
	meshes[key] = Shapes.merge(parts,false)
	return meshes[key]

static func profile_at(y: float, feminine: bool, identity: int) -> Vector4:
	var high = 1
	while high < PROFILE.size() - 1 and y > PROFILE[high].x:
		high += 1
	var lower: Vector4 = PROFILE[high - 1]
	var upper: Vector4 = PROFILE[high]
	var weight = clampf(inverse_lerp(lower.x, upper.x, y), 0, 1)
	var previous: Vector4 = PROFILE[maxi(0,high-2)]
	var next: Vector4 = PROFILE[mini(PROFILE.size()-1,high+1)]
	var interval = upper.x-lower.x
	var lower_tangent = (upper-previous)*(interval/(upper.x-previous.x))
	var upper_tangent = (next-lower)*(interval/(next.x-lower.x))
	var squared = weight*weight
	var cubed = squared*weight
	var ring = lower*(2*cubed-3*squared+1) + upper*(-2*cubed+3*squared)
	ring += lower_tangent*(cubed-2*squared+weight) + upper_tangent*(cubed-squared)
	var jaw = exp(-pow((y-1.530)/.046,2.0))
	ring.y *= (1.0 - (.024 + .070*jaw if feminine else 0.0)) * (1.0 + (identity-1.5)*.022)
	ring.z += (.003 if feminine else 0.0) * exp(-pow((y-1.652)/.026,2.0))
	return ring

static func relief(x: float, y: float, center_x: float, center_y: float, dx: float, dy: float) -> float:
	return exp(-pow((x-center_x)/dx,2.0)-pow((y-center_y)/dy,2.0))

static func hair(feminine: bool, style: int) -> Mesh:
	var key = "hair_%d_%d" % [int(feminine),style]
	if meshes.has(key):
		return meshes[key]
	var style_index = posmod(style,4)
	var long_hair = feminine and style_index in [0,3]
	var long_cut = .161 if style_index==3 else .115
	var rows = 31
	var sides = 72
	var points = PackedVector3Array()
	var colors = PackedColorArray()
	for row in range(rows):
		var t = float(row)/(rows-1)
		for column in range(sides):
			var a = TAU*float(column)/sides
			var turn = cos(a)
			var line = 1.601 if not feminine and style_index==0 else 1.577
			line += (.072 if not feminine and style_index==2 else .103) * smoothstep(.18,.93,turn)
			line += sin(a*2.0+style_index*.67-.40)*.011*smoothstep(.36,.98,turn)
			if not feminine:
				line += .032 * (1.0-smoothstep(.12,.82,turn))
				line -= .015*exp(-pow((absf(wrapf(a,-PI,PI))-1.16)/.12,2.0))
			line += .0014*sin(39*a+.7)+.001*sin(23*a)
			if long_hair:
				line -= long_cut*(1.0-smoothstep(.30,.76,turn))
				line += (.009*sin(5*a+.5)+.004*cos(11*a))*(1.0-smoothstep(.25,.77,turn))
			elif not feminine:
				line -= .019*maxf(0,-turn)
			var y = lerpf(line,1.749,t)
			var section = profile_at(clampf(y-.009*smoothstep(1.62,1.71,y),1.586,1.738),feminine,style_index)
			var sweep = a+t*.84+.17*sin(a+t*PI)
			var ridge = .0023*sin(15*sweep)+.0013*sin(30*sweep+.5)
			var padding = (.0085 + ridge*.64 + .0045*sin(PI*t)) * (1.0-smoothstep(.86,1.0,t))
			var curtain = maxf(0.0,1.570-y)
			var width = section.y + padding + curtain*.13
			var x = sin(a)*width
			var cap_width = profile_at(1.73,feminine,style_index).y
			x *= 1.0-.92*smoothstep(.94,1.0,t)
			x += .010*sin(t*5)*curtain/maxf(.05,cap_width)
			var radius = absf(section.w+.015) if turn<0 else section.z+.015
			var arc = pow(turn,.68) if turn>0 else turn
			var z = -.015 + arc*(radius+padding) - curtain*.20
			z = lerpf(z,-.022,.94*smoothstep(.91,1.0,t))
			var tint = .87+.065*sin(11*a+t*7.5)+.033*sin(23*a+t*12)
			var crown = sin(PI*t)*smoothstep(.35,.85,turn)
			if not feminine:
				y += crown*(.009+.006*sin(a))
				x += .009*crown
			var lock = .89+.09*sin(30*sweep+.5)
			points.append(Vector3(x,y,z))
			colors.append(Color(tint*lock,tint*lock*.97,tint*lock*.94))
	var shell = grid(points,colors,rows,sides)
	var parts = [[shell,Transform3D.IDENTITY,Color.WHITE]]
	if feminine and style_index==1:
		parts.append(Shapes.lump(Vector3(0,1.675,-.113),Vector3(.082,.073,.062),Color(.88,.87,.86)))
	if feminine and style_index==2:
		var tail = Shapes.loft([
			Vector4(1.337,.007,.009,-.146),Vector4(1.395,.024,.024,-.160),
			Vector4(1.507,.034,.031,-.170),Vector4(1.58,.033,.028,-.152),
			Vector4(1.635,.023,.027,-.124),Vector4(1.660,.016,.018,-.105),
		],14)
		parts.append([tail,Transform3D.IDENTITY,Color(.86,.85,.84)])
	meshes[key] = Shapes.merge(parts,true)
	return meshes[key]

static func grid(points: PackedVector3Array, colors: PackedColorArray, rows: int, sides: int) -> Mesh:
	var normals = PackedVector3Array()
	var indices = PackedInt32Array()
	for row in range(rows):
		for column in range(sides):
			var i = row*sides+column
			var next = (column+1)%sides
			var across = points[row*sides+next]-points[row*sides+posmod(column-1,sides)]
			var up = points[mini(row+1,rows-1)*sides+column]-points[maxi(row-1,0)*sides+column]
			var normal = across.cross(up).normalized()
			normals.append(normal)
			if row<rows-1:
				indices.append_array([i,i+sides,row*sides+next,row*sides+next,i+sides,(row+1)*sides+next])
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
