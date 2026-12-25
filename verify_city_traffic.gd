extends SceneTree

const Motion = preload("res://game_motion.gd")
const Patrol = preload("res://game_patrol.gd")
const Signals = preload("res://game_traffic_signals.gd")
const Car = preload("res://game_car.gd")
const STEP = .04
var errors: Array[String] = []
var game: Node3D
var traffic: Node3D

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, detail: String) -> void:
	if not condition: errors.append(detail)

func phase_at(junction: int, phase_time: float) -> void:
	var center: Vector3 = traffic.signals.junctions[junction]
	var offset = roundf(center.x/84.0)*2.6+roundf(center.z/80.0)*1.7
	traffic.signals.elapsed = fposmod(phase_time-offset,Signals.PHASE*2)
	traffic.signals.advance(0)

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	game.city.set_process(false)
	game.public_transport.set_physics_process(false)
	traffic = game.traffic
	await physics_frame
	await physics_frame
	await camera_enforcement()
	if not OS.get_cmdline_user_args().has("--cameras-only"):
		await urban_drive()
		if traffic.cars.size()>=2:
			await signals_and_police()
	game.queue_free()
	await process_frame
	for issue in errors: printerr(issue)
	if errors.is_empty():
		print("TRAFFIC_CAMERAS_OK: coverage, clear sightlines, stop lines, red light, speed limit and police dispatch")
	if errors.is_empty() and not OS.get_cmdline_user_args().has("--cameras-only"):
		print("CITY_TRAFFIC_OK: 34 circulating cars, 56 synchronized intersections, queueing, bus priority signals, police passing and recovery")
	quit(int(not errors.is_empty()))

func camera_enforcement() -> void:
	var fixtures = game.fixtures
	var signals = traffic.signals
	var camera_count: int = signals.junctions.size()*Signals.HEADINGS.size()
	expect(fixtures.signal_cameras.size()==camera_count,"A traffic light was missing its camera")
	expect(fixtures.cameras.size()==camera_count+fixtures.CAMERA_SITES.size(),"Standalone cameras did not load")
	var visible_count = 0
	var checked = 0
	for axis in range(Signals.HEADINGS.size()):
		var heading: Vector3 = Signals.HEADINGS[axis]
		for approach in signals.approaches[axis]:
			var camera: Dictionary = fixtures.signal_cameras[Vector2i(approach["junction"],axis)]
			var target: Vector3 = approach["point"]-heading*2.19+Vector3.UP
			visible_count += int(fixtures.sees(camera["origin"],camera["direction"],target,fixtures.CAMERA_RANGE,fixtures.CAMERA_CONE))
			checked += 1
	expect(visible_count==checked,"Visible stop lines: %d/%d" % [visible_count,checked])

	var axis = Signals.HEADINGS.find(Vector3.RIGHT)
	var approach: Dictionary = signals.approaches[axis].filter(
		func(lane): return Vector3(lane["point"]).distance_to(Vector3(-145,.16,-100.15))<1.0)[0]
	var line: Vector3 = approach["point"]
	var junction: int = approach["junction"]
	var car = Car.new()
	car.assemble(Node3D.new(),"sedan")
	car.basis = Basis.looking_at(Vector3.RIGHT)
	game.add_child(car)
	game.active_car = car
	await physics_frame
	var stop = line-Vector3.RIGHT*car.footprint().y
	var previous = Transform3D(car.basis,stop-Vector3.RIGHT*.20)
	phase_at(junction,2.0)
	car.position = stop-Vector3.RIGHT*.02
	game.check_traffic_camera(previous,STEP)
	expect(game.wanted==0,"Stopping before the line called the police")
	car.position = stop+Vector3.RIGHT*.20
	phase_at(junction,20.0)
	game.check_traffic_camera(previous,STEP)
	expect(game.wanted==0,"Normal driving on green called the police")
	phase_at(junction,33.5)
	game.check_traffic_camera(previous,STEP)
	expect(game.wanted==0,"An amber light was recorded as red")
	phase_at(junction,2.0)
	var outside_lane = Vector3.BACK*8.0
	car.position = stop+Vector3.RIGHT*.20+outside_lane
	game.check_traffic_camera(previous.translated(outside_lane),STEP)
	expect(game.wanted==0,"A car on the sidewalk was counted as crossing the stop line")

	car.position = stop+Vector3.RIGHT*.20
	var eye: Vector3 = fixtures.signal_cameras[Vector2i(junction,axis)]["origin"]
	var obstruction = StaticBody3D.new()
	var barrier = BoxShape3D.new()
	barrier.size = Vector3(1.0,1.0,1.0)
	var collision = CollisionShape3D.new()
	collision.shape = barrier
	obstruction.add_child(collision)
	obstruction.position = eye.lerp(stop+Vector3.UP,.5)
	game.add_child(obstruction)
	await physics_frame
	await physics_frame
	game.check_traffic_camera(previous,STEP)
	expect(game.wanted==0,"The traffic camera reported a violation through a solid object")
	obstruction.queue_free()
	await process_frame
	await physics_frame

	game.check_traffic_camera(previous,STEP)
	expect(game.wanted==1 and game.patrols.size()==1 and str(game.get("notification")).contains("красный"),
		"Running a red light did not dispatch one police car and show the reason")
	game.check_traffic_camera(previous,STEP)
	expect(game.wanted==1 and game.patrols.size()==1,"A single traffic incident escalated the pursuit")
	game.clear_wanted()
	phase_at(junction,20.0)
	game.check_traffic_camera(previous,.0225)
	expect(game.wanted==0,"A small speedometer difference triggered the camera")
	game.check_traffic_camera(previous,.016)
	expect(game.wanted==1 and game.patrols.size()==1 and str(game.get("notification")).contains("скорости"),
		"Speeding at a green light did not dispatch police and show the reason")
	game.clear_wanted()
	game.active_car = null
	car.queue_free()
	await process_frame

func urban_drive() -> void:
	expect(traffic.cars.size()==34,"Expected 34 civilian cars")
	expect(traffic.signals.junctions.size()==56 and traffic.signals.bulbs.size()==3,"Signal heads were missing")
	var count = 0
	for lit in traffic.signals.bulbs: count += lit.multimesh.instance_count
	expect(count==56*4,"Each signal head must display a single active lens")
	var starting: Dictionary = {}
	var travelled: Dictionary = {}
	var lanes: Dictionary = {}
	for car in traffic.cars:
		starting[car] = car.global_position
		travelled[car] = 0.0
		lanes[car] = car.lane
		expect(car.collision_layer==Motion.CAR and car.wheels.size()==4,"A civilian car lacked a hull or rotating wheels")
	await advance(1050,func():
		for car in traffic.cars:
			travelled[car]+=car.global_position.distance_to(starting[car])
			starting[car]=car.global_position
	,true)
	var circulation = 0
	var changed_streets = 0
	for car in traffic.cars:
		if travelled[car]>42: circulation+=1
		if car.lane!=lanes[car]: changed_streets+=1
		for other in traffic.cars:
			if other!=car: expect(car.global_position.distance_to(other.global_position)>1.7,"Two traffic cars overlap")
	print("TRAFFIC_CIRCULATION: %d travelled, %d changed streets" % [circulation,changed_streets])
	expect(circulation>=28 and changed_streets>=27,"Traffic stayed stuck after a full signal cycle")

func signals_and_police() -> void:
	var front: AnimatableBody3D = traffic.cars[0]
	var rear: AnimatableBody3D = traffic.cars[1]
	for i in range(2,traffic.cars.size()): traffic.cars[i].queue_free()
	traffic.cars.resize(2)
	for car in traffic.observers: car.queue_free()
	traffic.observers.clear()
	traffic.claims.clear()
	for bus in game.public_transport.buses: bus.collision_layer=0
	var projection: Dictionary = game.streets.lane_projection(Vector3(-180,.16,-100.15),Vector3.RIGHT)
	var road_id: int = projection.lane.id
	var strip: Dictionary = traffic.lanes[road_id]
	var junction: int = strip["junction"]
	var curve: Curve3D = strip["curve"]
	await physics_frame
	front.place(road_id,33.0)
	rear.place(road_id,21.0)
	phase_at(junction,2.0)
	expect(traffic.signals.state(junction,Vector3.FORWARD)==Signals.GREEN and traffic.signals.state(junction,Vector3.RIGHT)==Signals.RED,"Vehicle axes got the same green phase")
	await advance(168)
	var edge = curve.get_baked_length()-1.1-front.half.y-.30
	expect(front.lane==road_id and front.progress<=edge+.035 and front.progress>=edge-.72 and front.speed<.28 and front.brake_glow,
		"Lead car did not brake at the stop line (%s at %.2f for line %.2f, %.2f m/s)" % [front.global_position,front.progress,edge,front.speed])
	expect(rear.lane==road_id and rear.speed<.45 and front.global_position.distance_to(rear.global_position)>front.half.y+rear.half.y,"Following car failed to queue behind the lead car")
	phase_at(junction,15.5)
	expect(traffic.signals.state(junction,Vector3.FORWARD)==Signals.AMBER and traffic.signals.state(junction,Vector3.RIGHT)==Signals.RED,"Signal skipped amber")
	phase_at(junction,17.5)
	expect(traffic.signals.state(junction,Vector3.FORWARD)==Signals.RED and traffic.signals.state(junction,Vector3.RIGHT)==Signals.RED,"New traffic was let in before the junction cleared")
	var bus_brake: float = traffic.signals.distance_to_red(curve.sample_baked(38.0),Vector3.RIGHT,5.0,8.0)
	expect(is_finite(bus_brake) and bus_brake>8 and bus_brake<24,"Bus could not detect a red light on its lane")
	phase_at(junction,20.0)
	await advance(210)
	expect(front.lane!=road_id and rear.global_position.x> -149,"The queue did not start moving on green")
	rear.queue_free()
	traffic.cars.resize(1)
	traffic.claims.clear()
	await physics_frame
	front.place(road_id,31)
	front.speed=5.0
	phase_at(junction,20.0)
	var police = Patrol.new()
	police.position = curve.sample_baked(7.0)-Vector3.UP*.035
	police.rotation.y = -PI*.5
	police.prepare(Node3D.new())
	game.add_child(police)
	game.patrols.append(police)
	await advance(38)
	expect(front.shoulder_offset>1.8 and front.speed<2.8,"Civilian did not slow and use the shoulder for the active siren")
	var yield_at: Vector3 = front.global_position
	for _frame in range(205):
		await advance(1,func(): police.drive(STEP,1,0,false,false))
		if police.global_position.x>yield_at.x+6.0: break
	expect(police.global_position.x>yield_at.x+6.0 and police.durability==180,
		"Cruiser did not pass intact (patrol %s, civilian %s, target x %.2f, condition %d)" % [police.global_position,front.global_position,yield_at.x+6.0,police.durability])
	police.stop_sirens()
	expect(not traffic.siren_behind(front.global_position,Vector3.RIGHT),"A police car with the siren off still requested priority")
	game.patrols.clear()
	police.queue_free()
	await advance(95)
	expect(front.global_position.distance_to(yield_at)>7.0 and front.shoulder_offset<.30,"Civilian did not merge back into the lane")
	traffic.claims.clear()
	front.place(road_id,edge)
	phase_at(junction,2.0)
	var waiting = Patrol.new()
	waiting.position = curve.sample_baked(29.0)-Vector3.UP*.035
	waiting.rotation.y = -PI*.5
	waiting.prepare(Node3D.new())
	game.add_child(waiting)
	game.patrols.append(waiting)
	await advance(37)
	expect(front.shoulder_offset>2.15 and front.progress<=edge+.035 and front.speed<.15,"A car at a red light did not clear the lane for the siren")
	waiting.stop_sirens()
	game.patrols.clear()
	waiting.queue_free()
	await process_frame

func advance(frames: int,after: Callable=Callable(),buses: bool=false) -> void:
	for frame in range(frames):
		await physics_frame
		traffic.tick(STEP)
		if buses: game.public_transport.tick(STEP)
		if after.is_valid(): after.call()
