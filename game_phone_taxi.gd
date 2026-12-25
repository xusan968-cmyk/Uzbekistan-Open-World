extends Node3D

var city: Node3D
var advisor: Node
var car: AnimatableBody3D
var curve: Curve3D
var riding := false
var distance := 0.0
var wait := 0.0
var old_layer := 0
var old_mask := 0
var old_active := true
var old_visible := true
var charged := false
var destination := Vector3.ZERO
var timer: Timer
var blocked_time := 0.0
var skip_button: Button
var speed := 0.0
var sensor_in := 0.0
var clearance := INF
var struck_people := {}
const Road = preload("res://game_road_motion.gd")

func wallet_key() -> String:
	return "rubles" if city.get("rubles")!=null else ("yuan" if city.get("yuan")!=null else "wallet")

func pay(amount: int) -> bool:
	var key := wallet_key(); var owner: Object = city.courier if key=="wallet" else city
	var balance: int = int(owner.get(key))
	if not preload("res://game_session.gd").can_pay(balance,amount): return false
	var updated: int = preload("res://game_session.gd").charge(balance,amount)
	var data := ConfigFile.new(); var path = preload("res://game_session.gd").progress_path()
	if data.load(path)!=OK: return false
	data.set_value("moscow" if key=="rubles" else ("shanghai" if key=="yuan" else "courier"),key,updated)
	var staged: String = path+".taxi.tmp"
	if data.save(staged)!=OK: return false
	if DirAccess.rename_absolute(staged,path)!=OK:
		DirAccess.remove_absolute(staged); return false
	owner.set(key,updated); return true

func dispatch(to: Vector3) -> bool:
	set_physics_process(false)
	if city.get("driving")==true or not city.player.active or city.player.global_position.y>4:
		city.show_notice("Для вызова такси выйдите на улицу пешком"); return false
	var traffic = city.traffic
	curve = road_route(city,city.player.global_position,to)
	if curve==null: city.show_notice("К адресу нет доступного проезда для такси"); return false
	if curve.point_count<2: city.show_notice("Адрес уже рядом — можно дойти пешком"); return false
	var pickup := curve.sample_baked(0)
	if pickup.distance_to(city.player.global_position)>65: city.show_notice("Подойдите ближе к дороге и вызовите такси"); return false
	var visual: Node3D = traffic.load_moscow_car("sedan")
	if visual==null: return false
	car = AnimatableBody3D.new(); car.name = "PhoneTaxi"; car.sync_to_physics = false
	car.collision_layer = preload("res://game_motion.gd").CAR
	car.collision_mask = 1|preload("res://game_motion.gd").CAR|preload("res://game_motion.gd").RESIDENT|preload("res://game_motion.gd").PLAYER
	car.add_child(visual)
	preload("res://game_taxi_livery.gd").apply(visual)
	var shape := CollisionShape3D.new(); var box := BoxShape3D.new(); box.size = Vector3(1.7,1.4,4.3)
	shape.shape = box; shape.position.y = .8; car.add_child(shape)
	city.add_child(car); car.global_position = pickup
	var label := Label3D.new(); label.name = "TaxiSign"; label.text = "ТАКСИ · E — сесть"; label.position.y = 2.1; label.font_size = 36; label.pixel_size = .008
	car.add_child(label); destination = to
	timer = Timer.new(); timer.wait_time = 1; add_child(timer); timer.start()
	timer.timeout.connect(func():
		wait += 1
		if not riding and wait>90: finish_trip(false))
	city.show_notice("Такси у дороги. Подойдите и нажмите «Сесть в такси» в Картах.")
	return true

func board() -> void:
	if riding: return
	if city.player.global_position.distance_to(car.global_position)>8: city.show_notice("Подойдите к такси у дороги"); return
	if city.law.level>0: city.show_notice("Сначала уйдите от погони"); return
	if not pay(28): city.show_notice("Не хватает денег или не удалось сохранить оплату"); return
	charged = not preload("res://game_session.gd").world_rules().unlimited_money; riding = true
	car.get_node("TaxiSign").text = "ТАКСИ"
	old_layer = city.player.collision_layer; old_mask = city.player.collision_mask
	old_active = city.player.active; old_visible = city.player.visible
	city.player.active = false; city.player.collision_layer = 0; city.player.collision_mask = 0
	city.player.hide(); city.player.velocity = Vector3.ZERO
	skip_button = Button.new(); skip_button.name = "SkipTaxiTrip"
	skip_button.text = "R · Пропустить поездку · ещё 28 "+advisor.currency()+" (всего 56)"
	city.hud.add_child(skip_button)
	skip_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	skip_button.offset_left = -230; skip_button.offset_right = 230
	skip_button.offset_top = -100; skip_button.offset_bottom = -54
	skip_button.pressed.connect(skip_trip)
	city.weapons.release_trigger(); advisor.close_phone(); set_physics_process(true)

func skip_trip() -> void:
	if not riding: return
	if not pay(28): city.show_notice("Для пропуска нужны ещё 28 "+advisor.currency()+". Такси продолжает поездку."); return
	distance = curve.get_baked_length()
	car.global_position = curve.sample_baked(distance)
	var forward := car.global_position-curve.sample_baked(maxf(0,distance-1))
	if forward.length_squared()>.001: car.rotation.y = atan2(-forward.x,-forward.z)
	finish_trip(true)

func _input(event: InputEvent) -> void:
	if riding and is_instance_valid(skip_button) and (event is InputEventMouseButton or event is InputEventScreenTouch):
		if skip_button.get_global_rect().has_point(event.position): return
	if riding and event is InputEventKey and event.pressed and event.physical_keycode==KEY_R:
		skip_trip(); get_viewport().set_input_as_handled(); return
	if not riding and is_instance_valid(car) and event is InputEventKey and event.pressed and event.physical_keycode==KEY_E:
		if city.player.active and not advisor.phone.visible and city.player.global_position.distance_to(car.global_position)<8:
			board(); get_viewport().set_input_as_handled(); return
	if riding and (event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch):
		if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE: finish_trip(false)
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if not riding: return
	var forward := curve.sample_baked(minf(curve.get_baked_length(),distance+1.0))-car.global_position
	if forward.length_squared()<.001: finish_trip(true); return
	forward = forward.normalized()
	sensor_in -= delta
	if sensor_in<=0:
		sensor_in = .10
		clearance = Road.clearance(car,forward,speed,[car.get_rid(),city.player.get_rid()])
	else: clearance = maxf(0,clearance-speed*delta)
	var limit := minf(Road.CRUISE_SPEED,sqrt(maxf(0,clearance-.65)*2*Road.BRAKING))
	# Slow down for corners and for the end of the journey.
	var future := (curve.sample_baked(minf(curve.get_baked_length(),distance+12))-car.global_position).normalized()
	if forward.dot(future)<.92: limit = minf(limit,8.0)
	limit = minf(limit,sqrt(maxf(0,curve.get_baked_length()-distance)*2*Road.BRAKING))
	speed = move_toward(speed,limit,delta*(Road.BRAKING if speed>limit else 4.5))
	if speed<.2 and clearance<2:
		blocked_time += delta
		if blocked_time>30: finish_trip(false)
		return
	blocked_time = 0
	var step := minf(speed*delta,curve.get_baked_length()-distance)
	var motion := curve.sample_baked(distance+step)-car.global_position
	var collision := car.move_and_collide(motion)
	var fraction := clampf(collision.get_travel().dot(motion)/motion.length_squared(),0,1) if collision!=null and motion.length_squared()>.000001 else 1.0
	distance += step*fraction
	if Road.hit_person(collision,forward*speed,struck_people): speed *= .92
	elif collision!=null: speed = 0
	car.rotation.y = atan2(-forward.x,-forward.z)
	city.player.global_position = car.global_position+Vector3.UP*.45
	city.player.hide()
	if distance>=curve.get_baked_length()-.1: finish_trip(true)

func finish_trip(arrived: bool) -> void:
	set_physics_process(false)
	if riding:
		city.player.active = old_active; city.player.collision_layer = old_layer; city.player.collision_mask = old_mask
		city.player.visible = old_visible; city.player.velocity = Vector3.ZERO
		city.player.global_position = car.global_position+car.global_basis.x*2.4+Vector3.UP*.2
		if arrived: advisor.navigate(destination); city.show_notice("Такси прибыло. Место отмечено на карте.")
		elif charged: pay(-28); charged = false; city.show_notice("Поездка отменена, оплата возвращена")
	riding = false
	if is_instance_valid(car): car.queue_free()
	queue_free()

func _exit_tree() -> void:
	if is_instance_valid(skip_button): skip_button.queue_free()
	if riding and is_instance_valid(city.player):
		city.player.active = old_active; city.player.collision_layer = old_layer; city.player.collision_mask = old_mask; city.player.visible = old_visible
	if is_instance_valid(car): car.queue_free()

static func road_route(city: Node3D,from: Vector3,to: Vector3) -> Curve3D:
	var traffic = city.get("traffic")
	if traffic==null: return null
	var graph: AStar3D = city.get_meta("phone_road_graph") if city.has_meta("phone_road_graph") else null
	if graph==null:
		graph = AStar3D.new()
		for id in traffic.lanes:
			var spine: Curve3D = traffic.lanes[id].curve
			graph.add_point(id,spine.sample_baked(spine.get_baked_length()*.5))
		for id in traffic.lanes:
			for next in traffic.lanes[id].exit_ids:
				if graph.has_point(next): graph.connect_points(id,next,false)
		city.set_meta("phone_road_graph",graph)
	var start := graph.get_closest_point(from); var finish := graph.get_closest_point(to)
	if start<0 or finish<0: return null
	var ids := graph.get_id_path(start,finish)
	if ids.is_empty(): return null
	var curve := Curve3D.new(); curve.bake_interval = 1.5
	for i in ids.size():
		var spine: Curve3D = traffic.lanes[ids[i]].curve
		var begin = spine.get_closest_offset(from) if i==0 else 0.0
		var end = spine.get_closest_offset(to) if i==ids.size()-1 else spine.get_baked_length()
		for j in range(ceili(maxf(0,end-begin)/2)+1): curve.add_point(spine.sample_baked(minf(end,begin+j*2)))
	return curve
