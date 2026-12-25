extends Node3D
# One posed skeleton, parented to the bike. No animation player running while parked.
var rider:Node3D
var car:Node3D
func install(vehicle:Node3D):
	car=vehicle
	name="Rider"
	car.add_child(self)
	var city=get_tree().current_scene
	var family=city.get("family") if city!=null else null
	var female=family!=null and family.active=="mukhlisa"
	rider=preload("res://game_principal_avatar.gd").new()
	rider.build(Color("263549"),Color("202837"),Color("a67155"),false,female)
	add_child(rider)
	if family!=null:
		rider.dress(family.outfit)
		rider.set_clothing_colours(family.profiles[family.active].get("colours",{}))
	else:rider.dress([6,4,0,0,0])
	rider.rotation.y=PI
	rider.position=Vector3(0,.028,.16)
	rider.pose_car_access(.02,1.,0.,false)
	rider.chest.rotation.x=.36
	for i in 2:
		rider.limbs[i*2].rotation.x=-.64
		rider.elbows[i].rotation.x=-.78
	rider.update_clothing_pose()
	seat_legs()
	for finger in rider.grip_fingers:
		rider.skeleton.set_bone_pose_rotation(finger.id,finger.closed)
	var rig=rider.relative_to_avatar(rider.skeleton)
	for right in [true,false]:
		var target=rider.to_local(car.to_global(Vector3(.32 if right else -.32,1.005,-.35)))
		rider.reach_hand(right,target,rig)

func _process(_delta):
	var game=get_tree().current_scene
	if game==null:return
	var access=game.get("vehicle_access")
	if game.get("arcade_mode")!="race" and (game.get("active_car")!=car or (access!=null and access.active)):
		car.bike_rider=null
		queue_free()
		return
	var cabin=car.get_node_or_null("DriverCabin")
	visible=not (cabin!=null and cabin.visible)
	rotation.z=car.bike_body.rotation.z

# Solve the two rigid segments once in motorcycle space, with knees facing forward.
func seat_legs():
	var sk=rider.skeleton
	var rig=global_transform.affine_inverse()*sk.global_transform
	var inv=rig.affine_inverse()
	for i in 2:
		var upper=rider.mapped_bones[3+i]
		var lower=rider.mapped_bones[7+i]
		var foot=rider.mapped_bones[9+i]
		var hip=sk.get_bone_global_pose(upper)
		var thigh=sk.get_bone_global_rest(upper)
		var shin=sk.get_bone_global_rest(lower)
		var boot=sk.get_bone_global_rest(foot)
		var h=rig*hip.origin
		var side=signf(h.x)
		var a=(rig*thigh.origin).distance_to(rig*shin.origin)
		var b=(rig*shin.origin).distance_to(rig*boot.origin)
		var target=Vector3(side*.255,.39,.15)
		var axis=h.direction_to(target)
		var d=clampf(h.distance_to(target),absf(a-b)+.005,a+b-.005)
		var along=(a*a-b*b+d*d)/(2.*d)
		var bend=Vector3(side*.23,0,-1).slide(axis).normalized()
		var k=h+axis*along+bend*sqrt(maxf(0.,a*a-along*along))
		var toe=h+axis*d
		var knee_at=inv*k
		var ankle=inv*toe
		hip.basis=Basis(Quaternion(thigh.origin.direction_to(shin.origin),hip.origin.direction_to(knee_at)))*thigh.basis
		shin.basis=Basis(Quaternion(shin.origin.direction_to(boot.origin),knee_at.direction_to(ankle)))*shin.basis
		shin.origin=knee_at
		boot.origin=ankle
		sk.set_bone_global_pose_override(upper,hip,1.,true)
		sk.set_bone_global_pose_override(lower,shin,1.,true)
		sk.set_bone_global_pose_override(foot,boot,1.,true)
	sk.force_update_all_bone_transforms()
