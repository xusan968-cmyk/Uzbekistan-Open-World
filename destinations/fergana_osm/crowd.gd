extends "res://game_moscow_crowd.gd"

const GroundPlan = preload("res://destinations/fergana_osm/ground_plan.gd")
const Walker = preload("res://destinations/fergana_osm/walker.gd")
var ground_plan := GroundPlan.new()
const WALK_CELL := 64.0
var candidate_cells: Dictionary = {}

func install(world: Node3D) -> void:
	city = world
	ground_plan.install(world.data)
	name = "FerganaPedestrians"
	rng.seed = 27812
	capsule.radius = .34
	capsule.height = 1.77
	for road in world.data.roads:
		if not road[6] and road[2] == "service": continue
		var nodes: Array = road[5]
		for i in range(1,nodes.size()):
			var start := Vector2(nodes[i-1][1],nodes[i-1][2])
			var finish := Vector2(nodes[i][1],nodes[i][2])
			var length := start.distance_to(finish)
			if length < 10.0: continue
			var side := Vector2(-(finish-start).y,(finish-start).x).normalized()
			var shift: float = 0.0 if road[6] else float(road[3])*.5+GroundPlan.sidewalk_width(road[3])*.5
			for offset in ([0.0] if road[6] else [-shift,shift]):
				var steps := maxi(1,ceili(length/54.0))
				for step in steps:
					var a: Vector2 = start.lerp(finish,float(step)/steps)+side*offset
					var b: Vector2 = start.lerp(finish,float(step+1)/steps)+side*offset
					var index := sidewalk_candidates.size()
					sidewalk_candidates.append(PackedVector2Array([a,b]))
					var first := Vector2i((Vector2(minf(a.x,b.x),minf(a.y,b.y))/WALK_CELL).floor())
					var last := Vector2i((Vector2(maxf(a.x,b.x),maxf(a.y,b.y))/WALK_CELL).floor())
					for x in range(first.x,last.x+1):
						for z in range(first.y,last.y+1):
							var cell := Vector2i(x,z)
							if not candidate_cells.has(cell): candidate_cells[cell] = []
							candidate_cells[cell].append(index)

func prepare_walkways() -> void:
	pass

func prepare_local_sidewalks(focus: Vector2) -> void:
	var near_candidates: Dictionary = {}
	var cell := Vector2i((focus/WALK_CELL).floor())
	var radius := ceili(SPAWN_RANGE/WALK_CELL)+1
	for x in range(-radius,radius+1):
		for z in range(-radius,radius+1):
			for index in candidate_cells.get(cell+Vector2i(x,z),[]): near_candidates[index] = true
	for i in near_candidates:
		if sampled_sidewalks.has(i): continue
		var street: PackedVector2Array = sidewalk_candidates[i]
		var near := Geometry2D.get_closest_point_to_segment(focus,street[0],street[1])
		if near.distance_squared_to(focus)>SPAWN_RANGE*SPAWN_RANGE: continue
		sampled_sidewalks[i] = true
		var center := (street[0]+street[1])*.5
		var overlaps: bool = walkways.any(func(walk): return Geometry2D.get_closest_point_to_segment(center,walk.start,walk.finish).distance_squared_to(center)<9.0)
		if not overlaps:
			add_walkway("Фергана",2,street[0],street[1],walkways.size()%11==0)

func add_walkway(district: String, capacity: int, start: Vector2, finish: Vector2, police: bool = false) -> void:
	var side := (finish-start).normalized().orthogonal()*.20
	var left := clear_walk(start+side,finish+side)
	var right := clear_walk(start-side,finish-side)
	if left.size()<5 or right.size()<5: return
	var walk := Walkway.new()
	walk.district = district
	walk.capacity = 1 if police else capacity
	walk.police = police
	walk.lanes.assign([left,right])
	walk.start = start
	walk.finish = finish
	walkways.append(walk)

func make_resident():
	var person := Walker.new()
	person.ground_plan = ground_plan
	return person

func walkable_point(point: Vector2) -> Vector3:
	if ground_plan.is_road(point,.46): return Vector3.INF
	return super.walkable_point(point)
