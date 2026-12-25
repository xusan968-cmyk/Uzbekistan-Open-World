extends RefCounted
## A temporary hand material on the native skin, without overlapping hand shells.
static var meshes: Dictionary={}
static var finish: StandardMaterial3D
static func material() -> StandardMaterial3D:
	if finish==null:
		finish=StandardMaterial3D.new();finish.vertex_color_use_as_albedo=true;finish.roughness=.86
	return finish

static func native(source: MeshInstance3D,rig: Skeleton3D) -> MeshInstance3D:
	var key=[source.mesh.get_instance_id(),source.skin.get_instance_id()]
	if not meshes.has(key):
		var arrays=source.mesh.surface_get_arrays(0);var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array=arrays[Mesh.ARRAY_BONES];var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
		var stride=bones.size()/points.size();var names=[];var wrists: Array[Vector3]=[]
		for i in source.skin.get_bind_count():names.append(str(source.skin.get_bind_name(i)))
		for side in ["R","L"]:
			var bind=names.find("Wrist."+side);wrists.append(source.skin.get_bind_pose(bind).affine_inverse().origin)
		var groups=PackedInt32Array();var lengths=[0.0,0.0]
		for i in points.size():
			var hand=[0.0,0.0]
			for j in stride:
				var k=i*stride+j;var name: String=names[bones[k]]
				if "Wrist" in name or name.begins_with("Index") or name.begins_with("Middle") or name.begins_with("Ring") or name.begins_with("Pinky") or name.begins_with("Thumb"):
					hand[0 if name.ends_with(".R") else 1]+=weights[k]
			var group=0 if hand[0]>.25 else (1 if hand[1]>.25 else -1);groups.append(group)
			if group>=0:lengths[group]=maxf(lengths[group],points[i].distance_to(wrists[group]))
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX];var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		for i in range(0,indices.size(),3):
			var side=groups[indices[i]]
			if side<0 or groups[indices[i+1]]!=side or groups[indices[i+2]]!=side:continue
			var centre=(points[indices[i]]+points[indices[i+1]]+points[indices[i+2]])/3
			var kind=5.0 if centre.distance_to(wrists[side])<lengths[side]*.24 else 4.0
			for vertex in indices.slice(i,i+3):uv[vertex].x=kind
		arrays[Mesh.ARRAY_TEX_UV]=uv
		var mesh=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);meshes[key]=mesh
	var glove=MeshInstance3D.new();glove.name="FootballGlove";glove.mesh=meshes[key];glove.skin=source.skin;glove.transform=source.transform
	source.get_parent().add_child(glove);glove.skeleton=glove.get_path_to(rig);glove.material_override=source.material_override
	# Replace the top surface rather than drawing over its fingers: identical
	# skinning, one draw surface, no cracks or depth fighting at the finger joints.
	glove.cast_shadow=source.cast_shadow;source.hide();return glove

static func legacy(right: bool,female: bool) -> MeshInstance3D:
	var key=[right,female]
	if not meshes.has(key):
		var shape=preload("res://game_human_shapes.gd")
		var cuff=CylinderMesh.new();cuff.top_radius=.031;cuff.bottom_radius=.034;cuff.height=.036;cuff.radial_segments=10
		meshes[key]=shape.merge([[shape.hand(female,-1 if right else 1),Transform3D(Basis.from_scale(Vector3.ONE*1.09),Vector3.ZERO),Color("e9eadc")],[cuff,Transform3D(Basis.IDENTITY,Vector3(0,.020,0)),Color("273846")]],true)
	var glove=MeshInstance3D.new();glove.name="FootballGlove";glove.mesh=meshes[key];glove.material_override=material();glove.position.y=-.200
	glove.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;return glove
