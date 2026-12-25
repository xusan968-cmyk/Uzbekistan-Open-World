extends SceneTree

const Game = preload("res://game.gd")
var game: Node3D
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func key(code: Key, pressed: bool) -> void:
	var event = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func physics_ticks(count: int) -> void:
	for tick in range(count):
		await physics_frame

func finish_access() -> void:
	for frame in range(180):
		if not game.vehicle_access.active: return
		await physics_frame

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	await physics_frame
	await physics_frame
	game.city.set_process(false)
	game.city.set_time(0)
	game.city.advance_clock(899.9)
	expect(game.city.time_index==1,"Day did not last 900 seconds including sunset")
	game.city.advance_clock(.1)
	expect(game.city.time_index==2,"Night did not start at 900 seconds")
	game.city.advance_clock(899.9)
	expect(game.city.time_index==2,"Night ended before 900 seconds")
	game.city.advance_clock(.11)
	expect(game.city.time_index==0 and game.city.phase_seconds<.1,"Cycle did not wrap to day")
	expect(game.city.vehicles.size()==game.city.map_data["parked_cars"].size(),"Not all parked cars were registered")
	expect(game.civilians.size()>=15,"Too few citizens were spawned")
	var resident: CharacterBody3D = game.civilians[0]
	var resident_start = resident.position
	var player_start: Vector3 = game.player.position
	if DisplayServer.get_name().to_lower()!="headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		expect(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"Mouse capture is unavailable in the windowed check")
	key(KEY_W,true)
	await process_frame
	if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		var yaw_before: float = game.yaw
		var motion = InputEventMouseMotion.new()
		motion.screen_relative = Vector2(42,8)
		motion.relative = motion.screen_relative
		root.push_input(motion,true)
		expect(game.yaw!=yaw_before,"Mouse look did not respond while holding W")
	await physics_ticks(39)
	key(KEY_W,false)
	expect(game.player.position.distance_to(player_start)>1.2,"W did not move the player")
	expect(resident.position.distance_to(resident_start)>.25,"The pedestrian did not move on the sidewalk")

	game.player.stand_at(Game.Places.HOME_START)
	key(KEY_E,true)
	await process_frame
	key(KEY_E,false)
	await finish_access()
	expect(game.active_car!=null and not game.player.visible and game.wanted==0,"E did not seat the player in their starter car at home")
	if game.active_car!=null:
		var car_start: Vector3 = game.active_car.position
		var car_yaw: float = game.active_car.rotation.y
		key(KEY_W,true)
		await physics_ticks(48)
		key(KEY_D,true)
		await physics_ticks(27)
		key(KEY_D,false)
		key(KEY_W,false)
		expect(game.active_car.position.distance_to(car_start)>3.5,"Car did not drive out of its parking spot")
		expect(absf(angle_difference(car_yaw,game.active_car.rotation.y))>.10,"Car could not steer under acceleration")
		expect(game.active_car.wheels.size()==4 and absf(game.active_car.wheels[0].rotation.x)>.05,"Original wheels are not animated")
		key(KEY_SPACE,true)
		await physics_ticks(42)
		key(KEY_SPACE,false)
		key(KEY_E,true)
		await process_frame
		key(KEY_E,false)
		await finish_access()
		expect(game.active_car==null and game.player.visible,"E did not return the player to the street")
		if game.active_car!=null: game.return_to_depot(false)

	game.player.stand_at(Game.PICKUP)
	key(KEY_F,true)
	await process_frame
	key(KEY_F,false)
	expect(game.carrying,"F did not collect the delivery")
	var initial_wallet: int = game.wallet
	game.player.stand_at(game.delivery_destination())
	key(KEY_F,true)
	await process_frame
	key(KEY_F,false)
	expect(not game.carrying and game.deliveries==1 and game.wallet==initial_wallet+150,"First completed job did not award $150")

	game.player.stand_at(Vector3(-176,.20,-67))
	key(KEY_E,true)
	await process_frame
	key(KEY_E,false)
	await finish_access()
	expect(game.active_car!=null and game.wanted==1 and game.patrols.size()==1 and game.officers.size()==2,"Taking another car did not dispatch a two-person patrol")
	if game.active_car!=null and not game.officers.is_empty():
		game.officers[0].leave_vehicle(game.active_car.position + Vector3(1.9,0,0))
		await physics_ticks(5)
		expect(game.wanted>0 and game.arrest_for>0,"Police caught the player instantly or did not start an arrest")
		await physics_ticks(ceili(Game.ARREST_TIME*60)+3)
		expect(game.wanted==0 and game.active_car==null and game.wallet==initial_wallet+110,"Police catch did not charge the fine and return the player")
		expect(game.outcome.visible and game.outcome.title.text=="Задержан","Police catch did not show the arrest screen")
		await physics_ticks(ceili(game.outcome.DURATION*60)+3)

	game.raise_wanted()
	game.player.stand_at(Vector3(194,.23,220))
	game.hidden_for = 13.98
	await physics_frame
	await physics_frame
	await physics_frame
	expect(game.wanted==0,"Police did not end a search after 14 seconds out of sight")
	key(KEY_TAB,true)
	await process_frame
	key(KEY_TAB,false)
	expect(game.city.spectator_enabled,"Tab did not switch to the free camera")
	key(KEY_TAB,true)
	await process_frame
	key(KEY_TAB,false)
	expect(not game.city.spectator_enabled,"Tab did not return to the player")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for message in failures: printerr(message)
	if failures.is_empty():
		print("GAME_OK: clock, pedestrians, player, driving, 4 wheels, exit, paid delivery, pursuit, fine, escape, map view")
	quit(0 if failures.is_empty() else 1)
