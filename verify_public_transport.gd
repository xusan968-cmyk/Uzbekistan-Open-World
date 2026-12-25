extends SceneTree

const Routes = preload("res://game_bus_routes.gd")
const Places = preload("res://game_locations.gd")
var game: Node3D
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool,message: String) -> void:
	if not condition:
		failures.append(message)

func press_e() -> void:
	var key = InputEventKey.new()
	key.keycode=KEY_E
	key.physical_keycode=KEY_E
	key.pressed=true
	root.push_input(key,true)

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled=false
	root.add_child(game)
	game.set_physics_process(false)
	game.city.set_process(false)
	game.public_transport.set_physics_process(false)
	await physics_frame
	await physics_frame
	var transport = game.public_transport
	expect(transport.buses.size()==10,"Some bus lines failed to start")
	expect(Routes.STOPS.size()==45,"Stops were missing")
	var stops_served: Dictionary = {}
	var colors: Dictionary = {}
	for bus in transport.buses:
		colors[Routes.LINES[bus.number-1][1]]=true
		for index in range(bus.stops.size()):
			var first: int = bus.stops[index]
			var next: int = bus.stops[(index+1)%bus.stops.size()]
			stops_served[first]=true
			expect(bus.leg_lengths[index]>8,"An empty leg was added to route %d" % bus.number)
			var curve: Curve3D = bus.legs[index]
			var start = curve.sample_baked(0.0)
			var end = curve.sample_baked(bus.leg_lengths[index])
			var entry = Routes.lane_center(first)+Routes.heading(first).cross(Vector3.UP)*Routes.lane_offset(first)
			var exit = Routes.lane_center(next)+Routes.heading(next).cross(Vector3.UP)*Routes.lane_offset(next)
			expect(start.distance_to(entry)<.75 and end.distance_to(exit)<.75,
				"Route %d stopped too far from its marked curb" % bus.number)
	expect(colors.size()==10 and stops_served.size()==Routes.STOPS.size(),"The network did not cover all stops with distinct buses")
	for index in range(Routes.STOPS.size()):
		expect(not Places.find("bus_stop_%d" % index).is_empty(),"A bus stop was missing from the map")
		for other in range(index):
			expect(Routes.stop_position(index).distance_to(Routes.stop_position(other))>48.0,"Two shelters overlap on the city map")
	check_walks(game.streets.graph)
	var reached = {0:true}
	for pass_index in range(transport.buses.size()):
		for bus in transport.buses:
			if bus.stops.any(func(stop): return reached.has(stop)):
				for stop in bus.stops: reached[stop]=true
	expect(reached.size()==Routes.STOPS.size(),"Some routes are disconnected from the rest of the network")
	if not transport.buses.is_empty():
		await ride(transport.buses[0])
	for failure in failures:
		printerr(failure)
	if failures.is_empty():
		print("BUS_TRANSIT_OK: ten lines, %d connected shelters, sidewalk coverage, boarding and next-stop exit" % Routes.STOPS.size())
	quit(0 if failures.is_empty() else 1)

func check_walks(graph: AStar3D) -> void:
	var distances = {}
	var edges = {}
	for id in graph.get_point_ids():
		distances[id] = INF
		for other in graph.get_point_connections(id):
			if other>id: edges[Vector2i(id,other)] = []
	var frontier: Array[int] = []
	for stop in range(Routes.STOPS.size()):
		var p = Routes.stop_position(stop)
		var closest = INF
		var segment = Vector2i.ZERO
		var foot = Vector3.ZERO
		for edge: Vector2i in edges:
			var candidate = Geometry3D.get_closest_point_to_segment(p,graph.get_point_position(edge.x),graph.get_point_position(edge.y))
			var distance = candidate.distance_to(p)
			if distance<closest:
				closest = distance
				foot = candidate
				segment = edge
		expect(closest<.3,"Shelter %d is outside the pedestrian network" % stop)
		edges[segment].append(Vector2(foot.distance_to(graph.get_point_position(segment.x)),closest))
		for id in [segment.x,segment.y]:
			distances[id] = minf(distances[id],closest+foot.distance_to(graph.get_point_position(id)))
			frontier.append(id)
	var i = 0
	while i<frontier.size():
		var id = frontier[i]
		i += 1
		for other in graph.get_point_connections(id):
			var length = graph.get_point_position(id).distance_to(graph.get_point_position(other))
			if distances[id]+length<distances[other]-.0001:
				distances[other] = distances[id]+length
				frontier.append(other)
	var longest = 0.0
	for edge: Vector2i in edges:
		var length = graph.get_point_position(edge.x).distance_to(graph.get_point_position(edge.y))
		var entries: Array = edges[edge]
		entries.append(Vector2(0,distances[edge.x]))
		entries.append(Vector2(length,distances[edge.y]))
		entries.sort_custom(func(a,b): return a.x<b.x)
		for j in range(1,entries.size()):
			var a: Vector2 = entries[j-1]
			var b: Vector2 = entries[j]
			var span = b.x-a.x
			var peak = a.y+clampf((b.y+span-a.y)*.5,0,span)
			longest = maxf(longest,minf(peak,b.y+span))
	print("LONGEST_SIDEWALK_WALK_M: %.2f" % longest)
	expect(longest<=102,"A city sidewalk is too far from the nearest stop")

func ride(bus: AnimatableBody3D) -> void:
	var transport = game.public_transport
	var first: int = bus.stop_id()
	var next: int = bus.next_stop_id()
	var start = bus.global_position
	var max_steps = int(ceil(bus.leg_lengths[bus.current]/.52))+660
	game.player.stand_at(Routes.stop_position(first))
	press_e()
	expect(transport.riding() and not game.player.active,"E did not board the bus at its open doors")
	if not transport.riding():
		return
	for step in range(200):
		await physics_frame
		game.traffic.tick(.12)
		transport.tick(.12)
		if bus.global_position.distance_to(start)>3.0:
			break
	expect(bus.global_position.distance_to(start)>3.0 and game.player.global_position.distance_to(bus.global_position)<1,
		"The passenger did not travel with the bus")
	press_e()
	expect(transport.exit_requested and transport.riding(),"E did not request a stop while the bus was moving")
	for step in range(max_steps):
		await physics_frame
		game.traffic.tick(.12)
		transport.tick(.12)
		if not transport.riding():
			break
	expect(not transport.riding() and game.player.active and game.player.global_position.distance_to(Routes.stop_position(next))<3.5,
		"The passenger did not exit at the following stop (progress %.1f, speed %.1f)" % [bus.progress,bus.speed])
