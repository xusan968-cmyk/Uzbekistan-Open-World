extends "res://game_moscow_buses.gd"

const OldFleet = preload("res://game_bus_routes.gd")
const Citywide = preload("res://destinations/fergana_osm/citywide.gd")
const MappedTraffic = preload("res://destinations/fergana_osm/traffic.gd")
const ROUTE_DATA := "res://destinations/fergana_osm/transit_routes.json"
const LIVERIES := {1:0,2:1,3:2,4:3,5:4,6:5,9:8,11:6,15:7}
const FAR_TICK := .35
const NEAR_RANGE_SQUARED := 350.0 * 350.0
const MODEL_RANGE_SQUARED := 225.0 * 225.0
const STOP_CELL := 24.0

var traffic: Node3D
var lane_ids: Dictionary = {}
var stations: Dictionary = {}
var stops_by_cell: Dictionary = {}
var traces: Array[Dictionary] = []
var pending_steps := PackedFloat32Array()

func install(city: Node3D) -> void:
	traffic = city.traffic
	signals = traffic.signals
	name = "FerganaBuses"
	vehicle_name = "Автобус"
	palette.merge({"stop_navy":"153b5b","stop_pole":"3e5c70","stop_cyan":"76caee","stop_glass":"bed8e4",
		"stop_silver":"a6c4cf","stop_seat":"506f83","stop_marking":"efd79a"})
	var glass: StandardMaterial3D = mat("stop_glass")
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = .32
	var lines: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROUTE_DATA))
	if not lines is Array:
		push_error("FFC: Fergana bus route data could not be read")
		return
	var reference_graph: Node3D
	if city.data.has("citywide"):
		# The verified services use the original junction splits and the original termini.
		reference_graph = MappedTraffic.new()
		for id in MappedTraffic.read_road_rules().signal_nodes:
			reference_graph.controlled_nodes[int(id)] = true
		reference_graph.build_network(Citywide.read_core())
		traffic = reference_graph
	for id in traffic.lanes:
		var lane: Dictionary = traffic.lanes[id]
		lane_ids[lane_key(lane.way,lane.start,lane.junction)] = id
	for line: Dictionary in lines:
		var route := build_reference_route(line)
		if not route.is_empty(): register_route(route)
	if reference_graph!=null:
		reference_graph.free()
		traffic = city.traffic
	for station: Dictionary in stations.values():
		var platform := station.duplicate()
		platform.route = ", ".join(station.lines)
		build_stop(platform)
		var sign := get_child(get_child_count()-1) as Label3D
		if sign!=null: sign.visibility_range_end = 95.0
	flush()
	batches.clear()
	lane_ids.clear()

static func lane_key(way: int, start: int, end: int) -> String:
	# Dictionary keys use integer IDs without truncating large OSM node IDs.
	return "%d/%d/%d" % [way,start,end]

func append_lanes(sequence: Array[int], keys: Array) -> bool:
	for key: Array in keys:
		var id: int = lane_ids.get(lane_key(int(key[0]),int(key[1]),int(key[2])),-1)
		if id<0 or (not sequence.is_empty() and id not in traffic.lanes[sequence[-1]].exit_ids):
			return false
		sequence.append(id)
	return true

func build_reference_route(line: Dictionary) -> Dictionary:
	var number: int = line.number
	var sequence: Array[int] = []
	var records: Array[Dictionary] = []
	for i in line.directions.size():
		var direction: Dictionary = line.directions[i]
		var first := sequence.size()
		if not append_lanes(sequence,direction.lanes) or not append_lanes(sequence,direction.turnaround):
			push_error("FFC: Street graph changed for Fergana route %d" % number)
			return {}
		for entry: Array in direction.stops:
			records.append({"id":entry[0],"title":entry[1],"lane_index":first+int(entry[2]),
				"fraction":float(entry[3]),"direction":i,"destination":direction.target})
	if sequence.size()<2 or records.size()<2 or sequence[0] not in traffic.lanes[sequence[-1]].exit_ids:
		push_error("FFC: Invalid turnaround for Fergana route %d" % number)
		return {}
	var path := Curve3D.new()
	path.bake_interval = 1.0
	path.up_vector_enabled = false
	var starts := PackedFloat32Array()
	var length := 0.0
	for i in sequence.size():
		var current: int = sequence[i]
		var next: int = sequence[(i+1)%sequence.size()]
		var street: Curve3D = traffic.lanes[current].curve
		if i==0: path.add_point(street.get_point_position(0))
		else: length += append_point(path,street.get_point_position(0))
		starts.append(length)
		for p in range(1,street.point_count): length += append_point(path,street.get_point_position(p))
		var corner: Curve3D = traffic.ensure_turn(current,next)
		for p in corner.point_count: length += append_point(path,corner.get_point_position(p))
	length += append_point(path,path.get_point_position(0))
	var route_stops: Array[Dictionary] = []
	var services: Array = [[],[]]
	var name_number := str(number)
	for record in records:
		var street: Dictionary = traffic.lanes[sequence[record.lane_index]]
		var span: Curve3D = street.curve
		var along := span.get_baked_length()*float(record.fraction)
		var stop := make_stop(record,street,span,along,starts[record.lane_index]+along,name_number)
		if not route_stops.is_empty() and stop.distance-float(route_stops[-1].distance)<3.0: continue
		route_stops.append(stop)
		services[record.direction].append(stop)
	var old: Array = OldFleet.LINES[LIVERIES[number]]
	var ink := Color(old[1]).lightened(.23)
	return {"number":number,"name":name_number,"destination":"%s ↔ %s" % [line.directions[0].origin,line.directions[0].target],
		"curve":path,"length":path.get_baked_length(),"stops":route_stops,"services":services,"ink":ink,
		"cruise_speed":15.0,"corner_speed":7.4,"stop_time":6.0,"planning_speed":10.0,"stream_models":true,
		"livery":[old[1],old[2]],"appearance":[name_number,old[1],old[2],old[3],old[4]]}

func append_point(curve: Curve3D, point: Vector3) -> float:
	var gap := curve.get_point_position(curve.point_count-1).distance_to(point)
	if gap<=.008: return 0.0
	curve.add_point(point)
	return gap

func make_stop(record: Dictionary, lane: Dictionary, curve: Curve3D, along: float, distance: float, route_number: String) -> Dictionary:
	var at := curve.sample_baked(along)
	var heading := (curve.sample_baked(along+1.1)-curve.sample_baked(along-1.1)).normalized()
	var curb: Vector3 = at+heading.cross(Vector3.UP)*(lane.width*.5-lane.get("shift",lane.width*.25)+1.2)
	curb.y = .035
	return {"id":record.id,"title":record.title,"at":curb,"lane":at,"heading":heading,"route":route_number,
		"distance":distance,"direction":record.direction,"destination":record.destination}

func register_route(route: Dictionary) -> void:
	routes.append(route)
	stops.append_array(route.stops)
	for stop: Dictionary in route.stops:
		var cell := stop_cell(stop.at)
		if not stops_by_cell.has(cell): stops_by_cell[cell] = []
		stops_by_cell[cell].append(stop)
		if not stations.has(stop.id):
			stations[stop.id] = stop.duplicate()
			stations[stop.id].lines = PackedStringArray()
		if stop.route not in stations[stop.id].lines: stations[stop.id].lines.append(stop.route)
	for service: Array in route.services:
		if service.size()<2: continue
		var from: float = service[0].distance
		var to: float = service[-1].distance
		var count := maxi(1,ceili((to-from)/16.0))
		var curve: Curve3D = route.curve
		var shape := PackedVector3Array()
		for i in range(count+1): shape.append(curve.sample_baked(lerpf(from,to,float(i)/count)))
		traces.append({"name":route.name,"ink":route.ink,"points":shape})
	var fleet := clampi(ceili(float(route.length)/3000.0),3,8)
	var mid: Array = route.services[0]
	var first := int(route.stops.find(mid[mid.size()/2])) if not mid.is_empty() else 0
	for i in fleet:
		var bus := ElectricBus.new()
		bus.name = "CityBus_%s_%d" % [route.name,i+1]
		add_child(bus)
		var progress: float = fposmod(float(route.stops[first].distance)+float(route.length)*i/fleet,route.length)
		var departure: int = route.stops.size()-1
		for index in route.stops.size():
			if float(route.stops[index].distance)>progress: break
			departure = index
		bus.configure(route,first if i==0 else departure,6.0 if i==0 else 0.0,-1.0 if i==0 else progress)
		bus.collision_layer = 0
		buses.append(bus)
		pending_steps.append(-fmod(float(buses.size())*.023,FAR_TICK))

func map_routes() -> Array[Dictionary]:
	return traces

static func stop_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x/STOP_CELL),floori(at.z/STOP_CELL))

func nearby_stop(at: Vector3) -> Dictionary:
	if at.y<-1.0 or at.y>4.0: return {}
	var platform := {}
	var radius := BOARDING_RADIUS*BOARDING_RADIUS
	var first := stop_cell(at-Vector3.ONE*BOARDING_RADIUS)
	var last := stop_cell(at+Vector3.ONE*BOARDING_RADIUS)
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			for entry: Dictionary in stops_by_cell.get(Vector2i(x,z),[]):
				var distance := at.distance_squared_to(entry.at)
				if distance<radius:
					radius = distance
					platform = entry
	if platform.is_empty(): return {}
	# Routes sharing a platform must all be boardable from the same shelter.
	for bus in buses:
		if not bus.doors_open(): continue
		var stop: Dictionary = bus.route.stops[bus.parked_stop]
		if stop.id==platform.id and stop.at.distance_squared_to(at)<=BOARDING_RADIUS*BOARDING_RADIUS:
			return stop
	return platform

func tick(delta: float, player: CharacterBody3D) -> void:
	if not can_process(): return
	var player_at := player.global_position
	for i in buses.size():
		var bus := buses[i]
		var distance := bus.position.distance_squared_to(player_at)
		var near := bus==riding_bus or distance<NEAR_RANGE_SQUARED
		var showing := bus==riding_bus or distance<MODEL_RANGE_SQUARED
		bus.collision_layer = Motion.CAR if near else 0
		if showing: bus.ensure_visual()
		if bus.visual!=null:
			if showing and not bus.visual.visible: bus.visual.animate_motion(0,bus.dwell>.65,1.0)
			bus.visual.visible = showing
		pending_steps[i] += delta
		if near or pending_steps[i]>=FAR_TICK:
			bus.tick(maxf(delta,pending_steps[i]),signals if near else null,near)
			pending_steps[i] = 0.0
	if not riding: return
	if exit_requested and riding_bus.doors_open():
		leave_bus(player)
	else:
		player.global_position = riding_bus.global_position+Vector3.UP*1.12
