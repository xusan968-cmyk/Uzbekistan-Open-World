extends Node3D

const Shapes = preload("res://game_human_shapes.gd")
const Head = preload("res://game_human_head.gd")
const Clothes = preload("res://game_human_clothes.gd")
const Outerwear = preload("res://game_human_outerwear.gd")
const Garments = preload("res://game_garment_styles.gd")
const Gait = preload("res://game_human_motion.gd")
const Wardrobe = preload("res://game_wardrobe.gd")
const HAIR_COLORS = [Color("282420"),Color("49382e"),Color("211f20"),Color("634938"),Color("7b644c"),Color("382d29")]
var frame: Node3D
var chest: Node3D
var upper_geometry: Node3D
var skeleton: Skeleton3D
var bone_controls: Array[Node3D] = []
var limbs: Array[Node3D] = []
var elbows: Array[Node3D] = []
var knees: Array[Node3D] = []
var ankles: Array[Node3D] = []
var right_hand: Marker3D
var tops: Array[MeshInstance3D] = []
var trousers_parts: Array[MeshInstance3D] = []
var shoes: Array[MeshInstance3D] = []
var jacket: MeshInstance3D
var sleeves: Array[MeshInstance3D] = []
var upper_arms: Array[MeshInstance3D] = []
var skirt: MeshInstance3D
var exposed_legs: MeshInstance3D
var clothing_skin: Skin
var skin_color: Color
var hair: MeshInstance3D
var hat_mesh: MeshInstance3D
var hat_brim: MeshInstance3D
var stride = 0.0
var motion_speed = 0.0
var air_pose = 0.0
var pose_time = 0.0
var feminine = false
var hairstyle_id = 0
static var finishes: Dictionary = {}

func build(shirt: Color, trousers: Color, skin: Color, hat: bool = false, female_profile: bool = false, style: int = 0, uniform: bool = false) -> void:
	feminine = female_profile
	skin_color = skin
	hairstyle_id = posmod(style,4)
	frame = Node3D.new()
	frame.name = "CharacterRig"
	frame.scale = Vector3(1, .974 if feminine else 1.0, 1)
	add_child(frame)
	skeleton = Skeleton3D.new()
	skeleton.name = "ClothingSkeleton"
	frame.add_child(skeleton)
	skeleton.add_bone("Body")
	chest = pivot_at(frame,Vector3.UP*Gait.CHEST_HEIGHT)
	chest.name = "ChestPivot"
	upper_geometry = pivot_at(chest,Vector3.DOWN*Gait.CHEST_HEIGHT)
	var hair_color: Color = HAIR_COLORS[posmod(style,HAIR_COLORS.size())]
	var head = fit(upper_geometry,Head.head(feminine,hairstyle_id),skin,true,72,false,.87)
	head.name = "Head"
	head.material_override.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	var hair_style = (1 if feminine else 0) if hat else hairstyle_id
	hair = fit(upper_geometry,Head.hair(feminine,hair_style),hair_color,true,72,true,.79)
	hair.name = "Hair"
	hair.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	if hat:
		wear_headwear(1,shirt)
	for side in [-1,1]:
		var arm = pivot_at(chest,Vector3(side*(.193 if feminine else .220),1.352-Gait.CHEST_HEIGHT,0))
		var elbow = pivot_at(arm,Vector3(0,-.226,0))
		fit(elbow,Shapes.forearm(feminine),skin,true,72,false,.76)
		var hand = fit(elbow,Shapes.hand(feminine,side),skin,false,72,false,.76)
		hand.name = "Hand"
		hand.position.y = -.200
		elbows.append(elbow)
		if side<0:
			right_hand = Marker3D.new()
			right_hand.name = "Grip_R"
			right_hand.position = Vector3(0,-.225,.022)
			elbow.add_child(right_hand)
		var leg = pivot_at(frame,Vector3(side*(.099 if feminine else .095),Gait.HIP_HEIGHT,0))
		var knee = pivot_at(leg,Vector3.DOWN*Gait.THIGH)
		var ankle = pivot_at(knee,Vector3.DOWN*Gait.SHIN)
		var shoe_color: Color = [Color("b1abb0"),Color("c4b6a2"),Color("a1a4ad"),Color("e0ded1")][posmod(style,4)]
		var shoe = fit(ankle,Shapes.shoe(feminine),shoe_color,true,72,true)
		shoe.position.y = Gait.SHIN
		shoes.append(shoe)
		knees.append(knee)
		ankles.append(ankle)
		limbs.append(arm)
		limbs.append(leg)
		var side_name = "R" if side<0 else "L"
		clothing_bone(arm,"Shoulder_"+side_name,0)
		var hip_index = clothing_bone(leg,"Hip_"+side_name,0)
		clothing_bone(knee,"Knee_"+side_name,hip_index)
	var chest_index = clothing_bone(chest,"Chest",0)
	assert(chest_index==Gait.CHEST_BONE)
	for side in range(2):
		var shoulder_index = 1+side*3
		skeleton.set_bone_parent(shoulder_index,chest_index)
		skeleton.reset_bone_pose(shoulder_index)
	clothing_skin = skeleton.create_skin_from_rest_transforms()
	var garment_meshes = Clothes.meshes(feminine)
	if garment_meshes.size()==2:
		tops.push_front(wear(garment_meshes[0],shirt,clothing_skin))
		trousers_parts.append(wear(garment_meshes[1],trousers,clothing_skin))
		if not uniform:
			jacket = wear(Outerwear.model(feminine,hairstyle_id),Color.WHITE,clothing_skin)
			jacket.name = "CanvasJacket"
			jacket.visible = posmod(style,4)!=0
	update_clothing_pose()

func clothing_bone(control: Node3D, label: String, parent_index: int) -> int:
	var index = skeleton.add_bone(label)
	skeleton.set_bone_parent(index,parent_index)
	skeleton.set_bone_rest(index,control.transform)
	skeleton.reset_bone_pose(index)
	bone_controls.append(control)
	return index

func wear(mesh: Mesh, color: Color, skin_bind: Skin) -> MeshInstance3D:
	var garment = fit(skeleton,mesh,color,true,72,true)
	garment.skin = skin_bind
	garment.skeleton = NodePath("..")
	return garment

func update_clothing_pose() -> void:
	for i in range(bone_controls.size()):
		skeleton.set_bone_pose_rotation(i+1,bone_controls[i].quaternion)

func pivot_at(parent: Node3D, position_in_body: Vector3) -> Node3D:
	var pivot = Node3D.new()
	pivot.position = position_in_body
	parent.add_child(pivot)
	return pivot

func animate(delta: float, ground_speed: float, airborne: bool = false) -> void:
	pose_time += delta
	motion_speed = lerpf(motion_speed,ground_speed,1-exp(-delta*11))
	air_pose = lerpf(air_pose,float(airborne),1-exp(-delta*15))
	if motion_speed>.12:
		stride = fposmod(stride+delta*Gait.cadence(motion_speed),1)
	var effort = smoothstep(.07,1.20,motion_speed)*(1-air_pose)
	var running = Gait.run_amount(motion_speed)
	var hip_drop = Gait.pelvis_height(stride,effort,running)
	frame.position.y = hip_drop
	chest.rotation = Gait.chest_angles(stride,effort,running,air_pose,pose_time)
	for side in range(2):
		var phase = fposmod(stride+side*.5,1)
		var upper = limbs[side*2]
		var lower = limbs[side*2+1]
		var feet = Gait.leg_angles(phase,motion_speed,effort,hip_drop)
		var arm = Gait.arm_angles(phase,effort,running,air_pose)
		upper.rotation.x = arm.x
		upper.rotation.z = -.045 if side==0 else .045
		lower.rotation.x = lerpf(feet.x,-.21 if side==0 else .26,air_pose)
		knees[side].rotation.x = lerpf(feet.y,.76 if side==0 else .92,air_pose)
		ankles[side].rotation.x = lerpf(feet.z,-.27,air_pose)
		elbows[side].rotation.x = arm.y
	update_clothing_pose()

func hold_weapon(elevation: float, aimed: bool, swing: float) -> void:
	limbs[0].rotation.x = (-1.43 if aimed else -.81) - elevation - swing*.41
	limbs[0].rotation.z = swing*.64
	elbows[0].rotation.x = -.34 if aimed else -.29
	if aimed:
		limbs[2].rotation.x = -1.11-elevation*.7
		limbs[2].rotation.z = -.37
		elbows[1].rotation.x = -.56
	update_clothing_pose()

func hold_phone(phase: float) -> void:
	var reach = smoothstep(0,.23,phase)
	var lift = smoothstep(.17,.96,phase)
	var upper = limbs[0]
	upper.rotation.x = lerpf(upper.rotation.x,lerpf(.20,-.66,lift),reach)
	upper.rotation.z = lerpf(upper.rotation.z,lerpf(.075,.24,lift),reach)
	elbows[0].rotation.x = lerpf(elbows[0].rotation.x,lerpf(-.16,-1.68,lift),reach)
	chest.rotation.x += lift*.045
	update_clothing_pose()

func pose_car_access(delta: float,seat: float,door_reach: float,left_side: bool) -> void:
	motion_speed = 0
	air_pose = 0
	animate(delta,0)
	var bend = sin(PI*seat)
	chest.rotation.x = .075*seat+.31*bend
	chest.rotation.z = (.10 if left_side else -.10)*door_reach
	for side in range(2):
		limbs[side*2+1].rotation.x = lerpf(limbs[side*2+1].rotation.x,-1.47,seat)
		knees[side].rotation.x = lerpf(knees[side].rotation.x,1.38,seat)
		ankles[side].rotation.x = lerpf(ankles[side].rotation.x,.06,seat)
		limbs[side*2].rotation.x = lerpf(limbs[side*2].rotation.x,-.95,seat)
		elbows[side].rotation.x = lerpf(elbows[side].rotation.x,-.75,seat)
	var hand = 0 if left_side else 1
	limbs[hand*2].rotation.x = lerpf(limbs[hand*2].rotation.x,-1.03,door_reach)
	limbs[hand*2].rotation.z += (-.18 if hand==0 else .18)*door_reach
	elbows[hand].rotation.x = lerpf(elbows[hand].rotation.x,-.27,door_reach)
	update_clothing_pose()

func dress(items: Array) -> void:
	var top: int = items[Wardrobe.TOP]
	var bottom: int = items[Wardrobe.BOTTOM]
	var dress_style = int(items[Wardrobe.DRESS]) if feminine and items.size()>Wardrobe.DRESS else 0
	var shirt: Color = Wardrobe.ITEMS[Wardrobe.DRESS][dress_style][2] if dress_style>0 else Wardrobe.ITEMS[Wardrobe.TOP][top][2]
	var trousers: Color = Wardrobe.ITEMS[Wardrobe.BOTTOM][bottom][2]
	var cut = 2 if dress_style in [1,3] else (1 if dress_style==2 else top)
	for piece in tops:
		piece.mesh = Garments.top(feminine,cut,dress_style>0)
		piece.material_override = finish_for(shirt,true)
	for piece in trousers_parts:
		piece.visible = dress_style==0
		piece.mesh = Clothes.trouser_fit(feminine,bottom)
		piece.material_override = finish_for(trousers,true)
	if jacket!=null:
		jacket.show()
		jacket.mesh = Garments.torso_decor(feminine,top if dress_style==0 else cut,dress_style)
		jacket.material_override = finish_for(Color.WHITE,true)
	wear_arm_layers(cut)
	if dress_style>0:
		if skirt==null:
			skirt = wear(Garments.skirt(dress_style),shirt,clothing_skin)
			skirt.name = "Skirt"
		skirt.mesh = Garments.skirt(dress_style)
		skirt.material_override = finish_for(shirt,true)
	if skirt!=null:
		skirt.visible = dress_style>0
	var skin_height: float = [0.0,.660,.463,.268][dress_style] if dress_style>0 else (.650 if bottom==6 else (.568 if bottom==7 else 0.0))
	if skin_height>0:
		var legs = Clothes.bare_legs(feminine,skin_height)
		if exposed_legs==null:
			exposed_legs = wear(legs,skin_color,clothing_skin)
			exposed_legs.name = "Legs"
			exposed_legs.material_override = finish_for(skin_color)
		exposed_legs.mesh = legs
	if exposed_legs!=null:
		exposed_legs.visible = skin_height>0
	var hat_index: int = items[Wardrobe.HAT]
	wear_headwear(hat_index,Wardrobe.ITEMS[Wardrobe.HAT][hat_index][2])
	var shoe_style: int = items[Wardrobe.SHOES]
	var sneaker_color: Color = Wardrobe.ITEMS[Wardrobe.SHOES][shoe_style][2]
	for shoe in shoes:
		shoe.mesh = Shapes.shoe(feminine,shoe_style)
		shoe.material_override = finish_for(sneaker_color,true)

func wear_arm_layers(cut: int) -> void:
	var long_sleeve = cut>=3
	var short_sleeve = cut in [1,2]
	if long_sleeve and sleeves.is_empty():
		for elbow in elbows:
			var sleeve = fit(elbow,Garments.sleeves(feminine,cut),Color.WHITE,true,72,true)
			sleeve.name = "Sleeve"
			sleeves.append(sleeve)
	for sleeve in sleeves:
		sleeve.visible = long_sleeve
		if long_sleeve:
			sleeve.mesh = Garments.sleeves(feminine,cut)
	if short_sleeve and upper_arms.is_empty():
		for side in range(2):
			var upper_arm = fit(limbs[side*2],Shapes.upper_arm(feminine),skin_color)
			upper_arm.name = "UpperArm"
			upper_arms.append(upper_arm)
	for arm in upper_arms:
		arm.visible = short_sleeve

func wear_headwear(kind: int,color: Color) -> void:
	hair.mesh = Head.hair(feminine,hairstyle_id if kind==0 else (1 if feminine else 0))
	if kind==0 and hat_mesh==null:
		return
	if hat_mesh==null:
		hat_mesh = fit(upper_geometry,Shapes.cap(),color)
		hat_mesh.name = "Headwear"
		hat_brim = part(upper_geometry,Vector3(0,1.674,.081),Vector3(.152,.016,.143),Color("29303a"))
		hat_brim.name = "CapVisor"
	hat_mesh.visible = kind!=0
	hat_brim.visible = kind==1
	if kind!=0:
		hat_mesh.mesh = Shapes.headwear(kind)
		hat_mesh.material_override = finish_for(color)

static func finish_for(color: Color, tinted: bool = false, roughness: float = .88) -> StandardMaterial3D:
	var key = [color,tinted,roughness]
	if not finishes.has(key):
		var finish = StandardMaterial3D.new()
		finish.albedo_color = color
		finish.roughness = roughness
		finish.metallic_specular = .45 if roughness<.6 else (.18 if tinted else .28)
		finish.vertex_color_use_as_albedo = tinted
		finishes[key] = finish
	return finishes[key]

func part(parent: Node3D, offset: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var piece = fit(parent,Shapes.shared_sphere(),color,false)
	piece.position = offset
	piece.scale = size
	return piece

func fit(parent: Node3D, shape: Mesh, color: Color, shadow: bool = true, limit: float = 72, tinted: bool = false, roughness: float = .88) -> MeshInstance3D:
	var piece = MeshInstance3D.new()
	piece.mesh = shape
	piece.material_override = finish_for(color,tinted,roughness)
	piece.visibility_range_end = limit
	if not shadow: piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece
