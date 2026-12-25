extends "res://game_imported_avatar.gd"
## Named playable heroes use the supplied animated rigs, with independent wardrobe pieces.
const Clothing=preload("res://game_principal_wardrobe.gd")
var identity=""
var outfit: Array=[1,0,0,0,0]
var clothing: Array[MeshInstance3D]=[]
var headwear_root: Node3D
var football_root: Node3D
var football_colour=Color.TRANSPARENT
var football_slot=-1
var football_accessories: Array[Node3D]=[]
var sockets: Array[Dictionary]=[]
var colour_overrides: Dictionary={}

func set_clothing_colours(values: Dictionary) -> void:
	colour_overrides.clear()
	for key in ["top","bottom","hat","shoes"]:
		if values.get(key) is Color:colour_overrides[key]=values[key]
	apply_outfit()

func build(shirt: Color,trousers: Color,skin: Color,hat=false,female_profile=false,style=0,uniform=false) -> void:
	if role_hint.is_empty():role_hint=preload("res://game_hero_skins.gd").model_for(female_profile)
	super.build(shirt,trousers,skin,hat,female_profile,style,uniform)
	set_meta("principal_cast",true); body_mesh.hide()
	for i in 4:
		var piece=MeshInstance3D.new(); piece.name=["HeroHead","HeroTop","HeroBottom","HeroShoes"][i]
		body_mesh.get_parent().add_child(piece); piece.transform=body_mesh.transform
		piece.skeleton=piece.get_path_to(skeleton); piece.visibility_range_end=160; clothing.append(piece)
	set_character_identity("mukhlisa" if feminine else "bakhtiyor")

func set_character_identity(value: String) -> void:
	identity=value; set_meta("character_identity",value)
	skin_color=Color("b88160") if feminine else Color("9d6949")
	apply_outfit()

func dress(items: Array) -> void:
	if items.size()!=5: return
	outfit=items.duplicate(); apply_outfit()

func apply_outfit() -> void:
	if clothing.size()!=4: return
	var top=int(outfit[0]); var bottom=int(outfit[1]); var dress_style=int(outfit[4]) if feminine else 0
	var top_models=["worker","woman_casual","woman_casual","suit","suit","suit","woman_casual","woman_casual"] if feminine else ["punk_jacket","casual","casual","punk_jacket","business","business","hoodie","hoodie"]
	var bottom_models=["woman_casual","worker","suit","worker","suit","woman_casual","woman_casual","worker"] if feminine else ["casual","punk_jacket","business","punk_jacket","business","casual","hoodie","hoodie"]
	var ids=[model_id,top_models[top],bottom_models[bottom],"woman_casual" if feminine else "casual"]
	if top==(3 if feminine else 1):ids[1]=model_id
	if bottom==0:ids[2]=model_id
	if int(outfit[3])==(1 if feminine else 0):ids[3]=model_id
	if dress_style>0: ids[1]="woman_dress"; ids[2]="woman_dress"
	var shirt: Color=Wardrobe.ITEMS[4][dress_style][2] if dress_style>0 else Wardrobe.ITEMS[0][top][2]
	var pants: Color=Wardrobe.ITEMS[1][bottom][2]
	if football_slot>=0:
		ids[1]="woman_casual" if feminine else "casual"; ids[2]="woman_casual" if feminine else "hoodie"; shirt=football_colour; pants=Color("26333b")
	var colours=[Color.WHITE,shirt,shirt if dress_style>0 else pants,Wardrobe.ITEMS[3][int(outfit[3])][2]]
	var native_colours=[true,top==(3 if feminine else 1),bottom==0,int(outfit[3])==(1 if feminine else 0)]
	if football_slot<0:
		for entry in [["top",1],["bottom",2],["shoes",3]]:
			if colour_overrides.has(entry[0]):colours[entry[1]]=colour_overrides[entry[0]];native_colours[entry[1]]=false
	for i in 4:
		var fitted=Clothing.fit(ids[i],i,model_id,skeleton)
		clothing[i].mesh=fitted.mesh;clothing[i].skin=fitted.skin
		clothing[i].material_override=Clothing.material(colours[i],skin_color,native_colours[i] and ids[i]==model_id and football_slot<0 and dress_style==0)
	wear_headwear(int(outfit[2]),colour_overrides.get("hat",Wardrobe.ITEMS[2][int(outfit[2])][2]))

func socket(node: Node3D,bone: int,offset: Transform3D) -> void:
	add_child(node); sockets.append({"node":node,"bone":bone,"offset":offset})
	pose_dirty=true; update_clothing_pose()

func wear_headwear(kind: int,color: Color) -> void:
	if is_instance_valid(headwear_root):
		sockets=sockets.filter(func(s):return s.node!=headwear_root)
		headwear_root.free(); headwear_root=null
	if kind==0 or not is_inside_tree(): return
	headwear_root=Node3D.new(); headwear_root.name="HeroHeadwear"
	var hat=MeshInstance3D.new(); hat.mesh=Shapes.headwear(kind); hat.material_override=finish_for(color)
	hat.position=Vector3(0,-1.51,0); headwear_root.add_child(hat)
	socket(headwear_root,head_bone,Transform3D.IDENTITY)

func update_clothing_pose() -> void:
	super.update_clothing_pose()
	if not imported_ready or not is_inside_tree(): return
	var rig=relative_to_avatar(skeleton)
	for s in sockets:
		if is_instance_valid(s.node):
			var pose=rig*skeleton.get_bone_global_pose(s.bone); pose.basis=pose.basis.orthonormalized()
			var rest=rig*skeleton.get_bone_global_rest(s.bone)
			pose.basis=pose.basis*rest.basis.orthonormalized().inverse()
			s.node.transform=pose*s.offset

func hold_camera(weight: float,elevation: float) -> void:
	if not is_inside_tree(): return
	var rig=relative_to_avatar(skeleton)
	var target=Vector3(-.12,1.52,.34)+Vector3(0,elevation*.18,0)
	# Keep the lens level with the eyes, and the support hand below the handset.
	skeleton.clear_bones_global_pose_override()
	var right_at=rig*skeleton.get_bone_global_pose(hand_bone).origin
	var left_at=rig*skeleton.get_bone_global_pose(left_hand_bone).origin
	reach_hand(true,right_at.lerp(target,weight),rig); reach_hand(false,left_at.lerp(target+Vector3(.08,-.08,-.025),weight),rig)
	for side in ["R","L"]:
		for finger in ["Index","Middle","Ring","Pinky"]:
			for joint in [1,2,3]:
				var bone=skeleton.find_bone(finger+str(joint)+"."+side)
				if bone>=0: skeleton.set_bone_pose_rotation(bone,Quaternion(Vector3.RIGHT,(.15 if joint==1 else .65)*weight))
	skeleton.force_update_all_bone_transforms()
	right_hand.transform=rig*skeleton.get_bone_global_pose(hand_bone); right_hand.basis=right_hand.basis.orthonormalized()

func hold_weapon(elevation: float,aimed: bool,swing: float) -> void:
	super.hold_weapon(elevation,aimed,swing)
	if weapon_kind in [0,8]:
		limbs[0].rotation.x-=swing*.6; limbs[0].rotation.z=swing*.7
		elbows[0].rotation.x=-.25-swing*.45; update_clothing_pose()

func wear_football_kit(team: int,slot: int) -> void:
	clear_football_kit(); football_slot=slot
	football_colour=Color("e3ad34") if slot%11==0 else [Color("318e58"),Color("3269b9")][team]
	apply_outfit()
	football_root=Node3D.new(); football_root.name="FootballKit"
	var number=Label3D.new(); number.text=str(slot%11+1); number.font_size=70; number.pixel_size=.003
	number.rotation.y=PI; number.position=Vector3(0,0,-.18); number.outline_size=0; football_root.add_child(number)
	socket(football_root,skeleton.find_bone("Chest"),Transform3D.IDENTITY)
	for side in ["R","L"]:
		var sock=MeshInstance3D.new(); var mesh=CylinderMesh.new(); mesh.top_radius=.062; mesh.bottom_radius=.052; mesh.height=.29; mesh.radial_segments=10
		sock.mesh=mesh; sock.material_override=finish_for(football_colour); sock.name="FootballSock"
		socket(sock,skeleton.find_bone("LowerLeg."+side),Transform3D(Basis.IDENTITY,Vector3(0,-.19,0))); football_accessories.append(sock)
		if slot%11==0:
			if side=="R":football_accessories.append(preload("res://game_football_gloves.gd").native(clothing[1],skeleton))

func clear_football_kit() -> void:
	football_slide_left=0;frame.rotation=Vector3.ZERO
	for piece in football_accessories:
		sockets=sockets.filter(func(s):return s.node!=piece); piece.free()
	football_accessories.clear()
	if clothing.size()>1:clothing[1].show()
	if is_instance_valid(football_root):
		sockets=sockets.filter(func(s):return s.node!=football_root); football_root.free(); football_root=null
	football_slot=-1; football_colour=Color.TRANSPARENT; apply_outfit()

func set_team_colour(color: Color) -> void:
	if clothing.size()==4: clothing[1].material_override=Clothing.material(color,skin_color)
