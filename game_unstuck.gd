extends RefCounted
const Motion=preload("res://game_motion.gd")
const BLOCKERS=Motion.WORLD|Motion.CAR|Motion.RESIDENT|Motion.PLAYER

# Probe from above the city, even if the player is under the terrain or in a lift.
# A free capsule alone can still fit in a sealed room or between two parked cars.
static func landing(space: PhysicsDirectSpaceState3D,at: Vector3,query: PhysicsShapeQueryParameters3D) -> Vector3:
	var ray=PhysicsRayQueryParameters3D.create(Vector3(at.x,120,at.z),Vector3(at.x,-2,at.z),Motion.WORLD)
	var hit=space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<.94 or hit.position.y<-.52 or hit.position.y>1.55:return Vector3.INF
	var p: Vector3=hit.position+Vector3.UP*.09
	query.transform.origin=p+Vector3.UP*.99
	if not space.intersect_shape(query,1).is_empty():return Vector3.INF
	var exits=0
	for way in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var target=p+way*2.4
		ray.from=target+Vector3.UP*.52;ray.to=target-Vector3.UP*.44
		var floor_hit=space.intersect_ray(ray)
		if floor_hit.is_empty() or floor_hit.normal.y<.85:continue
		query.motion=way*2.4
		var sweep=space.cast_motion(query)
		query.motion=Vector3.ZERO
		if not sweep.is_empty() and sweep[0]>.99:exits+=1
		if exits==2:return p
	return Vector3.INF

static func rescue(world: Node3D) -> bool:
	if world.get("aviation")!=null and world.aviation.active():
		world.aviation.finish_at(world.aviation.kiosk)
		world.show_notice("Возвращение в авиацентр")
		return true
	var player: CharacterBody3D=world.player
	var origin: Vector3=world.controlled_position()
	var anchor=world.spawn if world.get("spawn")!=null else world.get("safe_position")
	if anchor==null:anchor=world.get("last_ground")
	if anchor==null:anchor=player.global_position
	var last=world.get_meta("rescue_last",Vector3.INF)
	var attempt=mini(3,int(world.get_meta("rescue_count",0))) if last.distance_squared_to(origin)<16 else 0
	var space=world.get_world_3d().direct_space_state
	var capsule=CapsuleShape3D.new()
	capsule.radius=.51;capsule.height=1.94
	var query=PhysicsShapeQueryParameters3D.new()
	query.shape=capsule;query.collision_mask=BLOCKERS;query.exclude=[player.get_rid()]
	var point=Vector3.INF
	for pivot in [origin,anchor]:
		if not pivot.is_finite():continue
		for radius in [4.,9.,17.,30.,48.,72.]:
			if pivot==origin and radius<[4.,17.,30.,48.][attempt]:continue
			for i in 16:
				var angle=TAU*(i*7+attempt*5)/16.
				var at=pivot+Vector3(cos(angle),0,sin(angle))*radius
				if world.get("districts")!=null and world.get("data")!=null and world.data.has("bounds"):
					var bounds=world.data.bounds
					if at.x<bounds[0]+3 or at.z<bounds[1]+3 or at.x>bounds[2]-3 or at.z>bounds[3]-3:continue
				point=landing(space,at,query)
				if point.is_finite():break
			if point.is_finite():break
		if point.is_finite():break
	if not point.is_finite():return false
	if world.get("vehicle_access")!=null:world.vehicle_access.cancel()
	if world.get("metro")!=null and world.metro.active_line!=null:world.metro.active_line.riding_service=null
	if world.get("rail_ride")!=null:
		world.rail_ride=null
		if world.get("rail_exit_requested")!=null:world.rail_exit_requested=false
	if world.get("river")!=null and world.river.get("riding_vessel")!=null:
		world.river.riding_vessel=null
		world.river.exit_requested=false
	var bus=world.get("buses")
	if world.get("public_transport")!=null:bus=world.public_transport
	if world.get("mechanics")!=null:
		bus=world.mechanics.buses
		world.mechanics.access.cancel()
	if bus!=null:
		if bus.has_method("cancel_ride"):bus.cancel_ride()
		elif bus.get("riding_bus")!=null:
			bus.riding_bus=null
			if bus.get("exit_requested")!=null:bus.exit_requested=false
	for child in world.get_children():
		if child.get_script()==preload("res://game_phone_taxi.gd") and child.riding:child.finish_trip(false)
	var jobs=world.get("professions")
	if jobs!=null and jobs.get("rail")!=null and jobs.rail.active:jobs.cancel()
	var house=preload("res://game_resume_activity.gd").house(world)
	if house!=null:house.travelling=false
	var field=preload("res://game_resume_activity.gd").airfield(world)
	if field!=null:field.piloted=null
	world.active_car=null
	if world.get("driving")!=null:world.driving=false
	player.stand_at(point)
	player.knockback=Vector3.ZERO;player.dazed=0;player.vehicle_fall=0
	if world.get("last_ground")!=null:world.last_ground=point
	if world.get("safe_position")!=null:world.safe_position=point
	world.set_meta("rescue_count",attempt+1);world.set_meta("rescue_last",point)
	world.set_physics_process(true)
	world.show_notice("Игрок перемещён на свободное место")
	return true
