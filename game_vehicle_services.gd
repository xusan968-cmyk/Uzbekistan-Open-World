extends Node3D

const Places = preload("res://game_locations.gd")
const ParkedHull = preload("res://game_parked_hull.gd")
const ServiceCar = preload("res://game_service_car.gd")
const Motion = preload("res://game_motion.gd")
const Car = preload("res://game_car.gd")
const Roads = preload("res://city_road_layout.gd")
const TAXI_FARE = 28
const TOW_FEE = 45
const ABANDONED_TIME = 32.0
const TOW_SCAN_INTERVAL = 2.0
const WORKSHOP_BAYS = [Places.GARAGE_SITE+Vector3(0,.17,0),Places.GARAGE_SITE+Vector3(-3.65,.17,0),Places.GARAGE_SITE+Vector3(3.65,.17,0)]
const GARAGE_SPARE = Places.HOME_GARAGE+Vector3(-6.05,0,6.6)
const FOOD = {
	"pizza":["Пицца",18,40],
	"meal":["Горячий обед",12,26],
}
const STOCK = [
	["sedan","Cobalt LTZ",310],
	["muscle","Spark",490],
	["sports","Malibu Premier",850],
	
	["pickup","Damas",460],
	["tahoe","Tahoe",1100],
	["bike","Street Bike",540],
]

var game: Node3D
var owned: Dictionary = {}
var courier: Dictionary = {}
var called_car: CharacterBody3D
var transport = ""
var stage = ""
var travel_goal = Vector3.ZERO
var taxi_destination = {}
var tow_entry: Dictionary = {}
var city_tow = false
var tow_scan = TOW_SCAN_INTERVAL
var abandoned: Dictionary = {}
var impound_bays: Array[Vector3] = []
var previous_parking = Transform3D.IDENTITY
var trip_timer = 0.0
var poll_obstacles = 0.0
var food_key = ""
var food_due = 0.0
var food_position = Vector3.ZERO
var food_box: Node3D

func install(city_game: Node3D) -> void:
	game = city_game
	for entry in game.city.vehicles:
		if entry["courier"]:
			courier = entry
			courier["owned"] = true
			move_parked(courier,Places.HOME_GARAGE,PI)
			break
	build_garage()
	build_market()
	build_impound()

func personal() -> Dictionary:
	return owned if not owned.is_empty() else courier

func personal_position() -> Vector3:
	var car = personal()
	if car.is_empty():
		return Vector3.INF
	if game.active_car!=null and game.occupied==car:
		return game.active_car.global_position
	return car["display"].global_position

func market_available() -> bool:
	return game.near_service(Places.CAR_MARKET,3.4)

func garage_available() -> bool:
	return game.active_car==null and game.player.global_position.distance_to(Places.HOME_GARAGE+Vector3(2.1,0,3.0))<2.30

func store_in_garage() -> void:
	var entry = personal()
	if entry.is_empty() or not entry["display"].visible:
		game.show_notice("Своя машина недоступна")
	elif personal_position().distance_to(Places.HOME_GARAGE)>13.0:
		game.show_notice("Подгони машину к личному гаражу")
	elif not park_at_home(entry):
		game.show_notice("Освободи бокс")
	else:
		game.save_progress()
		game.show_notice("Машина в личном гараже")
		game.update_hud()

func catalog_rows() -> PackedStringArray:
	var rows = PackedStringArray()
	for index in range(STOCK.size()):
		var item: Array = STOCK[index]
		rows.append("%d   %s   ·   $%d" % [index+1,item[1],item[2]])
	if not owned.is_empty():
		rows.append("")
		rows.append("6   Продать свою машину   ·   $%d" % sale_price())
	return rows

func select_offer(index: int) -> void:
	if not market_available() or game.wanted>0:
		return
	if index==5:
		sell()
	elif index>=0 and index<STOCK.size():
		buy(index)

func buy(index: int) -> void:
	if not owned.is_empty():
		game.show_notice("Сначала продай личную машину. В гараже одно место.")
		return
	var item: Array = STOCK[index]
	if game.wallet<item[2]:
		game.show_notice("Не хватает денег")
		return
	if not parking_clear(Places.SALE_BAY,item[0]):
		game.show_notice("Площадка выдачи занята")
		return
	if not make_owned(item[0],Places.SALE_BAY,0.0,Car.MAX_DURABILITY):
		game.show_notice("Модель машины недоступна")
		return
	game.wallet -= int(item[2])
	game.save_progress()
	game.show_notice("Покупка оформлена. Машина на площадке выдачи.")
	game.refresh_shop_menu()
	game.update_hud()

func sale_price() -> int:
	var id: String = owned["model"]
	for item in STOCK:
		if item[0]==id:
			return roundi(item[2]*(.28+.32*float(owned["durability"])/Car.MAX_DURABILITY))
	return 0

func sell() -> void:
	if owned.is_empty():
		game.show_notice("У тебя нет купленной машины")
		return
	if not owned["display"].visible or personal_position().distance_to(Places.SALE_BAY)>20:
		game.show_notice("Припаркуй свою машину у авторынка")
		return
	game.wallet += sale_price()
	remove_owned()
	game.save_progress()
	game.show_notice("Машина продана")
	game.refresh_shop_menu()
	game.update_hud()

func make_owned(model: String,point: Vector3,angle: float,condition: int) -> bool:
	if not STOCK.any(func(item): return item[0]==model):
		return false
	var imported: Node3D = game.city.load_car(model)
	if imported==null:
		return false
	owned = make_parked(model,imported,point,angle,condition,true)
	imported.free()
	return true

func make_parked(model: String,visual: Node3D,point: Vector3,angle: float,condition: int,is_owned: bool = false) -> Dictionary:
	var display: Node3D = game.city.parked_mesh(visual)
	game.city.add_child(display)
	var hull = ParkedHull.new()
	var shape = BoxShape3D.new()
	shape.size = Car.model_size(model)
	var bounds = CollisionShape3D.new()
	bounds.shape = shape
	hull.add_child(bounds)
	game.city.add_child(hull)
	var entry = {"model":model,"display":display,"collider":hull,"courier":false,"owned":is_owned,"fuel":Car.saved_fuel(null,model)}
	hull.configure(entry)
	move_parked(entry,point,angle)
	hull.set_condition(condition)
	game.city.vehicles.append(entry)
	return entry

func remove_owned() -> void:
	game.city.vehicles.erase(owned)
	owned["display"].queue_free()
	owned["collider"].collision_layer = 0
	owned["collider"].queue_free()
	owned = {}

func move_parked(entry: Dictionary,point: Vector3,angle: float) -> void:
	entry["display"].global_position = point
	entry["display"].global_rotation.y = angle
	entry["collider"].global_position = point+Vector3.UP*Car.model_size(entry["model"]).y*.5
	entry["collider"].global_rotation.y = angle
	entry["collider"].collision_layer = Motion.WORLD | Motion.CAR

func park_at_home(entry: Dictionary, commit: bool = true) -> bool:
	var model: String = entry["model"]
	if not parking_clear(Places.HOME_GARAGE,model,entry):
		if entry!=owned or courier.is_empty() or not courier["display"].visible:
			return false
		if not parking_clear(Places.HOME_GARAGE,model,entry,courier) or not parking_clear(GARAGE_SPARE,courier["model"],courier):
			return false
		if commit:
			move_parked(courier,GARAGE_SPARE,PI)
	if commit:
		move_parked(entry,Places.HOME_GARAGE,PI)
	return true

func parking_clear(at: Vector3,model: String,entry: Dictionary = {},other: Dictionary = {}) -> bool:
	var query = PhysicsShapeQueryParameters3D.new()
	var space = BoxShape3D.new()
	space.size = Car.model_size(model)
	query.shape = space
	query.collision_mask = Motion.WORLD|Motion.CAR|Motion.PLAYER|Motion.RESIDENT
	query.transform.origin = at+Vector3.UP*(space.size.y*.5+.14)
	var exclusions: Array[RID] = []
	for car in [entry,other]:
		if not car.is_empty():
			exclusions.append(car["collider"].get_rid())
	query.exclude = exclusions
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func write_save(save: ConfigFile) -> void:
	if transport=="tow" and not city_tow:
		save.set_value("vehicle","tow_paid",true)
	if not food_key.is_empty():
		save.set_value("food","item",food_key)
		save.set_value("food","position",food_position)
	if not courier.is_empty():
		write_vehicle(save,courier,"courier_")
	if not owned.is_empty():
		save.set_value("vehicle","model",owned["model"])
		write_vehicle(save,owned,"")

func write_vehicle(save: ConfigFile,entry: Dictionary,prefix: String) -> void:
	var display: Node3D = entry["display"]
	var active: bool = game.active_car!=null and game.occupied==entry
	var reference: Node3D = game.active_car if active else display
	var condition: int = game.active_car.durability if active else entry["durability"]
	var parking = previous_parking if entry==tow_entry and stage=="to_garage" else reference.global_transform
	save.set_value("vehicle",prefix+"position",parking.origin)
	save.set_value("vehicle",prefix+"heading",parking.basis.get_euler().y)
	save.set_value("vehicle",prefix+"condition",condition)
	save.set_value("vehicle",prefix+"fuel",game.active_car.fuel if active else Car.saved_fuel(entry.get("fuel"),entry["model"]))
	save.set_value("vehicle",prefix+"prepaid_repair",bool(entry.get("prepaid_repair",false)))

func saved_vehicle_position(save: ConfigFile,key: String) -> Vector3:
	var point = save.get_value("vehicle",key,Places.HOME_GARAGE)
	if not point is Vector3 or not point.is_finite() or point.x< -370 or point.x>280 or absf(point.z)>317 or absf(point.y)>4:
		return Places.HOME_GARAGE
	return point

func read_save(save: ConfigFile) -> void:
	if save.get_value("vehicle","tow_paid",false):
		game.wallet += TOW_FEE
	if food_ready():
		food_box.queue_free()
		food_box = null
	food_key = ""
	var saved_food = str(save.get_value("food","item",""))
	var delivery = save.get_value("food","position",Vector3.INF)
	if FOOD.has(saved_food) and delivery is Vector3 and delivery.is_finite():
		food_key = saved_food
		food_position = delivery
		food_due = 1.2
	if not owned.is_empty():
		remove_owned()
	var model = Car.saved_model(str(save.get_value("vehicle","model","")))
	var point = saved_vehicle_position(save,"position")
	if not model.is_empty():
		if make_owned(model,point,float(save.get_value("vehicle","heading",PI)),int(save.get_value("vehicle","condition",Car.MAX_DURABILITY))):
			owned["prepaid_repair"] = bool(save.get_value("vehicle","prepaid_repair",false))
			owned["fuel"] = Car.saved_fuel(save.get_value("vehicle","fuel",Car.saved_fuel(null,model)),model)
	if not courier.is_empty():
		var starter_point = saved_vehicle_position(save,"courier_position")
		if not owned.is_empty() and starter_point.distance_to(point)<4.8 and point.distance_to(Places.HOME_GARAGE)<4.8:
			starter_point = GARAGE_SPARE
		move_parked(courier,starter_point,float(save.get_value("vehicle","courier_heading",PI)))
		courier["prepaid_repair"] = bool(save.get_value("vehicle","courier_prepaid_repair",false))
		var fallback_fuel = Car.saved_fuel(null,courier["model"])
		courier["fuel"] = Car.saved_fuel(save.get_value("vehicle","courier_fuel",fallback_fuel),courier["model"])
		courier["collider"].set_condition(int(save.get_value("vehicle","courier_condition",Car.MAX_DURABILITY)))

func request(service: String,destination: Dictionary = {}) -> void:
	if game.active_car!=null or not game.player.active or game.player.global_position.y>3.6:
		game.show_notice("Позвони с улицы")
	elif game.wanted>0:
		game.show_notice("Сначала уйди от погони")
	elif FOOD.has(service):
		order_food(service)
	elif called_car!=null and not city_tow:
		game.show_notice("Дождись уже вызванной машины")
	elif service=="taxi":
		request_taxi(destination)
	elif service=="tow":
		request_tow()

func order_food(meal: String) -> void:
	if not food_key.is_empty():
		game.show_notice("Один заказ уже оформлен")
		return
	var order: Array = FOOD[meal]
	if game.wallet<order[1]:
		game.show_notice("Не хватает денег")
		return
	var point: Vector3 = game.player.global_position
	var target = Vector3.INF
	for offset in [Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT,Vector3.BACK]:
		var spot: Vector3 = point+offset*4.3
		var floor: Dictionary = game.ray(spot+Vector3.UP*1.1,spot+Vector3.DOWN*1.6)
		if floor.is_empty() or floor.normal.y<.77:
			continue
		spot = floor.position+Vector3.UP*.035
		if game.exit_space_is_clear(spot):
			target = spot
			break
	if not target.is_finite():
		for corner in game.streets.near(point,0,52):
			var spot: Vector3 = game.streets.graph.get_point_position(corner)
			if point.distance_squared_to(spot)<point.distance_squared_to(target) and game.exit_space_is_clear(spot):
				target = spot
	if not target.is_finite():
		game.show_notice("Рядом нет свободного места для доставки")
		return
	food_key = meal
	food_due = 6.0
	food_position = target
	game.wallet -= int(order[1])
	game.save_progress()
	game.show_notice("%s · ждём курьера на отметке" % order[0])

func food_ready() -> bool:
	return is_instance_valid(food_box)

func collect_food() -> bool:
	if not food_ready() or not game.near_service(food_position,2.75):
		return false
	var order: Array = FOOD[food_key]
	game.player.restore_health(order[2])
	game.player.eat(50)
	game.show_notice("%s · здоровье восстановлено" % order[0])
	food_box.queue_free()
	food_box = null
	food_key = ""
	game.save_progress()
	return true

func request_taxi(destination: Dictionary) -> void:
	if destination.is_empty():
		game.show_notice("Выбери адрес в Картах")
		return
	if game.wallet<TAXI_FARE:
		game.show_notice("Для поездки нужно $%d" % TAXI_FARE)
		return
	if city_tow: cancel_transport()
	taxi_destination = destination.duplicate()
	if spawn_transport("taxi",game.player.global_position):
		game.show_notice("Такси едет · %s · E сесть" % taxi_destination["name"])

func request_tow() -> void:
	var entry = personal()
	if entry.is_empty() or not entry["display"].visible or personal_position().distance_to(game.player.global_position)>24:
		game.show_notice("Подойди к своей припаркованной машине")
		return
	if not free_tow_bay(entry,false).is_finite():
		game.show_notice("Бокс автосервиса занят")
		return
	if game.wallet<TOW_FEE:
		game.show_notice("Эвакуация стоит $%d" % TOW_FEE)
		return
	if city_tow: cancel_transport()
	if start_tow(entry,false):
		game.wallet -= TOW_FEE
		game.show_notice("Эвакуатор едет к машине. Ремонт включён · $%d" % TOW_FEE)

func start_tow(entry: Dictionary,automatic: bool) -> bool:
	var display: Node3D = entry["display"]
	var pickup_point = display.global_position
	var obstruction = blocked_lane(entry)
	if not obstruction.is_empty():
		pickup_point = obstruction["point"]-obstruction["direction"]*8.6
	if not spawn_transport("tow",pickup_point,automatic): return false
	tow_entry = entry
	city_tow = automatic
	previous_parking = display.global_transform
	if not obstruction.is_empty():
		# The truck stops behind the vehicle instead of trying to drive through it.
		travel_goal = pickup_point
	return true

func blocked_lane(entry: Dictionary) -> Dictionary:
	var point: Vector3 = entry["display"].global_position
	var nearby: Dictionary = game.streets.lane_projection(point)
	if nearby.is_empty() or absf(point.y-nearby["point"].y)>.62: return {}
	if not game.streets.bus_graph.has_point(nearby["lane"]["id"]): return {}
	var side: Vector3 = nearby["direction"].cross(Vector3.UP)
	var across = absf((point-nearby["point"]).dot(side))
	var along = absf((point-nearby["point"]).dot(nearby["direction"]))
	var car: Node3D = entry["display"]
	var half = Car.model_size(entry["model"])*.5
	var width = absf(side.dot(car.global_basis.x))*half.x+absf(side.dot(car.global_basis.z))*half.z
	return nearby if across<width+1.12 and along<half.z+12.0 else {}

func scan_abandoned() -> void:
	var current: Dictionary = {}
	for entry in game.city.vehicles:
		var display: Node3D = entry["display"]
		if not display.visible or blocked_lane(entry).is_empty(): continue
		var id = display.get_instance_id()
		current[id] = float(abandoned.get(id,0.0))+TOW_SCAN_INTERVAL
		if current[id]>=ABANDONED_TIME and called_car==null and game.player.global_position.distance_squared_to(display.global_position)>3.8*3.8:
			if free_tow_bay(entry,true).is_finite() and start_tow(entry,true):
				current.erase(id)
	abandoned = current

func free_tow_bay(entry: Dictionary,automatic: bool) -> Vector3:
	var bays = impound_bays if automatic else WORKSHOP_BAYS
	for bay in bays:
		if parking_clear(bay,entry["model"],entry): return bay
	return Vector3.INF

func spawn_transport(kind: String,destination: Vector3,quiet: bool = false) -> bool:
	var target: Dictionary = game.streets.lane_projection(destination)
	if target.is_empty() or destination.distance_to(target["point"])>43:
		if not quiet: game.show_notice("Служба не может подъехать. Выйди к дороге.")
		return false
	var model = "sedan" if kind=="taxi" else "pickup"
	for start in game.streets.dispatch_spots(target["point"]):
		var at: Vector3 = start["position"]
		var heading: Vector3 = start["forward"]
		var angle = atan2(-heading.x,-heading.z)
		if not parking_clear(at,model):
			continue
		var route: PackedVector3Array = game.streets.pursuit_route(at,heading,target["point"],target["direction"])
		if route.size()<2:
			continue
		var visual: Node3D = game.city.load_car(model)
		if visual==null:
			break
		called_car = ServiceCar.new()
		called_car.position = at
		called_car.rotation.y = angle
		called_car.prepare_service(visual,model,"ТАКСИ" if kind=="taxi" else "ЭВАКУАТОР",Color("ffd380") if kind=="taxi" else Color("afe5e1"))
		if kind=="taxi":preload("res://game_taxi_livery.gd").apply(visual)
		add_child(called_car)
		called_car.steer_along(route,destination)
		transport = kind
		stage = "pickup"
		travel_goal = target["point"]
		trip_timer = 90
		poll_obstacles = 0
		return true
	if not quiet: game.show_notice("Служба занята. Попробуй позвонить с другой улицы.")
	return false

func at_taxi() -> bool:
	return transport=="taxi" and stage=="waiting" and called_car.global_position.distance_to(game.player.global_position)<4.4

func riding() -> bool:
	return stage=="passenger"

func entry_reserved(entry: Dictionary) -> bool:
	return transport=="tow" and not tow_entry.is_empty() and tow_entry==entry

func board_taxi() -> void:
	if not at_taxi() or game.wallet<TAXI_FARE or game.wanted>0:
		return
	var destination: Vector3 = taxi_destination["position"]
	if not set_trip(destination):
		game.show_notice("Такси не может проехать к выбранной точке")
		return
	game.wallet -= TAXI_FARE
	stage = "passenger"
	game.player.set_seated(true)
	game.weapon_transport_start()
	game.save_progress()
	game.show_notice("Такси · "+str(taxi_destination["name"]))

func set_trip(destination: Vector3) -> bool:
	var target: Dictionary = game.streets.lane_projection(destination)
	if target.is_empty():
		return false
	travel_goal = target["point"]
	var route: PackedVector3Array = game.streets.pursuit_route(called_car.global_position,called_car.forward_on_road(),travel_goal,target["direction"])
	if route.is_empty():
		return false
	called_car.steer_along(route,destination)
	trip_timer = 155
	poll_obstacles = 0.5
	return true

func update(delta: float) -> void:
	if not food_key.is_empty() and not food_ready():
		food_due -= delta
		if food_due<=0:
			var package = MeshInstance3D.new()
			var mesh = BoxMesh.new()
			mesh.size = Vector3(.40,.12,.36)
			var label = StandardMaterial3D.new()
			label.albedo_color = Color("e8b279")
			package.mesh = mesh
			package.material_override = label
			add_child(package)
			package.global_position = food_position+Vector3.UP*.08
			food_box = package
			game.show_notice("Еда доставлена. F — забрать у отметки.")
	tow_scan -= delta
	if tow_scan<=0:
		tow_scan = TOW_SCAN_INTERVAL
		scan_abandoned()
	if called_car==null:
		return
	trip_timer -= delta
	if trip_timer<=0 or called_car.disabled:
		cancel_transport()
		return
	if stage=="waiting":
		return
	called_car.follow_streets(delta,game.city.time_index==2)
	poll_obstacles -= delta
	if called_car.needs_route and poll_obstacles<=0:
		poll_obstacles = 1.65
		var reroute: PackedVector3Array = game.streets.pursuit_route(called_car.global_position,called_car.forward_on_road(),travel_goal)
		if not reroute.is_empty():
			called_car.steer_along(reroute,travel_goal)
	if riding():
		game.player.global_position = called_car.global_position
	elif stage=="to_garage":
		var display: Node3D = tow_entry["display"]
		display.global_position = called_car.to_global(Vector3(0,.65,4.62))
		display.global_rotation.y = called_car.global_rotation.y
	var near_stop = called_car.global_position.distance_to(travel_goal)<7.0
	if (not called_car.has_arrived() and not near_stop) or absf(called_car.speed)>2.0:
		return
	match stage:
		"pickup":
			if transport=="taxi":
				stage = "waiting"
				trip_timer = 48
				game.show_notice("Такси ждёт у дороги · E — сесть")
			elif free_tow_bay(tow_entry,city_tow).is_finite() and set_trip(Places.IMPOUND_SITE if city_tow else Places.GARAGE_SITE+Vector3(0,0,11.8)):
				stage = "to_garage"
				tow_entry["collider"].collision_layer = 0
				if not city_tow: game.show_notice("Машину везут в автосервис «Мотор»")
			else:
				cancel_transport()
		"to_garage":
			var parking = free_tow_bay(tow_entry,city_tow)
			if not parking.is_finite():
				cancel_transport()
				return
			move_parked(tow_entry,parking,PI)
			var paid = not city_tow
			if paid: tow_entry["prepaid_repair"] = tow_entry["durability"]<Car.MAX_DURABILITY
			if paid and Car.saved_fuel(tow_entry.get("fuel"),tow_entry["model"])<.1: tow_entry["fuel"] = 4.0
			var notify = paid or tow_entry.get("owned",false)
			finish_transport()
			game.save_progress()
			if notify: game.show_notice("Машина в автосервисе «Мотор». F у машины — ремонт." if paid else "Машину убрали с дороги на стоянку эвакуации")
		"passenger":
			disembark(true)

func disembark(arrived: bool) -> void:
	if not riding():
		return
	if not arrived and absf(called_car.speed)>2.4:
		game.show_notice("Такси останавливается")
		called_car.route = PackedVector3Array()
		called_car.next_point = 0
		return
	var car_point = called_car.global_position
	var offboard = car_point+Vector3.UP*.06
	var right = called_car.global_basis.x
	var back = called_car.global_basis.z
	for offset in [right*3.15,-right*3.15,back*3.25,-back*3.25,right*4.9,-right*4.9]:
		var point = car_point+offset
		var ground: Dictionary = game.ray(point+Vector3.UP*1.4,point-Vector3.UP*1.4)
		if not ground.is_empty() and game.exit_space_is_clear(ground.position+Vector3.UP*.035):
			offboard = ground.position+Vector3.UP*.035
			break
	game.player.stand_at(offboard)
	finish_transport()
	game.show_notice("Такси · поездка завершена")
	game.update_hud()

func cancel_transport() -> void:
	if transport=="tow":
		if stage=="to_garage":
			move_parked(tow_entry,previous_parking.origin,previous_parking.basis.get_euler().y)
		var paid = not city_tow
		if paid: game.wallet += TOW_FEE
		finish_transport()
		game.save_progress()
		if paid: game.show_notice("Эвакуатор не добрался. Оплата возвращена.")
		return
	elif riding():
		disembark(true)
		return
	else:
		game.show_notice("Такси уехало")
	finish_transport()

func finish_transport() -> void:
	called_car.collision_layer = 0
	called_car.queue_free()
	called_car = null
	stage = ""
	transport = ""
	tow_entry = {}
	city_tow = false
	game.update_hud()

func build_impound() -> void:
	var p = Places.IMPOUND_SITE
	var asphalt = Color("5c666c")
	site_box(p-Vector3.UP*.064,Vector3(37,.128,53),asphalt,true)
	site_box(Vector3(-313,.079,94),Vector3(25,.158,7.3),asphalt,true)
	for row in [-1,1]:
		var x = p.x+row*10.5
		for slot in range(6):
			var z = p.z+(slot-2.5)*6.5
			impound_bays.append(Vector3(x,.17,z))
			for side in [-1,1]:
				site_box(Vector3(x+side*2.4,.14,z),Vector3(.085,.018,5.55),Color("eee2ad"))
			for stop in [-1,1]:
				site_box(Vector3(x,.14,z+2.78*stop),Vector3(4.8,.018,.07),Color("eee2ad"))
	var sign_pos = Vector3(-312,2.70,103)
	site_box(sign_pos+Vector3.DOWN*1.15,Vector3(.15,3.12,.15),Color("35434a"),true)
	site_box(sign_pos,Vector3(.24,.92,5.8),Color("395865"))
	var board = Label3D.new()
	board.text = "СТОЯНКА ЭВАКУАЦИИ"
	board.position = sign_pos+Vector3.RIGHT*.14
	board.rotation.y = PI*.5
	board.pixel_size = .013
	board.font_size = 32
	board.outline_size = 6
	add_child(board)

func build_garage() -> void:
	var p = Places.HOME_GARAGE
	site_box(p-Vector3.UP*.075,Vector3(7.1,.15,7.8),Color("a6a49b"),true)
	site_box(p+Vector3(0,-.08,7.0),Vector3(7,.16,6.4),Color("868b87"),true)
	site_box(GARAGE_SPARE-Vector3.UP*.08,Vector3(4.7,.16,6.4),Color("868b87"),true)
	for line in [-1.35,1.35]:
		site_box(GARAGE_SPARE+Vector3(line,.012,0),Vector3(.08,.018,5.45),Color("dbca87"))
	for side in [-1.0,1.0]:
		site_box(p+Vector3(side*3.40,1.46,0),Vector3(.25,2.92,7.7),Color("ccd1c3"),true)
	site_box(p+Vector3(0,1.46,-3.72),Vector3(6.82,2.92,.25),Color("c5cbbd"),true)
	site_box(p+Vector3(0,2.99,0),Vector3(7.19,.22,7.93),Color("476b69"),true)
	site_box(p+Vector3(0,.025,2.65),Vector3(5.5,.035,.09),Color("dbca87"))
	site_sign("ЛИЧНЫЙ ГАРАЖ",p+Vector3(0,2.92,4.08),.013)

func build_market() -> void:
	var p = Places.CAR_MARKET
	site_box(p+Vector3(2.8,-.08,1.55),Vector3(27,.16,15.2),Color("6b7375"),true)
	site_box(p+Vector3(0,.62,-1.33),Vector3(3.17,1.24,1.80),Color("527870"),true)
	site_box(p+Vector3(0,2.55,-1.08),Vector3(3.95,.19,2.68),Color("ccac6e"),true)
	for side in [-1.0,1.0]:
		site_box(p+Vector3(side*1.51,1.92,-1.20),Vector3(.12,1.34,.12),Color("527870"))
	for side in [-1.0,1.0]:
		site_box(Places.SALE_BAY+Vector3(side*1.46,.018,0),Vector3(.10,.035,5.9),Color("f1d998"))
	site_sign("АВТОРЫНОК",p+Vector3(0,2.73,.26),.014)
	site_sign("F  ·  КАТАЛОГ",p+Vector3(0,2.18,.28),.0095)
	var display_row = Node3D.new()
	display_row.name = "MarketStock"
	add_child(display_row)
	for i in range(STOCK.size()):
		var item: Array = STOCK[i]
		var stall = p+Vector3(-7.1+4.5*i,.012,5.35)
		for entry in game.city.vehicles:
			if entry["model"]!=item[0]:
				continue
			var sample: Node3D = entry["display"].duplicate()
			sample.name = str(item[0])
			sample.position = stall
			sample.rotation.y = PI
			display_row.add_child(sample)
			var size = Car.model_size(item[0])
			solid_box(stall+Vector3.UP*size.y*.5,size)
			site_sign("%d · %s" % [i+1,item[1]],stall+Vector3(0,.48,2.84),.0095)
			for line in [-1.47,1.47]:
				site_box(stall+Vector3(line,.006,0),Vector3(.075,.014,5.45),Color("efda9c"))
			break

func site_sign(caption: String,at: Vector3,scale: float) -> void:
	var sign = Label3D.new()
	sign.text = caption
	sign.font_size = 38
	sign.outline_size = 9
	sign.pixel_size = scale
	sign.modulate = Color("f7efda")
	sign.position = at
	add_child(sign)

func site_box(at: Vector3,size: Vector3,tint: Color,solid: bool = false) -> void:
	var display = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = size
	var surface = StandardMaterial3D.new()
	surface.albedo_color = tint
	display.mesh = mesh
	display.material_override = surface
	display.position = at
	add_child(display)
	if solid:
		solid_box(at,size)

func solid_box(at: Vector3,size: Vector3) -> void:
	var body = StaticBody3D.new()
	body.position = at
	var box = BoxShape3D.new()
	box.size = size
	var shape = CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	add_child(body)
