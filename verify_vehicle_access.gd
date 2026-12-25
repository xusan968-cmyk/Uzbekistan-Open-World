extends SceneTree

const Places = preload("res://game_locations.gd")
const Car = preload("res://game_car.gd")
const Motion = preload("res://game_motion.gd")
const FRAME = 1.0/60.0
var game: Node3D
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool,description: String) -> void:
	if not condition: failures.append(description)

func key(code: Key) -> void:
	var event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	game.city.set_process(false)
	game.public_transport.set_physics_process(false)
	await physics_frame
	await physics_frame
	for model in Car.MODEL_DIMENSIONS:
		var visual: Node3D = game.city.load_car(model)
		var candidate = Car.new()
		candidate.assemble(visual,model)
		expect(candidate.front_doors.size()==2 and candidate.steering_wheel!=null,"Missing door hinge or steering wheel on "+model)
		candidate.free()
	var entry: Dictionary = game.services.courier
	game.player.stand_at(Places.HOME_START)
	key(KEY_E)
	expect(game.vehicle_access.active and game.player.visible and not game.player.active,"Entry did not start with a visible character")
	if game.active_car!=null:
		await ride(entry)
	else:
		printerr(str(game.get("notification")))
	for problem in failures: printerr(problem)
	if failures.is_empty():
		print("VEHICLE_ACCESS_OK: hinged doors, seat pose, clear exit, working fuel gauge, running dry, fuel checkout and legacy saves")
	quit(int(not failures.is_empty()))

func ride(entry: Dictionary) -> void:
	var door: Node3D = game.vehicle_access.door
	var car: CharacterBody3D = game.active_car
	var maximum_open = 0.0
	var maximum_knee = 0.0
	for i in range(175):
		if not game.vehicle_access.active: break
		await physics_frame
		game.advance_vehicle_access(FRAME)
		if door!=null: maximum_open = maxf(maximum_open,absf(door.rotation.y))
		maximum_knee = maxf(maximum_knee,absf(game.player.avatar.knees[0].rotation.x))
	expect(not game.vehicle_access.active and game.active_car==car and not game.player.visible and car.uses_fuel,"Entry did not finish with the driver ready")
	expect(door!=null and maximum_open>.80 and absf(door.rotation.y)<.001 and maximum_knee>1.05,"Entry omitted the opening, seating or closing pose")
	car.position = Vector3(-352,.12,-200)
	car.rotation.y = 0
	var start_fuel: float = car.fuel
	for frame in range(90):
		await physics_frame
		car.drive(FRAME,1,0,false,false)
	expect(car.fuel<start_fuel-.01 and game.hud.fuel.visible,"Driving was not reflected in the tank and gauge")
	car.fuel = .00005
	for frame in range(555):
		await physics_frame
		car.drive(FRAME,1,0,false,false)
		if is_zero_approx(car.fuel) and absf(car.speed)<.05: break
	expect(car.fuel==0 and absf(car.speed)<.05 and car.durability==Car.MAX_DURABILITY,"Empty tank did not stop propulsion")
	var wall = StaticBody3D.new()
	wall.position = car.global_position+Vector3(-1.48,.9,0)
	var bounds = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = Vector3(.34,2.0,3.8)
	bounds.shape = shape
	wall.add_child(bounds)
	game.add_child(wall)
	await physics_frame
	await physics_frame
	key(KEY_E)
	expect(game.vehicle_access.active and game.vehicle_access.side==1,"Exit chose the blocked door rather than the free side")
	for frame in range(175):
		if not game.vehicle_access.active: break
		await physics_frame
		game.advance_vehicle_access(FRAME)
	expect(game.active_car==null and game.player.active and game.player.collision_layer==Motion.PLAYER and entry.get("fuel")==0,
		"Exit did not restore the capsule or persist the empty tank")
	if game.active_car!=null: return
	wall.queue_free()
	var at = Places.FUEL_POINT
	game.services.move_parked(entry,at,0)
	game.player.stand_at(at+Vector3(-1.55,.02,-.20))
	await physics_frame
	game.wallet = 35
	key(KEY_F)
	expect(is_equal_approx(entry.get("fuel"),17.5) and game.wallet==0,"Pump did not deliver an affordable partial refill")
	var snapshot = ConfigFile.new()
	game.services.write_save(snapshot)
	expect(snapshot.get_value("vehicle","courier_fuel",-1)==17.5,"Fuel was missing from save data")
	entry["fuel"] = 0
	game.services.read_save(snapshot)
	expect(entry.get("fuel")==17.5,"Saved fuel did not reload")
	snapshot.erase_section_key("vehicle","courier_fuel")
	game.services.read_save(snapshot)
	expect(is_equal_approx(entry.get("fuel"),Car.tank_size(entry["model"])*.8),"A save from before the fuel update started with an empty tank")
	expect(Places.find("fuel").get("position")==Places.FUEL_POINT,"The fuel station was missing from the map")
