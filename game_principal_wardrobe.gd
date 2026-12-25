extends RefCounted
const PALETTE=preload("res://game_principal_palette.gdshader")
static var models: Dictionary={}
static var meshes: Dictionary={}
static var materials: Dictionary={}
static var fitted: Dictionary={}

static func source(id: String) -> Dictionary:
	if not models.has(id):
		var instance=load("res://assets/hero_wardrobe/"+id+".glb").instantiate()
		var mesh=instance.find_children("*","MeshInstance3D",true,false)[0]
		var rig=instance.find_children("*","Skeleton3D",true,false)[0]
		var skin=mesh.skin.duplicate()
		for i in skin.get_bind_count():
			if skin.get_bind_name(i).is_empty() and skin.get_bind_bone(i)>=0: skin.set_bind_name(i,rig.get_bone_name(skin.get_bind_bone(i)))
		models[id]={"mesh":mesh.mesh,"skin":skin}
		instance.free()
	return models[id]

static func piece(id: String,region: int) -> Mesh:
	var key=[id,region]
	if not meshes.has(key):
		var arrays=source(id).mesh.surface_get_arrays(0)
		var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		var original: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var chosen=PackedInt32Array()
		for i in range(0,original.size(),3):
			if roundi(1.0-uv[original[i]].y)==region: chosen.append_array(original.slice(i,i+3))
		var result=ArrayMesh.new()
		if not chosen.is_empty(): arrays[Mesh.ARRAY_INDEX]=chosen; result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		meshes[key]=result
	return meshes[key]

static func fit(id: String,region: int,target_id: String,rig: Skeleton3D) -> Dictionary:
	if id==target_id:return {"mesh":piece(id,region),"skin":source(id).skin}
	var key=[id,region,target_id]
	if not fitted.has(key):
		var original=source(id).skin
		var skin=Skin.new();skin.set_bind_count(original.get_bind_count())
		var transforms: Array[Transform3D]=[]
		var normal_transforms: Array[Basis]=[]
		for i in original.get_bind_count():
			var name=original.get_bind_name(i);var bone=rig.find_bone(name)
			if bone<0:bone=0;name=rig.get_bone_name(0)
			var rest=rig.get_bone_global_rest(bone)
			transforms.append(rest*original.get_bind_pose(i))
			normal_transforms.append(transforms[-1].basis.inverse().transposed())
			skin.set_bind_name(i,name);skin.set_bind_pose(i,rest.affine_inverse())
		var arrays=piece(id,region).surface_get_arrays(0)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array=arrays[Mesh.ARRAY_BONES];var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
		var stride=bones.size()/vertices.size()
		for i in vertices.size():
			var point=Vector3.ZERO;var normal=Vector3.ZERO
			for j in stride:
				var k=i*stride+j
				if weights[k]<=0:continue
				var transform=transforms[bones[k]]
				point+=(transform*vertices[i])*weights[k]
				normal+=normal_transforms[bones[k]]*normals[i]*weights[k]
			vertices[i]=point;normals[i]=normal.normalized()
		arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals
		var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		fitted[key]={"mesh":mesh,"skin":skin}
	return fitted[key]

static func material(color: Color,skin: Color,original_cloth=false) -> ShaderMaterial:
	var key=[color,skin,original_cloth]
	if not materials.has(key):
		var result=ShaderMaterial.new(); result.shader=PALETTE
		result.set_shader_parameter("cloth",color); result.set_shader_parameter("skin",skin); result.set_shader_parameter("hair",Color("29231f"))
		result.set_shader_parameter("original_cloth",original_cloth)
		materials[key]=result
	return materials[key]
