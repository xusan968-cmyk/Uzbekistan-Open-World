extends SceneTree

const Game = preload("res://game.gd")
const Places = preload("res://game_locations.gd")
var game: Node3D
var faults: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool,message: String) -> void:
	if not ok:
		faults.append(message)

func key(code: Key) -> void:
	var event = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)

func option(id: String) -> void:
	game.set_phone_open(true)
	game.hud.phone.show_page("contacts")
	var button: Button = game.hud.phone.find_child("Call_"+id,true,false)
	expect(button!=null,"Phone action missing: "+id)
	if button!=null:
		button.pressed.emit()

func finish_access() -> void:
	for frame in range(180):
		if not game.vehicle_access.active: return
		await physics_frame
		game.advance_vehicle_access(1.0/60.0)

func run() -> void:
	game = load("res://game.tscn").instantiate()
	game.persistence_enabled = false
	root.add_child(game)
	game.set_physics_process(false)
	game.city.set_process(false)
	await physics_frame
	await physics_frame
	await starter_car()
	await taxi_driver()
	game.wallet = 1000
	await order_food()
	await dealer_and_garage()
	await call_taxi()
	await call_tow()
	for fault in faults:
		printerr(fault)
	if faults.is_empty():
		print("SERVICES_OK: taxi driver and radio, free-pin taxi ride, tow, food, car sales and saved starting car")
	quit(0 if faults.is_empty() else 1)

func starter_car() -> void:
	var car: Dictionary = game.services.personal()
	var home: Vector3 = Places.HOME_GARAGE
	expect(not car.is_empty() and car.get("courier") and car.get("owned") and car.get("model")=="sedan","The courier sedan did not become the player's first car")
	expect(game.services.personal_position().distance_to(home)<.05 and game.hud.minimap.personal_car.distance_to(home)<.05,"The first car or its map marker did not start in the garage")
	expect(game.player.position.distance_to(Places.HOME_START)<.08,"The player did not start next to the garage")
	key(KEY_E)
	await finish_access()
	expect(game.active_car!=null and game.wanted==0,"Getting into the starter car counted as theft")
	if game.active_car==null:
		return
	var destination = home+Vector3(0,0,8.3)
	game.active_car.global_position = destination
	game.active_car.rotation.y = 1.32
	game.active_car.set_condition(126)
	var save = ConfigFile.new()
	game.services.write_save(save)
	game.park_current()
	game.player.stand_at(Places.HOME_START)
	game.services.move_parked(car,home,PI)
	game.services.read_save(save)
	expect(game.services.personal_position().distance_to(destination)<.05 and car["durability"]==126,"The starter car's position or damage did not survive loading")
	expect(absf(angle_difference(car["display"].rotation.y,1.32))<.01,"The starter car lost its parked heading")
	var legacy = ConfigFile.new()
	legacy.set_value("vehicle","courier_garaged",true)
	legacy.set_value("vehicle","courier_condition",139)
	game.services.read_save(legacy)
	expect(game.services.personal_position().distance_to(home)<.05 and car["durability"]==139,"An existing garaged starter car failed to migrate")
	game.services.read_save(ConfigFile.new())
	await physics_frame

func order_food() -> void:
	game.player.stand_at(Game.DEPOT)
	await physics_frame
	option("pizza")
	expect(game.services.food_key=="pizza" and game.wallet==982 and not game.phone_open,"Pizza request did not debit once or close the phone: "+str(game.get("notification")))
	game.services.update(6.1)
	expect(game.services.food_ready(),"Food package did not arrive")
	game.player.health = 20
	game.player.stand_at(game.services.food_position)
	key(KEY_F)
	expect(game.player.health==60 and game.services.food_key.is_empty(),"Collecting food did not restore health exactly once")

func taxi_driver() -> void:
	game.player.stand_at(Places.HOME_START)
	key(KEY_M)
	expect(game.radio.station==0 and not game.hud.phone.pages.has("radio"),"Radio was available outside the car")
	key(KEY_E)
	await finish_access()
	expect(game.active_car!=null,"No personal car for the driver's shift")
	if game.active_car==null:
		return
	key(KEY_M)
	expect(game.radio.station==1 and game.radio.stream is AudioStreamWAV and game.radio.stream.get_length()>20,"Vehicle radio could not tune its first station")
	key(KEY_M)
	expect(game.radio.station==2 and game.radio.stream is AudioStreamWAV and game.radio.stream.get_length()>20,"Vehicle radio could not tune its second station")
	key(KEY_M)
	expect(game.radio.station==game.Radio.TALK and game.radio.stream is AudioStreamMP3 and game.radio.stream.get_length()>60,"The car radio did not play the first real podcast")
	expect(game.hud.radio_program.text.contains("Tides and Currents"),"The car radio did not show the first podcast title")
	game.radio.finished.emit()
	game.update_hud()
	expect(game.hud.radio_program.text.contains("Coral Bleaching") and game.radio.stream is AudioStreamMP3 and game.radio.stream.get_length()>60,"The next real podcast did not play")
	key(KEY_R)
	expect(game.radio.station==0 and not game.radio.playing,"Turning the car radio off did not stop playback")
	key(KEY_R)
	expect(game.radio.station==game.Radio.TALK and game.radio.program_name().contains("Coral Bleaching"),"The power key did not restore the last station")
	key(KEY_R)
	game.set_phone_open(true)
	game.hud.phone.show_page("jobs")
	var order: Button = game.hud.phone.find_child("StartTaxiWork",true,false)
	order.pressed.emit()
	var trip = game.taxi_work
	expect(trip.stage=="pickup" and is_instance_valid(trip.passenger) and trip.passenger.visible,"Accepting an order did not spawn a waiting passenger")
	if trip.stage=="pickup":
		var money: int = game.wallet
		var fare: int = trip.fare
		game.active_car.position = trip.pickup["position"]
		await physics_frame
		key(KEY_F)
		expect(trip.stage=="dropoff" and not trip.passenger.visible,"A stopped driver could not pick up the passenger")
		game.active_car.position = trip.dropoff["position"]
		await physics_frame
		key(KEY_F)
		expect(trip.stage.is_empty() and trip.passenger.visible and game.wallet==money+fare,"Finishing the trip did not release the passenger or pay the fare")
		key(KEY_F)
		expect(game.wallet==money+fare,"Completing one ride could award money twice")
	game.park_current(true)
	game.player.stand_at(Places.HOME_START)
	await physics_frame

func dealer_and_garage() -> void:
	var row: Node3D = game.services.get_node("MarketStock")
	expect(row.get_child_count()==5 and row.has_node("sports") and row.has_node("pickup"),"The car market does not display the five available models")
	game.player.stand_at(row.get_child(0).global_position)
	expect(game.nearby_car().is_empty(),"A display car became drivable before purchase")
	var balance: int = game.wallet
	game.player.stand_at(Places.CAR_MARKET)
	await physics_frame
	key(KEY_F)
	expect(game.menu_kind=="car_market","The market didn't open at the desk")
	key(KEY_1)
	expect(not game.services.owned.is_empty() and game.wallet==balance-310,"The market did not charge the listed amount for the sedan")
	if game.services.owned.is_empty():
		key(KEY_ESCAPE)
		return
	game.update_hud()
	expect(game.hud.minimap.personal_car.distance_to(Places.SALE_BAY)<.1,"Personal marker did not follow the purchased car")
	var save = ConfigFile.new()
	game.services.write_save(save)
	key(KEY_6)
	expect(game.services.owned.is_empty() and game.wallet==balance-124,"The parked car could not be sold")
	game.services.read_save(save)
	expect(game.services.owned.get("model")=="sedan","Ownership did not survive save/load")
	key(KEY_ESCAPE)
	if game.services.owned.is_empty():
		return
	var personal: Dictionary = game.services.owned
	game.services.move_parked(personal,Places.HOME_GARAGE+Vector3(0,0,10.0),0.0)
	game.player.stand_at(personal["display"].global_position+Vector3(1.8,0,.4))
	await physics_frame
	game.enter_car(personal)
	await finish_access()
	expect(game.active_car!=null and game.wanted==0,"Driving the bought car still triggered a theft")
	if game.active_car==null:
		return
	game.park_current()
	game.player.stand_at(Places.HOME_GARAGE+Vector3(2.1,0,3.0))
	await physics_frame
	key(KEY_F)
	expect(game.services.personal_position().distance_to(Places.HOME_GARAGE)<.1,"Personal garage did not park the car")
	expect(game.services.courier["display"].global_position.distance_to(Game.Services.GARAGE_SPARE)<.1,"The starter sedan did not move to the spare bay for the purchased car")
	var finish: Dictionary = game.ray(Places.HOME_GARAGE+Vector3(2.3,.45,0),Places.HOME_GARAGE+Vector3(2.3,-.35,0))
	expect(not finish.is_empty(),"Garage driveway had no floor")

func call_taxi() -> void:
	var point = Vector3(-132.2,.13,-78.2)
	game.waypoint_id = "home"
	game.hud.phone.select_point(point)
	game.player.stand_at(Game.DEPOT)
	await physics_frame
	var before: int = game.wallet
	option("taxi")
	expect(game.services.transport=="taxi","Taxi dispatch found no road")
	expect(game.services.taxi_destination.get("position")==point and game.waypoint_id==Places.PIN_ID,"Taxi ignored the new free pin and used the previous route")
	for i in range(5640):
		if game.services.stage=="waiting" or game.services.called_car==null:
			break
		await physics_frame
		game.services.update(1.0/60.0)
	expect(game.services.stage=="waiting","Taxi could not drive to the pickup point")
	if game.services.stage!="waiting":
		return
	var taxi: CharacterBody3D = game.services.called_car
	game.player.stand_at(taxi.global_position+taxi.global_basis.x*3.1)
	await physics_frame
	key(KEY_E)
	expect(game.services.riding() and not game.player.active and game.wallet==before-Game.Services.TAXI_FARE,"Passenger could not board or taxi fare was wrong")
	for i in range(9400):
		if not game.services.riding():
			break
		await physics_frame
		game.services.update(1.0/60.0)
	expect(game.player.active and game.services.called_car==null,"Taxi did not complete the ride")
	expect(game.player.global_position.distance_to(point)<12,"Taxi dropped off far from the free pin instead of its closest road")

func call_tow() -> void:
	if game.services.owned.is_empty() or game.services.called_car!=null:
		return
	var at = Vector3(-204,.13,-26)
	game.services.move_parked(game.services.owned,at,0.0)
	game.services.owned["fuel"] = 0.0
	game.services.owned["collider"].set_condition(0)
	game.player.stand_at(at+Vector3(3.45,0,0))
	await physics_frame
	var before: int = game.wallet
	option("tow")
	expect(game.services.transport=="tow" and game.wallet==before-Game.Services.TOW_FEE,"Tow dispatch did not accept the parked car")
	var was_in_garage_leg = false
	for i in range(14900):
		if game.services.called_car==null:
			break
		await physics_frame
		game.services.update(1.0/60.0)
		was_in_garage_leg = was_in_garage_leg or game.services.stage=="to_garage"
	var point: Vector3 = game.services.personal_position()
	expect(game.inside_garage(point) and point.distance_to(Places.HOME_GARAGE)>20,"Tow did not deliver to the repair bay; loaded=%s, stage=%s, notice=%s" % [was_in_garage_leg,game.services.stage,game.get("notification")])
	if not game.inside_garage(point): return
	expect(game.services.owned.get("fuel",0.0)==4.0,"A fully dry car received no reserve to reach the gas station")
	var saved = ConfigFile.new()
	game.services.write_save(saved)
	expect(saved.get_value("vehicle","prepaid_repair",false),"Prepaid repair was not recorded in the save")
	game.player.stand_at(point+Vector3(1.65,0,0))
	await physics_frame
	var balance: int = game.wallet
	key(KEY_F)
	expect(game.services.owned["durability"]==Game.Car.MAX_DURABILITY and game.wallet==balance,"F did not complete the prepaid repair from outside a broken car")
