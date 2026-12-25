extends "res://game_avatar.gd"
## Adapter for user-supplied Quaternius rigs. Animation advances only when the NPC ticks.
const Catalog=preload("res://game_character_catalog.gd")
const WeaponGrip = preload("res://game_weapon_grip.gd")
var role_hint=""
var model_id=""
var model: Node3D
var animation: AnimationPlayer
var body_mesh: MeshInstance3D
var proxies: Array[Node3D]=[]
var mapped_bones: Array[int]=[]
var hand_bone=-1
var left_hand_bone=-1
var weapon_kind=1
var head_bone=-1
var clip=""
var armed_left=0.0
var aim_elevation=0.0
var animation_time=0.0
var animation_budget=0.0
var dying=false
var death_left=0.0
var imported_ready=false
var pose_dirty=true
var proxy_cache=PackedVector3Array()
var frame_cache=Vector3.INF
var grip_fingers: Array[Dictionary] = []
var grip_rotation = Vector2.ZERO
var support_motion = Vector3.ZERO
var bound_weapon = false
var jump_weight=0.0
var airborne_floor=0.0
var airborne_leg_links: Array[Dictionary]=[]
var airborne_bone_poses: Array[Dictionary]=[]
var football_slide_left=0.0

func build(_shirt: Color,_trousers: Color,skin: Color,_hat=false,female_profile=false,style=0,uniform=false) -> void:
	feminine=female_profile; skin_color=skin; set_meta("imported_character",true)
	model_id=Catalog.choose(role_hint if not role_hint.is_empty() else ("police" if uniform else ""),feminine,style)
	feminine=Catalog.female(model_id)
	frame=Node3D.new(); frame.name="CharacterRig"; add_child(frame)
	model=Catalog.scene(model_id).instantiate(); model.name="ImportedModel"; frame.add_child(model); model.scale=Vector3.ONE*.96
	skeleton=model.find_children("*","Skeleton3D",true,false)[0]
	animation=model.find_children("*","AnimationPlayer",true,false)[0]
	animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animation.set_process(false); animation.set_physics_process(false)
	body_mesh=model.find_children("*","MeshInstance3D",true,false)[0]
	body_mesh.material_override=Catalog.palette(); body_mesh.visibility_range_end=100; body_mesh.visibility_range_end_margin=5
	# Existing interaction scripts may adjust these lightweight controls directly.
	chest=Node3D.new(); frame.add_child(chest)
	upper_geometry=Node3D.new(); add_child(upper_geometry)
	right_hand=Marker3D.new(); right_hand.name="Grip_R"; add_child(right_hand)
	for side in ["R","L"]:
		var arm=Node3D.new(); var hip=Node3D.new(); var elbow=Node3D.new(); var knee=Node3D.new(); var ankle=Node3D.new()
		for node in [arm,hip,elbow,knee,ankle]: frame.add_child(node)
		limbs.append(arm); limbs.append(hip); elbows.append(elbow); knees.append(knee); ankles.append(ankle)
	proxies.assign([chest,limbs[0],limbs[2],limbs[1],limbs[3],elbows[0],elbows[1],knees[0],knees[1],ankles[0],ankles[1]])
	for bone in ["Chest","UpperArm.R","UpperArm.L","UpperLeg.R","UpperLeg.L","LowerArm.R","LowerArm.L","LowerLeg.R","LowerLeg.L","Foot.R","Foot.L"]: mapped_bones.append(skeleton.find_bone(bone))
	hand_bone=skeleton.find_bone("Wrist.R"); left_hand_bone=skeleton.find_bone("Wrist.L"); head_bone=skeleton.find_bone("Head")
	for side in ["R","L"]:
		for finger in ["Index","Middle","Ring","Pinky","Thumb"]:
			for joint in [1,2,3]:
				var id=skeleton.find_bone(finger+str(joint)+"."+side)
				if id >= 0:
					var curl = [.51, 1.20, .80][joint - 1]
					if finger == "Thumb":
						curl = [.20, .50, .30][joint - 1]
					elif side == "R" and finger == "Index":
						curl = [.12, .58, .38][joint - 1]
					var axis = Vector3.BACK if side == "R" else Vector3.FORWARD
					var rest = skeleton.get_bone_rest(id).basis.get_rotation_quaternion()
					var clenched=curl if finger=="Thumb" else [.95,1.24,.84][joint-1]
					grip_fingers.append({"id": id, "closed": rest * Quaternion(axis, curl), "fist": rest * Quaternion(axis, clenched)})
	for name in animation.get_animation_list():
		var resource=animation.get_animation(name)
		if name in ["Idle","Idle_Neutral","Walk","Run","Run_Shoot","Idle_Gun","Idle_Gun_Pointing"]: resource.loop_mode=Animation.LOOP_LINEAR
	imported_ready=true; set_process(false)
	if is_inside_tree(): initialise_pose()

func _ready() -> void:
	if imported_ready: initialise_pose()

func initialise_pose() -> void:
	play("Idle_Neutral",0); animation.advance(.01)
	frame.position.y=preload("res://game_character_floor.gd").correction(self);airborne_floor=frame.position.y;update_clothing_pose()

func play(name: String,blend=.15) -> void:
	if clip==name: return
	clip=name; animation.play(name,blend); pose_dirty=true

func animate(delta: float,ground_speed: float,airborne=false) -> void:
	if not imported_ready or dying: return
	if football_slide_left>0:airborne=false
	pose_time+=delta; armed_left=maxf(0,armed_left-delta); motion_speed=ground_speed; air_pose=float(airborne)
	stride=fposmod(stride+delta*(1.25 if ground_speed>3.5 else .75),1)
	for control in proxies: control.rotation=Vector3.ZERO
	if armed_left>0:
		limbs[0].rotation.x=-aim_elevation; limbs[2].rotation.x=-aim_elevation
	frame.position.y=0
	var wanted="Run" if ground_speed>3.5 else ("Walk" if ground_speed>.15 else "Idle_Neutral")
	if armed_left>0 and ground_speed<=.15:wanted="Idle_Gun_Pointing"
	# Imported packs have no Jump clip. Use a neutral base in the air, rather
	# than adding bent knees to a continuing Run animation.
	if airborne or football_slide_left>0:wanted="Idle_Neutral"
	play(wanted)
	animation.speed_scale=clampf(ground_speed/(5.5 if ground_speed>3.5 else 1.45),.65,1.5) if ground_speed>.15 else 1.0
	# Bound skin/track work independently of rendering; the manager still advances movement every tick.
	animation_budget+=delta
	var interval=1.0/15 if ground_speed<.15 and armed_left<=0 else 1.0/30
	if animation_budget>=interval:
		skeleton.clear_bones_global_pose_override(); animation.advance(animation_budget); animation_time+=animation_budget; animation_budget=0; pose_dirty=true
	jump_weight=move_toward(jump_weight,1.0 if airborne else 0.0,delta*(10 if airborne else 8))
	if jump_weight>0:pose_jump(airborne)
	frame.position.y=airborne_floor if airborne else preload("res://game_character_floor.gd").correction(self)
	update_clothing_pose()

func pose_jump(airborne: bool) -> void:
	# Use local bone poses for the whole chain. Mixing a global knee override
	# with an animated foot leaves the foot behind and visibly stretches the shin.
	skeleton.clear_bones_global_pose_override();animation.advance(0)
	if airborne_bone_poses.is_empty():
		var axes=relative_to_avatar(skeleton).basis.orthonormalized()
		for item in [[3,-.40],[4,-.22],[7,.78],[8,.62]]:
			var bone=mapped_bones[item[0]];var rest=skeleton.get_bone_rest(bone)
			var global_rest=(axes*skeleton.get_bone_global_rest(bone).basis).orthonormalized()
			var axis=global_rest.inverse()*Vector3.RIGHT
			airborne_bone_poses.append({"bone":bone,"origin":rest.origin,"rotation":rest.basis.get_rotation_quaternion()*Quaternion(axis,item[1])})
	for pose in airborne_bone_poses:
		skeleton.set_bone_pose_rotation(pose.bone,skeleton.get_bone_pose_rotation(pose.bone).slerp(pose.rotation,jump_weight))
		skeleton.set_bone_pose_position(pose.bone,pose.origin if airborne else skeleton.get_bone_pose_position(pose.bone).lerp(pose.origin,jump_weight))
	skeleton.force_update_all_bone_transforms();pin_airborne_feet();pose_dirty=true

func pin_airborne_feet() -> void:
	if airborne_leg_links.is_empty():
		for side in 2:
			var knee=mapped_bones[7+side];var foot=mapped_bones[9+side]
			var relative=skeleton.get_bone_global_rest(knee).affine_inverse()*skeleton.get_bone_global_rest(foot)
			airborne_leg_links.append({"knee":knee,"foot":foot,"rest":relative})
	# Quaternius Foot bones are children of Root, not LowerLeg. They do not
	# follow a bent knee automatically. Reattach them to the shin in the air.
	for link in airborne_leg_links:
		var target=skeleton.get_bone_global_pose(link.knee)*link.rest
		skeleton.set_bone_global_pose_override(link.foot,target,1,true)
	skeleton.force_update_all_bone_transforms()

func hold_weapon(elevation: float,_aimed: bool,_swing: float) -> void:
	if dying: return
	if armed_left <= 0 or not is_equal_approx(aim_elevation, elevation):
		pose_dirty = true
	armed_left=.12; aim_elevation=elevation
	var wanted="Run" if motion_speed>3.5 else ("Walk" if motion_speed>.15 else "Idle_Gun_Pointing")
	if air_pose>0:wanted="Idle_Neutral"
	if clip!=wanted: play(wanted,.10); animation.advance(0)
	limbs[0].rotation.x=-elevation; limbs[2].rotation.x=-elevation
	update_clothing_pose()

func relative_to_avatar(node: Node3D) -> Transform3D:
	var result=Transform3D.IDENTITY; var current: Node=node
	while current!=self and current!=null:
		if current is Node3D: result=current.transform*result
		current=current.get_parent()
	return result

func update_clothing_pose() -> void:
	if not imported_ready or not is_inside_tree(): return
	var changed=pose_dirty or frame_cache!=frame.position or proxy_cache.size()!=proxies.size()
	if not changed:
		for i in proxies.size():
			if not proxy_cache[i].is_equal_approx(proxies[i].rotation): changed=true; break
	if not changed: return
	proxy_cache.clear()
	for control in proxies: proxy_cache.append(control.rotation)
	frame_cache=frame.position; pose_dirty=false
	skeleton.clear_bones_global_pose_override()
	var rig=relative_to_avatar(skeleton)
	var axes=rig.basis.orthonormalized()
	for i in proxies.size():
		if mapped_bones[i]<0 or proxies[i].rotation.is_zero_approx(): continue
		var pose=skeleton.get_bone_global_pose(mapped_bones[i])
		pose.basis=(axes.inverse()*Basis.from_euler(proxies[i].rotation)*axes)*pose.basis
		skeleton.set_bone_global_pose_override(mapped_bones[i],pose,1.0,true)
		skeleton.force_update_all_bone_transforms()
	if jump_weight>0:pin_airborne_feet()
	bound_weapon = armed_left > 0 and WeaponGrip.THIRD_SUPPORT.has(weapon_kind)
	if bound_weapon:
		pose_firearm_grip(rig)
	else:
		right_hand.transform = rig * skeleton.get_bone_global_pose(hand_bone)
		right_hand.basis = right_hand.basis.orthonormalized()
		if armed_left>0: right_hand.position+=right_hand.basis*Vector3(.012,.045,0)
	skeleton.force_update_all_bone_transforms()
	# Hit capsule remains driven by the actual head throughout animation/aiming.
	var head=rig*skeleton.get_bone_global_pose(head_bone)
	upper_geometry.position=head.origin+Vector3.UP*.06-Vector3(0,1.609,-.014)

func reach_hand(right: bool,target: Vector3,rig: Transform3D) -> void:
	var upper=mapped_bones[1 if right else 2]; var lower=mapped_bones[5 if right else 6]; var wrist=hand_bone if right else left_hand_bone
	var shoulder_pose=skeleton.get_bone_global_pose(upper); var elbow_pose=skeleton.get_bone_global_pose(lower); var hand_pose=skeleton.get_bone_global_pose(wrist)
	var shoulder=rig*shoulder_pose.origin; var elbow=rig*elbow_pose.origin; var hand=rig*hand_pose.origin
	var a=shoulder.distance_to(elbow); var b=elbow.distance_to(hand); var direction=(target-shoulder).normalized()
	var distance=clampf(target.distance_to(shoulder),absf(a-b)+.005,a+b-.005); target=shoulder+direction*distance
	var bend=Vector3(-.6 if right else .6,-1,-.1); bend=(bend-direction*bend.dot(direction)).normalized()
	var along=(a*a-b*b+distance*distance)/(2*distance); var height=sqrt(maxf(0,a*a-along*along))
	var wanted_elbow=rig.affine_inverse()*(shoulder+direction*along+bend*height)
	var wanted_hand=rig.affine_inverse()*target
	shoulder_pose.basis=Basis(Quaternion((elbow_pose.origin-shoulder_pose.origin).normalized(),(wanted_elbow-shoulder_pose.origin).normalized()))*shoulder_pose.basis
	skeleton.set_bone_global_pose_override(upper,shoulder_pose,1,true); skeleton.force_update_all_bone_transforms()
	elbow_pose=skeleton.get_bone_global_pose(lower); hand_pose=skeleton.get_bone_global_pose(wrist)
	elbow_pose.basis=Basis(Quaternion((hand_pose.origin-elbow_pose.origin).normalized(),(wanted_hand-elbow_pose.origin).normalized()))*elbow_pose.basis
	skeleton.set_bone_global_pose_override(lower,elbow_pose,1,true); skeleton.force_update_all_bone_transforms()

func set_weapon_kind(slot: int) -> void:
	weapon_kind=slot; pose_dirty=true

func set_firearm_motion(angles: Vector2, support: Vector3) -> void:
	if not angles.is_equal_approx(grip_rotation) or not support.is_equal_approx(support_motion):
		grip_rotation = angles
		support_motion = support
		pose_dirty = true

func pose_firearm_grip(rig: Transform3D) -> void:
	var lift = Basis(Vector3.RIGHT, -aim_elevation)
	var gun = lift * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, grip_rotation.x) * Basis(Vector3.FORWARD, grip_rotation.y)
	var trigger_basis = gun * WeaponGrip.TRIGGER_WRIST
	var anchor: Vector3 = WeaponGrip.THIRD_ANCHOR.get(weapon_kind, WeaponGrip.profile(weapon_kind).third)
	var wanted_grip = Vector3(0, 1.29, 0) + lift * anchor
	var two_handed_pistol = weapon_kind <= 2
	var support_basis = gun * (WeaponGrip.PISTOL_SUPPORT_WRIST if two_handed_pistol else WeaponGrip.FOREND_WRIST)
	var palm_contact = WeaponGrip.PISTOL_SUPPORT_CONTACT if two_handed_pistol else WeaponGrip.FOREND_CONTACT
	var support: Vector3 = WeaponGrip.THIRD_SUPPORT[weapon_kind] + support_motion
	var support_offset = gun * support - support_basis * palm_contact
	var left_shoulder = rig * skeleton.get_bone_global_pose(mapped_bones[2]).origin
	var left_elbow = rig * skeleton.get_bone_global_pose(mapped_bones[6]).origin
	var left_wrist = rig * skeleton.get_bone_global_pose(left_hand_bone).origin
	var left_reach = left_shoulder.distance_to(left_elbow) + left_elbow.distance_to(left_wrist) - .015
	# Fit the weapon to the shorter reach before solving either hand. This
	# keeps the palm on the fore-end even when the character aims down.
	var left_target = wanted_grip + support_offset
	wanted_grip += left_shoulder + (left_target - left_shoulder).limit_length(left_reach) - left_target
	reach_hand(true, wanted_grip - trigger_basis * WeaponGrip.TRIGGER_CONTACT, rig)
	var actual_grip = rig * skeleton.get_bone_global_pose(hand_bone).origin + trigger_basis * WeaponGrip.TRIGGER_CONTACT
	reach_hand(false, actual_grip + support_offset, rig)
	var inverse_axes = rig.basis.orthonormalized().inverse()
	for right in [true,false]:
		var id = hand_bone if right else left_hand_bone
		var pose = skeleton.get_bone_global_pose(id)
		pose.basis = inverse_axes * (trigger_basis if right else support_basis) * Basis.from_scale(pose.basis.get_scale())
		skeleton.set_bone_global_pose_override(id, pose, 1, true)
	for digit in grip_fingers:
		skeleton.set_bone_pose_rotation(digit.id, digit.closed)
	right_hand.transform = Transform3D(gun, actual_grip)

func hold_phone(phase: float) -> void:
	var weight=smoothstep(0,.8,phase)
	limbs[0].rotation.x=-.65*weight; elbows[0].rotation.x=-1.1*weight; update_clothing_pose()

func pose_car_access(delta: float,seat: float,reach: float,left_side: bool) -> void:
	animate(delta,0)
	chest.rotation.x=.25*sin(PI*seat)
	for i in 2:
		limbs[i*2+1].rotation.x=-1.45*seat; knees[i].rotation.x=1.36*seat
		limbs[i*2].rotation.x=-.7*seat; elbows[i].rotation.x=-.55*seat
	limbs[0 if left_side else 2].rotation.x-=reach*.5; update_clothing_pose()

func dress(_items: Array) -> void: pass # Preserve the supplied model's actual clothing geometry.
func wear_headwear(_kind: int,_color: Color) -> void: pass
func wear_arm_layers(_cut: int) -> void: pass
func set_team_colour(color: Color) -> void: body_mesh.material_override=Catalog.palette(color,.88)

func start_death() -> void:
	if dying: return
	dying=true; rotation.x=0; position.y=0; skeleton.clear_bones_global_pose_override()
	play("Death",.06); animation.speed_scale=1; death_left=animation.get_animation("Death").length
	set_process(true)

func _process(delta: float) -> void:
	if not dying: set_process(false); return
	var step=minf(delta,death_left); animation.advance(step); death_left=maxf(0,death_left-delta)
	if death_left<=0: set_process(false)
