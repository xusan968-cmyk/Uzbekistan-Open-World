extends RefCounted
# Continuous skin across the neck/jaw and elbows/wrists. Uses the existing rig.
const Portrait = preload("res://game_hero_head.gd")
const Shapes = preload("res://game_human_shapes.gd")
const Base = preload("res://game_human_head.gd")
const CHEST = 7
const FOREARM_R = 8
const FOREARM_L = 9
const HEAD = 10
static var body: ArrayMesh
static var cloth_cache: Dictionary = {}

static func neck_ring(y: float) -> Vector4:
	var rings = [Vector4(1.35,.079,.055,-.078),Vector4(1.385,.064,.040,-.074),
		Vector4(1.425,.049,.031,-.069),Vector4(1.465,.042,.027,-.067),
		Vector4(1.49,.040,.029,-.066),Vector4(1.507,.044,.049,-.069),
		Portrait.profile_at(1.53,false,Portrait.BAKHTIYOR)]
	var hi = 1
	while hi<rings.size()-1 and y>rings[hi].x: hi += 1
	var a: Vector4 = rings[hi-1]
	var b: Vector4 = rings[hi]
	var before: Vector4 = rings[maxi(0,hi-2)]
	var after: Vector4 = rings[mini(rings.size()-1,hi+1)]
	var t = clampf(inverse_lerp(a.x,b.x,y),0,1)
	var m0 = (b-before)*((b.x-a.x)/(b.x-before.x))
	var m1 = (after-a)*((b.x-a.x)/(after.x-a.x))
	return a*(2*t*t*t-3*t*t+1)+m0*(t*t*t-2*t*t+t)+b*(-2*t*t*t+3*t*t)+m1*(t*t*t-t*t)

static func head_neck() -> Mesh:
	var points = PackedVector3Array()
	var colors = PackedColorArray()
	var rows = 65
	var sides = 48
	for row in rows:
		var y = lerpf(1.35,1.741,float(row)/(rows-1))
		var ring = neck_ring(y) if y<1.53 else Portrait.profile_at(y,false,Portrait.BAKHTIYOR)
		for col in sides:
			var a = TAU*col/sides
			var x = sin(a)*ring.y
			var arc = pow(maxf(0,cos(a)),.83)
			var z = lerpf(-.015,ring.z,arc) if cos(a)>=0 else lerpf(-.015,ring.w,-cos(a))
			if cos(a)>=0 and y>=1.53: z = Portrait.front(x,y,false,Portrait.BAKHTIYOR)
			# The ears grow out of the head surface instead of separate spheres.
			var ear = exp(-pow((y-1.601)/.022,2))*exp(-pow(cos(a)/.16,2))
			x += signf(x)*.006*ear
			points.append(Vector3(x,y,z))
			colors.append(Color.WHITE)
	return Base.grid(points,colors,rows,sides)

static func arm(side: int) -> Mesh:
	var sections = [Vector4(-.517,.025,.019,.025),Vector4(-.501,.033,.022,.022),
		Vector4(-.473,.034,.025,.014),Vector4(-.450,.031,.026,.008),
		Vector4(-.426,.027,.028,.003),Vector4(-.402,.030,.031,.002),
		Vector4(-.356,.037,.036,-.001),Vector4(-.307,.044,.041,-.004),
		Vector4(-.267,.047,.043,-.003),Vector4(-.233,.043,.041,0),
		Vector4(-.204,.044,.041,0),Vector4(-.151,.048,.045,-.004),
		Vector4(-.105,.051,.048,-.005)]
	var dense = []
	for i in sections.size()-1:
		for j in 3:
			var a: Vector4 = sections[i]
			var b: Vector4 = sections[i+1]
			dense.append(a.lerp(b,float(j)/3))
	dense.append(sections[-1])
	var parts = [[Shapes.loft(dense,24),Transform3D.IDENTITY,Color.WHITE]]
	for digit in 4:
		var x = (-.0145+digit*.0094)*side*1.64
		var length: float = [.038,.043,.040,.032][digit]*1.54
		parts.append(Shapes.lump(Vector3(x,-.492-length*.27,.027+digit*.002),Vector3(.0148,length,.0155),Color.WHITE,side*(digit-1.5)*.04))
	parts.append(Shapes.lump(Vector3(side*.034,-.461,.027),Vector3(.024,.069,.023),Color.WHITE,-side*.42))
	return Shapes.merge(parts,false)

static func mesh() -> ArrayMesh:
	if body!=null: return body
	var parts = [[head_neck(),Transform3D.IDENTITY,Color.WHITE]]
	for side in [-1,1]: parts.append([arm(side),Transform3D(Basis.IDENTITY,Vector3(side*.220,1.352,0)),Color.WHITE])
	var merged = Shapes.merge(parts,true)
	var arrays = merged.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones = PackedInt32Array()
	var weights = PackedFloat32Array()
	var head_vertices = parts[0][0].surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()
	for i in vertices.size():
		var p = vertices[i]
		if i<head_vertices:
			var head_weight = smoothstep(1.395,1.53,p.y)
			bones.append_array([CHEST,HEAD,0,0])
			weights.append_array([1-head_weight,head_weight,0,0])
		else:
			var elbow_weight = 1-smoothstep(1.080,1.180,p.y)
			bones.append_array([1 if p.x<0 else 4,FOREARM_R if p.x<0 else FOREARM_L,0,0])
			weights.append_array([1-elbow_weight,elbow_weight,0,0])
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	body = ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return body

static func smooth_cloth(source: Mesh) -> ArrayMesh:
	var key = source.get_instance_id()
	if cloth_cache.has(key): return cloth_cache[key]
	var arrays = source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var sums: Dictionary = {}
	for i in points.size():
		var position = Vector3i((points[i]*100000).round())
		sums[position] = sums.get(position,Vector3.ZERO)+normals[i]
	for i in points.size(): normals[i] = sums[Vector3i((points[i]*100000).round())].normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	cloth_cache[key] = mesh
	cloth_cache[mesh.get_instance_id()] = mesh
	return mesh
