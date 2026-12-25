extends "res://game_car.gd"

const PoliceAudio = preload("res://game_police_audio.gd")
const SIREN_RANGE = 182.0
enum { PURSUE, ROADBLOCK_APPROACH, ROADBLOCK_TURN, ROADBLOCK_HOLD, RAMMING }
var route: PackedVector3Array
var next_point = 0
var segment_start = Vector3.ZERO
var planned_target: Vector3
var check_route_in = 0.0
var needs_route = false
var blocked_for = 0.0
var backing_for = 0.0
var backup_turn = 0.0
var lamps: Array[StandardMaterial3D] = []
var beacon_time = 0.0
var siren: AudioStreamPlayer3D
var priority_siren = false
var yelp: AudioStreamPlayer3D
var siren_mix = 0.0
var siren_cover = 0.0
var siren_blocked = false
var siren_scan = 0.0
var driver_out = false
var unloading = false
var crew: Array[CharacterBody3D] = []
var squad_index = 0
var obstacle_poll = 0.0
var clearance = INF
var friendly_ahead = false
var tactic = PURSUE
var tactic_time = 0.0
var tactic_retry = 0.0
var barrier = Vector3.ZERO
var barrier_heading = Vector3.ZERO

func prepare(visual: Node3D) -> void:
	assemble(visual,"police")
	top_speed = ROAD_SPEED
	steering_gain = 1.20
	var lights = ["Lightbar_Red", "Lightbar_Blue"]
	for index in range(lights.size()):
		var lamp = visual.find_child(lights[index],true,false) as MeshInstance3D
		if lamp==null: continue
		var finish = StandardMaterial3D.new()
		finish.albedo_color = [Color("df2638"),Color("3686ff")][index]
		finish.emission_enabled = true
		finish.emission = finish.albedo_color
		finish.emission_energy_multiplier = .2
		finish.roughness = .3
		lamp.material_override = finish
		lamps.append(finish)
	siren = siren_emitter(false)
	yelp = siren_emitter(true)

func _ready() -> void:
	priority_siren = true
	if siren.stream!=null:
		siren.play(fposmod(squad_index*.97,siren.stream.get_length()))
	if yelp.stream!=null:
		yelp.play(fposmod(squad_index*.47,yelp.stream.get_length()))
	engine_stopped.connect(stop_sirens)

func siren_emitter(fast: bool) -> AudioStreamPlayer3D:
	var speaker = AudioStreamPlayer3D.new()
	speaker.position = Vector3(0,1.49,.17)
	speaker.stream = PoliceAudio.siren_loop(fast)
	speaker.unit_size = 24.0
	speaker.max_distance = SIREN_RANGE
	speaker.max_db = -7.0
	speaker.volume_db = -66.0 if fast else -10.0
	speaker.attenuation_filter_cutoff_hz = 4600.0
	speaker.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
	add_child(speaker)
	return speaker

func stop_sirens() -> void:
	priority_siren = false
	if siren!=null:
		siren.stop()
		yelp.stop()

func has_priority_siren() -> bool:
	return priority_siren and not disabled and not driver_out and not unloading

func update_sirens(delta: float) -> void:
	if siren==null or disabled:
		return
	var listener = get_viewport().get_camera_3d()
	if listener==null:
		return
	var center = siren.global_position
	var distance = center.distance_to(listener.global_position)
	var quick = (1.0-smoothstep(24.0,53.0,distance)) if not driver_out and absf(speed)>2.7 else 0.0
	siren_mix = move_toward(siren_mix,quick,delta*1.55)
	siren_scan -= delta
	if siren_scan<=0:
		siren_scan = .26
		var query = PhysicsRayQueryParameters3D.create(center,listener.global_position,Motion.WORLD)
		siren_blocked = distance>3.0 and not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	siren_cover = move_toward(siren_cover,float(siren_blocked),delta*2.4)
	var volume = -10.0-9.0*siren_cover-minf(3.6,squad_index*1.2)
	var cutoff = lerpf(4600.0,1450.0,siren_cover)
	var pitch_offset = 1.0+.024*posmod(squad_index,4)
	for voice in [siren,yelp]:
		voice.pitch_scale = pitch_offset
		voice.attenuation_filter_cutoff_hz = cutoff
	siren.volume_db = volume+linear_to_db(maxf(.001,1.0-siren_mix))
	yelp.volume_db = volume-1.3+linear_to_db(maxf(.001,siren_mix))

func steer_along(path: PackedVector3Array, destination: Vector3) -> void:
	route = path
	next_point = 0
	segment_start = position
	planned_target = destination
	check_route_in = 1.1
	needs_route = false

func has_arrived() -> bool:
	return next_point>=route.size()

func follow_streets(delta: float, night: bool) -> void:
	update_sirens(delta)
	beacon_time += delta
	var tick = posmod(floori(beacon_time*9.0),8)
	for index in range(lamps.size()):
		var bright = not disabled and (tick==index*4 or tick==index*4+2)
		lamps[index].emission_energy_multiplier = 3.8 if bright else .16
	if driver_out or disabled or unloading:
		end_tactic()
		drive(delta,0,0,true,night)
		return
	if tactic!=PURSUE and drive_tactic(delta,night): return
	check_route_in -= delta
	if backing_for>0:
		backing_for = maxf(0,backing_for-delta)
		var room_to_reverse = scan_obstacles(-forward_on_road(),4.2).x>1.15
		drive(delta,-.72 if room_to_reverse else 0.0,backup_turn,not room_to_reverse,night)
		return
	while next_point<route.size() and reached(route[next_point]):
		segment_start = route[next_point]
		next_point += 1
	if has_arrived():
		drive(delta,0,0,true,night)
		return
	var focus = look_ahead(clampf(3.4+absf(speed)*.42,4.5,12.5))
	var offset = (focus-global_position)*Vector3(1,0,1)
	var desired_heading = atan2(-offset.x,-offset.z)
	var angle = angle_difference(rotation.y,desired_heading)
	var turn = clampf(-angle*1.95,-1,1)
	var desired_speed = lerpf(top_speed,4.6,smoothstep(.10,1.05,absf(angle)))
	var remaining = length_ahead(38.0)
	if remaining<38.0: desired_speed = minf(desired_speed,sqrt(maxf(3,remaining-1.8)*5.6))
	obstacle_poll -= delta
	if obstacle_poll<=0:
		var probes = scan_obstacles(forward_on_road(),clampf(speed*speed/25.0+5.5,8,22))
		clearance = probes.x
		friendly_ahead = probes.y>0
		obstacle_poll = .095
	var obstacle_speed = sqrt(maxf(0,clearance-2.4)*7.5)
	desired_speed = minf(desired_speed,obstacle_speed)
	var before = global_position
	var throttle = clampf((desired_speed-speed)*.35,0,1)
	drive(delta,throttle,turn,speed>desired_speed+.85 or desired_speed<.3,night)
	if (global_position-before).length_squared()<pow(delta*.85,2):
		blocked_for += delta
		if blocked_for>(3.2 if friendly_ahead else 1.5):
			backing_for = .96
			backup_turn = -turn if absf(turn)>.1 else .65
			check_route_in = 0
			needs_route = true
			blocked_for = 0
	else:
		blocked_for = 0.0

func prepare_roadblock(path: PackedVector3Array,point: Vector3,heading: Vector3) -> void:
	barrier = point
	barrier_heading = heading.rotated(Vector3.UP,PI*.38)
	tactic = ROADBLOCK_APPROACH
	tactic_time = 16.0
	backing_for = 0.0
	steer_along(path,point)

func try_ram(suspect: CharacterBody3D) -> bool:
	if speed<3.0 or impact_delay>0 or backing_for>0 or not clear_ram_path(suspect): return false
	ram_target = suspect
	tactic = RAMMING
	tactic_time = 1.45
	return true

func clear_ram_path(suspect: CharacterBody3D) -> bool:
	if not is_instance_valid(suspect) or suspect.disabled: return false
	var offset = (suspect.global_position-global_position)*Vector3(1,0,1)
	var distance = offset.length()
	if distance<2.6 or distance>19.0 or forward_on_road().dot(offset/distance)<.72: return false
	var origin = global_position+Vector3.UP*.80+forward_on_road()*2.20
	var query = PhysicsRayQueryParameters3D.create(origin,suspect.global_position+Vector3.UP*.80,
		Motion.WORLD | Motion.RESIDENT | Motion.CAR,[get_rid()])
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider==suspect

func end_tactic() -> void:
	if tactic==PURSUE: return
	tactic_retry = 5.0 if tactic==RAMMING else 7.0
	tactic = PURSUE
	ram_target = null
	needs_route = true
	check_route_in = 0.0

func drive_tactic(delta: float,night: bool) -> bool:
	tactic_time -= delta
	match tactic:
		ROADBLOCK_APPROACH:
			if tactic_time <= 0.0 or (has_arrived() and distance_on_street(barrier)>7.0):
				end_tactic()
			elif distance_on_street(barrier)<=4.7:
				tactic = ROADBLOCK_TURN
				tactic_time = 3.4
			return false
		ROADBLOCK_TURN:
			var aim = atan2(-barrier_heading.x,-barrier_heading.z)
			var diff = angle_difference(rotation.y,aim)
			if tactic_time<=0 or absf(diff)<.12:
				tactic = ROADBLOCK_HOLD
				tactic_time = 11.0
				drive(delta,0,0,true,night)
			else:
				drive(delta,.23 if speed<4.6 else 0.0,clampf(-diff*2.0,-1.0,1.0),false,night)
			return true
		ROADBLOCK_HOLD:
			if tactic_time<=0: end_tactic()
			drive(delta,0,0,true,night)
			return true
		RAMMING:
			if tactic_time<=0 or not clear_ram_path(ram_target):
				end_tactic()
				return false
			var lead = ram_target.global_position+ram_target.get_real_velocity()*.16
			var offset = lead-global_position
			var aim = atan2(-offset.x,-offset.z)
			var turn = clampf(-angle_difference(rotation.y,aim)*1.75,-.76,.76)
			drive(delta,1.0,turn,false,night)
			if impact_delay>=.3: end_tactic()
			return true
	return false

func distance_on_street(point: Vector3) -> float:
	return ((point-global_position)*Vector3(1,0,1)).length()

func forward_on_road() -> Vector3:
	return (-global_basis.z*Vector3(1,0,1)).normalized()

func reached(point: Vector3) -> bool:
	var gap = distance_on_street(point)
	if next_point+1==route.size(): return gap<3.3
	if gap<2.6: return true
	var incoming = (point-segment_start)*Vector3(1,0,1)
	if incoming.length_squared()<.05: return gap<3.2
	var beyond = (global_position-point)*Vector3(1,0,1)
	return gap<8.0 and beyond.dot(incoming.normalized())>0

func look_ahead(distance: float) -> Vector3:
	var point = route[next_point]
	for i in range(next_point,route.size()-1):
		var gap = distance_on_street(point) if i==next_point else 0.0
		if gap>=distance: return point
		distance -= gap
		var length = point.distance_to(route[i+1])
		if length>=distance and length>.01: return point.lerp(route[i+1],distance/length)
		distance -= length
		point = route[i+1]
	return point

func length_ahead(limit: float) -> float:
	var length = distance_on_street(route[next_point])
	for i in range(next_point,route.size()-1):
		if length>=limit: return limit
		length += route[i].distance_to(route[i+1])
	return length

func scan_obstacles(heading: Vector3, distance: float) -> Vector2:
	var closest = INF
	var patrol_in_front = false
	for lane_offset in [0.0,-.66,.66]:
		var from = global_position+heading*2.18+global_basis.x*lane_offset+Vector3.UP*.74
		var query = PhysicsRayQueryParameters3D.create(from,from+heading*distance,Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR)
		query.exclude = [get_rid()]
		var result = get_world_3d().direct_space_state.intersect_ray(query)
		if result.is_empty(): continue
		var gap = from.distance_to(result.position)
		if gap<closest:
			closest = gap
			patrol_in_front = result.collider.has_method("follow_streets")
	return Vector2(closest,1.0 if patrol_in_front else 0.0)

