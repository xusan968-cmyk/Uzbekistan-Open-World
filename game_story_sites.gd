extends RefCounted

const Motion = preload("res://game_motion.gd")

static func build(world: Node3D,city: String) -> Dictionary:
	var raw: Dictionary
	if city=="fergana":
		var entry: Array = world.data.airport.entry
		raw = {"hub":Vector3(-1047,.05,-74),"workshop":Vector3(-711,.05,-942),"park":Vector3(-1009,.05,-770),"warehouse":Vector3(-355,.05,-628),"finish":Vector3(entry[0],.05,entry[1])}
	elif city=="moscow":
		raw = {"hub":Vector3(-299,.14,-77),"workshop":Vector3(-120,.14,28),"park":Vector3(93,.14,354),"warehouse":Vector3(338,.14,-101),"finish":Vector3(-531,.22,406)}
	else:
		raw = {"hub":Vector3(211,.14,89),"workshop":Vector3(205,.14,132),"park":Vector3(-255,.14,205),"warehouse":Vector3(-353,.14,91),"finish":Vector3(800,.18,-745)}
	var result: Dictionary = {}
	for id in raw: result[id] = foot(world,raw[id])
	return result

static func foot(world: Node3D,around: Vector3) -> Vector3:
	var shape = CapsuleShape3D.new()
	shape.radius = .37
	shape.height = 1.76
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = Motion.WORLD|Motion.CAR
	for radius in [0.0,2.0,4.0,7.0,11.0,17.0,25.0]:
		for angle in 12:
			var at = around+Vector3(cos(angle*TAU/12),0,sin(angle*TAU/12))*radius
			var hit: Dictionary = world.ray(at+Vector3.UP*2.3,at-Vector3.UP*2.0)
			if hit.is_empty() or hit.normal.y<.8 or absf(hit.position.y-around.y)>1.0: continue
			var point: Vector3 = hit.position+Vector3.UP*.035
			query.transform.origin = point+Vector3.UP*.91
			if world.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return point
	return around

static func visible_foot(world: Node3D,around: Vector3,eye: Vector3,occupied: Array[Vector3]) -> Vector3:
	for radius in [0.0,2.5,5.0,8.0,12.0]:
		for angle in (1 if radius==0 else 12):
			var point = foot(world,around+Vector3(cos(angle*TAU/12),0,sin(angle*TAU/12))*radius)
			if occupied.any(func(other): return other.distance_squared_to(point)<2.3*2.3): continue
			if world.ray(eye,point+Vector3.UP*1.5).is_empty() and world.ray(eye,point+Vector3.UP*1.1).is_empty(): return point
	return foot(world,around)

static func road(world: Node3D,around: Vector3,behind: float=0.0) -> Dictionary:
	var lane: Dictionary = world.law.nearest_lane(around,Vector3.ZERO)
	if lane.is_empty(): return {}
	var data: Dictionary = world.traffic.lanes[lane.id]
	var curve: Curve3D = data.curve
	var progress = clampf(lane.distance-behind,1.0,maxf(1,curve.get_baked_length()-2))
	var heading = curve.sample_baked(minf(curve.get_baked_length(),progress+1))-curve.sample_baked(maxf(0,progress-1))
	return {"at":curve.sample_baked(progress),"heading":heading.normalized(),"lane":lane.id,"progress":progress}
