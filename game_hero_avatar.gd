extends "res://game_avatar.gd"

const Portrait = preload("res://game_hero_head.gd")
const HeroGait = preload("res://game_hero_motion.gd")
const Surface = preload("res://game_hero_surface.gd")
const BAKHTIYOR_SKIN = Color("9d6949")
var continuous_skin: MeshInstance3D
var replaced_skin_parts: Array[MeshInstance3D] = []
var face_rig: Node3D
var eyes_visual: MeshInstance3D
var features: MeshInstance3D
var identity = ""
var turn_heading = 0.0
var turn_weight = 0.0
var expression = 0.0
var face_style = 1
var last_pose_time = -1.0
var gesture_controls: Array[Node3D] = []
var gesture_rotations: Array[Quaternion] = []
var gesture_height = 0.0
var was_airborne = false
var landing_bend = 0.0
var previous_speed = 0.0
var acceleration_lean = 0.0
const HEAD_PIVOT = Vector3(0,1.48,-.015)

func build(shirt: Color,trousers: Color,skin: Color,hat: bool=false,female_profile: bool=false,style: int=0,uniform: bool=false) -> void:
	super.build(shirt,trousers,skin,hat,female_profile,style,uniform)
	face_style = 2 if feminine else 1
	face_rig = Node3D.new()
	face_rig.name = "HeroHeadRig"
	face_rig.position = HEAD_PIVOT
	upper_geometry.add_child(face_rig)
	var head = upper_geometry.get_node("Head")
	head.mesh = Portrait.skull(feminine,face_style)
	head.material_override = head.material_override.duplicate()
	head.material_override.vertex_color_use_as_albedo = true
	head.material_override.roughness = .78
	for node in [head,hair,hat_mesh,hat_brim]: move_to_head(node)
	features = fit(face_rig,Portrait.details(feminine,face_style,skin_color,HAIR_COLORS[posmod(style,HAIR_COLORS.size())]),Color.WHITE,false,42,true)
	features.name = "FaceFeatures"
	features.position = -HEAD_PIVOT
	features.material_override = features.material_override.duplicate()
	features.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	eyes_visual = fit(face_rig,Portrait.eyes(feminine,face_style),Color.WHITE,false,42,true,.54)
	eyes_visual.name = "Eyes"
	eyes_visual.position = -HEAD_PIVOT
	eyes_visual.material_override = eyes_visual.material_override.duplicate()
	eyes_visual.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	gesture_controls.append(chest)
	gesture_controls.append_array(limbs)
	gesture_controls.append_array(elbows)
	gesture_controls.append_array(knees)
	set_meta("principal_cast",true)

func move_to_head(node: Node3D) -> void:
	if node==null or node.get_parent()==face_rig: return
	node.get_parent().remove_child(node)
	face_rig.add_child(node)
	node.position -= HEAD_PIVOT

func wear_headwear(kind: int,color: Color) -> void:
	super.wear_headwear(kind,color)
	if identity in ["bakhtiyor","Бахтиёр"]: hair.mesh = Portrait.short_crop()
	if face_rig!=null:
		move_to_head(hat_mesh)
		move_to_head(hat_brim)

func set_character_identity(value: String) -> void:
	identity = value
	set_meta("character_identity",value)
	# Give the named cast consistent skin and hair independent of wardrobe colours.
	var skin = Color("c89471") if feminine else Color("bc8967")
	if value in ["Рустам","rustam"]: skin = Color("ac795c")
	if value in ["Надира","nadira"]: skin = Color("d1a17e")
	if value in ["bakhtiyor","Бахтиёр"]: skin = BAKHTIYOR_SKIN
	for piece in find_children("*","MeshInstance3D",true,false):
		if piece.material_override!=null and piece.material_override.albedo_color==skin_color:
			piece.material_override = finish_for(skin,piece.material_override.vertex_color_use_as_albedo,.78)
	skin_color = skin
	face_style = 0 if value in ["Рустам","rustam"] else (3 if value in ["Надира","nadira"] else (2 if feminine else 1))
	if value in ["bakhtiyor","Бахтиёр"]: face_style = Portrait.BAKHTIYOR
	var head = face_rig.get_node("Head")
	head.mesh = Portrait.skull(feminine,face_style)
	head.material_override = finish_for(skin,true,.78)
	features.mesh = Portrait.details(feminine,face_style,skin,Color("302722"))
	eyes_visual.mesh = Portrait.eyes(feminine,face_style)
	hair.material_override = finish_for(Color("292323") if feminine else Color("3b2c23"),true,.79)
	if face_style==Portrait.BAKHTIYOR:
		features.mesh = Portrait.details(false,face_style,skin,Color("24251f"))
		hair.mesh = Portrait.short_crop()
		hair.material_override = finish_for(Color("20221f"),true,.85)
		install_continuous_skin()

func install_continuous_skin() -> void:
	if continuous_skin==null:
		for side in 2:
			var index = skeleton.add_bone("SkinForearm_R" if side==0 else "SkinForearm_L")
			assert(index==Surface.FOREARM_R+side)
			skeleton.set_bone_parent(index,1+side*3)
			skeleton.set_bone_rest(index,elbows[side].transform)
			skeleton.reset_bone_pose(index)
		var head_index = skeleton.add_bone("SkinHead")
		assert(head_index==Surface.HEAD)
		skeleton.set_bone_parent(head_index,Surface.CHEST)
		skeleton.set_bone_rest(head_index,Transform3D(Basis.IDENTITY,HEAD_PIVOT-Vector3.UP*Gait.CHEST_HEIGHT))
		skeleton.reset_bone_pose(head_index)
		continuous_skin = wear(Surface.mesh(),skin_color,skeleton.create_skin_from_rest_transforms())
		continuous_skin.name = "ContinuousSkin"
		replaced_skin_parts.append(face_rig.get_node("Head"))
		for elbow in elbows:
			for child in elbow.get_children():
				if child is MeshInstance3D and child.name!="Sleeve": replaced_skin_parts.append(child)
	continuous_skin.material_override = finish_for(skin_color,true,.87)
	for piece in replaced_skin_parts: piece.hide()
	for piece in upper_arms: piece.hide()
	soften_clothing()
	update_clothing_pose()

func dress(items: Array) -> void:
	super.dress(items)
	if identity in ["bakhtiyor","Бахтиёр"]:
		soften_clothing()
		for piece in upper_arms: piece.hide()

func soften_clothing() -> void:
	for garment in tops: garment.mesh = Surface.smooth_cloth(garment.mesh)
	for garment in trousers_parts: garment.mesh = Surface.smooth_cloth(garment.mesh)

func update_clothing_pose() -> void:
	super.update_clothing_pose()
	if continuous_skin!=null:
		for side in 2: skeleton.set_bone_pose_rotation(Surface.FOREARM_R+side,elbows[side].quaternion)
		skeleton.set_bone_pose_rotation(Surface.HEAD,face_rig.quaternion)

func animate(delta: float,ground_speed: float,airborne: bool=false) -> void:
	pose_time += delta
	var smoothing = 1-exp(-delta*9)
	motion_speed = lerpf(motion_speed,ground_speed,smoothing)
	air_pose = lerpf(air_pose,float(airborne),1-exp(-delta*12))
	if motion_speed>.10:
		stride = fposmod(stride+delta*HeroGait.cadence(motion_speed),1)
	var effort = smoothstep(.08,1.35,motion_speed)*(1-air_pose)
	var running = HeroGait.run_amount(motion_speed)
	if was_airborne and not airborne: landing_bend = .065
	was_airborne = airborne
	landing_bend = move_toward(landing_bend,0,delta*.24)
	var acceleration = clampf((ground_speed-previous_speed)/maxf(delta,.001),-5,5)
	previous_speed = ground_speed
	acceleration_lean = lerpf(acceleration_lean,acceleration*.008,1-exp(-delta*6))
	var drop = HeroGait.pelvis_height(stride,effort,running)-landing_bend
	frame.position.y = lerpf(frame.position.y,drop,1-exp(-delta*18))
	chest.rotation = HeroGait.chest_angles(stride,effort,running,air_pose,pose_time)
	chest.rotation.x += acceleration_lean*(1-air_pose)+landing_bend*.7
	var turn = clampf(wrapf(rotation.y-turn_heading,-PI,PI)/maxf(delta,.001),-3,3)
	turn_heading = rotation.y
	turn_weight = lerpf(turn_weight,turn,1-exp(-delta*7))
	chest.rotation.z -= turn_weight*.012*effort
	for side in 2:
		var phase = fposmod(stride+side*.5,1)
		var angles = HeroGait.leg_angles(phase,motion_speed,effort,frame.position.y)
		var arm = HeroGait.arm_angles(phase,effort,running,air_pose)
		limbs[side*2].rotation = Vector3(arm.x,0,-.028 if side==0 else .028)
		limbs[side*2+1].rotation.x = lerpf(angles.x,-.25 if side==0 else .30,air_pose)
		knees[side].rotation.x = lerpf(angles.y,.85 if side==0 else 1.05,air_pose)
		ankles[side].rotation.x = lerpf(angles.z,-.24,air_pose)
		elbows[side].rotation.x = arm.y
	if face_rig!=null:
		face_rig.rotation = Vector3(-chest.rotation.x*.40+sin(pose_time*1.7)*.006,clampf(-turn_weight*.035,-.10,.10),-chest.rotation.z*.45)
		var blink_phase = fposmod(pose_time+(.9 if feminine else 0),3.9)
		var closure = sin(PI*clampf(blink_phase/.15,0,1)) if blink_phase<.15 else 0.0
		# Scale about the eye line rather than the origin of the full character.
		eyes_visual.scale.y = 1-closure*.94
		eyes_visual.position.y = -HEAD_PIVOT.y+(1-eyes_visual.scale.y)*1.623
	update_clothing_pose()

func hold_camera(weight: float,elevation: float) -> void:
	# Hold the lens in front of the eyes; the other hand supports the lower edge.
	var tilt := clampf(elevation,-.85,.95)
	limbs[0].rotation = limbs[0].rotation.lerp(Vector3(-1.30-tilt*.45,.30,.04),weight)
	elbows[0].rotation.x = lerpf(elbows[0].rotation.x,-1.35,weight)
	limbs[2].rotation = limbs[2].rotation.lerp(Vector3(-1.59-tilt*.35,-.71,0),weight)
	elbows[1].rotation.x = lerpf(elbows[1].rotation.x,-.69,weight)
	chest.rotation.x = lerpf(chest.rotation.x,-tilt*.08,weight)
	if face_rig!=null: face_rig.rotation.x = lerpf(face_rig.rotation.x,-tilt*.5,weight)
	update_clothing_pose()

func dialogue_pose(mode: String,time: float,weight: float) -> void:
	if face_rig==null: return
	# The authored gesture is the target. Blend from the previous evaluated pose.
	var dt = clampf(pose_time-last_pose_time,0.0,.10)
	if last_pose_time>=0 and dt>0 and dt<.10 and gesture_rotations.size()==gesture_controls.size():
		var blend = 1-exp(-dt*10)
		for i in gesture_controls.size():
			gesture_controls[i].quaternion = gesture_rotations[i].slerp(gesture_controls[i].quaternion,blend)
		frame.position.y = lerpf(gesture_height,frame.position.y,blend)
	gesture_rotations.clear()
	for control in gesture_controls: gesture_rotations.append(control.quaternion)
	gesture_height = frame.position.y
	last_pose_time = pose_time
	var talking = 1.0 if mode=="talk" else 0.0
	expression = lerpf(expression,talking,.12)
	face_rig.rotation.x += sin(time*3.2)*.018*weight*expression
	face_rig.rotation.y += sin(time*.73)*.035*weight*expression
