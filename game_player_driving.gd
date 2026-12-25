extends Node3D

const Car = preload("res://game_car.gd")
const Motion = preload("res://game_motion.gd")
var world: Node3D
var parked: Array[CharacterBody3D] = []

func install(city: Node3D,at: Vector3) -> void:
	world = city
	var car := Car.new()
	car.name = "PersonalCar"
	car.assemble(city.traffic.load_moscow_car("sedan"),"sedan")
	car.set_meta("model_id","sedan")
	world.add_child(car)
	car.global_position = at
	car.uses_fuel = true
	car.character_struck.connect(func(_person,_speed): world.law.report(true,true))
	world.personal_car = car
	parked.append(car)
	preload("res://game_street_fleet.gd").park.call_deferred(world,parked)

func nearby() -> CharacterBody3D:
	var closest: CharacterBody3D
	var distance := 3.7*3.7
	for car in parked:
		if not is_instance_valid(car): continue
		var gap := car.global_position.distance_squared_to(world.player.global_position)
		if gap<distance:
			distance = gap
			closest = car
	return closest

func use_car() -> void:
	if world.vehicle_access.active or world.overview or world.phone_open or world.map_panel.visible or world.departures.visible or world.armory_panel.visible or world.shop_panel.visible: return
	if world.rail_ride!=null or world.public_transport.riding: return
	if world.active_car==null:
		var source: AnimatableBody3D = world.traffic.nearby_takeover(world.player.global_position)
		if source!=null:
			take_over(source)
			return
	elif Vector2(world.active_car.speed,world.active_car.lateral_speed).length()>2.4:
		world.show_notice("Останови машину перед выходом")
		return
	var entering: bool = world.active_car==null
	var car: CharacterBody3D = nearby() if entering else world.active_car
	if car==null: return
	var plan: Dictionary = world.vehicle_access.choose(world,car,entering)
	if plan.is_empty():
		world.show_notice("Рядом с дверью нет места")
		return
	world.active_car = car
	world.vehicle_access.start(world,car,plan,entering)
	world.refresh_hud()

func take_over(source: AnimatableBody3D) -> void:
	var result: Dictionary = world.traffic.prepare_takeover(world,source)
	if result.is_empty():
		world.show_notice("Подойди к свободной водительской двери")
		return
	var car: CharacterBody3D = result.car
	car.name = "Taken_"+source.model_id
	car.set_meta("model_id",source.model_id)
	car.uses_fuel = true
	car.collision_layer = Motion.CAR
	car.character_struck.connect(func(_person,_speed): world.law.report(true,true))
	parked.append(car)
	var driver: CharacterBody3D = world.traffic.make_evicted_driver(world)
	world.traffic.replace_taken_car(source)
	world.active_car = car
	world.vehicle_access.start(world,car,result.plan,true,driver)
	world.refresh_hud()

func advance_access(delta: float) -> bool:
	if not world.vehicle_access.active: return false
	var car: CharacterBody3D = world.active_car
	car.drive(delta,0,0,true,world.time_index==2)
	var entering: bool = world.vehicle_access.entering
	if world.vehicle_access.advance(world,delta):
		car.uses_fuel = entering
		if not entering:
			car.headlight.hide()
			world.active_car = null
	return true

func reset() -> void:
	world.vehicle_access.cancel()
	if world.active_car!=null:
		world.active_car.speed = 0
		world.active_car.lateral_speed = 0
		world.active_car.drifting = false
		world.active_car.headlight.hide()
	world.active_car = null
