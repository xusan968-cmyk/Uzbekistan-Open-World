extends "res://game_city_traffic.gd"

const Streets = preload("res://game_streets.gd")
const FerganaSignals = preload("res://destinations/fergana_osm/signals.gd")
const ROAD_RULES := "res://destinations/fergana_osm/road_rules.json"
const FLEET_MODELS := ["sedan", "muscle", "pickup", "sports"]
const ROAD_Y := .057
const SPAWN_CELL := 64.0
const QUIET_RANGE := 105.0
const MIN_SPAWN_RANGE := 35.0
const MAX_SPAWN_RANGE := 184.0
const REMOVE_RANGE := 230.0
const FAR_INTERVAL := .05
const MAPPED_SHORT_LINKS := [975874135,184284580]

class DriveContext extends Node3D:
	var city: Node3D
	var patrols: Array = []

	func controlled_position() -> Vector3:
		return city.controlled_position()

var street_links: Dictionary = {}
var locations: Dictionary = {}
var refresh_in := 0.0
var inactive: Dictionary = {}
var exit_clearance: Dictionary = {}
var spawn_hull := BoxShape3D.new()
var spawn_query := PhysicsShapeQueryParameters3D.new()
var first_refresh := true
var road_rules: Dictionary
var controlled_nodes: Dictionary = {}
var connector_builder := Streets.new()

func install(world: Node3D) -> void:
	rng.seed = 178216
	var context := DriveContext.new()
	context.city = world
	add_child(context)
	game = context
	road_rules = read_road_rules()
	for id in road_rules.signal_nodes: controlled_nodes[int(id)] = true
	for id in world.data.get("regional_signal_nodes",[]):
		if controlled_nodes.has(int(id)): continue
		controlled_nodes[int(id)] = true
		road_rules.signal_nodes.append(id)
	build_network(world.data)
	if lanes.is_empty():
		return
	build_spawn_cells()
	signals.install_traffic(self,world,road_rules)
	spawn_query.shape = spawn_hull
	spawn_query.collision_mask = Motion.WORLD | Motion.CAR | Motion.PLAYER
	var limit: int = Session.world_rules().traffic_limit
	var capacity: int = limit if limit>0 else [10, 16, 20][Session.performance]
	var models: Array[PackedScene] = []
	for key in FLEET_MODELS:
		models.append(load("res://assets/cars/%s.glb" % key) as PackedScene)
	var police_model := load("res://assets/cars/police.glb") as PackedScene
	for index in capacity:
		var model_index := index % models.size()
		var car := Driver.new()
		car.name = "StreetCar%d" % (index + 1)
		car.use_speed_bumps = false
		car.cruise_factor = rng.randf_range(.84,1.09)
		var patrol: bool = index%8==7 and Session.world_rules().police
		var visual: Node3D = police_model.instantiate() if patrol else models[model_index].instantiate()
		if patrol:
			mark_patrol(visual)
			observers.append(car)
		car.set_up(visual,"police" if patrol else FLEET_MODELS[model_index],self)
		car.collision_mask |= Motion.WORLD
		add_child(car)
		car.collision_layer = 0
		car.position.y = -500.0
		car.hide()
		cars.append(car)
		inactive[car] = true
		pending_steps[car] = fposmod(index * .009, FAR_INTERVAL)

static func read_road_rules() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(ROAD_RULES))

func build_network(map: Dictionary) -> void:
	if signals==null:
		signals = FerganaSignals.new()
		add_child(signals)
	var bounds := Rect2(Vector2(map.bounds[0],map.bounds[1]), Vector2(map.bounds[2]-map.bounds[0],map.bounds[3]-map.bounds[1])).grow(-11.0)
	var selected: Array = []
	var uses: Dictionary = {}
	for road in map.roads:
		var duplex: bool = road[4] == 0
		if road[6] or road[2] == "service" or road[3] < (4.9 if duplex else 3.3):
			continue
		selected.append(road)
		for node in road[5]:
			var id := int(node[0])
			uses[id] = int(uses.get(id, 0)) + 1
			if controlled_nodes.has(id): uses[id] = maxi(2,uses[id])
	for road in selected:
		var nodes: Array = road[5]
		var points := PackedVector3Array()
		var start := -1
		var previous := -1
		for node in nodes:
			var at := Vector2(node[1], node[2])
			if not bounds.has_point(at):
				add_section(start, previous, points, road)
				start = -1
				points.clear()
				continue
			var id := int(node[0])
			var center := Vector3(at.x, ROAD_Y, at.y)
			if start < 0: start = id
			if points.is_empty() or center.distance_squared_to(points[-1]) > .04:
				points.append(center)
			if uses[id] > 1 and points.size() > 1:
				add_section(start, id, points, road)
				points = PackedVector3Array([center])
				start = id
			previous = id
		add_section(start, previous, points, road)
	for id in lanes:
		var lane: Dictionary = lanes[id]
		var options := PackedInt64Array()
		for other in street_links.get(lane.junction, PackedInt64Array()):
			var next: Dictionary = lanes[other]
			if next.junction != lane.start and lane.direction.dot(next.entry) > -.74:
				options.append(other)
		lane.exit_ids = options
	# Keep only lanes with a legal continuation. This also stops traffic entering dead-end driveways.
	var changed := true
	while changed:
		changed = false
		for id in lanes.keys():
			var lane: Dictionary = lanes[id]
			var viable := PackedInt64Array()
			for option in lane.exit_ids:
				if lanes.has(option): viable.append(option)
			if viable.is_empty():
				lanes.erase(id)
				changed = true
			else:
				lane.exit_ids = viable
	street_links.clear()

func add_section(start: int, finish: int, points: PackedVector3Array, road: Array) -> void:
	if start < 0 or finish == start or points.size() < 2:
		return
	if road[4] != -1:
		add_lane(start, finish, points, road)
	if road[4] != 1:
		var reversed := points.duplicate()
		reversed.reverse()
		add_lane(finish, start, reversed, road)

func add_lane(start: int, finish: int, center: PackedVector3Array, road: Array) -> void:
	var entry := (center[1]-center[0]).normalized()
	var exit := (center[-1]-center[-2]).normalized()
	var width := float(road[3])
	var shift := clampf(width*.25, 1.22, 2.9) if road[4] == 0 else .12
	var points := PackedVector3Array()
	var distances := PackedFloat32Array([0.0])
	for i in center.size():
		var before := (center[i]-center[i-1]).normalized() if i > 0 else entry
		var after := (center[i+1]-center[i]).normalized() if i+1 < center.size() else exit
		var normal := (before+after).normalized().cross(Vector3.UP)
		points.append(center[i] + normal*shift)
		if i > 0: distances.append(distances[-1]+points[i].distance_to(points[i-1]))
	var length := distances[-1]
	# Keep the two mapped links across the divided Dodxox and Yoshlik junctions.
	var minimum := 3.0 if int(road[0]) in MAPPED_SHORT_LINKS else 8.5
	if length < minimum:
		return
	var margin := minf(length*.23, clampf(width*.43, 2.6, 6.2))
	var trimmed := PackedVector3Array([at_distance(points, distances, margin)])
	for i in range(1,points.size()-1):
		if distances[i] > margin and distances[i] < length-margin:
			trimmed.append(points[i])
	trimmed.append(at_distance(points, distances, length-margin))
	var extent := Rect2(Vector2(trimmed[0].x,trimmed[0].z),Vector2.ZERO)
	for at in trimmed: extent = extent.expand(Vector2(at.x,at.z))
	var id := lanes.size()
	var speed := 10.3 if width >= 9.0 else 7.1
	if road[2] == "living_street": speed = 5.9
	lanes[id] = {"start":start, "junction":finish, "way":int(road[0]), "points":trimmed,
		"curve":make_curve(trimmed), "entry":entry, "direction":exit, "speed":speed,"width":width,"shift":shift,"extent":extent}
	if not street_links.has(start): street_links[start] = PackedInt64Array()
	var outgoing: PackedInt64Array = street_links[start]
	outgoing.append(id)
	street_links[start] = outgoing
	signals.junctions[finish] = center[-1]

func at_distance(points: PackedVector3Array, distances: PackedFloat32Array, distance: float) -> Vector3:
	for i in range(1,points.size()):
		if distances[i] >= distance:
			return points[i-1].lerp(points[i], (distance-distances[i-1])/maxf(.001,distances[i]-distances[i-1]))
	return points[-1]

func next_from(lane_id: int) -> int:
	var from: Dictionary = lanes[lane_id]
	var options: PackedInt64Array = from.exit_ids
	var choice := options[rng.randi_range(0, options.size()-1)]
	if rng.randf() < .64:
		for option in options:
			if lanes[option].way == from.way and Vector3(from.direction).dot(lanes[option].entry) > .38:
				choice = option
				break
	var key := Vector2i(lane_id, choice)
	if not turns.has(key):
		var a: PackedVector3Array = from.points
		var b: PackedVector3Array = lanes[choice].points
		var turn := connector_builder.join_lanes(a.slice(-2), b.slice(0, 1), lanes[choice].entry)
		turns[key] = make_curve(turn.slice(1))
	return choice

func can_cross(car: AnimatableBody3D, junction: int, out_lane: int) -> bool:
	if is_instance_valid(claims.get(junction)):
		return owns_crossing(junction, car)
	if not signals.yield_clear(car,junction): return false
	var saved: Vector2 = exit_clearance.get(car, Vector2.ZERO)
	if saved.x > time:
		return saved.y > .5
	var clear := super.can_cross(car, junction, out_lane)
	exit_clearance[car] = Vector2(time+.16, 1.0 if clear else 0.0)
	return clear

func build_spawn_cells() -> void:
	for id in lanes:
		var curve: Curve3D = lanes[id].curve
		var length := curve.get_baked_length()
		if length < 16.0: continue
		var samples := maxi(1, floori(length/21.0))
		for i in samples:
			var progress := length * (i+.5)/samples
			var at := curve.sample_baked(progress)
			var cell := spawn_cell(at)
			if not locations.has(cell): locations[cell] = []
			locations[cell].append({"lane":id, "at":at, "progress":progress})

func spawn_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x/SPAWN_CELL),floori(at.z/SPAWN_CELL))

func tick(delta: float) -> void:
	if not can_process(): return
	time += delta
	signals.advance(delta)
	if game.city.get("law")!=null: signals.check_player(game.city.active_car if game.city.driving else null,game.city.law)
	var at: Vector3 = game.controlled_position()
	tick_evicted_drivers(delta,at)
	var light: bool = Session.performance == Session.HIGH_FPS
	var view: Camera3D = game.city.camera
	var camera_at := view.global_position
	var zoom_scale := detail_distance_scale(view)
	for car in cars:
		if inactive.has(car): continue
		car.update_detail(camera_at.distance_squared_to(car.global_position)*zoom_scale)
		var distance_sq := at.distance_squared_to(car.global_position)
		var close_range: float = 77.0 if light else QUIET_RANGE
		var near: bool = distance_sq < close_range*close_range
		if near:
			car.drive_traffic(minf(.06, delta + float(pending_steps[car])), true, .10)
			pending_steps[car] = 0.0
		else:
			var elapsed: float = pending_steps[car] + delta
			var interval = .10 if light and distance_sq>143.0*143.0 else FAR_INTERVAL
			if elapsed+0.00001 < interval:
				pending_steps[car] = elapsed
			else:
				car.drive_traffic(elapsed, not light and distance_sq < 143.0*143.0, .28)
				pending_steps[car] = 0.0
	refresh_in -= delta
	if refresh_in <= 0:
		refresh_in = .58
		refresh_fleet(at)

func refresh_fleet(at: Vector3) -> void:
	var camera: Camera3D = game.city.camera
	for car in cars:
		if inactive.has(car): continue
		var gap := at.distance_squared_to(car.global_position)
		var stuck_out_of_view: bool = car.motion_stalled > 16.0 and gap > 75.0*75.0 and not camera.is_position_in_frustum(car.global_position)
		if gap > REMOVE_RANGE*REMOVE_RANGE or stuck_out_of_view:
			release(lanes[car.lane].junction, car)
			car.hide()
			car.collision_layer = 0
			car.position.y = -500.0
			inactive[car] = true
			exit_clearance.erase(car)
	if inactive.is_empty(): return
	var cell := spawn_cell(at)
	var nearby: Array = []
	for x in range(-3,4):
		for z in range(-3,4):
			for sample in locations.get(cell + Vector2i(x,z), []):
				var distance := Vector3(sample.at).distance_squared_to(at)
				if distance < MIN_SPAWN_RANGE*MIN_SPAWN_RANGE or distance > MAX_SPAWN_RANGE*MAX_SPAWN_RANGE:
					continue
				if first_refresh or distance > 164.0*164.0 or not camera.is_position_in_frustum(sample.at):
					nearby.append(sample)
	for car in inactive.keys():
		for i in mini(30, nearby.size()):
			var index := rng.randi_range(0, nearby.size()-1)
			var sample: Dictionary = nearby[index]
			nearby.remove_at(index)
			if put_on_road(car, sample): break
	first_refresh = false

func put_on_road(car: AnimatableBody3D, sample: Dictionary) -> bool:
	var at: Vector3 = sample.at
	var player_car: CharacterBody3D = game.city.car
	if player_car.global_position.distance_squared_to(at) < 11.0*11.0: return false
	for other in cars:
		if not inactive.has(other) and other.global_position.distance_squared_to(at) < 13.0*13.0:
			return false
	var curve: Curve3D = lanes[sample.lane].curve
	var progress: float = sample.progress
	var tangent := curve.sample_baked(progress+1.0)-curve.sample_baked(progress-1.0)
	var facing := Basis.looking_at(tangent)
	spawn_hull.size = Vector3(car.half.x*2.0+.19, 1.35, car.half.y*2.0+.19)
	spawn_query.transform = Transform3D(facing, at+Vector3.UP*.85)
	if not get_world_3d().direct_space_state.intersect_shape(spawn_query, 1).is_empty():
		return false
	car.place(sample.lane, progress)
	car.global_basis = facing
	car.speed = 4.2 + rng.randf()*2.0
	car.scan_distance = INF
	car.sensor_timer = rng.randf_range(.02,.10)
	car.collision_layer = Motion.CAR
	car.show()
	inactive.erase(car)
	pending_steps[car] = rng.randf_range(0.0,FAR_INTERVAL)
	return true

func load_moscow_car(model: String) -> Node3D:
	return load("res://assets/cars/%s.glb" % model).instantiate()

func replace_taken_car(source: AnimatableBody3D) -> void:
	release(lanes[source.lane].junction,source)
	source.collision_layer = 0
	source.hide()
	source.position.y = -500.0
	inactive[source] = true
	pending_steps[source] = 0.0
	exit_clearance.erase(source)

func release_driver(resident: CharacterBody3D,retreat: Vector3) -> void:
	super.release_driver(resident,retreat)
	game.city.law.report(true,true)

func mark_patrol(visual: Node3D) -> void:
	for side in [-1.0, 1.0]:
		var label := Label3D.new()
		label.text = "POLITSIYA"
		label.font_size = 27
		label.pixel_size = .0034
		label.position = Vector3(side*1.02,.94,-.30)
		label.rotation.y = side*PI*.5
		label.double_sided = false
		visual.add_child(label)

func spawn_space(at: Vector3, ignored: AnimatableBody3D) -> bool:
	if game.city.car.global_position.distance_squared_to(at) < 14.0*14.0: return false
	for car in cars:
		if car != ignored and not inactive.has(car) and car.global_position.distance_squared_to(at) < 19.0*19.0:
			return false
	return true

func ensure_turn(from: int, to: int) -> Curve3D:
	var key := Vector2i(from,to)
	if not turns.has(key):
		var a: PackedVector3Array = lanes[from].points
		var b: PackedVector3Array = lanes[to].points
		var connector := connector_builder.join_lanes(a.slice(-2),b.slice(0,1),lanes[to].entry)
		turns[key] = make_curve(connector.slice(1))
	return turns[key]
