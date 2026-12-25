extends AnimatableBody3D

const Motion = preload("res://game_motion.gd")
const Visual = preload("res://game_bus_visual.gd")
const Routes = preload("res://game_bus_routes.gd")
const Fixtures = preload("res://game_street_fixtures.gd")
const DWELL = 6.8
var visual: Node3D
var number: int
var line_name: String
var bus_length: float
var stops: Array
var legs: Array[Curve3D] = []
var leg_lengths: PackedFloat32Array
var current = 0
var progress = 0.0
var speed = 0.0
var dwell = 0.0
var last_forward = Vector3.FORWARD
var sensor_in = 0.0
var blocked = false
var signals: Node3D

func configure(route_number: int,line: Array,streets) -> bool:
	number=route_number
	line_name=line[0]
	bus_length=line[3]
	stops=line[5]
	for index in range(stops.size()):
		var first: int = stops[index]
		var second: int = stops[(index+1)%stops.size()]
		var from = Routes.lane_center(first)+Routes.heading(first).cross(Vector3.UP)*Routes.lane_offset(first)
		var toward = Routes.lane_center(second)+Routes.heading(second).cross(Vector3.UP)*Routes.lane_offset(second)
		var polyline: PackedVector3Array = streets.pursuit_route(from,Routes.heading(first),toward,Routes.heading(second),true)
		if polyline.size()<2:
			return false
		var curve = Curve3D.new()
		curve.bake_interval=.55
		curve.add_point(polyline[0])
		for point in polyline:
			if point.distance_squared_to(curve.get_point_position(curve.point_count-1))>.025:
				curve.add_point(point)
		legs.append(curve)
		leg_lengths.append(curve.get_baked_length())
	collision_layer=Motion.CAR
	collision_mask=0
	sync_to_physics=false
	var hull = BoxShape3D.new()
	hull.size=Vector3(Visual.WIDTH-.08,line[4]-.28,bus_length-.18)
	var shape = CollisionShape3D.new()
	shape.shape=hull
	shape.position.y=hull.size.y*.5+.20
	add_child(shape)
	visual=Visual.new()
	visual.build(number,line,Routes.STOPS[stops[-1]][0])
	add_child(visual)
	return true

func place_at(leg: int,along: float,waiting: float) -> void:
	current=leg
	progress=clampf(along,0,leg_lengths[leg])
	speed=0
	dwell=waiting
	pose()

func stop_id() -> int:
	return stops[current]

func next_stop_id() -> int:
	return stops[(current+1)%stops.size()]

func doors_open() -> bool:
	return dwell>.65

func tick_bus(delta: float) -> void:
	if dwell>0:
		dwell=maxf(0,dwell-delta)
		visual.animate_motion(0,doors_open(),delta)
		return
	var remaining = leg_lengths[current]-progress
	sensor_in-=delta
	if sensor_in<=0:
		sensor_in=.15
		blocked=obstacle_ahead()
	var curve = legs[current]
	var ahead = curve.sample_baked(minf(leg_lengths[current],progress+7.8))
	var at = curve.sample_baked(progress)
	var turn_amount = last_forward.dot(((ahead-at)*Vector3(1,0,1)).normalized())
	var limit = 10.4 if turn_amount>.86 else 6.2
	limit = minf(limit,Fixtures.bump_speed_limit(global_position,last_forward))
	var target_speed = minf(limit,sqrt(maxf(0.25,remaining)*4.8))
	var red_light = signals.distance_to_red(global_position,last_forward,bus_length*.5+.35,speed) if signals!=null else INF
	target_speed = minf(target_speed,sqrt(maxf(0,red_light)*7.5))
	if blocked:
		target_speed=0
	speed=move_toward(speed,target_speed,delta*(4.6 if target_speed<speed else 2.35))
	var advance = minf(minf(speed*delta,remaining),maxf(0,red_light))
	progress+=advance
	if remaining<=advance+.001 and not blocked:
		current=(current+1)%stops.size()
		progress=0
		speed=0
		dwell=DWELL
	pose()
	visual.animate_motion(advance,doors_open(),delta)

func pose() -> void:
	var length = leg_lengths[current]
	var curve = legs[current]
	var next_point = curve.sample_baked(minf(length,progress+2.9))
	var previous = curve.sample_baked(maxf(0,progress-2.9))
	var direction = ((next_point-previous)*Vector3(1,0,1)).normalized()
	if direction.length_squared()>.1:
		last_forward=direction
	var leaving = (Routes.curb_distance(stop_id())-Routes.lane_offset(stop_id())-Visual.WIDTH*.5-.28)*(1.0-smoothstep(0,17,progress))
	var arriving = (Routes.curb_distance(next_stop_id())-Routes.lane_offset(next_stop_id())-Visual.WIDTH*.5-.28)*(1.0-smoothstep(0,17,length-progress))
	var shoulder = maxf(leaving,arriving)
	var point = curve.sample_baked(progress)+last_forward.cross(Vector3.UP)*shoulder
	global_position=point+Vector3.UP*(Fixtures.bump_height(point)-.035)
	rotation.y=atan2(-last_forward.x,-last_forward.z)

func obstacle_ahead() -> bool:
	var range_ahead = bus_length*.5+1.5+speed*.63
	var origin = global_position+Vector3.UP*.76
	var query = PhysicsRayQueryParameters3D.create(origin,origin+last_forward*range_ahead,
		Motion.CAR | Motion.PLAYER | Motion.RESIDENT)
	query.exclude=[get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()
