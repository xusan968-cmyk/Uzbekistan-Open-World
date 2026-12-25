extends RefCounted

const Motion = preload("res://game_motion.gd")
const SHOULDER = .68
const DISTANCE = 2.25
var blend = 0.0

func advance(delta: float,wanted: bool) -> void:
	blend = lerpf(blend,1.0 if wanted else 0.0,1.0-exp(-delta*12.0))
	if blend<.001: blend = 0.0
	elif blend>.999: blend = 1.0

func apply(camera: Camera3D,player: Node3D,rotation: Vector3) -> void:
	var basis = Basis.from_euler(rotation)
	var head = player.global_position+Vector3.UP*1.55
	var focus = head+basis.x*SHOULDER*blend
	var target = focus+basis.z*lerpf(5.0,DISTANCE,blend)
	var query = PhysicsRayQueryParameters3D.create(head,target,Motion.WORLD)
	var hit = player.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty(): target = head.move_toward(target,maxf(.12,head.distance_to(hit.position)-.20))
	camera.global_transform = Transform3D(basis,target)
