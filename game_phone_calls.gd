extends Node
const Session=preload("res://game_session.gd")
const Resume=preload("res://game_resume.gd")
var phone: Control
var pending=false
var number: LineEdit
var history: Label
func install(handset: Control) -> void:
	phone=handset; phone.call_requested.connect(request_service)
	var page=phone.pages.contacts
	number=LineEdit.new(); number.placeholder_text="101 · Pizza   102 · Taxi   103 · Tow   104 · Food"; page.add_child(number); page.move_child(number,0)
	var dial=phone.button(page,"☎"); dial.name="DialNumber"; page.move_child(dial,1)
	dial.pressed.connect(func():
		var service={"101":"pizza","102":"taxi","103":"tow","104":"meal"}.get(number.text.strip_edges(),"")
		if service.is_empty(): say("Номер не обслуживается")
		else: phone.call_requested.emit(service))
	history=phone.label(page,"",14,Color("a1e5cd")); history.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; page.move_child(history,2)

func say(value: String) -> void:
	history.text=value
	var world=get_tree().current_scene
	if world!=null and world.has_method("show_notice"): world.show_notice(value)

func refresh() -> void:
	var currency=phone.map_tools.currency()
	for entry in [["pizza","Пицца","Pizza","Pitsa",18],["meal","Обед","Meal","Taom",12],["taxi","Такси","Taxi","Taksi",28],["tow","Эвакуатор и ремонт","Tow and repair","Evakuator va ta’mir",45]]:
		var b=phone.find_child("Call_"+entry[0],true,false)
		if b!=null: b.text=str(entry[1 if phone.device.language=="ru" else (2 if phone.device.language=="en" else 3)])+" · "+str(entry[4])+" "+currency

func request_service(service: String) -> void:
	# The legacy city already has its own full service controller.
	if phone.call_requested.get_connections().size()>1: return
	var world=get_tree().current_scene as Node3D
	if world==null or world.get("player")==null: return
	if service=="taxi":
		if phone.selected_destination().is_empty(): phone.show_page("map"); say("Выбери адрес в Картах и вызови такси"); return
		phone.map_tools.call_taxi(); return
	if service not in ["pizza","meal","tow"] or pending: say("Дождись выполнения текущего вызова"); return
	if not world.player.active or world.player.global_position.y>5 or world.law.level>0: say("Позвони с улицы, когда нет погони"); return
	var cost=45 if service=="tow" else (18 if service=="pizza" else 12)
	if not Session.can_pay(Resume.money(world),cost): say("Не хватает денег"); return
	var destination=Vector3.INF
	if service=="tow":
		destination=workshop_parking(world)
		if destination==Vector3.INF: say("Не найдена свободная площадка у автомастерской"); return
	pending=true; say("Вызов принят · ожидай 12 секунд. Оплата при выполнении")
	await get_tree().create_timer(12,false).timeout
	pending=false
	if not is_instance_valid(world) or not world.is_inside_tree(): return
	if not world.player.active or world.player.health<=0 or world.law.level>0: say("Вызов отменён · деньги не списаны"); return
	var cash=Resume.money(world)
	if not Session.can_pay(cash,cost): say("Вызов отменён: не хватает денег"); return
	var energy=world.player.energy; var satiety=world.player.satiety
	var health=world.player.health; var car=world.get("personal_car")
	var pose=Transform3D.IDENTITY; var condition=0
	if service=="tow":
		if not is_instance_valid(car): say("Личная машина не найдена"); return
		pose=car.global_transform; condition=car.durability
		car.global_position=destination; car.speed=0; car.velocity=Vector3.ZERO; car.set_condition(car.MAX_DURABILITY)
	else:
		world.player.restore_health(40 if service=="pizza" else 30)
		world.player.eat(55 if service=="pizza" else 40)
	Resume.set_money(world,Session.charge(cash,cost))
	if Resume.save(world)!=OK:
		Resume.set_money(world,cash); world.player.health=health; world.player.energy=energy; world.player.satiety=satiety
		if service=="tow": car.global_transform=pose; car.set_condition(condition)
		say("Не удалось сохранить заказ · оплата отменена"); return
	say("Машина доставлена в автомастерскую и отремонтирована" if service=="tow" else "Еда доставлена · здоровье восстановлено")

func workshop_parking(world: Node3D) -> Vector3:
	var car=world.get("personal_car")
	if not is_instance_valid(car): return Vector3.INF
	var places: Array=[]
	if world.get("data") is Dictionary:
		for place in world.data.get("places",[]):
			if place.get("kind")=="workshop": places.append(Vector3(place.get("entry",place.point)[0],0,place.get("entry",place.point)[1]))
	else:
		for place in phone.local_points:
			if str(place.name).to_lower().contains("мастерск") or str(place.name).to_lower().contains("автосервис"): places.append(place.position)
	places.sort_custom(func(a,b): return a.distance_squared_to(car.position)<b.distance_squared_to(car.position))
	for at in places.slice(0,5):
		for delta in [Vector3(5,0,0),Vector3(-5,0,0),Vector3(0,0,6),Vector3(0,0,-6)]:
			var spot: Vector3=at+delta
			var floor=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot+Vector3.UP*3,spot-Vector3.UP*3,1))
			if floor.is_empty() or floor.normal.y<.8: continue
			var check=PhysicsShapeQueryParameters3D.new(); check.shape=BoxShape3D.new(); check.shape.size=Vector3(2.2,2.1,5.5)
			check.transform.origin=floor.position+Vector3.UP*1.1; check.collision_mask=1|8; check.exclude=[car.get_rid()]
			if world.get_world_3d().direct_space_state.intersect_shape(check,1).is_empty(): return floor.position+Vector3.UP*.05
	return Vector3.INF
