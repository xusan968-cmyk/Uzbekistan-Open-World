extends "res://game_moscow_crowd.gd"

const Traffic = preload("res://destinations/shanghai_traffic.gd")
const Walker = preload("res://destinations/fergana_osm/walker.gd")

class RoadPlan extends RefCounted:
	func road_clearance(point: Vector2) -> float:
		var clearance := INF
		if absf(point.y)<805:
			for x in [-800,-600,-400,-200,200,400,600,800]: clearance = minf(clearance,absf(point.x-x)-5.0)
		if absf(point.x)<805:
			for z in [-800,-600,-400,-200,0,200,400,600,800]: clearance = minf(clearance,absf(point.y-z)-5.0)
		return clearance

	func is_road(point: Vector2,margin: float = 0.0) -> bool:
		return road_clearance(point)<margin

var road_plan := RoadPlan.new()

func install(world: Node3D) -> void:
	city = world
	name = "ShanghaiPedestrians"
	rng.seed = 310023
	capsule.radius = .34
	capsule.height = 1.77
	for columns in [Traffic.WEST,Traffic.EAST]:
		for x in columns:
			for i in range(1,Traffic.ROWS.size()):
				for side in [-7.0,7.0]:
					add_candidate(Vector2(x+side,Traffic.ROWS[i-1]+11.0),Vector2(x+side,Traffic.ROWS[i]-11.0))
		for z in Traffic.ROWS:
			for i in range(1,columns.size()):
				for side in [-7.0,7.0]:
					add_candidate(Vector2(columns[i-1]+11.0,z+side),Vector2(columns[i]-11.0,z+side))

func add_candidate(start: Vector2,finish: Vector2) -> void:
	var pieces := maxi(1,ceili(start.distance_to(finish)/WALK_SEGMENT))
	for piece in pieces:
		sidewalk_candidates.append(PackedVector2Array([start.lerp(finish,float(piece)/pieces),start.lerp(finish,float(piece+1)/pieces)]))

func prepare_walkways() -> void:
	pass

func make_resident():
	var person := Walker.new()
	person.ground_plan = road_plan
	return person

func walkable_point(point: Vector2) -> Vector3:
	if road_plan.is_road(point,.46): return Vector3.INF
	return super.walkable_point(point)

func add_walkway(district: String,capacity: int,start: Vector2,finish: Vector2,police: bool = false) -> void:
	super.add_walkway("Шанхай",capacity,start,finish,police or walkways.size()%17==0)
