extends SceneTree

const Game = preload("res://game.gd")
const Car = preload("res://game_car.gd")
const Patrol = preload("res://game_patrol.gd")

var game: Node3D
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, detail: String) -> void:
	if not condition: failures.append(detail)

func ticks(count: int) -> void:
	for i in range(count): await physics_frame

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	await ticks(2)
	await verify_levels()
	await verify_driver()
	await verify_shooting()
	await verify_unblocked_body()
	for detail in failures: printerr(detail)
	if failures.is_empty(): print("PURSUIT_OK: five wanted levels, 1/2/3/3/4 cruisers, pairs, gear, road trip, braking, moving shot, passenger, and passable bodies")
	quit(0 if failures.is_empty() else 1)

func verify_levels() -> void:
	game.player.stand_at(Vector3(-128.75,.09,-57))
	for level in range(1,6):
		game.raise_wanted()
		await ticks(2)
		var count: int = [1,2,3,3,4][level-1]
		expect(game.wanted==level and game.patrols.size()==count and game.officers.size()==count*2,"Wrong response size on star %d: %d cars / %d officers" % [level,game.patrols.size(),game.officers.size()])
		for patrol in game.patrols:
			expect(patrol.crew.size()==2 and patrol.crew.all(func(unit): return unit.riding_car==patrol and not unit.visible and unit.collision_layer==0),"Squad did not arrive with two seated officers")
			for unit in patrol.crew:
				var slot = 1 if level<=3 else (5 if level==5 else (4 if unit.seat_index==0 else 3))
				expect(unit.weapon_slot==slot and unit.muzzle!=null,"Wrong weapon at level %d" % level)
				expect((unit.armor==45 and unit.vest.visible) if level==5 else unit.armor==0,"Invalid level-specific armor")
	game.raise_wanted()
	expect(game.wanted==5 and game.patrols.size()==4,"Repeated wanted events exceeded the fifth-level roster")
	game.update_hud()
	expect(game.hud.pursuit.text.contains("★★★★★") and game.hud.minimap.patrol_positions.size()==4,"HUD or minimap omitted the fifth-level patrols")
	game.clear_wanted()
	await process_frame

func verify_driver() -> void:
	var target = Vector3(-128.75,.09,-57)
	game.player.stand_at(target)
	game.raise_wanted()
	if game.patrols.is_empty():
		failures.append("No cruiser for the driving test")
		return
	var patrol = game.patrols[0]
	var start: Vector3 = patrol.position
	var initial_yaw: float = patrol.rotation.y
	for i in range(1240):
		await physics_frame
		game.update_patrol(patrol,1.0/60.0,target)
		if patrol.driver_out: break
	expect(patrol.driver_out and patrol.position.distance_to(start)>25 and absf(angle_difference(initial_yaw,patrol.rotation.y))>.5,"Full patrol trip did not finish with a turn and two disembarking officers: "+str(patrol.position)+" route "+str(patrol.next_point))
	if patrol.crew.size()==2:
		expect(patrol.crew[0].visible and patrol.crew[1].visible and patrol.crew[0].position.distance_to(patrol.crew[1].position)>1,"Crew did not exit into separate positions")
	game.clear_wanted()
	await process_frame
	var obstacle = wall(Vector3(-184,1.20,-50),Vector3(2.6,2.4,.44))
	patrol = Patrol.new()
	patrol.position = Vector3(-184,.23,-74)
	patrol.rotation.y = PI
	patrol.prepare(game.city.load_car("police"))
	patrol.steer_along(PackedVector3Array([Vector3(-184,.20,-39)]),Vector3(-184,.20,-39))
	game.add_child(patrol)
	for i in range(155):
		await physics_frame
		patrol.follow_streets(1.0/60.0,false)
	expect(patrol.position.z>-68 and patrol.position.z<-53 and patrol.durability==Car.MAX_DURABILITY,"Cruiser did not brake before a solid obstruction: "+str(patrol.position)+" / "+str(patrol.durability))
	patrol.queue_free()
	obstacle.queue_free()
	await process_frame

func wall(point: Vector3, size: Vector3) -> StaticBody3D:
	var fixture = StaticBody3D.new()
	var shape = BoxShape3D.new()
	shape.size = size
	var collider = CollisionShape3D.new()
	collider.shape = shape
	fixture.position = point
	fixture.add_child(collider)
	game.add_child(fixture)
	return fixture

func verify_shooting() -> void:
	game.player.stand_at(Vector3(-187,.21,-54))
	game.player.heal()
	var officer = game.make_resident(Vector3(-185,.19,-63),true,0)
	await ticks(2)
	officer.ready_in = 0
	for i in range(50):
		await physics_frame
		game.player.move_player(1.0/60.0,Vector3.RIGHT,false,false)
		officer.aim_and_fire(1.0/60.0,game.police_aim_point(game.player.position),true)
	expect(game.player.position.x>-185 and game.player.health==88,"Police shot did not track a walking target without dealing instant damage")
	officer.queue_free()
	game.services.move_parked(game.services.courier,Game.COURIER_CAR,PI)
	game.player.stand_at(Game.DEPOT)
	game.player.heal()
	game.enter_car(game.nearby_car())
	for frame in range(180):
		if not game.vehicle_access.active: break
		await physics_frame
		game.advance_vehicle_access(1.0/60.0)
	if game.active_car==null:
		failures.append("Missing vehicle for the passenger shooting test")
		return
	game.raise_wanted()
	if game.patrols.is_empty():
		failures.append("Missing patrol for the passenger shooting test")
		return
	var patrol = game.patrols[0]
	patrol.position = game.active_car.position+Vector3(-8,0,0)
	patrol.rotation.y = 0
	await ticks(2)
	var passenger = patrol.crew[1]
	passenger.ready_in = 0.0
	for i in range(49):
		await physics_frame
		passenger.aim_and_fire(1.0/60.0,game.active_car.position+Vector3.UP*.99,true)
	expect(passenger.riding_car==patrol and game.active_car.durability==Car.MAX_DURABILITY-11 and game.player.health==100,"Passenger hit was blocked by its own car or affected the driver directly")
	game.clear_wanted()
	game.park_current(true)
	await process_frame

func verify_unblocked_body() -> void:
	var person = game.make_resident(Vector3(-184,.20,-54),false,0)
	game.player.stand_at(Vector3(-184,.22,-58))
	person.receive_weapon_hit(250,Vector3.BACK)
	await ticks(3)
	expect(person.defeated and person.visible and person.collider.disabled and person.collision_layer==0,"Disabled body is still collidable or was hidden")
	for i in range(145):
		await physics_frame
		game.player.move_player(1.0/60.0,Vector3.BACK,false,false)
	expect(game.player.position.z>-51.5,"The character still cannot cross the body")
