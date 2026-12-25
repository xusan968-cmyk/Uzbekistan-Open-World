extends SceneTree

const Places = preload("res://game_locations.gd")
const Motion = preload("res://game_motion.gd")
const Roads = preload("res://city_road_layout.gd")
const Car = preload("res://game_car.gd")
var failures: Array[String] = []
var game: Node3D

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool,detail: String) -> void:
	if not condition: failures.append(detail)

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	game.city.set_process(false)
	game.public_transport.set_physics_process(false)
	await physics_frame
	await physics_frame
	await streets()
	await detection()
	await impound()
	for issue in failures: printerr(issue)
	if failures.is_empty():
		print("STREET_SERVICES_OK: widened physical roads and sidewalks, bump traversal, camera visibility, patrol detection, automatic removal and delivery")
	quit(int(not failures.is_empty()))

func surface(x: float,z: float) -> float:
	return game.ray(Vector3(x,2,z),Vector3(x,-1,z)).get("position",Vector3.DOWN).y

func streets() -> void:
	expect(game.city.map_data["area_m"]==[630.0,634.0] and game.city.map_data["building_count"]==92,"The expanded city changed its landmark layout")
	expect(surface(-276,56+7.35)>.07 and surface(-276,56+7.35)<.13,"Added width was missing from the normal carriageway")
	expect(surface(-246,-24+10.85)>.07 and surface(-246,-24+10.85)<.15,"Added width was missing from the boulevard")
	expect(surface(-276,56+Roads.sidewalk(56))>.23,"The widened road blocked the new sidewalk")
	expect(surface(-355,-242)>-.08,"The new western fringe has no solid ground")
	expect(game.fixtures.cameras.size()==14+game.traffic.signals.junctions.size()*4 and game.traffic.observers.size()==3,"Cameras or cruising patrols did not load")
	var bump = Vector3(-192,0,59.85)
	expect(surface(bump.x,bump.z)>.177 and surface(bump.x+1.35,bump.z)<.10,"The speed bump had no raised surface and approach ramp")
	var drive = Car.new()
	drive.assemble(Node3D.new(),"sedan")
	drive.position = bump-Vector3.RIGHT*7+Vector3.UP*.13
	drive.rotation.y = -PI*.5
	game.add_child(drive)
	var highest = .0
	for _frame in range(156):
		await physics_frame
		drive.drive(1.0/60.0,.50,0,false,false)
		highest = maxf(highest,drive.global_position.y)
		if drive.global_position.x>bump.x+4.0: break
	expect(drive.global_position.x>bump.x+4.0 and highest>.15 and drive.durability==Car.MAX_DURABILITY,
		"Driving over the bump jammed or damaged a car at %s, max %.3f" % [drive.global_position,highest])
	drive.queue_free()
	await process_frame

func detection() -> void:
	var fixtures = game.fixtures
	var cameras: Array = fixtures.cameras.duplicate()
	game.player.stand_at(Vector3(-184,.21,-58))
	await physics_frame
	expect(fixtures.witness(game.controlled_position()+Vector3.UP).contains("камера"),"Courier parking was outside its camera's line of sight")
	game.on_weapon_used(false,false)
	expect(game.wanted==1 and game.patrols.size()==1,"A visible crime did not trigger pursuit")
	game.clear_wanted()
	game.incident_cooldown = 0.0
	game.player.stand_at(Vector3(-355,.12,-238))
	await physics_frame
	game.on_weapon_used(false,false)
	expect(game.wanted==0 and game.patrols.is_empty(),"An unwitnessed action called the police")
	fixtures.cameras.clear()
	fixtures.cameras.append({"origin":Vector3(-350,2.5,-230),"direction":Vector3.FORWARD})
	game.player.stand_at(Vector3(-350,.12,-245))
	await physics_frame
	expect(not fixtures.witness(game.controlled_position()+Vector3.UP).is_empty(),"A clear camera failed to see its cone")
	var wall = StaticBody3D.new()
	wall.position = Vector3(-350,2,-238)
	var shape = BoxShape3D.new()
	shape.size = Vector3(7,4,.3)
	var box = CollisionShape3D.new()
	box.shape = shape
	wall.add_child(box)
	game.add_child(wall)
	await physics_frame
	await physics_frame
	game.on_weapon_used(false,false)
	expect(game.wanted==0,"A camera spotted an action through a wall")
	wall.queue_free()
	fixtures.cameras.clear()
	var officer = game.traffic.observers[0]
	officer.position = Vector3(-347,.13,-243)
	officer.rotation.y = PI*.5
	await physics_frame
	game.on_weapon_used(false,false)
	expect(game.wanted==1 and str(game.get("notification")).contains("патруль"),"A routine patrol facing the player did not report the crime")
	fixtures.cameras.assign(cameras)
	game.clear_wanted()
	officer.queue_free()
	game.traffic.observers.remove_at(0)
	await process_frame

func impound() -> void:
	var services = game.services
	var entry: Dictionary = game.city.vehicles.filter(func(car):return not car.get("owned",false))[0]
	var road = Vector3(-255,.13,56+Roads.BASE_OFFSET)
	game.player.stand_at(Vector3(-259,.23,73))
	services.move_parked(entry,road,-PI*.5)
	entry["collider"].set_condition(56)
	await physics_frame
	var balance: int = game.wallet
	for i in range(15): services.scan_abandoned()
	expect(services.called_car==null,"A recently stopped car was removed immediately")
	services.scan_abandoned()
	expect(services.city_tow and services.tow_entry==entry and services.entry_reserved(entry),"Blocking car was not assigned to automatic towing")
	if services.called_car==null: return
	var loaded = false
	for i in range(11200):
		await physics_frame
		game.traffic.tick(1.0/60.0)
		game.public_transport.tick(1.0/60.0)
		services.update(1.0/60.0)
		loaded = loaded or services.stage=="to_garage"
		if services.called_car==null: break
	var parked: Vector3 = entry["display"].global_position
	expect(loaded and parked.distance_to(Places.IMPOUND_SITE)<30 and entry["collider"].collision_layer & Motion.CAR,
		"The abandoned car remained on the road (%s), loaded=%s, stage=%s" % [parked,loaded,services.stage])
	expect(game.wallet==balance and entry["durability"]==56,"The municipal pickup charged the wallet or repaired the car")
