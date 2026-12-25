extends RefCounted
static func hands(avatar: Node3D,right: Vector3,left: Vector3) -> void:
	if avatar.has_method("reach_hand"):
		var rig=avatar.relative_to_avatar(avatar.skeleton)
		avatar.reach_hand(true,right,rig);avatar.reach_hand(false,left,rig)
		for is_right in [true,false]:
			var id=avatar.hand_bone if is_right else avatar.left_hand_bone
			var pose=avatar.skeleton.get_bone_global_pose(id)
			var basis=Basis(Vector3.LEFT if is_right else Vector3.RIGHT,Vector3.BACK,Vector3.UP if is_right else Vector3.DOWN)
			pose.basis=rig.basis.orthonormalized().inverse()*basis*Basis.from_scale(pose.basis.get_scale());avatar.skeleton.set_bone_global_pose_override(id,pose,1,true)
		for curl in avatar.grip_fingers:
			avatar.skeleton.set_bone_pose_rotation(curl.id,curl.fist)
		avatar.skeleton.force_update_all_bone_transforms()
	else:
		avatar.limbs[0].rotation.x=-1.2;avatar.elbows[0].rotation.x=-.8;avatar.limbs[2].rotation.x=-1.15;avatar.elbows[1].rotation.x=-.9;avatar.update_clothing_pose()
static func punch(avatar: Node3D,phase: float,right: bool) -> void:
	var thrust=punch_curve(phase)
	var r=Vector3(-.15,1.32,.22);var l=Vector3(.15,1.32,.22)
	if right:r=Vector3(-.10,1.34,.22+thrust*.26)
	else:l=Vector3(.10,1.34,.22+thrust*.26)
	hands(avatar,r,l)
static func punch_curve(phase: float) -> float:
	# Contact at .18 seconds of a .48 second punch.
	return smoothstep(.07,.375,phase)*(1.0-smoothstep(.40,.92,phase))
static func cuff(officer: Node3D,player: Node3D,phase: float) -> void:
	hands(officer.avatar,Vector3(-.12,1.10,.35),Vector3(.12,1.10,.35))
	if player.avatar.has_method("reach_hand"):
		var rig=player.avatar.relative_to_avatar(player.avatar.skeleton)
		player.avatar.reach_hand(true,Vector3(-.12,1.0,-.16*phase),rig)
		player.avatar.reach_hand(false,Vector3(.12,1.0,-.16*phase),rig)
		player.avatar.skeleton.force_update_all_bone_transforms()
