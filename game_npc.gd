extends CharacterBody3D

signal knocked_out(unit: CharacterBody3D)
const AIBudget = preload("res://game_ai_budget.gd")
const Avatar = preload("res://game_avatar.gd")
const Session = preload("res://game_session.gd")
const Motion = preload("res://game_motion.gd")
const CROWD_FULL_RANGE_SQ = 32.0*32.0
const CROWD_SIM_RANGE_SQ = 100.0*100.0
var avatar: Node3D
var path: PackedVector3Array
var pace = 1.65
var crowd_time = 0.0
var probe_every_step = true
var path_index = 0
var detour: Array[Vector3] = []
var next_obstacle_check = 0.0
var perception_interval = .20
var perception_phase = 0.0
var logic_sleeping = false
var perception_checks = 0
var patrol_origin: Vector3
var facing = 0.0
var stalled_for = 0.0
var refresh_in = 0.0
var health = 100
var body_armor=0
var vehicle_fall := 0.0
var dazed = 0.0
var knockback = Vector3.ZERO
var is_police = false
var defeated = false
var time_down = 0.0
var collider: CollisionShape3D
var head_target: Area3D
var patrol_label: Label3D
var panic_left = 0.0

func assemble(shirt: Color, skin: Color, officer: bool, style: int, feminine: bool) -> void:
	perception_phase = fposmod(style * .61803398875, 1.0) * .20
	next_obstacle_check = perception_phase
	is_police = officer
	health = 100
	collision_layer = Motion.RESIDENT
	collision_mask = Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR
	floor_snap_length = .45
	var shape = CapsuleShape3D.new()
	shape.height = 1.73
	shape.radius = .26
	collider = CollisionShape3D.new()
	collider.position.y = .865
	collider.shape = shape
	add_child(collider)
	avatar = create_avatar()
	var trousers = Color("172535") if officer else [Color("4b4b68"),Color("5c5b48"),Color("364858")][style%3] as Color
	avatar.build(shirt,trousers,skin,officer,feminine,(style>>1)+posmod(style,3),officer)
	preload("res://game_citizen_appearance.gd").apply(avatar,officer,style)
	avatar.scale *= 1.0 + float(style % 5 - 2) * .022
	add_child(avatar)
	head_target = Area3D.new()
	head_target.collision_layer = Motion.HEAD_TARGET
	head_target.collision_mask = 0
	head_target.monitoring = false
	head_target.monitorable = false
	head_target.position = Vector3(0,1.609,-.014)
	head_target.set_meta("resident",self)
	var hit_shape = CapsuleShape3D.new()
	hit_shape.height = .25
	hit_shape.radius = .090
	var head_collider = CollisionShape3D.new()
	head_collider.shape = hit_shape
	head_target.add_child(head_collider)
	avatar.upper_geometry.add_child(head_target)
	pace = 5.25 if officer else 1.35 + .17 * (style%5)
	if officer:
		var badge = Label3D.new()
		badge.text = "POLICE"
		badge.position.y = 2.1
		badge.font_size = 26
		badge.pixel_size = .005
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.modulate = Color("9fd9ff")
		add_child(badge)
		patrol_label = badge

func follow(route_points: PackedVector3Array) -> void:
	path = route_points
	path_index = 0
	stalled_for = 0.0
	detour.clear()
	next_obstacle_check = perception_phase

func route_complete() -> bool:
	return (detour.is_empty() and path_index>=path.size()) or stalled_for>1.6

func crowd_step(delta: float, distance_sq: float, phase: int) -> float:
	var light = Session.performance==Session.HIGH_FPS
	var configured: int = Session.world_rules().npc_range
	var sleep_range = float(configured) if configured>0 else (78.0 if light else 100.0)
	var wake_range = sleep_range - 8.0
	var reacting := dazed>0.0 or knockback.length_squared()>.01 or vehicle_fall>0.0 or panic_left>0.0
	if reacting:
		set_logic_sleeping(false)
	elif not logic_sleeping and distance_sq > sleep_range * sleep_range:
		set_logic_sleeping(true)
	elif logic_sleeping and distance_sq < wake_range * wake_range:
		set_logic_sleeping(false)
	if logic_sleeping:
		crowd_time = 0.0
		return 0.0
	perception_interval = .20 if distance_sq < 35.0 * 35.0 else .40
	crowd_time += delta
	probe_every_step = reacting or distance_sq<12.0*12.0
	var full_rate = reacting or distance_sq<=(24.0*24.0 if light else CROWD_FULL_RANGE_SQ)
	var stride = 1 if full_rate else (4 if light and distance_sq>52.0*52.0 else (3 if distance_sq>64.0*64.0 else 2))
	if Engine.get_physics_frames()%stride!=phase%stride: return 0.0
	var step = minf(crowd_time,delta*4.0)
	crowd_time = 0.0
	return step

func set_logic_sleeping(sleeping: bool) -> void:
	if logic_sleeping == sleeping: return
	logic_sleeping = sleeping
	set_process(not sleeping)
	set_physics_process(not sleeping)
	# Movement and animation are manager-driven; its crowd_step also gates direct calls.
	# Keep collision and headshot shapes active, including for distant sniper shots.
	if not sleeping: next_obstacle_check = perception_phase

func follow_route(delta: float, physics_delta: float = 0.0) -> void:
	while not detour.is_empty():
		var offset = (detour[0]-global_position)*Vector3(1,0,1)
		if offset.length_squared()>.075:
			walk(delta,offset.normalized(),physics_delta)
			return
		detour.pop_front()
	next_obstacle_check -= delta
	while path_index < path.size():
		var offset = (path[path_index] - global_position) * Vector3(1,0,1)
		if offset.length_squared() > .55:
			var heading = offset.normalized()
			if next_obstacle_check<=0 and dazed<=0 and AIBudget.permit(&"pedestrian_obstacles", 2):
				next_obstacle_check = perception_interval
				perception_checks += 1
				var vehicle = car_ahead(offset)
				if vehicle!=null:
					detour_around(vehicle,heading)
					if not detour.is_empty():
						heading = ((detour[0]-global_position)*Vector3(1,0,1)).normalized()
			walk(delta,heading,physics_delta)
			return
		path_index += 1
	walk(delta,Vector3.ZERO,physics_delta)

func car_ahead(offset: Vector3) -> Node3D:
	var clearance = offset.normalized().cross(Vector3.UP)*.23
	var probe = global_position+Vector3.UP*.68
	var travel = offset.limit_length(3.6)
	for lane in [Vector3.ZERO,clearance,-clearance]:
		var query = PhysicsRayQueryParameters3D.create(probe+lane,probe+lane+travel,Motion.CAR)
		var hit = get_world_3d().direct_space_state.intersect_ray(query)
		var obstacle: Node3D = hit.get("collider")
		if obstacle!=null and obstacle.has_method("footprint"):
			return obstacle
	return null

func detour_around(vehicle: Node3D, heading: Vector3) -> void:
	var pad = vehicle.footprint()+Vector2(.64,.67)
	var end_index = path_index
	while end_index<path.size() and within_footprint(vehicle.to_local(path[end_index]),pad):
		end_index += 1
	var destination = path[end_index] if end_index<path.size() else global_position+heading*(2.0*pad.length()+.5)
	var corners: Array[Vector3] = []
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		var point = vehicle.to_global(Vector3(corner.x*pad.x,0,corner.y*pad.y))
		point.y = global_position.y
		corners.append(point)
	var best = INF
	for i in range(corners.size()):
		var first = corners[i]
		if not detour_segment_clear(global_position,first):
			continue
		for j in [i,posmod(i+1,4),posmod(i-1,4)]:
			var last = corners[j]
			if not detour_segment_clear(first,last) or not detour_segment_clear(last,destination):
				continue
			var distance = global_position.distance_to(first)+first.distance_to(last)+last.distance_to(destination)
			var side_bias = .20*signf((first-global_position).dot(heading.cross(Vector3.UP)))
			if distance+side_bias<best:
				best = distance+side_bias
				detour.assign([first] if i==j else [first,last])
	if not detour.is_empty():
		path_index = end_index
		stalled_for = 0

func within_footprint(local_point: Vector3, pad: Vector2) -> bool:
	return absf(local_point.x)<pad.x and absf(local_point.z)<pad.y

func detour_segment_clear(a: Vector3,b: Vector3) -> bool:
	var motion = (b-a)*Vector3(1,0,1)
	if motion.length_squared()<.008:
		return true
	var side = motion.normalized().cross(Vector3.UP)*.30
	var start = a+Vector3.UP*.67
	for offset in [Vector3.ZERO,side,-side]:
		var query = PhysicsRayQueryParameters3D.create(start+offset,start+offset+motion,Motion.WORLD | Motion.CAR)
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return false
	return true

func walk(delta: float, heading: Vector3, physics_delta: float = 0.0) -> void:
	if defeated: return
	dazed = maxf(0,dazed-delta)
	knockback = knockback.move_toward(Vector3.ZERO,delta*8.0)
	var walk_velocity = (Vector3.ZERO if dazed>0 else heading*(maxf(pace,4.7) if panic_left>0 else pace)) + knockback
	velocity.x = walk_velocity.x
	velocity.z = walk_velocity.z
	velocity.y = -.25 if is_on_floor() else velocity.y - 16 * delta
	# A flat walk already has a swept collision test in move_and_slide.
	# Probe a curb after first contact, or proactively close to the player.
	var blocked: bool = is_on_wall() or stalled_for>0.0
	if blocked or probe_every_step:
		var probe: Vector3 = walk_velocity * delta
		# A short downcast at the rounded capsule edge only hits the curb corner.
		# Check support farther ahead without extending the actual swept movement.
		if blocked and probe.length_squared()>.0001 and probe.length_squared()<.14*.14:
			probe = probe.normalized()*.14
		Motion.step_up(self,probe,.36)
	# move_and_slide uses one engine tick internally. Cover elapsed motion when
	# the crowd scheduler skipped a tick, while leaving continuous sweeps in place.
	var tick_scale = delta/physics_delta if physics_delta>0.0 else 1.0
	velocity *= tick_scale
	move_and_slide()
	velocity /= tick_scale
	var measured = Vector2(get_real_velocity().x,get_real_velocity().z).length()/tick_scale
	if heading.length_squared() > .02 and dazed==0:
		facing = lerp_angle(facing, atan2(heading.x,heading.z), minf(delta * 9,1))
		avatar.rotation.y = facing
		stalled_for = stalled_for + delta if measured < .2 else 0.0
	avatar.rotation.z = lerpf(avatar.rotation.z,0.0,minf(delta*10,1))
	avatar.animate(delta,0.0 if dazed>0 else measured)
	if panic_left>0 and dazed<=0 and vehicle_fall<=0:
		avatar.chest.rotation.x -= .13
		for elbow in avatar.elbows: elbow.rotation.x = -.85
		avatar.update_clothing_pose()
	if vehicle_fall>0: vehicle_fall = preload("res://game_impact_pose.gd").advance(avatar,vehicle_fall,delta)

func receive_vehicle_hit(direction: Vector3, impact_speed: float) -> void:
	set_logic_sleeping(false)
	if defeated: return
	if impact_speed>=6.0:
		receive_weapon_hit(roundi((impact_speed-3)*4.4),direction)
		if defeated: return
	if impact_speed>=4: vehicle_fall = preload("res://game_impact_pose.gd").DURATION
	knockback = direction * clampf(impact_speed*.64,2.4,9.4)
	dazed = maxf(dazed,clampf(impact_speed*.16,.40,2.7))

func receive_weapon_hit(points: int, direction: Vector3) -> void:
	var absorbed=mini(body_armor,ceili(points*.6));body_armor-=absorbed;points-=absorbed
	set_logic_sleeping(false)
	if defeated: return
	if points>0:preload("res://game_hit_feedback.gd").hit(self,direction)
	if points>0 and is_inside_tree(): get_tree().call_group("ffc_civilian_crowds","frighten",global_position,38.0)
	health = maxi(0,health-points)
	if health==0:
		defeated = true
		velocity = Vector3.ZERO
		knockback = Vector3.ZERO
		if avatar.has_method("start_death"): avatar.start_death()
		else:
			avatar.position.y = .27
			avatar.rotation.x = -PI*.5
			avatar.rotation.z = 0
		collision_layer = 0
		collision_mask = 0
		collider.set_deferred("disabled",true)
		head_target.set_deferred("collision_layer",0)
		if patrol_label!=null: patrol_label.hide()
		knocked_out.emit(self)
		return
	knockback = direction * 2.5
	dazed = maxf(dazed,3.2 if health==0 else .43)

func receive_headshot(points: int,direction: Vector3) -> void:
	var armor=body_armor;body_armor=0;receive_weapon_hit(points,direction);body_armor=armor

func receive_typed_hit(points: int,direction: Vector3,kind: StringName) -> bool:
	if defeated:return false
	receive_weapon_hit(points,direction)
	if kind==&"explosion" and not defeated:
		vehicle_fall=preload("res://game_impact_pose.gd").DURATION;knockback=direction.normalized()*6
	return true

func create_avatar() -> Node3D:
	var visual=preload("res://game_imported_avatar.gd").new()
	visual.role_hint=str(get_meta("npc_visual_role","police" if is_police else ""))
	return visual
