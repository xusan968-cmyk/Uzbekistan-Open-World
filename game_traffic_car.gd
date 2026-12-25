extends AnimatableBody3D

const AIBudget = preload("res://game_ai_budget.gd")
const Motion = preload("res://game_motion.gd")
const Car = preload("res://game_car.gd")
const Fixtures = preload("res://game_street_fixtures.gd")
const PLANAR = Vector3(1,0,1)
const SHOULDER = 2.32
const BRAKING = 6.6
const WHEEL_UPDATE_RANGE_SQ = 180.0*180.0
var traffic: Node3D
var vehicle_model: Node3D
var distant_model: Node3D
var using_distant := false
var model_id: String
var half: Vector2
var cruise_factor = 1.0
var speed = 0.0
var lane = -1
var next_lane = -1
var joining = false
var progress = 0.0
var shoulder_offset = 0.0
var yield_until = 0.0
var signal_stop = false
var motion_stalled = 0.0
var sensor_timer = 0.0
var siren_timer = 0.0
var siren_nearby = false
var sensor_checks = 0
var scan_distance = INF
var use_speed_bumps := true
var wheels: Array[Node3D] = []
var wheel_radius = .32
var wheel_roll = 0.0
var wheel_steering = 0.0
var tail_finish: StandardMaterial3D
var head_finish: StandardMaterial3D
var brake_glow = false
var lamps_on = false
var durability = Car.MAX_DURABILITY
var damage = Car.Damage.new()
var struck_people := {}
var obstacle_ray := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	obstacle_ray.exclude = [get_rid()]

func set_up(visual: Node3D,model: String,system: Node3D) -> void:
	traffic = system
	vehicle_model = visual
	model_id = model
	var dimensions = Car.model_size(model)
	half = Vector2(dimensions.x,dimensions.z)*.5
	collision_layer = Motion.CAR
	collision_mask = Motion.PLAYER | Motion.RESIDENT | Motion.CAR
	sync_to_physics = false
	var hull = BoxShape3D.new()
	hull.size = dimensions-Vector3(.06,.16,.10)
	var collider = CollisionShape3D.new()
	collider.shape = hull
	collider.position.y = dimensions.y*.5+.055
	add_child(collider)
	add_child(visual)
	preload("res://game_prop_finish.gd").apply(visual,"car")
	damage.bind(visual)
	for part in visual.find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end = 170
	# The simple shell is a sibling, so taking a vehicle never copies it.
	var far_path := "res://assets/cars/%s_far.glb" % model
	if model!="police" and visual.find_child("Body",true,false)!=null and ResourceLoader.exists(far_path):
		var shell := load(far_path) as PackedScene
		distant_model = shell.instantiate() as Node3D
		add_child(distant_model)
		distant_model.hide()
		preload("res://game_prop_finish.gd").apply(distant_model,"car")
		for part in distant_model.find_children("*","MeshInstance3D",true,false):
			part.visibility_range_end = 170
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for wheel_name in ["Wheel_FL","Wheel_FR","Wheel_RL","Wheel_RR"]:
		var wheel = visual.find_child(wheel_name,true,false) as Node3D
		if wheel!=null: wheels.append(wheel)
	if not wheels.is_empty() and wheels[0].position.y>.10:
		wheel_radius = wheels[0].position.y
	tail_finish = emissive(Color("9e1925"))
	head_finish = emissive(Color("e4dcc7"))
	for side in ["L","R"]:
		var tail = visual.find_child("BrakeLight_"+side,true,false) as MeshInstance3D
		var head = visual.find_child("Headlight_"+side,true,false) as MeshInstance3D
		if tail!=null: tail.material_override = tail_finish
		if head!=null: head.material_override = head_finish

func update_detail(camera_distance_sq: float) -> void:
	if distant_model==null: return
	# A small overlap keeps the model stable when hovering at the cutover.
	var far := camera_distance_sq > (39.0*39.0 if using_distant else 45.0*45.0) and durability>Car.Damage.GLASS_CRACKED
	if far == using_distant: return
	using_distant = far
	vehicle_model.visible = not far
	distant_model.visible = far

func place(lane_id: int, distance: float) -> void:
	lane = lane_id
	next_lane = traffic.next_from(lane)
	joining = false
	progress = distance
	shoulder_offset = 0
	speed = 0
	sensor_timer = fposmod(float(get_instance_id()) * .61803398875, 1.0) * .10
	scan_distance = INF
	siren_timer = sensor_timer
	siren_nearby = false
	yield_until = 0
	motion_stalled = 0
	wheel_roll = 0.0
	wheel_steering = 0.0
	update_wheels(0.0,0.0,0.0)
	durability = Car.MAX_DURABILITY
	damage.sync(durability,Car.CRITICAL_DURABILITY,Car.make_smoke)
	var strip: Dictionary = traffic.lanes[lane]
	var dir: Vector3 = strip["direction"]
	var point: Vector3 = strip["curve"].sample_baked(progress)
	global_transform = Transform3D(Basis.looking_at(dir),point+Vector3.UP*vertical_offset(point))

func drive_traffic(delta: float, draw_wheels: bool = true,sensor_interval: float = .10) -> void:
	apply_car_damage(damage.burn_loss(delta,durability))
	var strip: Dictionary = traffic.lanes[lane]
	var curve: Curve3D = traffic.turns[Vector2i(lane,next_lane)] if joining else strip["curve"]
	var route_length = curve.get_baked_length()
	var length = route_length
	var heading: Vector3 = strip["direction"]
	var pose := global_transform
	var along = (-pose.basis.z*PLANAR).normalized()
	var remaining = length-progress
	var end_line = length-1.1-half.y-.30
	var braking_for_signal = false
	var pulled_aside = false
	var shoulder_goal = 0.0
	var limit = preload("res://game_road_motion.gd").CRUISE_SPEED
	if use_speed_bumps:
		limit = minf(limit,Fixtures.bump_speed_limit(pose.origin,along))
	var intersection: int = strip["junction"]
	var committed: bool = traffic.owns_crossing(intersection,self)
	if joining:
		var outgoing: Vector3 = traffic.lanes[next_lane]["direction"]
		if heading.dot(outgoing)<.5: limit = 5.2
	else:
		siren_timer -= delta
		if siren_timer <= 0 and AIBudget.permit(&"traffic_sirens", 8):
			siren_timer = .20
			siren_nearby = traffic.siren_behind(pose.origin,heading)
		if siren_nearby:
			yield_until = traffic.time+.95
		pulled_aside = yield_until>traffic.time and not committed
		if pulled_aside:
			limit = minf(limit,2.2)
			var shift = minf(SHOULDER,.75*remaining)
			if shoulder_offset>shift or space_to_pull(heading,shift-shoulder_offset):
				shoulder_goal = shift
			if shoulder_offset<.85: limit = minf(limit,1.4)
		if progress<=end_line+.27 and not committed:
			var aspect: int = traffic.signals.state(intersection,heading)
			var amber_stop = aspect==traffic.signals.AMBER and (speed<1.0 or speed*speed<2*BRAKING*maxf(0,end_line-progress-.35))
			var has_priority: bool = aspect!=traffic.signals.RED and not amber_stop and not pulled_aside
			if remaining<26.0 and has_priority:
				has_priority = traffic.can_cross(self,intersection,next_lane)
			braking_for_signal = not has_priority and end_line-progress<17
			if not has_priority:
				limit = minf(limit,sqrt(maxf(0,end_line-progress)*2*BRAKING))
				length = minf(length,end_line)
			elif end_line-progress<.72:
				traffic.claim(intersection,self)
	signal_stop = braking_for_signal
	sensor_timer -= delta
	if sensor_timer<=0 and (is_inf(scan_distance) or AIBudget.permit(&"traffic_sensors", 16)):
		sensor_timer = sensor_interval
		scan_distance = clearance(along)
		sensor_checks += 1
	else:
		scan_distance = maxf(0,scan_distance-speed*delta)
	limit = minf(limit,sqrt(maxf(0,scan_distance-.65)*2*BRAKING))
	if durability==0: limit = 0
	var prior = speed
	speed = move_toward(speed,limit,delta*(BRAKING if speed>limit else 2.9))
	var advance = minf(speed*delta,maxf(0,length-progress))
	var shift_rate = 2.0 if pulled_aside else 1.4
	var lateral = move_toward(shoulder_offset,shoulder_goal,delta*shift_rate) if durability>0 else shoulder_offset
	var point = curve.sample_baked(progress+advance)
	var ahead = curve.sample_baked(minf(route_length,progress+advance+1.2))
	var behind = curve.sample_baked(maxf(0,progress+advance-1.2))
	var direction = (ahead-behind).normalized()
	var side = (direction*PLANAR).normalized().cross(Vector3.UP)
	var target = point+side*lateral+Vector3.UP*vertical_offset(point)
	var motion = target-pose.origin
	var motion_length = motion.length_squared()
	var clipped = move_and_collide(motion,false,.005) if motion_length>.000001 else null
	var fraction = clampf(clipped.get_travel().dot(motion)/motion_length,0,1) if clipped!=null else 1.0
	shoulder_offset = lerpf(shoulder_offset,lateral,fraction)
	progress += advance*fraction
	if preload("res://game_road_motion.gd").hit_person(clipped,along*speed,struck_people):
		speed *= .92
	elif fraction<.5: speed = minf(speed,1.3)
	if direction.length_squared()>.5:
		var orientation := Basis.looking_at(direction)
		if orientation != pose.basis:
			global_basis = orientation
	if progress>=route_length-.012:
		if joining:
			traffic.release(strip["junction"],self)
			lane = next_lane
			next_lane = traffic.next_from(lane)
		else:
			traffic.claim(strip["junction"],self)
		joining = not joining
		progress = 0
	motion_stalled = motion_stalled+delta if speed<.25 else 0.0
	var turn = clampf(along.signed_angle_to((direction*PLANAR).normalized(),Vector3.UP)*2.5,-.32,.32)
	update_wheels(advance*fraction,turn,delta,draw_wheels)
	update_lamps(prior>speed+.028 or signal_stop or pulled_aside,traffic.game.city.time_index!=0)

func vertical_offset(at: Vector3) -> float:
	return (Fixtures.bump_height(at) if use_speed_bumps else 0.0) - .035

func update_wheels(distance: float, turn: float, delta: float, draw_wheels: bool = true) -> void:
	wheel_roll = fposmod(wheel_roll-distance/wheel_radius,TAU)
	wheel_steering = lerpf(wheel_steering,turn,minf(1,delta*12))
	if not draw_wheels or using_distant: return
	# Compose a fresh rotation to roll around the steered axle without accumulating tilt.
	for wheel in wheels:
		var front: bool = wheel.name==&"Wheel_FL" or wheel.name==&"Wheel_FR"
		wheel.rotation = Vector3(wheel_roll,wheel_steering if front else 0.0,0.0)

func clearance(heading: Vector3) -> float:
	var side = heading.cross(Vector3.UP)
	var start = global_position+heading*(half.y-.11)+Vector3.UP*.65
	var length = maxf(8.0,speed*speed/(2*BRAKING)+7.0)
	var best = INF
	for offset in [0.0,-half.x*.72,half.x*.72]:
		var origin = start+side*offset
		var hit = query(origin,origin+heading*length,collision_mask)
		if not hit.is_empty(): best = minf(best,origin.distance_to(hit.position))
	return best

func space_to_pull(heading: Vector3, distance: float) -> bool:
	if distance<=0: return true
	var side = heading.cross(Vector3.UP)
	for offset in [0.0,half.y*.78,-half.y*.78]:
		var origin = global_position+heading*offset+side*half.x*.70+Vector3.UP*.62
		if not query(origin,origin+side*(distance+.45),collision_mask | Motion.WORLD).is_empty(): return false
	return true

func query(from: Vector3,to: Vector3,mask: int) -> Dictionary:
	obstacle_ray.from = from
	obstacle_ray.to = to
	obstacle_ray.collision_mask = mask
	return get_world_3d().direct_space_state.intersect_ray(obstacle_ray)

func update_lamps(braking: bool,night: bool) -> void:
	if brake_glow==braking and lamps_on==night: return
	brake_glow = braking
	lamps_on = night
	tail_finish.emission_energy_multiplier = 2.4 if braking else (.68 if night else .10)
	head_finish.emission_energy_multiplier = 1.55 if night else .08

func footprint() -> Vector2:
	return half

func apply_car_damage(points: int) -> void:
	if points<=0 or durability==0: return
	durability = maxi(0,durability-points)
	if using_distant and durability<=Car.Damage.GLASS_CRACKED: update_detail(0.0)
	damage.sync(durability,Car.CRITICAL_DURABILITY,Car.make_smoke)

func receive_weapon_hit(points: int,_direction: Vector3) -> void:
	apply_car_damage(roundi(points*.68))

func emissive(color: Color) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.emission = color
	material.emission_enabled = true
	material.emission_energy_multiplier = .08
	material.roughness = .34
	return material
