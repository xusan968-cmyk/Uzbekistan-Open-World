extends Node3D
static var pieces: Dictionary={}
static var band_mesh: ArrayMesh
var body: Node3D
var right_mesh: MeshInstance3D
var left_mesh: MeshInstance3D
var signature: Array=[]
var hands: Array[MeshInstance3D]=[]
var reach: Array[float]=[]
var wrist_bridges: Array[MeshInstance3D]=[]
func install(avatar: Node3D) -> void:
	signature=[avatar.identity,avatar.outfit.duplicate(),avatar.colour_overrides.duplicate()]
	body=preload("res://game_principal_avatar.gd").new();body.role_hint=avatar.model_id;body.build(Color.WHITE,Color.WHITE,avatar.skin_color,false,avatar.feminine);add_child(body);body.dress(avatar.outfit);body.set_character_identity(avatar.identity)
	body.set_clothing_colours(avatar.colour_overrides)
	body.rotation.y=PI;body.position=Vector3(0,-1.52,.12)
	body.play("Idle_Gun_Pointing",0);body.animation.advance(0)
	var source=body.clothing[1]
	for side in ["R","L"]:
		var mesh=MeshInstance3D.new();source.get_parent().add_child(mesh);mesh.transform=source.transform;mesh.skeleton=mesh.get_path_to(body.skeleton);mesh.skin=source.skin;mesh.material_override=source.material_override;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.mesh=arm_mesh(source,side)
		if side=="R":right_mesh=mesh
		else:left_mesh=mesh
		var hand=MeshInstance3D.new();hand.mesh=preload("res://game_gripping_hand.gd").mesh(side=="R")
		var material=StandardMaterial3D.new();material.albedo_color=avatar.skin_color.darkened(.10);material.roughness=.85
		hand.material_override=material;hand.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(hand);hands.append(hand)
		var bridge=MeshInstance3D.new();var taper=CylinderMesh.new()
		taper.top_radius=.026;taper.bottom_radius=.019;taper.height=1;taper.radial_segments=12;taper.rings=3
		bridge.mesh=taper;bridge.material_override=material;bridge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(bridge);wrist_bridges.append(bridge)
		var band=MeshInstance3D.new()
		band.mesh=wrist_band()
		band.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bridge.add_child(band)
	for original in body.clothing:original.hide()
	for right in [true,false]:
		var upper=body.skeleton.get_bone_global_pose(body.mapped_bones[1 if right else 2]).origin
		var lower=body.skeleton.get_bone_global_pose(body.mapped_bones[5 if right else 6]).origin
		var wrist=body.skeleton.get_bone_global_pose(body.hand_bone if right else body.left_hand_bone).origin
		var rig=body.skeleton.global_basis
		reach.append((rig*(lower-upper)).length()+(rig*(wrist-lower)).length())
static func wrist_band() -> ArrayMesh:
	# Rounded woven cuff closes the different sleeve cuts on the eight skins.
	# Its parent has unit height scaled along the wrist-to-elbow axis.
	if band_mesh!=null:return band_mesh
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings=[Vector2(-.45,.018),Vector2(-.44,.028),Vector2(-.41,.034),Vector2(-.37,.035),Vector2(-.34,.035),Vector2(-.32,.035),Vector2(-.08,.038),Vector2(-.05,.0385),Vector2(-.02,.0385),Vector2(.01,.038),Vector2(.04,.029),Vector2(.01,.018)]
	for i in rings.size():
		var ring:Vector2=rings[i]
		for j in 16:
			var a=j*TAU/16.
			tool.set_color(Color("516171") if i in [3,7] else Color("20282f"))
			tool.add_vertex(Vector3(cos(a)*ring.y,ring.x,sin(a)*ring.y))
			if i==0:continue
			var p=i*16+j
			var q=i*16+(j+1)%16
			for index in [p-16,q,p,q,p-16,q-16]:tool.add_index(index)
	var cloth=StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo=true
	cloth.roughness=.9
	tool.set_material(cloth)
	tool.generate_normals()
	band_mesh=tool.commit()
	return band_mesh

static func arm_mesh(source: MeshInstance3D,side: String) -> ArrayMesh:
	var key=[source.mesh.get_instance_id(),side]
	if not pieces.has(key):
		var arrays=source.mesh.surface_get_arrays(0);var bones: PackedInt32Array=arrays[Mesh.ARRAY_BONES];var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS];var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var names=[]
		for i in source.skin.get_bind_count():names.append(source.skin.get_bind_name(i))
		var chosen=PackedInt32Array();var stride=bones.size()/arrays[Mesh.ARRAY_VERTEX].size()
		for i in range(0,indices.size(),3):
			var include=true
			for vertex in indices.slice(i,i+3):
				var arm=0.0
				var hand=0.0
				for j in stride:
					var n: String=names[bones[vertex*stride+j]]
					if n.ends_with("."+side) and not n.begins_with("Shoulder"):arm+=weights[vertex*stride+j] if "Arm" in n or "Wrist" in n or n.begins_with("Index") or n.begins_with("Middle") or n.begins_with("Ring") or n.begins_with("Pinky") or n.begins_with("Thumb") else 0.0
					if n.ends_with("."+side) and ("Wrist" in n or n.begins_with("Index") or n.begins_with("Middle") or n.begins_with("Ring") or n.begins_with("Pinky") or n.begins_with("Thumb")):hand+=weights[vertex*stride+j]
				if arm<.5 or hand>.45:include=false;break
			if include:chosen.append_array(indices.slice(i,i+3))
		# Average only coincident arm vertices. Preserve the sleeve/skin boundary.
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var positions:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
		var groups={}
		var vertices={}
		for v in chosen:
			if vertices.has(v):continue
			var key4=Vector4(positions[v].x,positions[v].y,positions[v].z,roundf(uv[v].x))
			vertices[v]=key4
			groups[key4]=groups.get(key4,Vector3.ZERO)+normals[v]
		for v in vertices:
			var normal:Vector3=groups[vertices[v]]
			if not normal.is_zero_approx():normals[v]=normal.normalized()
		arrays[Mesh.ARRAY_NORMAL]=normals
		arrays[Mesh.ARRAY_INDEX]=chosen;var result=ArrayMesh.new()
		if not chosen.is_empty():result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		pieces[key]=result
	return pieces[key]
func pose(right_at: Vector3,left_at: Vector3,show_left: bool,weapon_basis=Basis.IDENTITY,long_gun=false,fists=false,support_roll=0.0,slot=1,released=false,punch=0.0) -> void:
	var rig=body.relative_to_avatar(body.skeleton)
	body.skeleton.clear_bones_global_pose_override()
	body.skeleton.force_update_all_bone_transforms()
	# Native arms are short enough that their original third-person shoulders cannot
	# reach a view-model fore-end. Place the shoulders below the screen, then solve
	# the same two arm segments without stretching the skin or separating a wrist.
	for right in [true,false]:
		if not right and not show_left:continue
		# Pistol fingers stack vertically around its grip; the wrist points toward
		# the muzzle. The fore-end hand instead cups the rifle from below.
		var hand_basis=Basis(Vector3.LEFT,Vector3.FORWARD,Vector3.DOWN) if right else (Basis(Vector3.UP,Vector3.RIGHT,Vector3.FORWARD) if long_gun else Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP))
		if fists:
			var twist=maxf(0,punch) if right else minf(0,punch)
			hand_basis=Basis(Vector3.BACK,twist*1.24)*hand_basis
		elif right and slot==0:hand_basis=Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD)
		elif not right:hand_basis=Basis(Vector3.FORWARD,support_roll)*hand_basis
		hand_basis=weapon_basis*hand_basis
		var contact=right_at if right else left_at
		var center=Vector3(.025,.041,0)
		if not right and long_gun:center=Vector3(.033,.031,0)
		if slot==0:center=Vector3(.031,.035,0)
		if slot==8:center=Vector3(.052,.043,0)
		var wrist_at=contact-hand_basis*center
		# Keep the trimmed shoulder seam below the view, including long fore-ends.
		# Moving it toward the camera gives the natural-length arm room to reach;
		# moving it toward the hand exposes a floating, jagged upper-arm cut.
		var shoulder_at=Vector3(wrist_at.x+(.08 if right else -.10),minf(-.50,(wrist_at.z+.22)*.72-.08),wrist_at.z+.22)
		shoulder_at=shoulder_at.move_toward(wrist_at,maxf(0,shoulder_at.distance_to(wrist_at)-reach[0 if right else 1]*.94))
		var upper=body.mapped_bones[1 if right else 2]
		var shoulder=body.skeleton.get_bone_global_pose(upper)
		shoulder.origin=body.skeleton.to_local(get_parent().to_global(shoulder_at))
		body.skeleton.set_bone_global_pose_override(upper,shoulder,1,true)
		body.skeleton.force_update_all_bone_transforms()
		body.reach_hand(right,body.to_local(get_parent().to_global(wrist_at)),rig)
		var id=body.hand_bone if right else body.left_hand_bone
		var wrist=body.skeleton.get_bone_global_pose(id)
		var native_scale=wrist.basis.get_scale()
		wrist.basis=(body.skeleton.global_basis.inverse()*get_parent().global_basis*hand_basis).orthonormalized()*Basis.from_scale(native_scale)
		body.skeleton.set_bone_global_pose_override(id,wrist,1,true)
		hands[0 if right else 1].transform=Transform3D(hand_basis,wrist_at)
		var hand_mesh=preload("res://game_gripping_hand.gd").mesh(right,long_gun,fists)
		if right and slot==0:hand_mesh=preload("res://game_gripping_hand.gd").meshes["Bat_R"]
		if right and slot==8:hand_mesh=preload("res://game_gripping_hand.gd").meshes["Release_R" if released else "Ball_R"]
		if hands[0 if right else 1].mesh!=hand_mesh:hands[0 if right else 1].mesh=hand_mesh
		# Imported sleeve triangles stop before the wrist. A short tapered surface
		# joins that cut to the hand along the actual forearm, including reloads.
		var elbow_at=get_parent().to_local(body.skeleton.to_global(body.skeleton.get_bone_global_pose(body.mapped_bones[5 if right else 6]).origin))
		var towards=(elbow_at-wrist_at).normalized()
		wrist_bridges[0 if right else 1].transform=Transform3D(Basis(Quaternion(Vector3.UP,towards))*Basis.from_scale(Vector3(1,.095,1)),wrist_at+towards*.0475)
	body.skeleton.force_update_all_bone_transforms();left_mesh.visible=show_left;hands[1].visible=show_left
	wrist_bridges[1].visible=show_left
