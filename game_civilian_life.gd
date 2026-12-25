extends RefCounted
## Shared, manager-driven civilian activities. No extra per-NPC process/timer.
const Budget = preload("res://game_ai_budget.gd")
const CELL = 64.0
const VISIT_KINDS = ["shop","store","supermarket","market","cafe","restaurant","food","pharmacy","armory"]
var manager: Node3D
var sites: Dictionary = {}

func install(crowd: Node3D) -> void:
	manager = crowd
	var world = crowd.city
	var data = world.get("data")
	if data is Dictionary:
		for place in data.get("places",[]):
			if place.get("kind","") not in VISIT_KINDS or not place.has("frontage"): continue
			var f: Dictionary = place.frontage
			var outside = Vector3(f.at[0],0,f.at[1])+Vector3(f.outward[0],0,f.outward[1])*1.6
			add_site(outside,str(place.title))
	var points = world.get("map_points")
	if points is Array:
		for point in points:
			if point.get("type",point.get("kind",point.get("icon",""))) in VISIT_KINDS:
				add_site(point.at,str(point.get("name",point.get("title","Магазин"))))

func add_site(at: Vector3,title: String) -> void:
	var cell = Vector2i(floori(at.x/CELL),floori(at.z/CELL))
	if not sites.has(cell): sites[cell] = []
	sites[cell].append({"at":at,"title":title})

func alarm(at: Vector3,radius: float) -> void:
	if not is_instance_valid(manager) or not manager.can_process(): return
	for person in manager.pedestrians:
		if person.defeated or person.is_police or absf(person.global_position.y-at.y)>12: continue
		if person.global_position.distance_squared_to(at)>radius*radius: continue
		var trip = manager.trips[person]
		if trip.activity!="flee": trip.plan_in = 0.0; trip.escape_from = Vector3.INF
		trip.threat = at
		trip.visit_probe.clear()
		trip.activity = "flee"
		trip.activity_in = manager.rng.randf_range(8,13)
		trip.delay = 0.0
		person.panic_left = trip.activity_in
		person.set_logic_sleeping(false)

func advance(person: CharacterBody3D,trip: RefCounted,step: float,physics_delta: float) -> bool:
	if person.defeated: return false
	trip.next_activity -= step
	trip.plan_in = maxf(0,trip.plan_in-step)
	if trip.activity=="flee":
		trip.activity_in = maxf(0,trip.activity_in-step)
		person.panic_left = trip.activity_in
		if trip.activity_in<=0:
			resume_walk(person,trip)
			return false
		if trip.plan_in<=0 and Budget.permit(&"civilian_routes",1):
			trip.plan_in = 1.1
			flee_route(person,trip)
		move(person,step,physics_delta)
		return true
	person.panic_left = 0
	if not trip.visit_probe.is_empty(): probe_visit(person,trip)
	if trip.activity=="visit":
		if person.route_complete():
			if person.global_position.distance_squared_to(trip.visit_path[-1])<1.6:
				trip.activity = "browse"
				trip.activity_in = manager.rng.randf_range(7,16)
			else: begin_return(person,trip)
		else:
			trip.activity_in -= step
			if trip.activity_in<=0: begin_return(person,trip)
		move(person,step,physics_delta)
		return true
	if trip.activity=="browse":
		trip.activity_in -= step
		person.walk(step,Vector3.ZERO,physics_delta)
		if trip.activity_in<=0: begin_return(person,trip)
		return true
	if trip.activity=="return":
		if person.route_complete(): resume_walk(person,trip)
		else: move(person,step,physics_delta); return true
	if not person.is_police and trip.next_activity<=0 and trip.visit_probe.is_empty() and person.dazed<=0 and Budget.permit(&"civilian_visits",1):
		trip.next_activity = manager.rng.randf_range(18,38)
		try_visit(person,trip)
	return false

func move(person: CharacterBody3D,step: float,physics_delta: float) -> void:
	if person.stalled_for>.36 and person.refresh_in<=0 and Budget.permit(&"pedestrian_detours",2): manager.step_around_walker(person)
	person.follow_route(step,physics_delta)

func resume_walk(person: CharacterBody3D,trip: RefCounted) -> void:
	trip.activity = "walk"
	trip.next_activity = manager.rng.randf_range(15,35)
	person.panic_left = 0
	manager.send_on_walk(person,trip)

func begin_return(person: CharacterBody3D,trip: RefCounted) -> void:
	# Reuse the checked outward path in reverse; never teleport through a wall.
	trip.activity = "return"
	var path: PackedVector3Array = trip.visit_path.duplicate()
	var nearest = 0
	for i in path.size():
		if path[i].distance_squared_to(person.global_position)<path[nearest].distance_squared_to(person.global_position): nearest = i
	path.resize(nearest+1)
	path.reverse()
	person.follow(path)

func try_visit(person: CharacterBody3D,trip: RefCounted) -> void:
	var cell = Vector2i(floori(person.position.x/CELL),floori(person.position.z/CELL))
	var candidates: Array = []
	for x in range(-1,2):
		for z in range(-1,2):
			for site in sites.get(cell+Vector2i(x,z),[]):
				var distance = person.global_position.distance_squared_to(site.at)
				if distance>3 and distance<32*32: candidates.append(site)
	candidates.sort_custom(func(a,b): return person.global_position.distance_squared_to(a.at)<person.global_position.distance_squared_to(b.at))
	if candidates.is_empty(): return
	var end: Vector3 = candidates[manager.rng.randi_range(0,mini(2,candidates.size()-1))].at
	trip.visit_probe = {"start":person.global_position,"end":end,"route":PackedVector3Array([person.global_position]),"index":1,"count":maxi(1,ceili(person.global_position.distance_to(end)/1.2))}

func probe_visit(person: CharacterBody3D,trip: RefCounted) -> void:
	var job: Dictionary = trip.visit_probe
	if person.global_position.distance_squared_to(job.start)>9: trip.visit_probe.clear(); return
	# At most four floor/capsule pairs per physics frame across the whole crowd.
	while job.index<=job.count and Budget.permit(&"civilian_visit_samples",4):
		var sample: Vector3 = job.start.lerp(job.end,float(job.index)/job.count)
		var point: Vector3 = manager.walkable_point(Vector2(sample.x,sample.z))
		if not point.is_finite() or absf(job.route[-1].y-point.y)>.34:
			trip.visit_probe.clear(); return
		job.route.append(point); job.index += 1
	if job.index<=job.count: return
	# Closed buildings use the accessible entrance/window, never a fake wall crossing.
	var nearest = 0
	for i in job.route.size():
		if job.route[i].distance_squared_to(person.global_position)<job.route[nearest].distance_squared_to(person.global_position): nearest = i
	trip.visit_path = job.route.slice(nearest)
	trip.visit_path[0] = person.global_position
	trip.activity = "visit"; trip.activity_in = 28.0
	person.follow(trip.visit_path)
	trip.visit_probe.clear()

func flee_route(person: CharacterBody3D,trip: RefCounted) -> void:
	if trip.escape_from.is_finite() and not person.route_complete() and person.stalled_for<.3 and trip.escape_from.distance_squared_to(trip.threat)<25: return
	trip.escape_from = trip.threat
	var best = person.global_position.distance_squared_to(trip.threat)
	var chosen = PackedVector3Array()
	var chosen_walk = trip.route
	var nearby: Array = [trip.route]
	if person.route_complete():
		for walk in manager.walkways:
			if walk==trip.route or walk.police: continue
			if manager.walkway_distance(Vector2(person.position.x,person.position.z),walk)<3.0: nearby.append(walk)
	# Existing sidewalk lanes keep frightened people out of buildings and traffic.
	var result = escape_choice(person,trip,nearby,best)
	chosen = result.path; chosen_walk = result.walk
	if chosen_walk!=trip.route:
		trip.route.population -= 1; chosen_walk.population += 1; trip.route = chosen_walk
	person.follow(chosen)

func escape_choice(person: CharacterBody3D,trip: RefCounted,nearby: Array,best: float) -> Dictionary:
	var chosen = PackedVector3Array(); var selected = trip.route
	for walk in nearby:
		for lane in walk.lanes:
			var nearest = 0
			for i in lane.size():
				if lane[i].distance_squared_to(person.global_position)<lane[nearest].distance_squared_to(person.global_position): nearest = i
			for step in [-1,1]:
				var end = lane[0] if step<0 else lane[-1]
				var merit = end.distance_squared_to(trip.threat)
				if merit<=best: continue
				if not person.detour_segment_clear(person.global_position,lane[nearest]): continue
				best = merit; chosen = PackedVector3Array(); selected = walk
				for i in range(nearest,lane.size() if step>0 else -1,step): chosen.append(lane[i])
	return {"path":chosen,"walk":selected}
