extends Node3D

const Car = preload("res://game_car.gd")
const Resident = preload("res://game_npc.gd")
const Session = preload("res://game_session.gd")
const Motion = preload("res://game_motion.gd")
const TAKEOVER_SPEED = 8.0
const TAKEOVER_DISTANCE = 2.45
const Signals = preload("res://game_traffic_signals.gd")
const Driver = preload("res://game_traffic_car.gd")
const MODELS = ["sedan","muscle","pickup","sports"]
const PATROL_DISTRICTS = [Vector2(-193,-67),Vector2(85,-135),Vector2(-115,153)]
const PLANAR = Vector3(1,0,1)
const SPAWN_DISTRICTS = [
	Vector2(-235,-219),Vector2(-133,-234),Vector2(-29,-225),Vector2(73,-215),Vector2(150,-223),
	Vector2(-261,-129),Vector2(-123,-139),Vector2(-28,-143),Vector2(82,-128),Vector2(151,-116),
	Vector2(-268,16),Vector2(-151,4),Vector2(-57,34),Vector2(67,-9),Vector2(150,46),
	Vector2(-239,164),Vector2(-126,172),Vector2(-25,190),Vector2(89,216),Vector2(161,235),
	Vector2(-281,-251),Vector2(-176,-253),Vector2(-75,-247),Vector2(113,-244),
	Vector2(-220,-85),Vector2(-112,-71),Vector2(-175,-6),Vector2(26,-75),Vector2(125,17),
	Vector2(-281,101),Vector2(-187,104),Vector2(-79,106),Vector2(110,144),Vector2(-219,246)
]
var game: Node3D
var signals: Node3D
var lanes: Dictionary = {}
var turns: Dictionary = {}
var claims: Dictionary = {}
var cars: Array[AnimatableBody3D] = []
var observers: Array[AnimatableBody3D] = []
var rng = RandomNumberGenerator.new()
var time = 0.0
var evicted_drivers: Dictionary[CharacterBody3D,float] = {}
var spawn_points: Array[Dictionary] = []
var pending_steps: Dictionary = {}
var simulation_steps = 0
var adaptive_updates = true

func install(world: Node3D) -> void:
	game = world
	rng.seed = 41243
	signals = Signals.new()
	signals.name = "TrafficSignals"
	add_child(signals)
	signals.install(game.streets)
	for item in game.streets.lanes:
		var id: int = item["id"]
		if not game.streets.bus_graph.has_point(id): continue
		var points: PackedVector3Array = item["points"]
		var edge: Vector2i = item["edge"]
		lanes[id] = {"points":points,"curve":make_curve(points),"junction":edge.y,
			"direction":((points[-1]-points[0])*PLANAR).normalized(),"speed":minf(item["speed"],11.7),
			"exit_ids":game.streets.bus_graph.get_point_connections(id)}
	for id in lanes:
		var first: PackedVector3Array = lanes[id]["points"]
		for neighbor in lanes[id]["exit_ids"]:
			var next: Dictionary = lanes[neighbor]
			var second: PackedVector3Array = next["points"]
			var connector = game.streets.join_lanes(PackedVector3Array([first[-2],first[-1]]),PackedVector3Array([second[0]]),next["direction"])
			turns[Vector2i(id,neighbor)] = make_curve(connector.slice(1))
	var prototypes: Dictionary = {}
	for i in range(SPAWN_DISTRICTS.size()):
		var model: String = MODELS[i%MODELS.size()]
		if not prototypes.has(model): prototypes[model] = game.city.load_car(model)
		if prototypes[model]==null: continue
		var district: Vector2 = SPAWN_DISTRICTS[i]
		var spawn = spawn_near(Vector3(district.x,0,district.y))
		if spawn.is_empty(): continue
		var car = Driver.new()
		car.name = "Traffic%02d" % (i+1)
		car.cruise_factor = rng.randf_range(.84,1.07)
		car.set_up(prototypes[model].duplicate(),model,self)
		add_child(car)
		car.place(spawn["lane"],spawn["progress"])
		car.speed = rng.randf_range(3.5,6.3)
		car.sensor_timer = fposmod(i*.017,.10)
		cars.append(car)
	var police: Node3D = game.city.load_car("police")
	if police!=null:
		for i in range(PATROL_DISTRICTS.size()):
			var district: Vector2 = PATROL_DISTRICTS[i]
			var spawn = spawn_near(Vector3(district.x,0,district.y))
			if spawn.is_empty(): continue
			var patrol = Driver.new()
			patrol.name = "RoutinePatrol%02d" % (i+1)
			patrol.cruise_factor = .86
			patrol.set_up(police.duplicate(),"police",self)
			add_child(patrol)
			patrol.place(spawn["lane"],spawn["progress"])
			patrol.speed = 4.8
			observers.append(patrol)
		police.free()
	for item in prototypes.values():
		if item!=null: item.free()

func tick(delta: float) -> void:
	if not can_process(): return
	time += delta
	signals.advance(delta)
	var player_at: Vector3 = game.controlled_position()
	var camera: Camera3D = game.city.camera
	var camera_at := camera.global_position
	var zoom_scale := detail_distance_scale(camera)
	var light = Session.performance==Session.HIGH_FPS
	var wheel_range = 100.0*100.0 if light else Driver.WHEEL_UPDATE_RANGE_SQ
	for fleet in [cars,observers]:
		for car in fleet:
			var at: Vector3 = car.global_position
			var distance_sq = at.distance_squared_to(player_at)
			var elapsed: float = float(pending_steps.get(car,0.0))+delta
			var cadence = (.10 if light else .05) if distance_sq>180.0*180.0 else (.05 if light and distance_sq>95.0*95.0 else 0.0)
			if adaptive_updates and elapsed+0.00001<cadence:
				pending_steps[car] = elapsed
				continue
			pending_steps[car] = 0.0
			var camera_distance_sq := at.distance_squared_to(camera_at)
			car.update_detail(camera_distance_sq * zoom_scale)
			var draw_wheels: bool = camera_distance_sq<wheel_range
			var interval = .27 if light and at.distance_squared_to(player_at)>105.0*105.0 else .10
			car.drive_traffic(elapsed,draw_wheels,interval)
			simulation_steps += 1
			if car.motion_stalled<23: continue
			at = car.global_position
			if at.distance_squared_to(player_at)<105.0*105.0: continue
			if at.distance_squared_to(camera_at)<170.0*170.0 and camera.is_position_in_frustum(at): continue
			var spawn = spawn_near(at,car,14.0)
			if not spawn.is_empty():
				release(lanes[car.lane]["junction"],car)
				car.place(spawn["lane"],spawn["progress"])
	tick_evicted_drivers(delta,player_at)

func detail_distance_scale(camera: Camera3D) -> float:
	# A narrow field of view enlarges traffic through the sniper scope.
	var scale_factor := minf(1.0, tan(deg_to_rad(camera.fov*.5))/0.57735)
	return scale_factor*scale_factor

func nearby_takeover(player_at: Vector3) -> AnimatableBody3D:
	var nearest: AnimatableBody3D
	var best = TAKEOVER_DISTANCE*TAKEOVER_DISTANCE
	for car in cars:
		if car.speed>TAKEOVER_SPEED or car.durability<=0: continue
		var local: Vector3 = car.to_local(player_at)
		if local.x>-.36 or absf(local.y)>.86: continue
		var door: Vector3 = car.to_global(Vector3(-car.half.x,.0,-.58))
		var gap = door.distance_squared_to(player_at)
		if gap<best:
			best = gap
			nearest = car
	return nearest

func prepare_takeover(world: Node3D,source: AnimatableBody3D) -> Dictionary:
	if source==null or source not in cars: return {}
	var visual = source.vehicle_model.duplicate() as Node3D
	visual.show()
	var car = Car.new()
	car.assemble(visual,source.model_id)
	car.collision_layer = 0
	world.add_child(car)
	car.global_transform = source.global_transform
	var previous_layer = source.collision_layer
	source.collision_layer = 0
	var plan: Dictionary = world.vehicle_access.choose(world,car,true,-1)
	source.collision_layer = previous_layer
	if plan.is_empty():
		car.queue_free()
		return {}
	car.speed = source.speed
	car.set_condition(source.durability)
	return {"car":car,"plan":plan}

func make_evicted_driver(world: Node3D) -> CharacterBody3D:
	var resident = Resident.new()
	var style = rng.randi_range(0,20)
	var skins = [Color("c98f72"),Color("a76b50"),Color("dab397"),Color("845640")]
	resident.name = "TrafficDriver"
	resident.assemble(Color("576b80"),skins[style%skins.size()],false,style,style%2==0)
	resident.collision_layer = 0
	resident.collision_mask = 0
	resident.head_target.collision_layer = 0
	world.add_child(resident)
	return resident

func release_driver(resident: CharacterBody3D,retreat: Vector3) -> void:
	resident.collision_layer = Motion.RESIDENT
	resident.collision_mask = Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR
	resident.head_target.collision_layer = Motion.HEAD_TARGET
	resident.dazed = .36
	resident.knockback = retreat*2.9
	resident.pace = 2.30
	resident.follow(PackedVector3Array([resident.global_position+retreat*7.8]))
	if evicted_drivers.size()>=4:
		var oldest: CharacterBody3D = evicted_drivers.keys()[0]
		evicted_drivers.erase(oldest)
		oldest.collision_layer = 0
		oldest.queue_free()
	evicted_drivers[resident] = 0.0

func tick_evicted_drivers(delta: float,player_at: Vector3) -> void:
	for resident in evicted_drivers.keys():
		var elapsed: float = evicted_drivers[resident]+delta
		if elapsed>42.0 or resident.global_position.distance_squared_to(player_at)>90.0*90.0:
			evicted_drivers.erase(resident)
			resident.collision_layer = 0
			resident.queue_free()
		else:
			evicted_drivers[resident] = elapsed
			resident.follow_route(delta)

func replace_taken_car(source: AnimatableBody3D) -> void:
	release(lanes[source.lane]["junction"],source)
	var spawn = spawn_near(source.global_position,source,16.0)
	if not spawn.is_empty():
		source.place(spawn["lane"],spawn["progress"])
		source.speed = 4.0
		return
	cars.erase(source)
	pending_steps.erase(source)
	source.collision_layer = 0
	source.hide()
	source.queue_free()

func make_curve(points: PackedVector3Array) -> Curve3D:
	var curve = Curve3D.new()
	curve.bake_interval = .45
	for point in points: curve.add_point(point)
	return curve

func spawn_near(anchor: Vector3, ignored: AnimatableBody3D = null, minimum: float = 0.0) -> Dictionary:
	if spawn_points.is_empty():
		for id in lanes:
			var curve: Curve3D = lanes[id]["curve"]
			var progress = curve.get_baked_length()*.40
			spawn_points.append({"lane":id,"progress":progress,"point":curve.sample_baked(progress)})
	var best = INF
	var result = {}
	var camera: Camera3D = game.city.camera if ignored!=null else null
	var camera_at := camera.global_position if camera!=null else Vector3.ZERO
	var player_at: Vector3 = game.controlled_position() if ignored!=null else Vector3.ZERO
	var minimum_sq := minimum*minimum
	for entry in spawn_points:
		var point: Vector3 = entry["point"]
		var gap := point.distance_squared_to(anchor)
		if gap>=best or gap<minimum_sq: continue
		if camera!=null:
			if point.distance_squared_to(player_at)<105.0*105.0: continue
			if point.distance_squared_to(camera_at)<170.0*170.0 and camera.is_position_in_frustum(point): continue
		if not spawn_space(point,ignored): continue
		best = gap
		result = {"lane":entry["lane"],"progress":entry["progress"]}
	return result

func spawn_space(point: Vector3,ignored: AnimatableBody3D) -> bool:
	for fleet in [cars,observers]:
		for car in fleet:
			if car!=ignored and point.distance_squared_to(car.global_position)<22.0*22.0: return false
	for bus in game.public_transport.buses:
		if point.distance_squared_to(bus.global_position)<16.0*16.0: return false
	for entry in game.city.vehicles:
		if point.distance_squared_to(entry["display"].global_position)<5.8*5.8: return false
	return true

func next_from(lane: int) -> int:
	var data: Dictionary = lanes[lane]
	var options: PackedInt64Array = data["exit_ids"]
	if options.size()==1: return options[0]
	var heading: Vector3 = data["direction"]
	if rng.randf()<.54:
		for id in options:
			if lanes[id]["direction"].dot(heading)>.9: return id
	return options[rng.randi_range(0,options.size()-1)]

func siren_behind(position: Vector3,heading: Vector3) -> bool:
	var side = heading.cross(Vector3.UP)
	for patrol in game.patrols:
		if not patrol.has_priority_siren() or patrol.forward_on_road().dot(heading)<.82: continue
		var offset: Vector3 = (position-patrol.global_position)*PLANAR
		var ahead = offset.dot(heading)
		if ahead>=-7.0 and ahead<=64.0 and absf(offset.dot(side))<5.4: return true
	return false

func can_cross(car: AnimatableBody3D,junction: int,out_lane: int) -> bool:
	if claims.get(junction)==car: return true
	if is_instance_valid(claims.get(junction)): return false
	var center: Vector3 = signals.junctions[junction]
	for patrol in game.patrols:
		if not patrol.has_priority_siren(): continue
		var dir: Vector3 = patrol.forward_on_road()
		var offset: Vector3 = (center-patrol.global_position)*PLANAR
		var advance = offset.dot(dir)
		if advance>=-6.0 and advance<27.0 and absf(offset.dot(dir.cross(Vector3.UP)))<6.5: return false
	var outgoing: Dictionary = lanes[out_lane]
	var exit_point: Vector3 = outgoing["points"][0]
	var direction: Vector3 = outgoing["direction"]
	var exit_check: Dictionary = car.query(exit_point+Vector3.UP*.67,exit_point+direction*9.0+Vector3.UP*.67,car.collision_mask)
	return exit_check.is_empty()

func owns_crossing(junction: int,car: AnimatableBody3D) -> bool:
	return claims.get(junction)==car

func claim(junction: int,car: AnimatableBody3D) -> void:
	if not is_instance_valid(claims.get(junction)): claims[junction] = car

func release(junction: int,car: AnimatableBody3D) -> void:
	if claims.get(junction)==car: claims.erase(junction)
