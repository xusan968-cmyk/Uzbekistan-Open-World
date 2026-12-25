extends RefCounted

const Places = preload("res://game_locations.gd")

class BusLaneGraph extends AStar3D:
	func _compute_cost(from_id: int, to_id: int) -> float:
		var offset = (get_point_position(to_id)-get_point_position(from_id)).abs()
		var turn_cost = 4.0 if offset.x>1.0 and offset.z>1.0 else 0.0
		return offset.x+offset.z+turn_cost

var graph = AStar3D.new()
var road_graph = AStar3D.new()
var bus_graph = BusLaneGraph.new()
var junctions: Dictionary = {}
var lanes: Array[Dictionary] = []
var legs: Dictionary = {}
var corners: Array[int] = []

func load_sidewalks() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sidewalks.json"))
	var ids: Dictionary = {}
	for item in data["nodes"]:
		var index = corners.size()
		ids[item["id"]] = index
		corners.append(index)
		graph.add_point(index, coordinates(item["position"]))
	var point_id = corners.size()
	for edge in data["bidirectional_edges"]:
		var start: int = ids[edge["from"]]
		var target: int = ids[edge["to"]]
		for bridge_point in edge.get("bridge_points", []):
			graph.add_point(point_id, coordinates(bridge_point))
			graph.connect_points(start, point_id)
			start = point_id
			point_id += 1
		graph.connect_points(start, target)
	var bypass_walk = graph.get_closest_point(Vector3(-206.8,0,277.2))
	var airport_walk = graph.get_point_count()
	graph.add_point(airport_walk,Places.AIRPORT_WALK)
	graph.connect_points(bypass_walk,airport_walk)
	graph.add_point(airport_walk+1,Places.AIRPORT_ENTRY)
	graph.connect_points(airport_walk,airport_walk+1)

func load_roads() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://roads.json"))
	var ids: Dictionary = {}
	for item in data["nodes"]:
		var index = road_graph.get_point_count()
		ids[item["id"]] = index
		var point = coordinates(item["position"])
		road_graph.add_point(index,point)
		if str(item["id"]).begins_with("J"):
			junctions[index] = point
	for lane in data["directed_lanes"]:
		var start: int = ids[lane["from"]]
		var finish: int = ids[lane["to"]]
		if not road_graph.are_points_connected(start,finish,false): road_graph.connect_points(start,finish,false)
		var spine = PackedVector3Array()
		for point in lane["points"]: spine.append(coordinates(point))
		if spine.size()<2: continue
		var edge = Vector2i(start,finish)
		var lane_data = {"id":lanes.size(),"edge":edge,"points":spine,"speed":float(lane["speed_m_s"])}
		lanes.append(lane_data)
		if not legs.has(edge): legs[edge] = lane_data
		if str(lane["from"]).begins_with("J") and str(lane["to"]).begins_with("J"):
			bus_graph.add_point(lane_data["id"],road_graph.get_point_position(start).lerp(road_graph.get_point_position(finish),.5))
	for lane in lanes:
		if not bus_graph.has_point(lane["id"]): continue
		var edge: Vector2i = lane["edge"]
		for next_joint in road_graph.get_point_connections(edge.y):
			if next_joint==edge.x: continue
			var next: Dictionary = legs.get(Vector2i(edge.y,next_joint),{})
			if not next.is_empty() and bus_graph.has_point(next["id"]):
				bus_graph.connect_points(lane["id"],next["id"],false)
	var airport = road_graph.get_point_count()
	var bypass = road_graph.get_closest_point(Vector3(-216,.4,289))
	road_graph.add_point(airport,Places.AIRPORT_ROAD)
	road_graph.connect_points(bypass,airport)
	for edge in [Vector2i(bypass,airport),Vector2i(airport,bypass)]:
		var start = road_graph.get_point_position(edge.x)
		var finish = road_graph.get_point_position(edge.y)
		var offset = (finish-start).cross(Vector3.UP).normalized()*3.85
		var lane_data = {"id":lanes.size(),"edge":edge,"points":PackedVector3Array([start+offset,finish+offset]),"speed":11.1}
		lanes.append(lane_data)
		legs[edge] = lane_data

func coordinates(values: Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])

func near(point: Vector3, minimum: float, maximum: float) -> Array[int]:
	var result: Array[int] = []
	for corner in corners:
		var distance_squared = point.distance_squared_to(graph.get_point_position(corner))
		if distance_squared >= minimum * minimum and distance_squared <= maximum * maximum:
			result.append(corner)
	return result

func route(origin: Vector3, destination: Vector3) -> PackedVector3Array:
	return graph.get_point_path(graph.get_closest_point(origin), graph.get_closest_point(destination))

func delivery_route(origin: Vector3, destination: Vector3, driving: bool) -> PackedVector3Array:
	if origin.distance_squared_to(destination)<25.0*25.0: return PackedVector3Array()
	if driving:
		return road_graph.get_point_path(road_graph.get_closest_point(origin),road_graph.get_closest_point(destination))
	return route(origin,destination)

func dispatch_spots(suspect: Vector3, squad: int = 0) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	var preferred_distance = 52.0 + squad*10.0
	for lane in lanes:
		var points: PackedVector3Array = lane["points"]
		var point = points[0].lerp(points[1],[.54,.66,.42,.58][squad%4])
		var radius = suspect.distance_to(point)
		if radius<32.0 or radius>142.0: continue
		var forward = ((points[1]-points[0])*Vector3(1,0,1)).normalized()
		spots.append({"position":point,"forward":forward,"score":absf(radius-preferred_distance) - forward.dot((suspect-point).normalized())*15})
	spots.sort_custom(func(a,b): return a["score"]<b["score"])
	return spots

func lane_projection(point: Vector3, heading: Vector3 = Vector3.ZERO) -> Dictionary:
	var best: Dictionary = {}
	var best_score = INF
	for lane in lanes:
		var points: PackedVector3Array = lane["points"]
		for index in range(points.size()-1):
			var sample = Geometry3D.get_closest_point_to_segment(point,points[index],points[index+1])
			var direction = ((points[index+1]-points[index])*Vector3(1,0,1)).normalized()
			var score = point.distance_squared_to(sample)
			if heading.length_squared()>.5: score += 62.0*(1.0-direction.dot(heading))
			if score<best_score:
				best_score = score
				best = {"lane":lane,"point":sample,"index":index,"direction":direction}
	return best

func pursuit_route(origin: Vector3, heading: Vector3, destination: Vector3, destination_heading: Vector3 = Vector3.ZERO, city_bus: bool = false) -> PackedVector3Array:
	var start = lane_projection(origin,heading)
	var end = lane_projection(destination,destination_heading)
	if start.is_empty() or end.is_empty(): return PackedVector3Array()
	var source: Dictionary = start["lane"]
	var target: Dictionary = end["lane"]
	var route_points = PackedVector3Array([start["point"]])
	var last: Vector3 = end["point"]
	if source["id"]==target["id"] and (last-origin).dot(heading)>0:
		for i in range(int(start["index"])+1,int(end["index"])+1): route_points.append(source["points"][i])
		route_points.append(last)
		return route_points
	var source_points: PackedVector3Array = source["points"]
	for i in range(int(start["index"])+1,source_points.size()): route_points.append(source_points[i])
	var middle: Array[Dictionary] = []
	if city_bus:
		var street_lanes = bus_graph.get_id_path(source["id"],target["id"])
		if street_lanes.size()<2: return PackedVector3Array()
		for i in range(1,street_lanes.size()-1): middle.append(lanes[street_lanes[i]])
	else:
		var joints = road_graph.get_id_path(source["edge"].y,target["edge"].x)
		for i in range(joints.size()-1): middle.append(legs[Vector2i(joints[i],joints[i+1])])
	for leg in middle:
		var points: PackedVector3Array = leg["points"]
		route_points = join_lanes(route_points,points,(points[1]-points[0]).normalized())
	var final_leg = PackedVector3Array()
	for i in range(int(end["index"])+1): final_leg.append(target["points"][i])
	if final_leg.is_empty() or final_leg[-1].distance_to(last)>.08: final_leg.append(last)
	route_points = join_lanes(route_points,final_leg,end["direction"])
	return route_points

func join_lanes(previous: PackedVector3Array, next: PackedVector3Array, outward: Vector3) -> PackedVector3Array:
	if previous.size()>=2 and not next.is_empty():
		var entry = previous[-1]
		var exit = next[0]
		var inward = ((entry-previous[-2])*Vector3(1,0,1)).normalized()
		var length = entry.distance_to(exit)
		if length>4.0 and inward.length_squared()>.9:
			var arm = minf(length*.42,9.0)
			var front = entry+inward*arm
			var back = exit-outward*arm
			for i in range(1,5):
				previous.append(entry.bezier_interpolate(front,back,exit,float(i)/5.0))
	previous.append_array(next)
	return previous
