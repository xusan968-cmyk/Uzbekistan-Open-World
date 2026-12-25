extends "res://game_npc.gd"

var ground_plan: RefCounted

func detour_segment_clear(a: Vector3,b: Vector3) -> bool:
	var steps := maxi(1,ceili(a.distance_to(b)/.6))
	for i in range(1,steps+1):
		var at := a.lerp(b,float(i)/steps)
		if ground_plan.is_road(Vector2(at.x,at.z),.40): return false
	return super.detour_segment_clear(a,b)

func walk(delta: float, heading: Vector3, physics_delta: float = 0.0) -> void:
	if dazed<=0.0 and not defeated and heading!=Vector3.ZERO:
		var current := Vector2(global_position.x,global_position.z)
		var stride = maxf(pace,4.7) if panic_left>0 else pace
		var next: Vector2 = current+Vector2(heading.x,heading.z)*stride*delta*2.0
		var next_clearance: float = ground_plan.road_clearance(next)
		if next_clearance<.38 and next_clearance<=ground_plan.road_clearance(current):
			heading = Vector3.ZERO
	super.walk(delta,heading,physics_delta)
