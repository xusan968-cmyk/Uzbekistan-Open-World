extends "res://game_npc.gd"

const StoryPose = preload("res://game_story_pose.gd")
const Handset = preload("res://game_handset.gd")
var role = "Рустам"
var pose_mode = "talk"
var pose_clock = 0.0
var phone: MeshInstance3D
var seated = false

func create(label: String,female: bool=false) -> void:
	role = label
	assemble(Color("3b7686") if female else Color("a47b40"),Color("ba8c70"),false,8 if female else 6,female)
	avatar.set_character_identity(label)
	avatar.dress([3 if female else 1,0,0,0,0])
	phone = MeshInstance3D.new()
	phone.mesh = Handset.mesh()
	phone.position = Vector3(.014,-.074,.023)
	avatar.right_hand.add_child(phone)
	phone.hide()

func act(delta: float,mode: String="",clock: float=-1.0) -> void:
	if defeated: return
	pose_clock = pose_clock+delta if clock<0 else clock
	if not mode.is_empty(): pose_mode = mode
	if seated:
		avatar.pose_car_access(delta,1,0,false)
	else:
		walk(delta,Vector3.ZERO)
		StoryPose.apply(avatar,pose_mode,pose_clock)
	phone.visible = pose_mode in ["call","photo"]

func board(car: CharacterBody3D,delta: float) -> void:
	seated = true
	collision_layer = 0
	collision_mask = 0
	global_position = car.to_global(Vector3(.34,.24,-.03))
	avatar.global_rotation.y = car.global_rotation.y+PI
	act(delta)

func leave_at(at: Vector3) -> void:
	seated = false
	collision_layer = Motion.RESIDENT
	collision_mask = Motion.WORLD|Motion.RESIDENT|Motion.CAR|Motion.PLAYER
	position = at
	pose_mode = "talk"

func create_avatar() -> Node3D:
	var visual=preload("res://game_principal_avatar.gd").new()
	if not get_meta("family_cast",false):
		visual.role_hint="suit" if role=="Надира" else "hoodie"
	return visual
