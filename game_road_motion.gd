extends RefCounted
const CRUISE_SPEED := 75.0/3.6
const BRAKING := 6.6
const Motion = preload("res://game_motion.gd")

static func hit_person(contact: KinematicCollision3D,velocity: Vector3,cooldowns: Dictionary) -> bool:
	if contact==null or velocity.length()<2.5: return false
	var person = contact.get_collider()
	if person==null or not person.has_method("receive_vehicle_hit"): return false
	if -velocity.dot(contact.get_normal())<velocity.length()*.22: return false
	var now := Time.get_ticks_msec()
	for key in cooldowns.keys():
		if now-cooldowns[key]>1000: cooldowns.erase(key)
	var key: int = person.get_instance_id()
	if cooldowns.has(key): return false
	cooldowns[key] = now
	person.receive_vehicle_hit(velocity.normalized(),velocity.length())
	return true

static func clearance(car: PhysicsBody3D,heading: Vector3,speed: float,exclude: Array[RID]) -> float:
	var side := heading.cross(Vector3.UP)
	var start := car.global_position+heading*2.2+Vector3.UP*.65
	var reach := maxf(9.0,speed*speed/(2*BRAKING)+7)
	var best := INF
	for offset in [-.65,0.0,.65]:
		var origin: Vector3 = start+side*offset
		var ray := PhysicsRayQueryParameters3D.create(origin,origin+heading*reach,Motion.WORLD|Motion.CAR|Motion.RESIDENT|Motion.PLAYER,exclude)
		var hit = car.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty(): best = minf(best,origin.distance_to(hit.position))
	return best
