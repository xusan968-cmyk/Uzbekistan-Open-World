extends "res://game_taxi_work.gd"

const Resident = preload("res://game_npc.gd")
const MOSCOW_STOPS = [
	["Москва-Сити",Vector3(-352,0,-90.2)],
	["Новый Арбат",Vector3(-227,0,-97.8)],
	["Старый Арбат",Vector3(-120,0,-90.2)],
	["Театральный проезд",Vector3(315,0,-97.8)],
	["Красная площадь",Vector3(491,0,32.0)],
	["Северный бульвар",Vector3(80,0,-288.2)],
	["Жилой квартал",Vector3(-329,0,-201.8)],
	["Внуково",Vector3(-503,0,429)],
	["Южная набережная",Vector3(30,0,425)],
	["Парк Горького",Vector3(100,0,329)],
	["Речной вокзал",Vector3(421,0,321.2)],
]

func _ready() -> void:
	pickup_limit = 330.0
	dropoff_limit = 650.0

func personal_car_ready() -> bool:
	return game.active_car!=null and game.active_car==game.personal_car and not game.active_car.disabled

func wanted_level() -> int:
	return game.law.level

func locate_stops() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for stop in MOSCOW_STOPS:
		var snap: Dictionary = game.law.nearest_lane(stop[1],Vector3.ZERO)
		if snap.is_empty(): continue
		var lane: Dictionary = game.traffic.lanes[snap["id"]]
		var curve: Curve3D = lane["curve"]
		var point = curve.sample_baked(snap["distance"])
		results.append({"name":stop[0],"position":point,"direction":lane["direction"]})
	return results

func spawn_passenger(curb: Vector3) -> CharacterBody3D:
	var person = Resident.new()
	var style: int = game.rng.randi_range(0,23)
	person.assemble(Color("687f94"),Color("c89d7d"),false,style,style%2==1)
	person.position = curb
	add_child(person)
	return person

func release_passenger() -> void:
	var direction: Vector3 = dropoff["direction"]
	var goal: Vector3 = passenger.global_position+direction*12.0
	var ground: Dictionary = game.ray(goal+Vector3.UP*2.0,goal-Vector3.UP)
	if not ground.is_empty():
		passenger.follow(PackedVector3Array([ground.position+Vector3.UP*.035]))

func select_work_route() -> void:
	game.track_work("taxi")

func fare_text() -> String:
	return "%d ₽" % (fare*14)

func pay_fare() -> void:
	game.rubles += fare*14
	game.get_node("/root/FfcAwards").shift("taxi",fare*14)
