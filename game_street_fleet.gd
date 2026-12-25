extends RefCounted
const Motion=preload("res://game_motion.gd")

# Called once after the original parking spot and its physics bodies are ready.
static func park(world:Node3D,parking:Array) -> void:
	if not is_instance_valid(world) or not world.is_inside_tree():return
	var home=world.personal_car
	if not is_instance_valid(home):return
	var space=world.get_world_3d().direct_space_state
	for model in ["tahoe","bike"]:
		if parking.any(func(v):return is_instance_valid(v) and v.get_meta("cabin_model","")==model):continue
		var size=home.model_size(model)
		var q=PhysicsShapeQueryParameters3D.new()
		q.shape=BoxShape3D.new()
		q.shape.size=size+Vector3(.94,-.34,.48)
		q.collision_mask=Motion.WORLD|Motion.CAR|Motion.RESIDENT|Motion.PLAYER
		for offset in [Vector2(0,6),Vector2(0,-6),Vector2(3.35,0),Vector2(-3.35,0),Vector2(0,12),Vector2(0,-12),Vector2(3.35,6),Vector2(-3.35,-6),Vector2(0,18),Vector2(0,-18)]:
			var at=home.to_global(Vector3(offset.x,0,offset.y))
			if parking.any(func(v):return is_instance_valid(v) and v.global_position.distance_squared_to(at)<10.):continue
			var floor_hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*1.4,at-Vector3.UP*1.8,Motion.WORLD))
			if floor_hit.is_empty() or absf(floor_hit.position.y-home.position.y)>.48 or floor_hit.normal.y<.96:continue
			at.y=floor_hit.position.y+.04
			q.transform=Transform3D(home.global_basis,at+Vector3.UP*(size.y*.5+.14))
			if not space.intersect_shape(q,1).is_empty():continue
			var car=load("res://game_car.gd").new()
			car.assemble(load("res://assets/cars/"+model+".glb").instantiate(),model)
			car.name="StreetBike" if model=="bike" else "Tahoe"
			world.add_child(car)
			car.global_transform=Transform3D(home.global_basis,at)
			car.uses_fuel=true
			if world.has_method("register_car"):world.register_car(car)
			else:parking.append(car)
			if world.get("law")!=null:
				car.character_struck.connect(func(_person,_speed):world.law.report(true,true))
			break
