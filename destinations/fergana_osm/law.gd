extends "res://game_moscow_law.gd"

# The expanded city still searches only the streets around the requested position.
func nearest_lane(point: Vector3,heading: Vector3) -> Dictionary:
	var center: Vector2i = traffic.spawn_cell(point)
	var checked: Dictionary = {}
	var best := INF
	var found: Dictionary = {}
	for radius in range(9):
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				if radius>0 and maxi(absi(x),absi(z))!=radius: continue
				for sample in traffic.locations.get(center+Vector2i(x,z),[]):
					var id: int = sample.lane
					if checked.has(id): continue
					checked[id] = true
					var lane: Dictionary = traffic.lanes[id]
					var curve: Curve3D = lane.curve
					var distance := curve.get_closest_offset(point)
					var at := curve.sample_baked(distance)
					var score := ((at-point)*Vector3(1,0,1)).length_squared()
					if Vector3(lane.direction).dot(heading)<-.2: score += 144.0
					if score<best:
						best = score
						found = {"id":id,"distance":distance}
		var edge := minf(minf(point.x-(center.x-radius)*64,(center.x+radius+1)*64-point.x),minf(point.z-(center.y-radius)*64,(center.y+radius+1)*64-point.z))-24.0
		if not found.is_empty() and edge>0 and best<edge*edge: return found
	return found if not found.is_empty() else super.nearest_lane(point,heading)

func route_from(point: Vector3, heading: Vector3, target: Vector3) -> PackedVector3Array:
	var start := nearest_lane(point,heading)
	if start.is_empty(): return PackedVector3Array()
	var end := approach_destination(start,target)
	if start.is_empty() or end.is_empty(): return PackedVector3Array()
	var route := navigation.get_id_path(start.id,end.id)
	if start.id==end.id and end.distance<=start.distance+2.0:
		for next in traffic.lanes[start.id].exit_ids:
			var continuation := navigation.get_id_path(next,end.id)
			if not continuation.is_empty():
				route = PackedInt64Array([start.id])
				route.append_array(continuation)
				break
	if route.is_empty(): return PackedVector3Array()
	var points := PackedVector3Array()
	for i in route.size():
		var curve: Curve3D = traffic.lanes[route[i]].curve
		var from: float = start.distance if i==0 else 0.0
		var to: float = end.distance if i==route.size()-1 else curve.get_baked_length()
		for step in maxi(1,ceili((to-from)/5.0)):
			points.append(curve.sample_baked(minf(to,from+step*5.0)))
		points.append(curve.sample_baked(to))
		if i+1<route.size():
			var turn: Curve3D = traffic.ensure_turn(route[i],route[i+1])
			for step in range(1,4): points.append(turn.sample_baked(turn.get_baked_length()*step/3.0))
	return points
