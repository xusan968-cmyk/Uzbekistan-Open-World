extends RefCounted

static var geometry: Dictionary = {}
static var oval: SphereMesh

static func upper_arm(feminine: bool) -> Mesh:
	var key = "upper_arm_%s" % feminine
	if not geometry.has(key):
		var width = .88 if feminine else 1.0
		geometry[key] = loft([
			Vector4(-.233,.037*width,.038*width,0),
			Vector4(-.193,.044*width,.045*width,0),
			Vector4(-.142,.046*width,.047*width,-.005),
			Vector4(-.105,.052*width,.048*width,-.009),
		],16)
	return geometry[key]

static func forearm(feminine: bool) -> Mesh:
	var key = "forearm_%s" % feminine
	if not geometry.has(key):
		var scale = .87 if feminine else 1.0
		geometry[key] = loft([
			Vector4(-.211,.026*scale,.029*scale,.005),
			Vector4(-.166,.031*scale,.032*scale,.003),
			Vector4(-.112,.038*scale,.038*scale,-.001),
			Vector4(-.059,.046*scale,.043*scale,-.003),
			Vector4(-.015,.048*scale,.044*scale,-.004),
			Vector4(.030,.043*scale,.041*scale,-.001),
		],16)
	return geometry[key]

static func hand(feminine: bool, side: int) -> Mesh:
	var key = "hand_%s_%d" % [feminine,side]
	if geometry.has(key):
		return geometry[key]
	var scale = .89 if feminine else 1.0
	var palm = loft([
		Vector4(-.055,.015*scale,.014,.014),Vector4(-.041,.019*scale,.019,.009),
		Vector4(-.015,.022*scale,.021,.003),Vector4(.014,.021*scale,.025,.002),
	],14)
	var parts = [[palm,Transform3D.IDENTITY,Color.WHITE]]
	for digit in range(4):
		var x = (-.0145 + digit*.0094)*side*scale
		var length = [.038,.043,.040,.032][digit]
		var curl = .019+digit*.002
		parts.append(lump(Vector3(x,-.045-length*.27,curl),Vector3(.009*scale,length,.012),Color.WHITE,side*(digit-1.5)*.04))
	parts.append(lump(Vector3(side*.021*scale,-.023,.027),Vector3(.015*scale,.045,.018),Color.WHITE,-side*.42))
	var proportions = Transform3D(Basis.IDENTITY.scaled(Vector3(1.64,1.54,1.29)),Vector3.ZERO)
	for part in parts:
		part[1] = proportions*part[1]
	geometry[key] = merge(parts,false)
	return geometry[key]

static func shoe(feminine: bool, kind: int = 0) -> Mesh:
	var key = "shoe_%s_%d" % [feminine,kind]
	if geometry.has(key):
		return geometry[key]
	var width = .90 if feminine else 1.0
	var ankle: float = [-.334,-.352,-.305,-.343][kind]
	var raised_heel: float = [0.0,-.004,.005,.010][kind]
	var upper = loft([
		Vector4(-.454,.057*width,.121,.056),
		Vector4(-.423,.054*width,.122,.056),
		Vector4(-.397,.050*width,.104,.044),
		Vector4(-.365,.046*width,.064,.010),
		Vector4(ankle,.041*width,.052,-.002),
	],18)
	var sole = loft([
		Vector4(-.469,.055*width,.119,.056),
		Vector4(-.462,.061*width,.125,.056),
		Vector4(-.444+raised_heel,.060*width,.123,.056),
	],18)
	var parts = [[upper,Transform3D.IDENTITY,Color(.30,.34,.39)],[sole,Transform3D.IDENTITY,Color(.58,.58,.55)]]
	if kind in [1,2]:
		parts.append(lump(Vector3(0,-.430,.146),Vector3(.077*width,.037,.074),Color(.77,.78,.75)))
	if kind==3:
		parts.append(lump(Vector3(0,-.429,-.027),Vector3(.101*width,.037,.082),Color(.70,.73,.68)))
	for i in range(3):
		parts.append(lump(Vector3(0,-.395+i*.009,.086-i*.017),Vector3(.053*width,.009,.013),Color(.69,.68,.64)))
	geometry[key] = merge(parts,true)
	return geometry[key]

static func cap() -> Mesh:
	if not geometry.has("cap"):
		geometry["cap"] = loft([
			Vector4(1.672,.095,.105,-.012),Vector4(1.707,.092,.108,-.014),
			Vector4(1.744,.077,.096,-.018),Vector4(1.774,.043,.050,-.023),
			Vector4(1.782,.010,.013,-.026),
		],22)
	return geometry["cap"]

static func headwear(kind: int) -> Mesh:
	if kind==1:
		return cap()
	var key = "hat_%d" % kind
	if not geometry.has(key):
		if kind==2:
			geometry[key] = loft([
				Vector4(1.656,.089,.096,-.014),Vector4(1.675,.097,.103,-.015),
				Vector4(1.691,.097,.103,-.016),Vector4(1.700,.092,.100,-.018),
				Vector4(1.745,.077,.083,-.021),Vector4(1.771,.040,.045,-.027),
				Vector4(1.777,.012,.016,-.030),
			],30)
		else:
			geometry[key] = loft([
				Vector4(1.644,.132,.143,-.015),Vector4(1.651,.135,.145,-.015),
				Vector4(1.677,.104,.113,-.016),Vector4(1.693,.099,.104,-.018),
				Vector4(1.748,.090,.096,-.022),Vector4(1.760,.080,.088,-.025),
			],32)
	return geometry[key]

static func shared_sphere() -> SphereMesh:
	if oval==null:
		oval = SphereMesh.new()
		oval.radial_segments = 12
		oval.rings = 6
	return oval

static func lump(where: Vector3, size: Vector3, color: Color, lean: float = 0.0) -> Array:
	return [shared_sphere(),Transform3D(Basis(Vector3.FORWARD,lean)*Basis.IDENTITY.scaled(size),where),color]

# Each section gives height, the two radii, and forward offset.
static func loft(sections: Array, sides: int) -> ArrayMesh:
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var indices = PackedInt32Array()
	for i in range(sections.size()):
		var section: Vector4 = sections[i]
		var before: Vector4 = sections[maxi(0,i-1)]
		var after: Vector4 = sections[mini(sections.size()-1,i+1)]
		for side in range(sides):
			var angle = TAU*side/sides
			var x = cos(angle)
			var z = sin(angle)
			vertices.append(Vector3(x*section.y,section.x,z*section.z+section.w))
			var tangent = Vector3(-z*section.y,0,x*section.z)
			var rising = Vector3(x*(after.y-before.y),after.x-before.x,z*(after.z-before.z)+after.w-before.w)
			normals.append(rising.cross(tangent).normalized())
			if i+1<sections.size():
				var a = i*sides+side
				var b = i*sides+(side+1)%sides
				indices.append_array([a,b,a+sides,b,b+sides,a+sides])
	for is_top in [false,true]:
		var ring_index = sections.size()-1 if is_top else 0
		var section: Vector4 = sections[ring_index]
		var normal = Vector3.UP if is_top else Vector3.DOWN
		var center = vertices.size()
		vertices.append(Vector3(0,section.x,section.w))
		normals.append(normal)
		for side in range(sides):
			vertices.append(vertices[ring_index*sides+side])
			normals.append(normal)
			var a = center+1+side
			var b = center+1+(side+1)%sides
			indices.append_array([center,a,b] if is_top else [center,b,a])
	return from_arrays(vertices,normals,indices)

static func merge(parts: Array, colored: bool) -> ArrayMesh:
	var points = PackedVector3Array()
	var normals = PackedVector3Array()
	var indices = PackedInt32Array()
	var colors = PackedColorArray()
	for part in parts:
		var geometry_part: Mesh = part[0]
		var pose: Transform3D = part[1]
		var tint: Color = part[2]
		var arrays = geometry_part.surface_get_arrays(0)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var local_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var local_colors = arrays[Mesh.ARRAY_COLOR]
		var local_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var normal_basis = pose.basis.inverse().transposed()
		var offset = points.size()
		for i in range(positions.size()):
			points.append(pose*positions[i])
			normals.append((normal_basis*local_normals[i]).normalized())
			if colored:
				colors.append(tint if local_colors==null else local_colors[i]*tint)
		for i in local_indices:
			indices.append(i+offset)
	return from_arrays(points,normals,indices,colors)

static func from_arrays(points: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, colors: PackedColorArray = PackedColorArray()) -> ArrayMesh:
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	var result = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result
