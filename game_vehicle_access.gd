extends RefCounted

const Motion = preload("res://game_motion.gd")
const ANIMATION_TIME = 1.18
const DOOR_ANGLE = 1.02
const DRIVER_EXIT_TIME = .88
var active = false
var entering = false
var side = -1
var door: Node3D
var closed_yaw = 0.0
var handle=Vector3.ZERO
var door_span=1.06

static func aperture(leaf:Node3D) -> float:
	if leaf is MeshInstance3D and leaf.mesh!=null:
		return clampf(leaf.get_aabb().end.z,.87,1.3)
	return 1.06
var path = PackedVector3Array()
var distance_to_door = 0.0
var walk_time = 0.0
var elapsed = 0.0
var standing = Vector3.ZERO
var ground_level = 0.0
var seat = Vector3.ZERO
var seat_blend = 0.0
var approach_yaw = 0.0
var driver: CharacterBody3D
var driver_landing = Vector3.ZERO
var driver_sequence = false
var driver_standing_y = 0.0

func choose(game: Node3D,car: CharacterBody3D,getting_in: bool,required_side: int = 0) -> Dictionary:
	var best: Dictionary = {}
	var closest = INF
	for door_side in [-1,1]:
		if required_side!=0 and door_side!=required_side: continue
		var leaf: Node3D = car.front_doors.get(door_side)
		var hinge = car.to_local(leaf.global_position).z if leaf!=null else -.88
		var span=aperture(leaf)
		var curb = car.to_global(Vector3(door_side*(car.half_extent.x+.62),0,hinge+span*.87))
		var point = ground(game,curb)
		if not point.is_finite() or not game.exit_space_is_clear(point,true): continue
		var room_start = car.to_global(Vector3(door_side*(car.half_extent.x+.08),.95,hinge+.25))
		var room_end = room_start+car.global_basis.x*door_side*span*sin(DOOR_ANGLE)
		if not clear_segment(game,room_start,room_end,car.get_rid()): continue
		if not getting_in:
			return {"side":door_side,"point":point,"path":PackedVector3Array()}
		var route = walk_around(game,car,point,door_side)
		if route.is_empty(): continue
		var length = walk_length(route)
		if length>=closest: continue
		var landing = Vector3.INF
		if required_side!=0:
			for drift in [-1.18,1.32]:
				var candidate = ground(game,point+car.global_basis.x*door_side*.85+car.global_basis.z*drift)
				if candidate.is_finite() and game.exit_space_is_clear(candidate,true) and clear_segment(game,point+Vector3.UP*.66,candidate+Vector3.UP*.66):
					landing = candidate
					break
			if not landing.is_finite(): continue
		best = {"side":door_side,"point":point,"path":route,"driver_landing":landing}
		closest = length
	return best

func walk_around(game: Node3D,car: CharacterBody3D,point: Vector3,door_side: int) -> PackedVector3Array:
	var start: Vector3 = game.player.global_position
	if clear_segment(game,start+Vector3.UP*.68,point+Vector3.UP*.68):
		return PackedVector3Array([start,point])
	var local = car.to_local(start)
	var cheapest = INF
	var path_to_door = PackedVector3Array()
	for end in [-1,1]:
		var edge: float = end*(car.half_extent.y+.74)
		var near_corner = ground(game,car.to_global(Vector3(signf(local.x)*(car.half_extent.x+.73),0,edge)))
		var far_corner = ground(game,car.to_global(Vector3(door_side*(car.half_extent.x+.73),0,edge)))
		if not near_corner.is_finite() or not far_corner.is_finite(): continue
		var points = PackedVector3Array([start,near_corner,far_corner,point])
		var clear = true
		for i in range(1,points.size()):
			if not clear_segment(game,points[i-1]+Vector3.UP*.68,points[i]+Vector3.UP*.68):
				clear = false
				break
		var meters = walk_length(points)
		if clear and meters<cheapest:
			path_to_door = points
			cheapest = meters
	return path_to_door

func ground(game: Node3D,at: Vector3) -> Vector3:
	var hit: Dictionary = game.ray(at+Vector3.UP*.91,at-Vector3.UP*1.32)
	if hit.is_empty() or absf(hit.position.y-at.y)>.65 or hit.normal.y<.65: return Vector3.INF
	return hit.position+Vector3.UP*.029

func clear_segment(game: Node3D,start: Vector3,finish: Vector3,exclude: RID=RID()) -> bool:
	if start.distance_squared_to(finish)<.002: return true
	var skip: Array[RID] = [game.player.get_rid()]
	if exclude.is_valid(): skip.append(exclude)
	var ray = PhysicsRayQueryParameters3D.create(start,finish,Motion.WORLD | Motion.CAR,skip)
	ray.hit_from_inside = true
	return game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func walk_length(points: PackedVector3Array) -> float:
	var length = 0.0
	for i in range(1,points.size()): length += points[i-1].distance_to(points[i])
	return length

func start(game: Node3D,car: CharacterBody3D,plan: Dictionary,getting_in: bool,occupant: CharacterBody3D = null) -> void:
	active = true
	entering = getting_in
	side = plan["side"]
	standing = car.to_local(plan["point"])
	ground_level = plan["point"].y
	path = plan["path"]
	distance_to_door = walk_length(path)
	walk_time = distance_to_door/3.5
	elapsed = 0.0
	seat_blend = 0.0 if entering else 1.0
	door = car.front_doors.get(side)
	closed_yaw = door.rotation.y if door!=null else 0.0
	door_span=aperture(door)
	if door!=null:
		var height=1.08 if car.get_meta("cabin_model","")=="pickup" else .89
		handle=door.to_local(car.to_global(Vector3(side*(car.half_extent.x-.022),height,car.to_local(door.global_position).z+door_span*.84)))
	approach_yaw = game.yaw
	var wheel: Node3D = car.steering_wheel
	seat = car.to_local(wheel.global_position)+Vector3(0,-1.42,.43) if wheel!=null else Vector3(-.39,-.31,.09)
	if car.get_meta("cabin_model","")=="bike":seat=Vector3(0,-.036,.16)
	driver = occupant
	driver_sequence = occupant!=null
	if driver_sequence:
		driver_standing_y = plan["driver_landing"].y
		driver_landing = car.to_local(plan["driver_landing"])
		pose_driver(car,0.0,0.0)
	game.player.set_seated(true)
	if not entering:
		game.player.global_position = car.to_global(seat)
		var direction = -car.global_basis.z
		game.player.avatar.rotation.y = atan2(direction.x,direction.z)
		game.player.avatar.pose_car_access(0.0,1.0,0.0,side<0)
	game.player.show()
	var equipment = game.get("weapons")
	if equipment!=null:
		equipment.release_trigger()
		equipment.mount.hide()

func advance(game: Node3D,delta: float) -> bool:
	var car: CharacterBody3D = game.active_car
	elapsed += delta
	if elapsed<walk_time:
		if driver!=null: pose_driver(car,0.0,delta)
		walk_to_door(game,delta)
		return false
	var delay = DRIVER_EXIT_TIME if driver_sequence else 0.0
	var action_time = elapsed-walk_time
	if driver!=null:
		var pull = clampf(action_time/DRIVER_EXIT_TIME,0.0,1.0)
		pose_driver(car,pull,delta)
		var toward = -car.global_basis.x*side
		game.player.heading = atan2(toward.x,toward.z)
		game.player.avatar.rotation.y = game.player.heading
		standing.y = ground_level-car.global_position.y
		game.player.global_position = car.to_global(standing)
		game.player.avatar.pose_car_access(delta,0.0,.85*smoothstep(.04,.50,pull),side<0)
		game.yaw = lerp_angle(approach_yaw,car.rotation.y+side*.47,smoothstep(0.0,.7,pull))
		if door!=null: door.rotation.y = closed_yaw+side*DOOR_ANGLE*smoothstep(.0,.32,pull)
		if pull<1.0: return false
		game.traffic.release_driver(driver,car.global_basis.x*side)
		driver = null
	var phase = clampf((action_time-delay)/ANIMATION_TIME,0,1)
	var seated_progress = smoothstep(.27,.78,phase)
	seat_blend = seated_progress if entering else 1.0-seated_progress
	var opening = (1.0 if driver_sequence else smoothstep(.06,.30,phase))*(1.0-smoothstep(.73,.99,phase))
	if door!=null:
		door.rotation.y = closed_yaw+side*DOOR_ANGLE*opening
	standing.y = ground_level-car.global_position.y
	var outside: Vector3 = car.to_global(standing)
	var path_to_seat = standing.lerp(seat,seat_blend)
	var duck=sin(PI*seat_blend)
	path_to_seat.y += duck*(.14 if car.get_meta("cabin_model","")=="bike" else -.14)
	path_to_seat.z += duck*door_span*.115
	game.player.global_position = car.to_global(path_to_seat)
	var inward: Vector3 = -car.global_basis.x*side
	var forward: Vector3 = -car.global_basis.z
	var outside_yaw = atan2(inward.x,inward.z)
	if not entering:
		outside_yaw = lerp_angle(outside_yaw,atan2(-inward.x,-inward.z),smoothstep(.58,.94,phase))
	var body_yaw = lerp_angle(outside_yaw,atan2(forward.x,forward.z),smoothstep(.12,.92,seat_blend))
	game.player.heading = body_yaw
	game.player.avatar.rotation.y = body_yaw
	var reach = sin(PI*smoothstep(0.0,.34,phase))*.88+sin(PI*smoothstep(.71,1.0,phase))*.58
	game.player.avatar.pose_car_access(delta,seat_blend,reach,side<0)
	if door!=null and game.player.avatar.has_method("reach_hand"):
		var avatar=game.player.avatar
		var right=side<0 if entering else side>0
		var rig=avatar.relative_to_avatar(avatar.skeleton)
		var bone=avatar.hand_bone if right else avatar.left_hand_bone
		var rest:Vector3=rig*avatar.skeleton.get_bone_global_pose(bone).origin
		var grab=smoothstep(.0,.08,phase)*(1.-smoothstep(.27,.44,phase))
		grab+=smoothstep(.58,.73,phase)*(1.-smoothstep(.94,1.,phase))
		var near_handle=handle-Vector3(side*.11*seat_blend,0,0)
		var target:Vector3=avatar.to_local(door.to_global(near_handle))
		avatar.reach_hand(right,rest.lerp(target,grab),rig)
		avatar.pose_dirty=true
	game.yaw = lerp_angle(approach_yaw,car.rotation.y+side*.47,smoothstep(0,.60,phase))
	if phase<1: return false
	if entering: game.player.set_seated(true)
	else: game.player.stand_at(outside)
	cancel()
	return true

func pose_driver(car: CharacterBody3D,phase: float,delta: float) -> void:
	var blend = smoothstep(.20,.95,phase)
	driver_landing.y = driver_standing_y-car.global_position.y
	var local = seat.lerp(driver_landing,blend)
	local.y -= sin(PI*blend)*.10
	driver.global_position = car.to_global(local)
	var forward = -car.global_basis.z
	var outside = car.global_basis.x*side
	driver.avatar.rotation.y = lerp_angle(atan2(forward.x,forward.z),atan2(outside.x,outside.z),blend)
	driver.avatar.pose_car_access(delta,1.0-blend,.35*sin(PI*blend),side<0)

func walk_to_door(game: Node3D,delta: float) -> void:
	var along = elapsed/walk_time*distance_to_door
	for i in range(1,path.size()):
		var segment = path[i]-path[i-1]
		if segment.length()<along:
			along -= segment.length()
			continue
		game.player.global_position = path[i-1]+segment.normalized()*along
		game.player.heading = lerp_angle(game.player.heading,atan2(segment.x,segment.z),minf(1.0,delta*14))
		game.player.avatar.rotation.y = game.player.heading
		game.player.avatar.animate(delta,3.5,false)
		return

func cancel() -> void:
	if is_instance_valid(door): door.rotation.y = closed_yaw
	door = null
	if is_instance_valid(driver): driver.queue_free()
	driver = null
	driver_sequence = false
	active = false
	path.clear()
