extends Node3D

const Places = preload("res://game_locations.gd")
const Motion = preload("res://game_motion.gd")
const STOPS = [
	["Курьерская стоянка",Vector3(-186,.13,-24)],
	["Центральный парк",Vector3(-48,.13,34)],
	["Halal Bank",Vector3(-103,.13,-24)],
	["Набережная",Vector3(176,.13,94)],
	["Сад Ферганы",Vector3(78,.13,-184)],
	["Городской рынок",Vector3(-96,.13,136)],
	["Деловой центр",Vector3(-132,.13,-211)],
	["Мотель",Vector3(-300,.13,91)],
]

var game: Node3D
var stage = ""
var job_car: CharacterBody3D
var passenger: CharacterBody3D
var passenger_label: Label3D
var pickup: Dictionary = {}
var dropoff: Dictionary = {}
var fare = 0
var pickup_limit = 227.0
var dropoff_limit = 360.0
var release_passenger_in = 0.0

func toggle() -> void:
	if not stage.is_empty():
		cancel("Заказ такси отменён")
		return
	if not personal_car_ready():
		game.show_notice("Сядь в исправную личную машину")
		return
	if wanted_level()>0:
		game.show_notice("Сначала уйди от погони")
		return
	var origin: Vector3 = game.active_car.global_position
	var stops = locate_stops()
	var nearby = stops.filter(func(stop):
		var gap = origin.distance_to(stop["position"])
		return gap>=50 and gap<=pickup_limit
	)
	if nearby.is_empty():
		game.show_notice("В этом районе нет заказов. Подъедь ближе к городу.")
		return
	var offset = game.rng.randi_range(0,nearby.size()-1)
	for i in range(nearby.size()):
		var candidate: Dictionary = nearby[(i+offset)%nearby.size()]
		var curb = safe_curb(candidate)
		if not curb.is_finite():
			continue
		var options = stops.filter(func(stop):
			return candidate["position"].distance_to(stop["position"])>=94 and candidate["position"].distance_to(stop["position"])<=dropoff_limit
		)
		if not options.is_empty():
			pickup = candidate
			dropoff = options[game.rng.randi_range(0,options.size()-1)]
			begin(curb)
			return
	game.show_notice("Сейчас нет доступного пассажира")

func begin(curb: Vector3) -> void:
	if is_instance_valid(passenger):
		passenger.queue_free()
	job_car = game.active_car
	preload("res://game_taxi_livery.gd").apply(job_car)
	stage = "pickup"
	fare = clampi(roundi(27.0+float(pickup["position"].distance_to(dropoff["position"]))*.17),38,94)
	passenger = spawn_passenger(curb)
	passenger_label = Label3D.new()
	passenger_label.text = "ПАССАЖИР"
	passenger_label.position.y = 2.14
	passenger_label.pixel_size = .007
	passenger_label.font_size = 35
	passenger_label.outline_size = 9
	passenger_label.modulate = Color("ffe185")
	passenger_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	passenger.add_child(passenger_label)
	select_work_route()
	game.show_notice("Заказ такси · забери пассажира · "+fare_text())

func destination() -> Dictionary:
	if stage.is_empty():
		return {}
	var stop = pickup if stage=="pickup" else dropoff
	var action = "Забрать пассажира" if stage=="pickup" else "Отвезти пассажира"
	return {"id":Places.PIN_ID,"position":stop["position"],"name":action+" · "+stop["name"]}

func status() -> String:
	var order = destination()
	return "" if order.is_empty() else "%s · %s" % [order["name"],fare_text()]

func prompt() -> String:
	if stage.is_empty() or not is_instance_valid(job_car) or game.active_car!=job_car or not is_instance_valid(passenger):
		return ""
	var objective: Vector3 = (pickup if stage=="pickup" else dropoff)["position"]
	var position = job_car.global_position
	if position.distance_squared_to(objective)>7.5*7.5:
		return ""
	if Vector2(job_car.speed,job_car.lateral_speed).length()>1.65:
		return "Такси · остановись у метки"
	return "F   Посадить пассажира" if stage=="pickup" else "F   Высадить пассажира"

func interact() -> bool:
	if not prompt().begins_with("F"):
		return false
	if stage=="pickup":
		stage = "dropoff"
		passenger.hide()
		passenger.collision_layer = 0
		passenger.collision_mask = 0
		passenger.collider.set_deferred("disabled",true)
		passenger.head_target.set_deferred("collision_layer",0)
		game.show_notice("Пассажир в машине · "+str(dropoff["name"]))
	else:
		var curb = safe_curb(dropoff)
		if not curb.is_finite():
			game.show_notice("Подъедь к свободной обочине")
			return true
		passenger.global_position = curb
		passenger.show()
		passenger_label.hide()
		passenger.collision_layer = Motion.RESIDENT
		passenger.collision_mask = Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR
		passenger.collider.set_deferred("disabled",false)
		passenger.head_target.set_deferred("collision_layer",Motion.HEAD_TARGET)
		passenger.patrol_origin = curb
		release_passenger()
		release_passenger_in = 14.0
		stage = ""
		if is_instance_valid(job_car):preload("res://game_taxi_livery.gd").restore(job_car)
		job_car = null
		pay_fare()
		game.save_progress()
		game.show_notice("Поездка завершена · +"+fare_text())
	game.update_hud()
	return true

func tick(delta: float) -> void:
	if not stage.is_empty():
		if not is_instance_valid(job_car) or game.active_car!=job_car or job_car.disabled:
			cancel("Заказ отменён. Машина недоступна.")
		elif wanted_level()>0 or passenger.defeated:
			cancel("Пассажир отказался от поездки")
	elif is_instance_valid(passenger) and release_passenger_in>0:
		release_passenger_in -= delta
		if not passenger.defeated:
			passenger.follow_route(delta)
		if release_passenger_in<=0 and passenger.global_position.distance_squared_to(game.controlled_position())>36.0:
			passenger.queue_free()
			passenger = null
		elif release_passenger_in<=0:
			release_passenger_in = .5

func cancel(message: String) -> void:
	if is_instance_valid(job_car):preload("res://game_taxi_livery.gd").restore(job_car)
	stage = ""
	job_car = null
	if is_instance_valid(passenger):
		passenger.queue_free()
	passenger = null
	game.show_notice(message)

func safe_curb(stop: Dictionary) -> Vector3:
	var point: Vector3 = stop["position"]
	var along: Vector3 = stop["direction"]
	var across = along.cross(Vector3.UP)
	for distance in [6.1,-6.1,8.5,-8.5]:
		for shift in [0.0,2.2,-2.2]:
			var base = point+across*distance+along*shift
			var ground: Dictionary = game.ray(base+Vector3.UP*2.8,base-Vector3.UP*1.4)
			if not ground.is_empty():
				var curb: Vector3 = ground.position+Vector3.UP*.04
				if game.exit_space_is_clear(curb):
					return curb
	return Vector3.INF

func personal_car_ready() -> bool:
	return game.active_car!=null and game.occupied.get("owned",false) and not game.active_car.disabled

func wanted_level() -> int:
	return game.wanted

func locate_stops() -> Array[Dictionary]:
	var stops: Array[Dictionary] = []
	for stop in STOPS:
		var lane: Dictionary = game.streets.lane_projection(stop[1])
		if not lane.is_empty():
			stops.append({"name":stop[0],"position":lane["point"],"direction":lane["direction"]})
	return stops

func spawn_passenger(curb: Vector3) -> CharacterBody3D:
	return game.make_resident(curb,false,game.rng.randi_range(0,23))

func release_passenger() -> void:
	game.set_civilian_goal(passenger)

func select_work_route() -> void:
	game.set_waypoint({})

func fare_text() -> String:
	return "$%d" % fare

func pay_fare() -> void:
	game.wallet += fare
