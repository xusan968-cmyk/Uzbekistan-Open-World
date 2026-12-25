extends RefCounted
static var offsets: Dictionary={}
static var samples: Dictionary={}
static func sole(avatar: Node3D) -> float:
	var mesh=avatar.body_mesh;var arrays=mesh.mesh.surface_get_arrays(0);var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array=arrays[Mesh.ARRAY_BONES];var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
	var skin: Skin=mesh.skin;var transforms: Array[Transform3D]=[]
	var rig=avatar.relative_to_avatar(avatar.skeleton)
	for i in skin.get_bind_count():
		var id=avatar.skeleton.find_bone(skin.get_bind_name(i)) if not skin.get_bind_name(i).is_empty() else skin.get_bind_bone(i)
		transforms.append(rig*avatar.skeleton.get_bone_global_pose(id)*skin.get_bind_pose(i))
	var result=INF;var count=bones.size()/points.size()
	for i in points.size():
		var point=Vector3.ZERO
		for j in count:
			var k=i*count+j
			if weights[k]>0:point+=(transforms[bones[k]]*points[i])*weights[k]
		result=minf(result,point.y)
	return result
static func foot_height(avatar: Node3D) -> float:
	var rig=avatar.relative_to_avatar(avatar.skeleton)
	if not samples.has(avatar.model_id):
		var mesh=avatar.body_mesh;var arrays=mesh.mesh.surface_get_arrays(0);var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array=arrays[Mesh.ARRAY_BONES];var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS];var skin: Skin=mesh.skin
		var names=[];var transforms: Array[Transform3D]=[]
		for i in skin.get_bind_count():
			var id=avatar.skeleton.find_bone(skin.get_bind_name(i)) if not skin.get_bind_name(i).is_empty() else skin.get_bind_bone(i)
			names.append(avatar.skeleton.get_bone_name(id));transforms.append(avatar.skeleton.get_bone_global_pose(id)*skin.get_bind_pose(i))
		var result=[];var count=bones.size()/points.size()
		for side in ["R","L"]:
			var foot=avatar.skeleton.find_bone("Foot."+side);var inverse=avatar.skeleton.get_bone_global_pose(foot).affine_inverse();var candidates: Array[Vector3]=[]
			for i in points.size():
				var point=Vector3.ZERO;var foot_weight=0.0
				for j in count:
					var k=i*count+j
					if weights[k]<=0:continue
					point+=(transforms[bones[k]]*points[i])*weights[k]
					if names[bones[k]] in ["Foot."+side,"Toe."+side]:foot_weight+=weights[k]
				if foot_weight>.65:candidates.append(inverse*point)
			var probes: Array[Vector3]=[]
			for x in [-1,1]:
				for y in [-1,1]:
					for z in [-1,1]:
						var direction=Vector3(x,y,z);var best=-INF;var selected=Vector3.ZERO
						for point in candidates:
							if point.dot(direction)>best:best=point.dot(direction);selected=point
						probes.append(selected)
			result.append({"bone":foot,"points":probes})
		samples[avatar.model_id]=result
	var lowest=INF
	for side in samples[avatar.model_id]:
		var transform=rig*avatar.skeleton.get_bone_global_pose(side.bone)
		for point in side.points:lowest=minf(lowest,(transform*point).y)
	return lowest

static func correction(avatar: Node3D) -> float:
	return clampf(.018-foot_height(avatar),-.15,.30)
