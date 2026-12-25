extends RefCounted
## Shared arcade flight dynamics for both combatants, in SI units.
const ANGULAR_ACCEL=1.15
const MAX_G=6.0
var angular_velocity=Vector3.ZERO
var speed=85.0
var throttle=.72
var bank=0.0
var initialized=false

func seed(body: CharacterBody3D,initial_speed: float,power: float) -> void:
	speed=initial_speed; throttle=power; body.velocity=-body.global_basis.z*speed
	angular_velocity=Vector3.ZERO; initialized=true

func advance(body: CharacterBody3D,delta: float,desired: Basis,power: float) -> bool:
	throttle=clampf(throttle+power*delta*.40,.12,1)
	var current=body.global_basis.get_rotation_quaternion().normalized()
	var target=desired.get_rotation_quaternion().normalized()
	var error=(current.inverse()*target).normalized()
	if error.w<0: error=Quaternion(-error.x,-error.y,-error.z,-error.w)
	# atan2 remains stable near identity, unlike acos/get_axis on float noise.
	var vector=Vector3(error.x,error.y,error.z)
	var angle=2*atan2(vector.length(),error.w)
	var axis=vector.normalized() if angle>.0004 else Vector3.ZERO
	var limit=clampf(9.81*MAX_G/maxf(40,speed),.40,1.05)
	var requested=axis*minf(limit,minf(angle*2.0,sqrt(2*ANGULAR_ACCEL*angle)))
	angular_velocity=angular_velocity.move_toward(requested,ANGULAR_ACCEL*delta).limit_length(limit)
	var rate=angular_velocity.length()
	if angle<.0004 and rate<.0004:
		angular_velocity=Vector3.ZERO; body.global_basis=Basis(target)
	elif rate>.00001: body.global_basis=Basis(current*Quaternion(angular_velocity/rate,rate*delta)).orthonormalized()
	var forward=-body.global_basis.z
	# Climbing and hard turns consume speed; momentum catches up to the nose gradually.
	var desired_speed=clampf(lerpf(48,128,throttle)-maxf(0,forward.y)*18-rate*10,36,138)
	speed=move_toward(speed,desired_speed,delta*(10 if desired_speed>speed else 7))
	var sink=(1-smoothstep(36,65,speed))*8.0
	body.velocity=body.velocity.lerp(forward*speed+Vector3.DOWN*sink,1-exp(-delta*2.6))
	bank=lerpf(bank,clampf(angular_velocity.y*speed*.035,-1.05,1.05),1-exp(-delta*3))
	var hit=body.move_and_collide(body.velocity*delta)
	return hit==null and body.global_position.y>2 and body.global_position.y<1100
