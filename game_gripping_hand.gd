extends RefCounted
## Connected hand surfaces, prepared offline. Y follows the palm, X faces the grip.
## No procedural fingers, skinning or remeshing is performed at runtime.
static var meshes: Dictionary={}
static func mesh(right: bool,long_gun=false,fists=false) -> Mesh:
	if meshes.is_empty():
		var source=(load("res://assets/first_person/hands.glb") as PackedScene).instantiate()
		for part in source.find_children("*","MeshInstance3D",true,false):meshes[part.name]=part.mesh
		source.free()
	var kind=("Fist_R" if right else "Fist_L") if fists else ("Trigger_R" if right else ("Foreend_L" if long_gun else "Support_L"))
	return meshes[kind]
