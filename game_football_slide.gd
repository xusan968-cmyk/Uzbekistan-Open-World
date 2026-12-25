extends RefCounted
const Floor=preload("res://game_character_floor.gd")

static func prepare(avatar: Node3D,left: float) -> void:
	avatar.frame.rotation=Vector3.ZERO
	if avatar.get("football_slide_left")!=null:avatar.football_slide_left=left

static func pose(avatar: Node3D,left: float) -> void:
	var elapsed=clampf(.95-left,0,.95)
	var weight=smoothstep(0,.14,elapsed)*(1-smoothstep(.70,.95,elapsed))
	avatar.frame.rotation=Vector3(.24,0,-.32)*weight
	avatar.frame.position.y-=.66*weight
	avatar.chest.rotation.x=.12*weight
	avatar.limbs[0].rotation=Vector3(.35*weight,0,-.44*weight)
	avatar.limbs[2].rotation=Vector3(.18*weight,0,.32*weight)
	for elbow in avatar.elbows:elbow.rotation.x=-.55*weight
	if avatar.has_meta("imported_character"):
		pose_native(avatar,weight)
	else:
		avatar.limbs[1].rotation.x=-1.48*weight;avatar.knees[0].rotation.x=.12*weight
		avatar.limbs[3].rotation.x=-1.42*weight;avatar.knees[1].rotation.x=2.50*weight
		for side in 2:avatar.ankles[side].rotation.x=-(avatar.limbs[side*2+1].rotation.x+avatar.knees[side].rotation.x)-.10*weight
		avatar.update_clothing_pose()
		var lowest=INF;var inverse=avatar.global_transform.affine_inverse()
		for shoe in avatar.shoes:
			var t=inverse*shoe.global_transform;var box=shoe.get_aabb()
			for corner in 8:lowest=minf(lowest,(t*box.get_endpoint(corner)).y)
		avatar.frame.position.y+=maxf(0,.018-lowest);avatar.update_clothing_pose()

static func binding(avatar: Node3D) -> Dictionary:
	if not avatar.has_meta("football_slide_binding"):
		var axes=avatar.relative_to_avatar(avatar.skeleton).basis.orthonormalized();var legs=[];var feet=[]
		for item in [[3,-1.48],[4,-1.42],[7,.12],[8,2.50]]:
			var bone=avatar.mapped_bones[item[0]];var rest=avatar.skeleton.get_bone_rest(bone)
			var axis=(axes*avatar.skeleton.get_bone_global_rest(bone).basis).orthonormalized().inverse()*Vector3.RIGHT
			legs.append({"bone":bone,"rest":rest,"axis":axis,"angle":item[1]})
		for side in 2:
			var knee=avatar.mapped_bones[7+side];var foot=avatar.mapped_bones[9+side]
			var rest=avatar.skeleton.get_bone_global_rest(foot)
			feet.append({"knee":knee,"foot":foot,"link":avatar.skeleton.get_bone_global_rest(knee).affine_inverse()*rest,"basis":rest.basis})
		avatar.set_meta("football_slide_binding",{"legs":legs,"feet":feet,"axes":axes})
	return avatar.get_meta("football_slide_binding")

static func pin_feet(avatar: Node3D,data: Dictionary,weight: float) -> void:
	for foot in data.feet:
		var target=avatar.skeleton.get_bone_global_pose(foot.knee)*foot.link
		target.basis=data.axes.inverse()*Basis(Vector3.RIGHT,-.10*weight)*data.axes*foot.basis
		avatar.skeleton.set_bone_global_pose_override(foot.foot,target,1,true)
	avatar.skeleton.force_update_all_bone_transforms()

static func pose_native(avatar: Node3D,weight: float) -> void:
	var data=binding(avatar)
	avatar.skeleton.clear_bones_global_pose_override()
	for leg in data.legs:
		avatar.skeleton.set_bone_pose_rotation(leg.bone,leg.rest.basis.get_rotation_quaternion()*Quaternion(leg.axis,leg.angle*weight))
		avatar.skeleton.set_bone_pose_position(leg.bone,leg.rest.origin)
	for index in [1,3]:avatar.limbs[index].rotation=Vector3.ZERO
	for knee in avatar.knees:knee.rotation=Vector3.ZERO
	avatar.pose_dirty=true;avatar.update_clothing_pose();pin_feet(avatar,data,weight)
	avatar.frame.position.y+=maxf(0,.018-Floor.foot_height(avatar))
	avatar.update_clothing_pose();pin_feet(avatar,data,weight);avatar.update_clothing_pose()
