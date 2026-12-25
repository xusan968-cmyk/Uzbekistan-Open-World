extends RefCounted

static func house(world: Node3D) -> Node3D:
	if world.get("apartment")!=null: return world.apartment
	var controller = world.get_node_or_null("CareerHousing")
	return controller.building if controller!=null else null

static func airfield(world: Node3D) -> Node3D:
	if world.get("aviation")!=null and world.aviation.piloted!=null: return world.aviation
	var terminal = world.get("terminal")
	return terminal.light_airfield if terminal!=null else null

static func capture(world: Node3D) -> Dictionary:
	var state = {}
	if world.get("aviation")!=null: state["aviation"] = world.aviation.capture()
	var building = house(world)
	if building!=null and building.travelling:
		state["lift"] = {"from":building.from_level,"to":building.to_level,"elapsed":building.ride_elapsed}
	var field = airfield(world)
	if field!=null and field.piloted!=null and field!=world.get("aviation"):
		var plane = field.piloted
		var flight = {"index":field.aircraft.find(plane),"transform":plane.global_transform}
		for key in ["speed","throttle","nose_pitch","bank","climb","grounded","velocity"]: flight[key] = plane.get(key)
		state["flight"] = flight
	return state

static func restore(world: Node3D,state: Dictionary) -> void:
	if world.get("aviation")!=null and state.get("aviation") is Dictionary: world.aviation.restore(state.aviation)
	var building = house(world)
	if building!=null and state.get("lift") is Dictionary:
		building.from_level = clampi(int(state.lift.get("from",0)),0,building.HOME_LEVEL)
		building.to_level = clampi(int(state.lift.get("to",building.HOME_LEVEL)),0,building.HOME_LEVEL)
		building.ride_elapsed = clampf(float(state.lift.get("elapsed",0)),0,building.RIDE_TIME-.001)
		building.travelling = true
		world.player.set_seated(true)
		building.animate_ride(0,world,world.camera)
		if world.get_node_or_null("CareerHousing")!=null: world.set_physics_process(false)
	var field = airfield(world)
	if field!=null and state.get("flight") is Dictionary:
		var index = int(state.flight.get("index",-1))
		var pose: Variant = state.flight.get("transform")
		if index<0 or index>=field.aircraft.size() or not pose is Transform3D or not pose.is_finite(): return
		var plane = field.aircraft[index]
		plane.global_transform = pose
		for key in ["speed","throttle","nose_pitch","bank","climb","grounded","velocity"]:
			if state.flight.has(key): plane.set(key,state.flight[key])
		plane.visual.rotation = Vector3(plane.nose_pitch,0,plane.bank)
		field.piloted = plane
		world.player.set_seated(true)
		world.player.global_position = plane.global_position+Vector3.UP*.85
