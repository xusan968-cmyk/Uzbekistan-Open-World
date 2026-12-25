extends RefCounted

const Gait = preload("res://game_human_motion.gd")
const Shapes = preload("res://game_human_shapes.gd")
const PATH = "res://assets/characters/%s_clothes.glb"
static var profiles: Dictionary = {}
static var trouser_fits: Dictionary = {}
static var bare_leg_meshes: Dictionary = {}

static func bare_legs(feminine: bool, height: float) -> ArrayMesh:
	var key = [feminine,height]
	if bare_leg_meshes.has(key):
		return bare_leg_meshes[key]
	var profile = [
		Vector4(.095,.035,.037,-.004),Vector4(.177,.038,.039,-.010),
		Vector4(.277,.046,.045,-.020),Vector4(.394,.041,.048,-.007),
		Vector4(.483,.043,.049,.013),Vector4(.549,.048,.051,.014),
		Vector4(.680,.060,.060,.003),
	]
	var sections: Array[Vector4] = [profile[0]]
	for i in range(1,profile.size()):
		if profile[i].x>=height:
			var a: Vector4 = profile[i-1]
			var b: Vector4 = profile[i]
			sections.append(a.lerp(b,inverse_lerp(a.x,b.x,height)))
			break
		sections.append(profile[i])
	if feminine:
		for i in range(sections.size()):
			sections[i] *= Vector4(1,.94,.98,1)
	var leg = Shapes.loft(sections,16)
	var spread = .099 if feminine else .095
	var pair = Shapes.merge([
		[leg,Transform3D(Basis.IDENTITY,Vector3.LEFT*spread),Color.WHITE],
		[leg,Transform3D(Basis.IDENTITY,Vector3.RIGHT*spread),Color.WHITE],
	],false)
	bare_leg_meshes[key] = skin_mesh(pair,false,feminine)
	return bare_leg_meshes[key]

static func meshes(feminine: bool) -> Array[ArrayMesh]:
	if profiles.has(feminine):
		return profiles[feminine]
	var path = PATH % ("woman" if feminine else "man")
	var source: Node
	if ResourceLoader.exists(path):
		source = load(path).instantiate()
	else:
		var document = GLTFDocument.new()
		var state = GLTFState.new()
		if document.append_from_file(path,state) == OK:
			source = document.generate_scene(state)
	var pieces: Array[ArrayMesh] = []
	if source == null:
		push_error("Missing character clothes: " + path)
		return pieces
	for garment in ["Shirt","Trousers"]:
		var part = source.find_child(garment,true,false) as MeshInstance3D
		if part == null:
			push_error("Missing garment " + garment + " in " + path)
			source.free()
			pieces.clear()
			return pieces
		pieces.append(skin_mesh(part.mesh,garment=="Shirt",feminine))
	source.free()
	profiles[feminine] = pieces
	return pieces

static func trouser_fit(feminine: bool,kind: int) -> ArrayMesh:
	var base = meshes(feminine)[1]
	if kind==0:
		return base
	var key = [feminine,kind]
	if trouser_fits.has(key):
		return trouser_fits[key]
	var arrays = base.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in range(vertices.size()):
		var point = vertices[i]
		var leg_center = -.098 if point.x<0 else .098
		var width: float = [1.0,1.12,.93,1.16,1.07,.82,1.30,1.23][kind]
		var drape = 1.0+(width-1.0)*(1.0-smoothstep(.59,.78,point.y))
		point.x = leg_center+(point.x-leg_center)*drape
		if kind==3:
			var pocket = smoothstep(.142,.168,absf(point.x))*smoothstep(.53,.56,point.y)*(1.0-smoothstep(.68,.71,point.y))
			point.x += signf(point.x)*.013*pocket
			colors[i] *= 1.0-pocket*.15
			colors[i].a = 1.0
		if kind==4 and point.y<.79:
			var crease = 1.0-smoothstep(.003,.023,absf(point.x-leg_center))
			point.z += maxf(0,point.z)*crease*.10
		if kind==5:
			var cuff = 1.0-smoothstep(.137,.174,point.y)
			var piping = smoothstep(.135,.158,absf(point.x))*smoothstep(.18,.3,point.y)
			colors[i] = colors[i].lerp(Color(.43,.48,.45),cuff)
			colors[i] = colors[i].lerp(Color(1.7,1.9,1.7),piping*.88)
		if kind in [6,7]:
			var hem = .591 if kind==6 else .499
			var band = 1.0-smoothstep(.125,.179,point.y)
			colors[i] = colors[i].lerp(Color(.66,.68,.72),band)
			point.y = lerpf(hem,.825,clampf(inverse_lerp(.097,.825,point.y),0,1)) if point.y<.825 else point.y
		vertices[i] = point
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var result = ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if kind in [6,7]:
		result = skin_mesh(result,false,feminine)
	trouser_fits[key] = result
	return result

static func skin_mesh(geometry: Mesh, is_shirt: bool, feminine: bool, is_skirt: bool = false) -> ArrayMesh:
	var arrays = geometry.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones = PackedInt32Array()
	var weights = PackedFloat32Array()
	for vertex in vertices:
		var side_index = 0 if vertex.x<0 else 3
		if is_shirt:
			var shoulder_x = .193 if feminine else .220
			var outer_seam = shoulder_x-.058
			var cuff = 1.0-smoothstep(1.14,1.28,vertex.y)
			var influence = smoothstep(outer_seam-.012*cuff,shoulder_x+.004-.018*cuff,absf(vertex.x))
			influence *= 1.0-smoothstep(1.322,1.413,vertex.y)
			if vertex.y<1.10:
				influence = 0.0
			var chest = smoothstep(.99,1.19,vertex.y)*(1.0-influence)
			bones.append_array([0,1+side_index,Gait.CHEST_BONE,0])
			weights.append_array([1.0-influence-chest,influence,chest,0])
		elif is_skirt:
			var hip_weight = .84*(1.0-smoothstep(.70,.95,vertex.y))
			var left = smoothstep(-.16,.16,vertex.x)
			var knee_weight = .45*hip_weight*(1.0-smoothstep(.24,.38,vertex.y))
			bones.append_array([0,2,5,3+side_index])
			weights.append_array([1.0-hip_weight,(hip_weight-knee_weight)*(1.0-left),(hip_weight-knee_weight)*left,knee_weight])
		else:
			var leg = 1.0-smoothstep(.735,.925,vertex.y)
			var knee = 1.0-smoothstep(.413,.522,vertex.y)
			bones.append_array([0,2+side_index,3+side_index,0])
			weights.append_array([1.0-leg,leg*(1.0-knee),leg*knee,0])
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
