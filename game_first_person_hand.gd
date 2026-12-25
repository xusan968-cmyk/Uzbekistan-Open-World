extends RefCounted
const Shapes=preload("res://game_human_shapes.gd")
static var cache: Dictionary={}

static func mesh(side: int) -> Mesh:
	if cache.has(side): return cache[side]
	var parts: Array=[]
	parts.append(Shapes.lump(Vector3(side*.028,-.018,.018),Vector3(.042,.083,.035),Color.WHITE))
	for digit in 4:
		var y=.015-digit*.019
		var points=[Vector3(side*.029,y,.019),Vector3(side*.043,y,-.004),Vector3(side*.024,y,-.031),Vector3(-side*.006,y,-.032)]
		for joint in 3: parts.append(link(points[joint],points[joint+1],.0085 if digit<3 else .0075))
	var thumb=[Vector3(side*.029,.019,.012),Vector3(side*.006,.030,-.001),Vector3(-side*.020,.016,-.011)]
	for joint in 2: parts.append(link(thumb[joint],thumb[joint+1],.010))
	cache[side]=Shapes.merge(parts,false)
	return cache[side]

static func link(a: Vector3,b: Vector3,radius: float) -> Array:
	var mesh=CapsuleMesh.new(); mesh.radius=radius; mesh.height=a.distance_to(b)+radius*2
	mesh.radial_segments=10; mesh.rings=3
	return [mesh,Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*.5),Color.WHITE]
