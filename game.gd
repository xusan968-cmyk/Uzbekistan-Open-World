extends Node3D

const Session = preload("res://game_session.gd")
const Settings = preload("res://game_settings.gd")
var settings: Control

const City = preload("res://viewer.gd")
const Player = preload("res://game_player.gd")
const Car = preload("res://game_car.gd")
const Resident = preload("res://game_npc.gd")
const Streets = preload("res://game_streets.gd")
const Hud = preload("res://game_hud.gd")
const Outcome = preload("res://game_player_outcome.gd")
var outcome = Outcome.new()
const Motion = preload("res://game_motion.gd")
const Weapons = preload("res://game_weapons.gd")
const Patrol = preload("res://game_patrol.gd")
const Officer = preload("res://game_officer.gd")
const ParkedHull = preload("res://game_parked_hull.gd")
const Cash = preload("res://game_cash.gd")
const Places = preload("res://game_locations.gd")
const OfficeTower = preload("res://game_office_tower.gd")
const Airport = preload("res://game_airport.gd")
const Travel = preload("res://game_intercity.gd")
const Services = preload("res://game_vehicle_services.gd")
const TaxiWork = preload("res://game_taxi_work.gd")
const PublicTransport = preload("res://game_public_transport.gd")
const CityTraffic = preload("res://game_city_traffic.gd")
const StreetFixtures = preload("res://game_street_fixtures.gd")
const VehicleAccess = preload("res://game_vehicle_access.gd")
const Radio = preload("res://game_radio.gd")
const PoliceAudio = preload("res://game_police_audio.gd")
const Escalation = preload("res://game_escalation.gd")
const TankPatrol = preload("res://game_tank_patrol.gd")
const ARREST_TIME = 1.55
const NORMAL_FOV = 65.0
const SCOPE_FOV = 20.0
const PATROLS_PER_LEVEL = [0,1,2,3,3,4,6]
const DEPOT = Vector3(-196.0,.23,-43.2)
const DEPOT_HEADING = -2.55
const COURIER_CAR = Vector3(-199,.18,-45)
const PICKUP = Vector3(-188,.19,-38)
const HOME = Vector3(-238,.34,-62.2)
const BEDSIDE = Vector3(-242.64,.34,-70.28)
const SLEEP_DURATION = 2.45
const ARMORY = Vector3(95,.32,35.8)
const STORE = Vector3(-273,.31,236.5)
const WARDROBE = Vector3(-234.25,.31,-69.08)
const MEDKIT_PRICE = 28
const REPAIR_PRICE = 44
const Wardrobe = preload("res://game_wardrobe.gd")
const CASH_DROP_CHANCE = .55
const CASH_MINIMUM = 8
const CASH_MAXIMUM = 42
const MAX_CIVILIANS = 32
const BUSY_DISTRICTS = [Vector2(-108,-144),Vector2(-24,18),Vector2(-90,104),Vector2(174,70)]
const JOBS = [
	["Библиотека",Vector3(-82,.27,36),150],
	[Places.SCHOOL_13_NAME,Places.SCHOOL_13_ENTRY,180],
	["Садовая мечеть",Vector3(-251,.41,192),240],
]
const SHIRTS = ["cb7c5b","5c8391","e1b266","807442","638b78","82698c"]
const SKIN = ["d9ab83","aa785a","814c37","c58967","e2b495"]

var city: Node3D
var services: Node3D
var taxi_work: Node3D
var public_transport: Node3D
var traffic: Node3D
var fixtures: Node3D
var radio: AudioStreamPlayer
var police_audio: AudioStreamPlayer
var player: CharacterBody3D
var hud: CanvasLayer
var streets = Streets.new()
var civilians: Array[CharacterBody3D] = []
var officers: Array[CharacterBody3D] = []
var cash_drops: Array[Node3D] = []
var next_civilian = 0.0
var patrols: Array[CharacterBody3D] = []
var dispatch_in = 0.0
var next_police_shot = 0.0
var rng = RandomNumberGenerator.new()
var loot_rng = RandomNumberGenerator.new()
var occupied: Dictionary = {}
var active_car: CharacterBody3D
var vehicle_access = VehicleAccess.new()
var weapons: Node3D
var marker: Node3D
var marker_sign: Label3D
const STARTING_DOLLARS = Session.STARTING_DOLLARS
var wallet = STARTING_DOLLARS
var deliveries = 0
var carrying = false
var escalation = Escalation.new()
var wanted = 0
var hidden_for = 0.0
var arrest_for = 0.0
var last_seen: Vector3
var notification = ""
var notice_time = 0.0
var hud_in = 0.0
var incident_cooldown = 0.0
var owns: Array[int] = [0,1]
var clothes_owned: Array = [[0],[0],[0],[0],[0]]
var clothes_worn: Array[int] = [0,0,0,0,0]
var feminine_hero = false
var medkits = 0
var repair_kits = 0
var menu_kind = ""
var scope_active = false
var sleep_elapsed = -1.0
var office_towers: Array[Node3D] = []
var airport: Node3D
var lift_tower: Node3D
var lift_origin = 0
var lift_target = 0
var lift_elapsed = 0.0
var lift_duration = 0.0
var clothes_category = 0
var clothes_page = 0
const CLOTHES_PER_PAGE = 4
var phone_open = false
var captured_before_phone = false
var waypoint_id = ""
var custom_waypoint = Vector3.INF
var armory_open: bool:
	get: return menu_kind=="armory"
var save_pending = -1.0
var yaw = .12
var pitch = -.19
var look_cooldown = 0.0
var jump_queued = false
var persistence_enabled = true

func _ready() -> void:
	var lan = get_node_or_null("/root/FfcLan")
	if lan!=null and lan.is_room(): persistence_enabled = false
	Session.load_preferences()
	rng.seed = 4431
	loot_rng.randomize()
	city = City.new()
	city.spectator_enabled = false
	add_child(city)
	for vehicle in city.vehicles:
		vehicle["courier"] = vehicle["display"].position.distance_to(COURIER_CAR) < 1
		vehicle["collider"].set_script(ParkedHull)
		vehicle["collider"].configure(vehicle)
	player = Player.new()
	player.position = Places.HOME_START
	add_child(player)
	weapons = Weapons.new()
	add_child(weapons)
	weapons.assemble(player)
	weapons.used_weapon.connect(on_weapon_used)
	weapons.ammo_changed.connect(queue_progress_save)
	weapons.headshot_landed.connect(func(): show_notice("Попадание в голову"))
	weapons.empty_magazine.connect(func():
		show_notice("Гранаты закончились. Запас продаётся в оружейном магазине." if weapons.selected==Weapons.GRENADE_SLOT else "Патроны закончились. Запас продаётся в оружейном магазине.")
	)
	hud = Hud.new()
	add_child(hud)
	add_child(outcome)
	hud.minimap.configure(city.map_data)
	hud.phone.chart.configure(city.map_data)
	hud.phone.close_requested.connect(func(): set_phone_open(false))
	hud.phone.route_requested.connect(on_phone_route)
	hud.phone.call_requested.connect(on_phone_call)
	hud.phone.driver_requested.connect(on_driver_request)
	streets.load_sidewalks()
	streets.load_roads()
	public_transport = PublicTransport.new()
	add_child(public_transport)
	public_transport.install(self)
	hud.phone.transit.configure(city.map_data,public_transport.buses)
	services = Services.new()
	add_child(services)
	services.install(self)
	traffic = CityTraffic.new()
	traffic.name = "CityTraffic"
	add_child(traffic)
	traffic.install(self)
	fixtures = StreetFixtures.new()
	fixtures.name = "StreetFixtures"
	add_child(fixtures)
	fixtures.install(self)
	for bus in public_transport.buses: bus.signals = traffic.signals
	taxi_work = TaxiWork.new()
	taxi_work.game = self
	add_child(taxi_work)
	radio = Radio.new()
	add_child(radio)
	police_audio = PoliceAudio.new()
	add_child(police_audio)
	for site in Places.OFFICE_SITES:
		var tower = OfficeTower.new()
		tower.position = site[1]
		add_child(tower)
		tower.build(site[0],site[2],site[3],site[4])
		office_towers.append(tower)
	airport = Airport.new()
	airport.name = "FerganaAirport"
	add_child(airport)
	airport.install(self)
	spawn_residents()
	make_marker()
	var arrival = Travel.arrive(get_tree(),"fergana")
	if not arrival.is_empty(): persistence_enabled = bool(arrival["persistent"])
	load_progress()
	if not arrival.is_empty():
		player.stand_at(Places.AIRPORT_COUNTER+Vector3(2,0,-3.5))
		city.restore_clock(float(arrival["clock"]))
		yaw = PI
		show_notice("Фергана · Прибытие из Москвы")
	if lan!=null and lan.is_room(): lan.register_city(self)
	settings = Settings.mount(self)
	update_marker()
	update_follow_camera()
	update_hud()

func open_pause() -> void:
	if settings!=null: settings.open()

func _input(event: InputEvent) -> void:
	if outcome.visible:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if code==KEY_F10 or (code==KEY_ESCAPE and menu_kind.is_empty() and not phone_open):
			open_pause()
			get_viewport().set_input_as_handled()
			return
	if airport!=null and airport.flight_active:
		get_viewport().set_input_as_handled()
		return
	if lift_duration>0 or sleep_elapsed>=0 or vehicle_access.active:
		get_viewport().set_input_as_handled()
		return
	if menu_kind=="lift":
		if event is InputEventKey and event.pressed and not event.echo:
			var key: Key = Session.command(event.physical_keycode if event.physical_keycode else event.keycode)
			match key:
				KEY_F,KEY_ESCAPE:
					set_shop_menu("")
				KEY_ENTER,KEY_KP_ENTER:
					begin_lift_ride()
				KEY_UP,KEY_DOWN,KEY_HOME,KEY_END:
					if key==KEY_HOME: lift_target = 0
					elif key==KEY_END: lift_target = lift_tower.roof_index()
					else: lift_target = clampi(lift_target+(1 if key==KEY_UP else -1),0,lift_tower.roof_index())
					refresh_shop_menu()
		get_viewport().set_input_as_handled()
		return
	if hud!=null and event is InputEventKey and event.pressed and not event.echo and not city.spectator_enabled:
		var code: Key = Session.command(event.physical_keycode if event.physical_keycode!=0 else event.keycode)
		var picking: bool = phone_open and hud.phone.place_picker.get_popup().visible
		if code==KEY_UP and not picking and airport.light_airfield.piloted==null:
			set_phone_open(not phone_open)
			get_viewport().set_input_as_handled()
			return
		if phone_open and code==KEY_ESCAPE:
			if picking: hud.phone.place_picker.get_popup().hide()
			else: set_phone_open(false)
			get_viewport().set_input_as_handled()
			return
		if phone_open and code==KEY_ENTER and not picking and hud.phone.current_page in ["map","jobs"]:
			if hud.phone.current_page=="map" and not hud.phone.selected_place.is_empty(): on_phone_route(hud.phone.selected_place)
			elif hud.phone.current_page=="jobs": on_phone_route("")
			get_viewport().set_input_as_handled()
			return
	if phone_open: return
	if not menu_kind.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			var code: Key = Session.command(event.physical_keycode)
			if code==KEY_F or code==KEY_ESCAPE or event.keycode==KEY_ESCAPE:
				set_shop_menu("")
			elif (code==KEY_LEFT or code==KEY_RIGHT) and menu_kind in ["store","wardrobe"]:
				clothes_category = posmod(clothes_category+(1 if code==KEY_RIGHT else -1),Wardrobe.category_count(feminine_hero))
				clothes_page = 0
				refresh_shop_menu()
			elif (code==KEY_UP or code==KEY_DOWN) and menu_kind in ["store","wardrobe"]:
				clothes_page = posmod(clothes_page+(1 if code==KEY_DOWN else -1),clothing_pages())
				refresh_shop_menu()
			elif code>=KEY_1 and code<=KEY_9:
				match menu_kind:
					"armory": purchase(code-KEY_1,event.shift_pressed)
					"store": buy_supplies(code-KEY_1)
					"wardrobe": select_wardrobe_entry(code-KEY_1)
					"car_market": services.select_offer(code-KEY_1)
					"airport": airport.begin_flight(code-KEY_1)
		get_viewport().set_input_as_handled()
		return
	if city == null or city.spectator_enabled or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and active_car==null and weapons.selected>=0:
		weapons.set_trigger(event.pressed)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		var sensitivity = (.37 if scope_active else 1.0)*Session.camera_sensitivity/100.0
		yaw = wrapf(yaw - event.screen_relative.x*.0031*sensitivity,-PI,PI)
		pitch = clampf(pitch - event.screen_relative.y*.0028*sensitivity,-1.09,.48)
		look_cooldown = 1.4
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if phone_open: return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var code: Key = Session.command(event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode)
	if airport.light_airfield.piloted!=null:
		if code==KEY_E: airport.light_airfield.exit_plane(self)
		get_viewport().set_input_as_handled()
		return
	if public_transport.riding():
		if code==KEY_E:
			public_transport.request_exit()
			get_viewport().set_input_as_handled()
		return
	if not city.spectator_enabled and (active_car!=null or services.riding()):
		if code==KEY_M or code==KEY_R:
			tune_radio(radio.next_station() if code==KEY_M else radio.power_station())
			get_viewport().set_input_as_handled()
			return
	if services.riding():
		if code==KEY_E:
			services.disembark(false)
		return
	if not city.spectator_enabled and active_car==null and code>=KEY_1 and code<=KEY_9:
		equip_weapon(code-KEY_1)
		get_viewport().set_input_as_handled()
		return
	match code:
		KEY_TAB:
			set_spectator(not city.spectator_enabled)
			get_viewport().set_input_as_handled()
		KEY_E:
			if not city.spectator_enabled:
				if active_car != null: leave_car()
				elif services.at_taxi(): services.board_taxi()
				elif not airport.light_airfield.enter(self) and not public_transport.board(): enter_nearby_car()
		KEY_F:
			if not city.spectator_enabled:
				if airport.light_airfield.security.issue_pass(self): return
				if taxi_work.interact(): return
				elif services.collect_food(): return
				elif airport.at_counter(): set_shop_menu("airport")
				elif services.market_available(): set_shop_menu("car_market")
				elif services.garage_available(): services.store_in_garage()
				elif not nearby_lift().is_empty(): open_lift()
				elif not fuel_target().is_empty(): refuel()
				elif inside_garage(controlled_position()): repair_at_garage()
				elif at_armory(): set_armory_open(true)
				elif near_service(STORE,6.1): set_shop_menu("store")
				elif near_service(WARDROBE,2.8): set_shop_menu("wardrobe")
				elif at_bed(): begin_sleep()
				elif at_home(): rest_at_home()
				else: interact_with_delivery()
		KEY_R:
			if not city.spectator_enabled and active_car==null: weapons.begin_reload()
		KEY_X:
			if not city.spectator_enabled: weapons.select_slot(-1)
		KEY_H:
			if not city.spectator_enabled: use_medkit()
		KEY_G:
			if not city.spectator_enabled: use_repair_kit()
		KEY_SPACE:
			if not city.spectator_enabled and active_car == null: jump_queued = true

func _physics_process(delta: float) -> void:
	if outcome.advance(delta): return
	if player.health<=0:
		recover_at_home()
		return
	traffic.tick(delta)
	airport.light_airfield.tick(delta,controlled_position(),airport.flight_active)
	if not airport.flight_active: airport.light_airfield.security.tick(delta,self,airport.light_airfield.piloted!=null)
	if outcome.visible: return
	if airport.flight_active:
		airport.advance_flight(delta)
		return
	if airport.light_airfield.piloted!=null:
		airport.light_airfield.control_inputs(delta,self,city.camera,null)
		notice_time = maxf(0,notice_time-delta)
		hud_in -= delta
		if hud_in<=0:
			hud_in = .10
			update_hud()
		return
	if city.spectator_enabled:
		radio.sync(false)
		return
	if sleep_elapsed>=0:
		advance_sleep(delta)
		return
	if lift_duration>0:
		advance_lift(delta)
		return
	incident_cooldown = maxf(0,incident_cooldown-delta)
	services.update(delta)
	if not menu_kind.is_empty() and (not menu_available(menu_kind) or wanted>0): set_shop_menu("")
	var throttle = float(Session.held(KEY_W)) - float(Session.held(KEY_S))
	var steering = float(Session.held(KEY_D)) - float(Session.held(KEY_A))
	if active_car != null:
		if vehicle_access.active: advance_vehicle_access(delta)
		else:
			var last_liters = floori(active_car.fuel)
			var previous_pose: Transform3D = active_car.global_transform
			active_car.drive(delta,0.0 if phone_open else throttle,0.0 if phone_open else steering,Session.held(KEY_SPACE) and not phone_open,city.time_index==2,true)
			check_traffic_camera(previous_pose,delta)
			if occupied.get("owned",false) and floori(active_car.fuel)!=last_liters: queue_progress_save()
			look_cooldown = maxf(look_cooldown-delta,0)
			if look_cooldown==0 and active_car.speed>3.0:
				yaw = lerp_angle(yaw,active_car.rotation.y,minf(delta*2.45,1))
	else:
		var move = Basis(Vector3.UP,yaw) * Vector3(steering,0,-throttle).normalized()
		var can_move = menu_kind.is_empty() and not phone_open
		player.move_player(delta,move if can_move else Vector3.ZERO,Session.held(KEY_SHIFT),jump_queued and can_move)
	jump_queued = false
	if player.health<=0:
		recover_at_home()
		return
	if controlled_position().y < -8:
		return_to_depot(false)
	var using_weapon = player.active and active_car==null and not phone_open and player.phone_phase<=.01 and menu_kind.is_empty() and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	var aim_requested = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	update_aim_view(using_weapon,aim_requested,delta)
	weapons.tick(delta,city.camera,using_weapon,aim_requested)
	if scope_active:
		weapons.mount.hide()
	update_crosshair()
	update_residents(delta)
	refresh_crowd(delta)
	update_cash_drops(delta)
	update_pursuit(delta)
	police_audio.update(wanted,hidden_for,delta)
	check_waypoint_arrival()
	taxi_work.tick(delta)
	radio.sync(active_car!=null or services.riding())
	notice_time = maxf(notice_time-delta,0)
	hud_in -= delta
	if hud_in <= 0:
		hud_in = .15
		update_hud()

func set_spectator(enabled: bool) -> void:
	if phone_open: set_phone_open(false)
	if not menu_kind.is_empty(): set_shop_menu("")
	city.spectator_enabled = enabled
	city.ui.visible = enabled
	hud.visible = not enabled
	update_aim_view(false,false,1)
	weapons.release_trigger()
	if enabled: weapons.mount.hide()
	if enabled: city.select_view(0)
	else: update_follow_camera()

func controlled_position() -> Vector3:
	return active_car.global_position if active_car != null else player.global_position

func set_phone_open(open: bool) -> void:
	if phone_open==open or (open and city.spectator_enabled): return
	if open and not menu_kind.is_empty(): set_shop_menu("")
	phone_open = open
	player.phone_in_use = open
	hud.phone.present(open)
	city.viewport_input_enabled = not open
	weapons.release_trigger()
	if open:
		captured_before_phone = Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		weapons.mount.hide()
		hud.sight.hide()
		update_aim_view(false,false,1)
	else:
		hud.phone.place_picker.get_popup().hide()
		if captured_before_phone and get_window().has_focus(): Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	update_hud()

func on_phone_route(id: String) -> void:
	var place: Dictionary = hud.phone.selected_destination() if id==Places.PIN_ID else Places.find(id)
	if not id.is_empty() and place.is_empty(): return
	set_waypoint(place)
	set_phone_open(false)
	show_notice("Маршрут к доставке" if id.is_empty() else "Маршрут · "+str(place["name"]))
	update_hud()

func on_phone_call(service: String) -> void:
	var destination: Dictionary = {}
	if service=="taxi":
		destination = hud.phone.selected_destination()
		if destination.is_empty():
			destination = current_waypoint()
		if destination.is_empty():
			hud.phone.show_page("map")
			show_notice("Отметь на карте, куда ехать")
			update_hud()
			return
		set_waypoint(destination)
	set_phone_open(false)
	services.request(service,destination)
	update_hud()

func current_waypoint() -> Dictionary:
	if waypoint_id==Places.PIN_ID and custom_waypoint.is_finite():
		return {"id":Places.PIN_ID,"name":"Метка на карте","position":custom_waypoint}
	return Places.find(waypoint_id)

func set_waypoint(place: Dictionary) -> void:
	waypoint_id = place.get("id","")
	custom_waypoint = place.get("position",Vector3.INF) if waypoint_id==Places.PIN_ID else Vector3.INF

func on_driver_request() -> void:
	set_phone_open(false)
	taxi_work.toggle()
	update_hud()

func tune_radio(index: int) -> void:
	var old_station: int = radio.station
	radio.tune(index)
	radio.sync(active_car!=null or services.riding())
	if radio.station!=old_station:
		queue_progress_save()
	update_hud()

func weapon_transport_start() -> void:
	weapons.release_trigger()
	weapons.mount.hide()
	update_aim_view(false,false,1)

func check_waypoint_arrival() -> void:
	if waypoint_id.is_empty() or services.riding(): return
	var place = current_waypoint()
	if place.is_empty():
		waypoint_id = ""
		return
	var radius = 6.3 if active_car!=null else 4.6
	if controlled_position().distance_squared_to(place["position"])<=radius*radius:
		waypoint_id = ""
		show_notice("Ты у цели · "+str(place["name"]))

func nearby_lift() -> Dictionary:
	if active_car!=null or player==null:
		return {}
	for tower in office_towers:
		var level: int = tower.nearest_landing(player.global_position)
		if level>=0:
			return {"tower":tower,"level":level}
	return {}

func open_lift() -> void:
	var stop = nearby_lift()
	if stop.is_empty():
		return
	lift_tower = stop["tower"]
	lift_origin = stop["level"]
	lift_target = lift_tower.roof_index() if lift_origin==0 else 0
	set_shop_menu("lift")

func begin_lift_ride() -> void:
	if menu_kind!="lift" or lift_target==lift_origin or wanted>0:
		return
	set_shop_menu("")
	player.set_seated(true)
	weapons.mount.hide()
	lift_elapsed = 0
	lift_duration = clampf(1.2 + absf(lift_target-lift_origin)*.28,1.6,5.65)
	advance_lift(0)

func advance_lift(delta: float) -> void:
	lift_elapsed += delta
	var fraction = clampf(lift_elapsed/lift_duration,0,1)
	var level = lerpf(lift_origin,lift_target,smoothstep(0,1,fraction))
	lift_tower.move_cabin(level)
	var cab: Vector3 = lift_tower.cabin_point(level)
	player.global_position = cab
	city.camera.global_position = cab+Vector3(-.72,1.56,.65)
	city.camera.look_at(city.camera.global_position+Vector3(1,-.09,.38))
	hud.interaction.text = "ЛИФТ    ·    "+lift_tower.floor_name(roundi(level))
	if fraction>=1:
		lift_duration = 0
		player.stand_at(lift_tower.landing(lift_target))
		yaw = .80
		pitch = -.11
		update_follow_camera()
		show_notice(lift_tower.floor_name(lift_target))
		update_hud()

func update_aim_view(usable: bool,aim_requested: bool,delta: float) -> void:
	weapons.aimed = usable and aim_requested and weapons.selected>0
	scope_active = weapons.aimed and weapons.selected==Weapons.SNIPER_SLOT
	hud.scope.visible = scope_active
	var target_fov = SCOPE_FOV if scope_active else NORMAL_FOV
	city.camera.fov = lerpf(city.camera.fov,target_fov,clampf(delta*15,0,1))
	if not city.spectator_enabled:
		update_follow_camera()

func update_follow_camera() -> void:
	var pivot = controlled_position() + Vector3.UP * (1.46 if active_car == null else 1.24)
	var on_bus: bool = public_transport.riding()
	if on_bus:
		pivot = public_transport.riding_bus.global_position+Vector3.UP*3.55
	var tracking = active_car==null and weapons!=null and weapons.aimed
	var kick: float = weapons.recoil if weapons!=null and active_car==null else 0.0
	var direction = Basis.from_euler(Vector3(pitch+kick,yaw,0)) * Vector3.BACK
	if scope_active and active_car==null:
		var eye = player.global_position+Vector3.UP*1.60
		city.camera.global_position = eye
		city.camera.look_at(eye-direction)
		return
	if tracking:
		pivot += Basis(Vector3.UP,yaw).x*.62
	var distance = 10.5 if on_bus else (7.5 if active_car!=null else (3.25 if tracking else 5.0))
	if vehicle_access.active:
		var feet = player.global_position+Vector3.UP*1.46
		pivot = feet.lerp(pivot,vehicle_access.seat_blend)
		distance = lerpf(5.0,7.5,vehicle_access.seat_blend)
	var target = pivot + direction * distance
	var hit = ray(pivot,target)
	if not hit.is_empty():
		target = pivot + direction * maxf(.14,pivot.distance_to(hit.position)-.20)
	city.camera.global_position = target
	city.camera.look_at(pivot)

func ray(from_point: Vector3, to_point: Vector3) -> Dictionary:
	var query = PhysicsRayQueryParameters3D.create(from_point,to_point,1)
	return get_world_3d().direct_space_state.intersect_ray(query)

func nearby_car() -> Dictionary:
	var nearest: Dictionary = {}
	var distance = 3.65
	for entry in city.vehicles:
		var display: Node3D = entry["display"]
		if not display.visible or services.entry_reserved(entry):
			continue
		var candidate = player.global_position.distance_to(display.global_position)
		if candidate < distance:
			nearest = entry
			distance = candidate
	return nearest

func enter_nearby_car() -> void:
	if vehicle_access.active or not player.active: return
	var source: AnimatableBody3D = traffic.nearby_takeover(player.global_position)
	if source==null:
		enter_car(nearby_car())
		return
	var takeover: Dictionary = traffic.prepare_takeover(self,source)
	if takeover.is_empty():
		show_notice("Для двери и водителя нужно свободное место")
		return
	var car: CharacterBody3D = takeover["car"]
	var entry = services.make_parked(source.model_id,source.vehicle_model,car.global_position,car.rotation.y,car.durability)
	var driver: CharacterBody3D = traffic.make_evicted_driver(self)
	driver.knocked_out.connect(drop_cash)
	traffic.replace_taken_car(source)
	activate_occupied_car(car,entry,takeover["plan"],driver)

func enter_car(entry: Dictionary) -> void:
	if entry.is_empty() or active_car!=null or not player.active or services.riding() or services.entry_reserved(entry):
		return
	if entry["durability"]==0:
		show_notice("Двигатель сломан. Найди другую машину.")
		return
	var visual: Node3D = city.load_car(entry["model"])
	if visual == null:
		show_notice("Не удалось открыть эту машину")
		return
	var display: Node3D = entry["display"]
	var car = Car.new()
	car.position = display.global_position
	car.rotation.y = display.rotation.y
	car.assemble(visual,entry["model"])
	car.collision_layer = 0
	add_child(car)
	var plan = vehicle_access.choose(self,car,true)
	if plan.is_empty():
		car.queue_free()
		show_notice("Подойди к свободной двери")
		return
	activate_occupied_car(car,entry,plan)

func activate_occupied_car(car: CharacterBody3D,entry: Dictionary,plan: Dictionary,driver: CharacterBody3D = null) -> void:
	car.character_struck.connect(on_car_impact)
	car.engine_stopped.connect(on_engine_stopped)
	car.fuel_empty.connect(on_fuel_empty)
	car.set_condition(entry["durability"])
	car.fuel = Car.saved_fuel(entry.get("fuel"),entry["model"])
	entry["collider"].collision_layer = 0
	entry["display"].hide()
	entry["collider"].sync_smoke()
	occupied = entry
	car.collision_layer = Motion.CAR
	active_car = car
	vehicle_access.start(self,car,plan,true,driver)
	pitch = -.24
	look_cooldown = 0.0

func leave_car() -> void:
	if active_car==null or vehicle_access.active: return
	if Vector2(active_car.speed,active_car.lateral_speed).length() > 2.4:
		show_notice("Останови машину перед выходом")
		return
	var plan = vehicle_access.choose(self,active_car,false)
	if plan.is_empty():
		show_notice("Двери перекрыты. Переставь машину.")
		return
	active_car.uses_fuel = false
	vehicle_access.start(self,active_car,plan,false)

func advance_vehicle_access(delta: float) -> void:
	active_car.drive(delta,0,0,true,city.time_index==2)
	var entering: bool = vehicle_access.entering
	if not vehicle_access.advance(self,delta): return
	if not entering:
		park_current()
	elif active_car!=null:
		active_car.uses_fuel = true
		if not occupied.get("owned",false): report_incident()
		elif active_car.fuel<=0: on_fuel_empty()
		else: show_notice("Личная машина")
	update_hud()

func exit_space_is_clear(point: Vector3,ignore_player: bool = false) -> bool:
	var capsule = CapsuleShape3D.new()
	capsule.height = 1.76
	capsule.radius = .32
	var query = PhysicsShapeQueryParameters3D.new()
	query.collision_mask = Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR
	query.shape = capsule
	query.transform.origin = point + Vector3.UP*.89
	if ignore_player: query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func park_current(recover: bool = false) -> void:
	vehicle_access.cancel()
	var display: Node3D = occupied["display"]
	var collider: StaticBody3D = occupied["collider"]
	var parking = display.global_transform if recover else active_car.global_transform
	services.move_parked(occupied,parking.origin,parking.basis.get_euler().y)
	display.show()
	occupied["fuel"] = active_car.fuel
	collider.set_condition(active_car.durability)
	collider.collision_layer = Motion.WORLD | Motion.CAR
	active_car.collision_layer = 0
	active_car.queue_free()
	active_car = null
	if occupied.get("owned",false):
		queue_progress_save()
	occupied = {}

func spawn_residents() -> void:
	var seen: Dictionary = {}
	var initial_zones = [[DEPOT,4],[Vector3(-108,0,-144),7],[Vector3(-24,0,18),7],[Vector3(-90,0,104),5],[Vector3(174,0,70),5],[Vector3(-240,0,167),2]]
	for zone in initial_zones:
		var center: Vector3 = zone[0]
		var candidates = streets.near(center,8,67)
		candidates.sort_custom(func(a: int,b: int) -> bool:
			return streets.graph.get_point_position(a).distance_squared_to(center)<streets.graph.get_point_position(b).distance_squared_to(center))
		var local_count = 0
		for corner in candidates:
			if local_count>=zone[1]:
				break
			if seen.has(corner):
				continue
			var point = streets.graph.get_point_position(corner)
			if not exit_space_is_clear(point):
				continue
			seen[corner] = true
			var npc = make_resident(point,false,rng.randi_range(0,23),1,0,int(local_count%2==0))
			civilians.append(npc)
			set_civilian_goal(npc)
			local_count += 1

func crowd_target(place: Vector3) -> int:
	if place.x < -333 or place.x > 228 or absf(place.z)>279:
		return 0
	if place.x < -218:
		return 4
	var map_point = Vector2(place.x,place.z)
	for center in BUSY_DISTRICTS:
		if map_point.distance_squared_to(center)<103.0*103.0:
			return 14
	return 7

func refresh_crowd(delta: float) -> void:
	next_civilian -= delta
	if next_civilian>0: return
	var place = controlled_position()
	var target = crowd_target(place)
	next_civilian = .95 if target>=14 else (1.7 if target>=7 else 3.4)
	if target==0: return
	var passing = 0
	var women = 0
	var farthest = -1
	var far_distance = 133.0*133.0
	for index in range(civilians.size()):
		var person = civilians[index]
		var gap = person.global_position.distance_squared_to(place)
		if not person.defeated and gap<70.0*70.0:
			passing += 1
			women += int(person.avatar.feminine)
		if gap>far_distance:
			far_distance = gap
			farthest = index
	if passing>=target or (civilians.size()>=MAX_CIVILIANS and farthest<0): return
	var candidates = streets.near(place,22,68) if target>=14 else streets.near(place,22,66)
	var chosen = Vector3.INF
	var best = INF
	for corner in candidates:
		var point = streets.graph.get_point_position(corner)
		var to_camera = (city.camera.global_position-point).normalized()
		var in_view: bool = to_camera.dot(city.camera.global_basis.z)>.63
		var score = absf(point.distance_to(place)-42) + (17.0 if in_view else 0.0)
		if score<best and exit_space_is_clear(point) and not civilians.any(func(person): return person.global_position.distance_squared_to(point)<8):
			chosen = point
			best = score
	if not chosen.is_finite(): return
	if civilians.size()>=MAX_CIVILIANS:
		var leaving = civilians.pop_at(farthest)
		leaving.queue_free()
	var feminine = women*2<passing if women*2!=passing else rng.randf()<.5
	var resident = make_resident(chosen,false,rng.randi_range(0,23),1,0,int(feminine))
	civilians.append(resident)
	set_civilian_goal(resident)

func make_resident(point: Vector3, officer: bool, style: int, rank: int = 1, seat: int = 0, profile: int = -1) -> CharacterBody3D:
	var npc = Officer.new() if officer else Resident.new()
	npc.position = point + Vector3.UP*.04
	npc.patrol_origin = point
	var feminine = posmod(style,2)==1 if profile<0 else profile==1
	npc.assemble(Color("214572") if officer else Color(SHIRTS[style%SHIRTS.size()]),Color(SKIN[style%SKIN.size()]),officer,style,feminine)
	if not officer:
		var street_clothes: Array[int] = []
		for category in range(Wardrobe.DRESS):
			var piece = rng.randi_range(0,Wardrobe.ITEMS[category].size()-1)
			street_clothes.append(piece)
		var dress = rng.randi_range(1,Wardrobe.ITEMS[Wardrobe.DRESS].size()-1) if feminine and rng.randf()<.30 else 0
		street_clothes.append(dress)
		if street_clothes[Wardrobe.TOP] in [5,6] and rng.randf()<.85:
			street_clothes[Wardrobe.BOTTOM] = street_clothes[Wardrobe.TOP]-1
		if rng.randf()<.56:
			street_clothes[Wardrobe.HAT] = 0
		npc.avatar.dress(street_clothes)
	add_child(npc)
	npc.knocked_out.connect(drop_cash)
	if officer:
		var slot: int = npc.set_rank(rank,seat)
		npc.equip(weapons.copy_equipment(slot),weapons.shot_sound.stream,style)
		npc.shot_fired.connect(on_officer_shot)
	return npc

func set_civilian_goal(npc: CharacterBody3D) -> void:
	var options = streets.near(npc.patrol_origin,13,100)
	if not options.is_empty():
		var target = streets.graph.get_point_position(options[rng.randi_range(0,options.size()-1)])
		npc.follow(streets.route(npc.global_position,target))

func update_residents(delta: float) -> void:
	var target = controlled_position()
	for index in range(civilians.size()):
		var npc = civilians[index]
		if npc.defeated:
			npc.time_down += delta
			if npc.time_down>14 and npc.visible:
				npc.hide()
				npc.collision_layer = 0
			if npc.time_down>40 and npc.patrol_origin.distance_squared_to(target)>55.0*55.0 and exit_space_is_clear(npc.patrol_origin):
				var replacement = make_resident(npc.patrol_origin,false,rng.randi_range(0,23),1,0,int(npc.avatar.feminine))
				set_civilian_goal(replacement)
				civilians[index] = replacement
				npc.queue_free()
			continue
		var step: float = npc.crowd_step(delta,npc.global_position.distance_squared_to(target),index & 1)
		if step<=0.0: continue
		if npc.route_complete():
			set_civilian_goal(npc)
		npc.follow_route(step,delta)

func drop_cash(unit: CharacterBody3D) -> void:
	var amount = random_cash()
	if amount==0: return
	var spot = unit.global_position+unit.global_basis.x*.53
	var floor = ray(spot+Vector3.UP*.66,spot+Vector3.DOWN*1.30)
	var pickup = Cash.new()
	pickup.position = floor.get("position",spot)+Vector3.UP*.035
	pickup.assemble(amount)
	add_child(pickup)
	cash_drops.append(pickup)

func random_cash() -> int:
	if loot_rng.randf()>=CASH_DROP_CHANCE: return 0
	return loot_rng.randi_range(CASH_MINIMUM,CASH_MAXIMUM)

func update_cash_drops(delta: float) -> void:
	for index in range(cash_drops.size()-1,-1,-1):
		var pickup = cash_drops[index]
		pickup.hover(delta)
		var close = active_car==null and pickup.lived>.25 and player.global_position.distance_squared_to(pickup.global_position)<1.6*1.6
		if close:
			wallet += pickup.value
			show_notice("Подобрано $%d" % pickup.value)
			save_progress()
		if close or pickup.lived>45:
			pickup.queue_free()
			cash_drops.remove_at(index)

func raise_wanted(major: bool = false) -> void:
	var old_level = wanted
	wanted = escalation.report(wanted,major)
	if wanted>1: arrest_for = 0.0
	hidden_for = 0.0
	last_seen = controlled_position()
	if wanted>old_level:
		for unit in officers:
			if unit.defeated: continue
			var old_weapon: int = unit.weapon_slot
			var new_weapon: int = unit.set_rank(mini(wanted,5),unit.seat_index)
			if new_weapon!=old_weapon:
				unit.equip(weapons.copy_equipment(new_weapon),weapons.shot_sound.stream,0)
	if wanted==Escalation.FINAL_LEVEL and old_level<wanted:
		show_notice("Шестой уровень розыска · выдвигаются танки")
	dispatch_available()

func dispatch_available() -> void:
	while patrols.size()<PATROLS_PER_LEVEL[wanted]:
		if not dispatch_patrol(last_seen):
			dispatch_in = .85
			return

func dispatch_patrol(suspect: Vector3) -> bool:
	var squad = patrols.size()
	var heavy = squad>=PATROLS_PER_LEVEL[5]
	var clearance = BoxShape3D.new()
	clearance.size = TankPatrol.HULL_SIZE if heavy else Vector3(2.12,1.63,5.15)
	var space = get_world_3d().direct_space_state
	for spot in streets.dispatch_spots(suspect,squad):
		var road: Vector3 = spot["position"]
		if patrols.any(func(car): return car.global_position.distance_squared_to(road)<22.0*22.0): continue
		var grounding = ray(road+Vector3.UP*1.6,road+Vector3.DOWN*1.2)
		if grounding.is_empty() or absf(grounding.position.y-road.y)>.75: continue
		var start: Vector3 = grounding.position+Vector3.UP*.045
		var heading: Vector3 = spot["forward"]
		var rotation = atan2(-heading.x,-heading.z)
		var query = PhysicsShapeQueryParameters3D.new()
		query.shape = clearance
		query.collision_mask = Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR
		query.transform = Transform3D(Basis(Vector3.UP,rotation),start+Vector3.UP*(clearance.size.y*.5+.035))
		if not space.intersect_shape(query,1).is_empty(): continue
		var patrol: CharacterBody3D
		if heavy:
			patrol = TankPatrol.new()
			patrol.assemble_tank()
		else:
			var model: Node3D = city.load_car("police")
			if model==null: return false
			patrol = Patrol.new()
			patrol.prepare(model)
		patrol.name = ("HeavyPatrol" if heavy else "PursuitPatrol")+str(squad+1)
		patrol.position = start
		patrol.rotation.y = rotation
		patrol.squad_index = squad
		var destination = approach_point(squad,suspect,heading)
		patrol.steer_along(streets.pursuit_route(start,heading,destination,target_road_heading()),destination)
		add_child(patrol)
		patrols.append(patrol)
		if heavy: return true
		for seat in range(2):
			var unit = make_resident(start,true,squad*2+seat,mini(wanted,5),seat)
			unit.board(patrol)
			patrol.crew.append(unit)
			officers.append(unit)
		return true
	return false

func target_road_heading() -> Vector3:
	if active_car==null or absf(active_car.speed)<3.0: return Vector3.ZERO
	return (-active_car.global_basis.z*signf(active_car.speed)*Vector3(1,0,1)).normalized()

func approach_point(squad: int, target: Vector3, incoming: Vector3) -> Vector3:
	var heading = target_road_heading()
	if heading.length_squared()>.5:
		var fore: float = [5.0,18.0,26.0,12.0,22.0,30.0][squad]
		var side: float = [0.0,4.5,-5.0,-9.0,2.0,-3.0][squad]
		return target+heading*(fore+minf(absf(active_car.speed)*.48,12))+heading.cross(Vector3.UP)*side
	var spacing: float = [0.0,10.0,-11.0,18.0,19.0,28.0][squad]
	return target+incoming.normalized()*spacing

func update_patrol(patrol: CharacterBody3D, delta: float, target: Vector3) -> bool:
	var can_track: bool = not patrol.driver_out and not patrol.disabled and not patrol.unloading
	var saw_player = can_track and patrol.global_position.distance_squared_to(target)<60.0*60.0 and ray(patrol.global_position+Vector3.UP*1.35,target+Vector3.UP*1.05).is_empty()
	if saw_player: last_seen = target
	if can_track and not patrol is TankPatrol: assign_patrol_tactic(patrol,delta,target,saw_player)
	if can_track and patrol.tactic==Patrol.PURSUE and patrol.check_route_in<=0 and patrol.backing_for==0:
		var forward: Vector3 = -patrol.global_basis.z
		var destination = approach_point(patrol.squad_index,last_seen,forward)
		if patrol.needs_route or patrol.planned_target.distance_squared_to(destination)>9.0*9.0:
			var path = streets.pursuit_route(patrol.global_position,forward,destination,target_road_heading())
			patrol.steer_along(path,destination)
		else:
			patrol.check_route_in = .65
	patrol.follow_streets(delta,city.time_index==2)
	if patrol is TankPatrol:
		patrol.engage(delta,target,saw_player,self)
		return saw_player
	if not patrol.driver_out:
		var slow_suspect = active_car==null or absf(active_car.speed)<2.6
		var gap = patrol.global_position.distance_squared_to(last_seen)
		var reached_stop = patrol.has_arrived() or (gap<20.0*20.0 and patrol.clearance<4.8)
		if patrol.disabled or (patrol.tactic==Patrol.PURSUE and slow_suspect and gap<46.0*46.0 and reached_stop and absf(patrol.speed)<2.1):
			patrol.unloading = true
		if patrol.unloading:
			disembark_patrol(patrol)
		elif patrol.crew.size()==2:
			var passenger = patrol.crew[1]
			var near_car = active_car!=null and patrol.global_position.distance_squared_to(target)<pow(passenger.attack_range,2)
			passenger.aim_and_fire(delta,police_aim_point(target),can_track and saw_player and near_car,next_police_shot<=0)
	return saw_player

func assign_patrol_tactic(patrol: CharacterBody3D,delta: float,target: Vector3,saw_player: bool) -> void:
	patrol.tactic_retry = maxf(0,patrol.tactic_retry-delta)
	if active_car==null or active_car.disabled or wanted<2:
		patrol.end_tactic()
		return
	if patrol.tactic!=Patrol.PURSUE:
		if patrol.tactic!=Patrol.RAMMING and patrol.barrier.distance_squared_to(target)>118.0*118.0:
			patrol.end_tactic()
		return
	if patrol.tactic_retry>0: return
	var heading = target_road_heading()
	if heading==Vector3.ZERO: return
	var blocker: bool = patrol.squad_index==1 or (wanted>=4 and patrol.squad_index==2)
	if not blocker and saw_player and patrol.try_ram(active_car): return
	if not blocker or patrol.backing_for>0: return
	patrol.tactic_retry = 1.25
	var projected = streets.lane_projection(last_seen+heading*(48.0+14.0*(patrol.squad_index-1)),heading)
	if projected.is_empty(): return
	var spot: Vector3 = projected["point"]
	var direction: Vector3 = projected["direction"]
	if direction.dot(heading)<.82 or (spot-target).dot(heading)<24.0: return
	if absf((spot-target).dot(heading.cross(Vector3.UP)))>10.0: return
	if spot.distance_to(patrol.global_position)>spot.distance_to(target)+19.0: return
	if patrols.any(func(other): return other!=patrol and other.tactic in [Patrol.ROADBLOCK_APPROACH,Patrol.ROADBLOCK_TURN,Patrol.ROADBLOCK_HOLD] and other.barrier.distance_squared_to(spot)<24.0*24.0): return
	var path = streets.pursuit_route(patrol.global_position,patrol.forward_on_road(),spot,direction)
	if not path.is_empty(): patrol.prepare_roadblock(path,spot,direction)

func disembark_patrol(patrol: CharacterBody3D) -> void:
	var origin: Vector3 = patrol.global_position
	var exits_used: Array[Vector3] = []
	for unit in patrol.crew:
		if unit.riding_car!=patrol: continue
		var side: Vector3 = patrol.global_basis.x*(-1 if unit.seat_index==0 else 1)
		var tail: Vector3 = patrol.global_basis.z
		for offset in [side*2.20,side*2.35+tail*1.5,-side*2.30+tail,tail*3.35,-tail*3.35]:
			var near_door: Vector3 = origin+offset
			var ground = ray(near_door+Vector3.UP*1.40,near_door+Vector3.DOWN*1.25)
			if ground.is_empty(): continue
			var point: Vector3 = ground.position+Vector3.UP*.03
			if exits_used.any(func(other): return other.distance_squared_to(point)<1.4): continue
			if exit_space_is_clear(point):
				unit.leave_vehicle(point)
				exits_used.append(point)
				break
	patrol.driver_out = not patrol.crew.any(func(unit): return unit.riding_car==patrol)

func update_pursuit(delta: float) -> void:
	if wanted == 0:
		return
	var target = controlled_position()
	next_police_shot = maxf(0,next_police_shot-delta)
	if patrols.size()<PATROLS_PER_LEVEL[wanted]:
		dispatch_in -= delta
		if dispatch_in<=0: dispatch_available()
	var seen = false
	for patrol in patrols:
		if update_patrol(patrol,delta,target): seen = true
	var attempting_arrest = false
	var can_arrest: bool = wanted==1 and (player.active or active_car!=null)
	var arrest_range_squared := 5.3 if active_car==null else 8.5
	var fire_minimum := 5.3 if wanted==1 else .9
	for officer in officers:
		if officer.defeated or officer.riding_car!=null: continue
		var offset = target-officer.global_position
		var has_sight = officer.dazed<=0 and offset.length_squared()<62.0*62.0 and ray(officer.global_position+Vector3.UP*1.1,target+Vector3.UP*1.1).is_empty()
		if has_sight:
			seen = true
			last_seen = target
			officer.refresh_in = 0.0
			if can_arrest and offset.length_squared()<arrest_range_squared and (active_car==null or absf(active_car.speed)<2.4):
				attempting_arrest = true
				officer.aim_and_fire(delta,target,false)
				officer.walk(delta,Vector3.ZERO)
			else:
				var fire_window = offset.length_squared()>=fire_minimum*fire_minimum and offset.length_squared()<=pow(officer.attack_range,2)
				if not officer.aim_and_fire(delta,police_aim_point(target),fire_window,next_police_shot<=0):
					officer.walk(delta,officer_heading(officer,offset))
		else:
			officer.aim_and_fire(delta,target,false)
			officer.refresh_in -= delta
			if officer.refresh_in <= 0 and (officer.search_anchor.distance_squared_to(last_seen)>6.0*6.0 or officer.route_complete()):
				officer.follow(streets.route(officer.global_position,last_seen))
				officer.refresh_in = .85
				officer.search_anchor = last_seen
			officer.follow_route(delta)
	arrest_for = arrest_for+delta if attempting_arrest else 0.0
	if player.health<=0: return
	if wanted==1 and arrest_for>=ARREST_TIME:
		return_to_depot(true)
		return
	escalation.tick(wanted,delta,seen)
	hidden_for = 0.0 if seen else hidden_for+delta
	if hidden_for >= 14.0:
		clear_wanted()
		show_notice("Ты скрылся от полиции")

func officer_heading(officer: CharacterBody3D, offset: Vector3) -> Vector3:
	var heading = (offset*Vector3(1,0,1)).normalized()
	var side = 1.0 if officer.seat_index==1 else -1.0
	var across = heading.rotated(Vector3.UP,side*.58)
	var start = officer.global_position+Vector3.UP*.67
	if offset.length_squared()>9.0*9.0 and offset.length_squared()<15.0*15.0 and officer.ready_in>.6:
		if ray(start,start+across*1.4).is_empty(): return across
	if ray(start,start+heading*1.45).is_empty(): return heading
	if ray(start,start+across*1.45).is_empty(): return across
	return heading.rotated(Vector3.UP,-side*.83)

func police_aim_point(target: Vector3) -> Vector3:
	var mover: CharacterBody3D = active_car if active_car!=null else player
	var drift = mover.get_real_velocity()*Vector3(1,0,1)
	return target+Vector3.UP*.99+(drift*.095).limit_length(1.5)

func airport_wanted_level() -> int:
	return wanted

func detain_at_airport(point: Vector3) -> void:
	show_player_outcome(true)
	if phone_open: set_phone_open(false)
	if active_car!=null: park_current(true)
	if not menu_kind.is_empty(): set_shop_menu("")
	player.stand_at(point)
	weapons.release_trigger()
	pitch = -.20
	show_notice("Задержание · охрана вернула тебя за КПП")

func clear_wanted() -> void:
	escalation.reset()
	wanted = 0
	hidden_for = 0.0
	arrest_for = 0.0
	next_police_shot = 0.0
	dispatch_in = 0.0
	for officer in officers: officer.queue_free()
	officers.clear()
	for patrol in patrols:
		patrol.stop_sirens()
		patrol.queue_free()
	patrols.clear()

func return_to_depot(caught: bool) -> void:
	if caught: show_player_outcome(true)
	public_transport.cancel_ride()
	if phone_open: set_phone_open(false)
	if active_car != null: park_current(true)
	player.stand_at(DEPOT)
	player.heal()
	yaw = DEPOT_HEADING
	pitch = -.19
	if caught:
		var fine = mini(wallet,40)
		wallet -= fine
		carry_reset()
		clear_wanted()
		save_progress()
		show_notice("Задержание. Штраф $%d" % fine)
	else:
		show_notice("Возвращение на стоянку")

func at_home() -> bool:
	return active_car==null and player.global_position.distance_to(HOME)<4.1

func at_bed() -> bool:
	return near_service(BEDSIDE,1.64)

func begin_sleep() -> void:
	if not at_bed():
		return
	if wanted>0:
		show_notice("Сначала уйди от погони")
		return
	if city.time_index!=2:
		show_notice("Спать можно ночью")
		return
	weapons.release_trigger()
	weapons.mount.hide()
	update_aim_view(false,false,1)
	update_crosshair()
	player.velocity = Vector3.ZERO
	sleep_elapsed = 0.0
	hud.sleep_fade.color.a = 0.0
	hud.sleep_fade.show()

func advance_sleep(delta: float) -> void:
	var before = sleep_elapsed
	sleep_elapsed += delta
	hud.sleep_fade.color.a = smoothstep(0.0,.67,sleep_elapsed)*(1.0-smoothstep(1.24,SLEEP_DURATION,sleep_elapsed))
	if before<1.0 and sleep_elapsed>=1.0:
		city.set_time(0)
		player.heal()
		update_hud()
		save_progress()
	if sleep_elapsed>=SLEEP_DURATION:
		sleep_elapsed = -1.0
		hud.sleep_fade.hide()
		show_notice("Доброе утро. Здоровье восстановлено.")
		update_hud()

func rest_at_home() -> void:
	if wanted>0:
		show_notice("Сначала уйди от погони")
		return
	player.heal()
	var repaired = false
	for entry in city.vehicles:
		if entry["durability"]<Car.MAX_DURABILITY and entry["display"].position.distance_to(HOME)<22:
			entry["collider"].set_condition(Car.MAX_DURABILITY)
			repaired = true
	show_notice("Здоровье восстановлено. Машина у дома починена." if repaired else "Дома. Здоровье восстановлено.")

func inside_garage(point: Vector3) -> bool:
	var offset = point-Places.GARAGE_SITE
	return absf(offset.x)<7.5 and absf(offset.z)<6.3 and offset.y>=-.18 and offset.y<2.9

func repair_at_garage() -> void:
	if wanted>0:
		show_notice("Сначала уйди от погони")
		return
	var hull: Node3D = active_car
	var entry = occupied
	var condition: int = active_car.durability if active_car!=null else Car.MAX_DURABILITY
	if hull==null:
		entry = nearby_car()
		if entry.is_empty() or not inside_garage(entry["display"].global_position):
			show_notice("Заедь на машине в бокс")
			return
		hull = entry["collider"]
		condition = entry["durability"]
	elif absf(active_car.speed)>2.1:
		show_notice("Сначала останови машину")
		return
	if condition>=Car.MAX_DURABILITY:
		show_notice("Машина исправна")
		return
	var prepaid: bool = entry.get("prepaid_repair",false)
	if not prepaid and wallet<Places.GARAGE_FEE:
		show_notice("Полный ремонт стоит $%d" % Places.GARAGE_FEE)
		return
	hull.set_condition(Car.MAX_DURABILITY)
	if prepaid: entry["prepaid_repair"] = false
	else: wallet -= Places.GARAGE_FEE
	save_progress()
	show_notice("Машина отремонтирована" if prepaid else "Машина отремонтирована · $%d" % Places.GARAGE_FEE)
	update_hud()

func at_armory() -> bool:
	return near_service(ARMORY,7.5)

func near_service(position_in_city: Vector3, radius: float) -> bool:
	return active_car==null and player.global_position.distance_to(position_in_city)<radius

func menu_available(kind: String) -> bool:
	match kind:
		"armory": return at_armory()
		"store": return near_service(STORE,6.1)
		"wardrobe": return near_service(WARDROBE,2.8)
		"lift": return not nearby_lift().is_empty()
		"car_market": return services.market_available()
		"airport": return airport.at_counter()
	return false

func set_armory_open(open: bool) -> void:
	set_shop_menu("armory" if open else "")

func set_shop_menu(kind: String) -> void:
	if not kind.is_empty() and (not menu_available(kind) or wanted>0):
		show_notice("Сначала уйди от погони")
		return
	menu_kind = kind
	clothes_category = 0
	clothes_page = 0
	hud.armory_panel.get_parent().visible = not menu_kind.is_empty()
	hud.wardrobe_gallery.visible = menu_kind=="wardrobe"
	hud.armory_items.visible = menu_kind!="wardrobe"
	weapons.release_trigger()
	if not menu_kind.is_empty():
		weapons.mount.hide()
		update_aim_view(false,false,1)
		refresh_shop_menu()
	update_hud()

func clothing_pages() -> int:
	var first = int(menu_kind=="store")
	return maxi(1,ceili(float(Wardrobe.ITEMS[clothes_category].size()-first)/CLOTHES_PER_PAGE))

func refresh_shop_menu() -> void:
	if menu_kind=="airport":
		hud.menu_title.text = "Рейсы из Ферганы"
		hud.armory_items.text = "\n".join(airport.departures())
		hud.menu_tip.text = "1–2   Посадка на Airbus A320"
		return
	if menu_kind=="car_market":
		hud.menu_title.text = "Авторынок"
		hud.armory_items.text = "\n".join(services.catalog_rows())
		hud.menu_tip.text = "1–5  Купить    ·    6  Продать припаркованную машину"
		return
	if menu_kind=="lift":
		hud.menu_title.text = lift_tower.title+" · Лифт"
		var rows = PackedStringArray()
		var first = clampi(lift_target-2,0,lift_tower.roof_index()-4)
		for level in range(first,first+5):
			var label: String = lift_tower.floor_name(level)
			rows.append(("▶   " if level==lift_target else "     ")+label+("  ·  ты здесь" if level==lift_origin else ""))
		hud.armory_items.text = "\n".join(rows)
		hud.menu_tip.text = "↑ ↓  Этаж     Enter  Поехать\nHome  Вестибюль     End  Крыша"
		return
	if menu_kind=="armory":
		hud.menu_title.text = "ОРУЖЕЙНЫЙ МАГАЗИН"
		hud.menu_tip.text = "2–8  Оружие    Shift + 2–8  Патроны    9  Гранаты"
		show_prices()
		return
	var items: Array = Wardrobe.ITEMS[clothes_category]
	var title: String = Wardrobe.NAMES[clothes_category]
	var rows = PackedStringArray()
	hud.menu_title.text = ("Магазин" if menu_kind=="store" else "Гардероб")+" · "+title
	var tabs = PackedStringArray()
	for category in range(Wardrobe.category_count(feminine_hero)):
		var label: String = Wardrobe.NAMES[category]
		tabs.append("["+label+"]" if category==clothes_category else label)
	var tip = "   ".join(tabs)+"\n← →   Сменить раздел"
	var pages = clothing_pages()
	if pages>1:
		tip += "     ↑ ↓   Страница %d из %d" % [clothes_page+1,pages]
	var start = clothes_page*CLOTHES_PER_PAGE
	if menu_kind=="store":
		rows.append("1   Аптечка   ·   $%d   |   У тебя %d" % [MEDKIT_PRICE,medkits])
		rows.append("2   Ремкомплект   ·   $%d   |   У тебя %d" % [REPAIR_PRICE,repair_kits])
		start += 1
		for piece in range(start,mini(start+CLOTHES_PER_PAGE,items.size())):
			var price = "куплено" if clothes_owned[clothes_category].has(piece) else "$%d" % items[piece][1]
			rows.append("%d   %s   ·   %s" % [piece-start+3,items[piece][0],price])
		tip += "\nКупленное появится в шкафу"
	else:
		var selection = clothes_worn[clothes_category]
		if feminine_hero and clothes_worn[Wardrobe.DRESS]>0 and clothes_category in [Wardrobe.TOP,Wardrobe.BOTTOM]:
			selection = -1
			tip += "\nВыбор верха или низа снимет платье"
		hud.show_wardrobe_cards(clothes_category,clothes_owned[clothes_category],selection,feminine_hero,start)
		tip += "\nВ гардеробе выбирают только одежду"
	hud.armory_items.text = "\n".join(rows)
	hud.menu_tip.text = tip

func buy_supplies(index: int) -> bool:
	var piece = clothes_page*CLOTHES_PER_PAGE+index-1
	var items: Array = Wardrobe.ITEMS[clothes_category]
	if menu_kind!="store" or not menu_available("store") or index<0 or index>=2+CLOTHES_PER_PAGE:
		return false
	if index>=2 and piece>=items.size():
		return false
	if index>=2 and clothes_owned[clothes_category].has(piece):
		show_notice("Эта вещь уже дома")
		return false
	var price: int = MEDKIT_PRICE if index==0 else (REPAIR_PRICE if index==1 else items[piece][1])
	if wallet<price:
		show_notice("Не хватает денег")
		return false
	wallet -= price
	match index:
		0:
			medkits += 1
			show_notice("Аптечка куплена. H — использовать.")
		1:
			repair_kits += 1
			show_notice("Ремкомплект куплен. G — починить машину.")
		_:
			clothes_owned[clothes_category].append(piece)
			show_notice("Вещь куплена. Она в шкафу дома.")
	save_progress()
	refresh_shop_menu()
	update_hud()
	return true

func select_wardrobe_entry(index: int) -> void:
	var piece = clothes_page*CLOTHES_PER_PAGE+index
	if index>=0 and index<CLOTHES_PER_PAGE and piece<Wardrobe.ITEMS[clothes_category].size():
		if not clothes_owned[clothes_category].has(piece):
			show_notice("Эту вещь можно купить в магазине у заправки")
			return
		clothes_worn[clothes_category] = piece
		if feminine_hero and clothes_category in [Wardrobe.TOP,Wardrobe.BOTTOM]:
			clothes_worn[Wardrobe.DRESS] = 0
	else:
		return
	apply_outfit()
	save_progress()
	refresh_shop_menu()

func apply_outfit() -> void:
	player.set_body_profile(feminine_hero)
	player.avatar.dress(clothes_worn)

func use_medkit() -> void:
	if medkits<=0 or player.health>=player.MAX_HEALTH: return
	medkits -= 1
	player.restore_health(35)
	show_notice("Аптечка использована")
	save_progress()
	update_hud()

func use_repair_kit() -> void:
	if repair_kits<=0: return
	var hull: Node3D = active_car
	var condition: int = active_car.durability if active_car!=null else Car.MAX_DURABILITY
	if hull==null:
		var entry = nearby_car()
		if entry.is_empty():
			show_notice("Подойди к машине")
			return
		hull = entry["collider"]
		condition = entry["durability"]
	if condition>=Car.MAX_DURABILITY: return
	hull.set_condition(condition+65)
	repair_kits -= 1
	show_notice("Машина частично восстановлена")
	save_progress()
	update_hud()

func equip_weapon(slot: int) -> bool:
	if not owns.has(slot):
		show_notice("Это оружие продаётся в оружейном магазине")
		return false
	if weapons.select_slot(slot): return true
	show_notice("Модель оружия недоступна")
	return false

func show_prices() -> void:
	var rows = PackedStringArray()
	for slot in range(1,Weapons.ITEMS.size()):
		if slot==Weapons.GRENADE_SLOT:
			rows.append("9   Гранаты ×%d   ·   $%d   |   У тебя %d" % [Weapons.AMMO_PACKS[slot],Weapons.AMMO_PRICES[slot],weapons.reserves[slot]])
			continue
		var unlock = "куплено" if owns.has(slot) else "$%d" % Weapons.PRICES[slot]
		rows.append("%d   %s   ·   %s   |   Патроны $%d" % [slot+1,Weapons.ITEMS[slot]["name"],unlock,Weapons.AMMO_PRICES[slot]])
	hud.armory_items.text = "\n".join(rows)

func purchase(slot: int, ammunition: bool) -> bool:
	if not armory_open or not at_armory() or slot<1 or slot>=Weapons.ITEMS.size(): return false
	var grenade = slot==Weapons.GRENADE_SLOT
	if ammunition and not grenade and not owns.has(slot):
		show_notice("Сначала купи оружие")
		return false
	if not ammunition and not grenade and owns.has(slot):
		show_notice("Это оружие уже у тебя")
		return false
	var price: int = Weapons.AMMO_PRICES[slot] if ammunition or grenade else Weapons.PRICES[slot]
	if wallet<price:
		show_notice("Не хватает денег")
		return false
	if not weapons.preload_equipment(slot):
		show_notice("Товар сейчас недоступен")
		return false
	wallet -= price
	if grenade:
		if not owns.has(slot):
			owns.append(slot)
		weapons.reserves[slot] += Weapons.AMMO_PACKS[slot]
		show_notice("Гранаты куплены. 9 — взять, ЛКМ — бросить.")
	elif ammunition:
		weapons.reserves[slot] += Weapons.AMMO_PACKS[slot]
		show_notice("Патроны куплены. Нажми R для перезарядки.")
	else:
		owns.append(slot)
		show_notice("Куплено. Патроны продаются отдельно.")
	save_progress()
	show_prices()
	update_hud()
	return true

func recover_at_home() -> void:
	show_player_outcome(false)
	public_transport.cancel_ride()
	if phone_open: set_phone_open(false)
	if not menu_kind.is_empty(): set_shop_menu("")
	if active_car!=null: park_current(true)
	clear_wanted()
	carry_reset()
	weapons.select_slot(-1)
	player.stand_at(HOME)
	player.heal()
	show_notice("Ты пришёл в себя дома")

func show_player_outcome(caught: bool) -> void:
	jump_queued = false
	weapons.release_trigger()
	update_aim_view(false,false,1)
	outcome.play(caught)

func on_car_impact(_actor: Node3D, speed_at_impact: float) -> void:
	if speed_at_impact>=6.2: report_incident()

func on_engine_stopped() -> void:
	show_notice("Двигатель сломан. Остановись и выйди из машины.")

func on_fuel_empty() -> void:
	show_notice("Бензин закончился. Можно вызвать эвакуатор с телефона.")

func fuel_target() -> Dictionary:
	var entry = occupied if active_car!=null else nearby_car()
	if entry.is_empty(): return {}
	var point: Vector3 = active_car.global_position if active_car!=null else entry["display"].global_position
	var offset = point-Places.FUEL_POINT
	if absf(offset.x)>12.4 or absf(offset.z)>10.6 or absf(offset.y)>1.45: return {}
	return entry

func refuel() -> void:
	var entry = fuel_target()
	if entry.is_empty(): return
	if wanted>0:
		show_notice("Сначала уйди от погони")
		return
	if active_car!=null and Vector2(active_car.speed,active_car.lateral_speed).length()>1.0:
		show_notice("Остановись у колонки")
		return
	var capacity = Car.tank_size(entry["model"])
	var old_level: float = active_car.fuel if active_car!=null else Car.saved_fuel(entry.get("fuel"),entry["model"])
	var missing = capacity-old_level
	if missing<.15:
		show_notice("Бак полный")
		return
	var liters = minf(missing,float(wallet)/Places.FUEL_PRICE)
	if liters<=0:
		show_notice("Не хватает денег на бензин")
		return
	var cost = mini(wallet,ceili(liters*Places.FUEL_PRICE-.00001))
	entry["fuel"] = old_level+liters
	if active_car!=null: active_car.fuel = entry["fuel"]
	wallet -= cost
	save_progress()
	show_notice("Заправлено %.1f л · $%d" % [liters,cost])
	update_hud()

func on_officer_shot(unit: CharacterBody3D, origin: Vector3, aim: Vector3) -> void:
	next_police_shot = .48 if wanted<4 else .32
	var direction = (aim-origin).normalized()
	var finish = aim+direction*.45
	var query = PhysicsRayQueryParameters3D.create(origin,finish,Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR)
	var excluded: Array[RID] = [unit.get_rid()]
	if unit.riding_car!=null: excluded.append(unit.riding_car.get_rid())
	query.exclude = excluded
	query.hit_from_inside = true
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	weapons.make_pulse(origin,Color("ffd586"),.10,.24,.065)
	weapons.trail(origin,hit.get("position",finish))
	if hit.is_empty(): return
	if hit.collider==player:
		player.receive_weapon_hit(unit.damage,(direction*Vector3(1,0,1)).normalized())
	elif active_car!=null and hit.collider==active_car:
		active_car.apply_car_damage(unit.vehicle_damage)

func check_traffic_camera(previous_pose: Transform3D, delta: float) -> void:
	if wanted>0: return
	var violation: String = fixtures.traffic_violation(active_car,previous_pose,delta)
	if violation.is_empty(): return
	raise_wanted()
	incident_cooldown = 3.2
	show_notice(violation+" · Вызвана полиция")

func on_weapon_used(is_bat: bool, hit_actor: bool) -> void:
	if not is_bat or hit_actor:
		report_incident(hit_actor)

func report_incident(major: bool = false) -> void:
	if incident_cooldown>0:
		return
	var witness: String = fixtures.witness(controlled_position()+Vector3.UP*1.0)
	if witness.is_empty(): return
	var clear = wanted==0
	raise_wanted(major)
	incident_cooldown = 3.2
	if clear: show_notice(witness)

func carry_reset() -> void:
	carrying = false
	update_marker()

func job_data() -> Array:
	return JOBS[deliveries%JOBS.size()]

func delivery_destination() -> Vector3:
	return job_data()[1] if carrying else PICKUP

func interact_with_delivery() -> void:
	if controlled_position().distance_to(delivery_destination()) > 4.8:
		return
	if active_car != null and absf(active_car.speed) > 2.4:
		show_notice("Остановись для передачи посылки")
		return
	if carrying:
		var reward: int = job_data()[2]
		wallet += reward
		deliveries += 1
		carrying = false
		save_progress()
		show_notice("Посылка доставлена. +$%d" % reward)
	else:
		carrying = true
		show_notice("Посылка получена")
	update_marker()

func make_marker() -> void:
	marker = Node3D.new()
	add_child(marker)
	var ring_mesh = TorusMesh.new()
	ring_mesh.inner_radius = .84
	ring_mesh.outer_radius = 1.02
	ring_mesh.rings = 24
	ring_mesh.ring_segments = 10
	var ring = MeshInstance3D.new()
	ring.mesh = ring_mesh
	var finish = StandardMaterial3D.new()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.albedo_color = Color("f5c465")
	ring.material_override = finish
	ring.position.y = .05
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(ring)
	marker_sign = Label3D.new()
	marker_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker_sign.position.y = 1.70
	marker_sign.font_size = 36
	marker_sign.pixel_size = .009
	marker_sign.modulate = Color("ffdc89")
	marker.add_child(marker_sign)

func update_marker() -> void:
	marker.position = delivery_destination()
	marker_sign.text = job_data()[0] if carrying else "КУРЬЕР"

func show_notice(message: String) -> void:
	notification = message
	notice_time = 4.2

func update_hud() -> void:
	hud.clock.text = "%s   •   %s   •   %s" % [["День","Закат","Ночь"][city.time_index],city.clock_face(),city.weather.label()]
	hud.cash.text = "$%d" % wallet
	hud.health.text = "ОЗ   %d / %d" % [player.health,player.MAX_HEALTH]
	hud.health_bar.value = player.health
	hud.vehicle_health.visible = active_car!=null
	hud.fuel.visible = active_car!=null and not vehicle_access.active
	if hud.fuel.visible:
		var fraction: float = active_car.fuel/active_car.tank
		hud.fuel.text = "БЕНЗИН   %d%%  ·  %.1f л" % [ceili(fraction*100.0),active_car.fuel]
		hud.fuel.modulate = Color("ffc380") if fraction<.16 else Color("b7e9dc")
	hud.radio_station.visible = active_car!=null or services.riding()
	hud.radio_station.text = radio.station_name()
	hud.radio_program.text = radio.program_name()
	hud.radio_program.visible = hud.radio_station.visible and not hud.radio_program.text.is_empty()
	if active_car!=null:
		hud.vehicle_health.text = "МАШИНА   %d%%" % roundi(active_car.durability*100.0/Car.MAX_DURABILITY)
		var condition: int = active_car.durability
		if condition==0: hud.vehicle_health.text += "   ·   Сломана"
		elif Car.Damage.on_fire(condition): hud.vehicle_health.text += "   ·   Горит"
		hud.vehicle_health.modulate = Color("ffaa82") if condition<=Car.CRITICAL_DURABILITY else Color("d6e3ee")
	hud.supplies.visible = medkits>0 or repair_kits>0
	hud.supplies.text = "H Апт. %d   •   G Рем. %d" % [medkits,repair_kits]
	hud.equipment.visible = weapons.selected>=0 and active_car==null and not public_transport.riding()
	if hud.equipment.visible:
		var item = Weapons.ITEMS[weapons.selected]
		var ammo = "   ·   %d / %d" % [weapons.rounds[weapons.selected],weapons.reserves[weapons.selected]] if weapons.selected>0 else ""
		if weapons.selected==Weapons.GRENADE_SLOT:
			ammo = "   ·   %d шт." % weapons.reserves[Weapons.GRENADE_SLOT]
		elif weapons.reload_left>0: ammo="   ·   Перезарядка"
		hud.equipment.text = "%s%s" % [item["name"],ammo]
	hud.pursuit.text = Escalation.stars(wanted,hidden_for>1.0)
	if arrest_for>0: hud.pursuit.text = "Задержание   %d%%" % roundi(arrest_for/ARREST_TIME*100)
	var distance = controlled_position().distance_to(delivery_destination())
	var action = "Забрать посылку" if not carrying else "%s  •  $%d" % [job_data()[0],job_data()[2]]
	var place = current_waypoint()
	if place.is_empty():
		place = taxi_work.destination()
	var destination: Vector3 = place.get("position",delivery_destination())
	var route_distance = controlled_position().distance_to(destination)
	hud.objective.text = "%s   ·   %d м" % [place.get("name",action),roundi(route_distance)]
	marker.visible = distance < 120 and taxi_work.stage.is_empty()
	hud.toast.text = notification if notice_time>0 else ""
	var interact = PackedStringArray()
	if menu_kind.is_empty():
		if services.food_ready() and near_service(services.food_position,2.75): interact.append("F   Забрать заказ")
		elif airport.at_counter(): interact.append("F   Табло рейсов")
		elif services.market_available(): interact.append("F   Авторынок")
		elif services.garage_available(): interact.append("F   Поставить машину в гараж")
		elif not nearby_lift().is_empty(): interact.append("F   Вызвать лифт")
		elif not fuel_target().is_empty(): interact.append("F   Заправиться · $%d/л" % Places.FUEL_PRICE)
		elif inside_garage(controlled_position()):
			var at_workshop = occupied if active_car!=null else nearby_car()
			interact.append("F   Оплаченный ремонт" if at_workshop.get("prepaid_repair",false) else "F   Ремонт за $%d" % Places.GARAGE_FEE)
		elif at_armory(): interact.append("F   Оружейный магазин")
		elif near_service(STORE,6.1): interact.append("F   Магазин")
		elif near_service(WARDROBE,2.8): interact.append("F   Открыть шкаф")
	if at_bed(): interact.append("F   Спать до утра" if city.time_index==2 else "Кровать · спать можно ночью")
	elif at_home(): interact.append("F   Отдохнуть дома")
	if distance <= 4.8: interact.append("F   Передать посылку" if carrying else "F   Взять посылку")
	var taxi_prompt: String = taxi_work.prompt()
	if not taxi_prompt.is_empty():
		interact.append(taxi_prompt)
	if public_transport.riding():
		interact.append(public_transport.prompt())
	elif services.riding():
		interact.append("Такси   ·   E  Попросить остановиться")
	elif services.at_taxi():
		interact.append("E   Сесть в такси")
	elif active_car != null:
		var travel = Vector2(active_car.speed,active_car.lateral_speed).length()
		interact.append("E   Выйти    ·    %d км/ч%s" % [roundi(travel*3.6),"    ·    Дрифт" if active_car.drifting else ""])
	else:
		var bus_prompt: String = public_transport.prompt()
		if not bus_prompt.is_empty(): interact.append(bus_prompt)
		if public_transport.available_bus()==null:
			if traffic.nearby_takeover(player.global_position)!=null:
				interact.append(Session.key_name(KEY_E)+"   Захватить машину")
			else:
				var nearby = nearby_car()
				if not nearby.is_empty(): interact.append("E   Личная машина" if nearby.get("owned",false) else "E   Чужая машина")
	if vehicle_access.active:
		var caption = "Посадка в машину" if vehicle_access.entering else "Выход из машины"
		if vehicle_access.driver!=null: caption = "Захват машины"
		interact = PackedStringArray([caption])
	var security_hint: String = airport.light_airfield.security.prompt(self)
	if not security_hint.is_empty(): interact.insert(0,security_hint)
	var pilot_mode: bool = airport.light_airfield.piloted!=null
	if pilot_mode:
		interact = PackedStringArray([airport.light_airfield.status(true,Session.key_name(KEY_E))])
		hud.objective.text = "Свободный полёт"
	elif player.active and not phone_open and menu_kind.is_empty() and airport.light_airfield.nearby(player.global_position)!=null:
		interact.insert(0,Session.key_name(KEY_E)+"   Сесть за штурвал" if airport.light_airfield.security.has_access(self) else "Доступ к самолётам через КПП")
	hud.interaction.text = "        ".join(interact)
	hud.controls.text = "WASD  Ходьба     Shift  Бег     Пробел  Прыжок     F  Действие     Tab  Обзор" if active_car == null else "WASD  Руль и педали     Пробел  Ручник / дрифт     F  Действие     Tab  Обзор"
	if weapons.selected>=0 and active_car==null:
		hud.controls.text = "ЛКМ  Бросить     ПКМ  Прицел     1–9  Оружие     X  Убрать     Tab  Обзор" if weapons.selected==Weapons.GRENADE_SLOT else "ЛКМ  Огонь     ПКМ  Прицел     1–9  Оружие     R  Перезарядка     X  Убрать     Tab  Обзор"
	elif active_car==null:
		hud.controls.text += "     1–9  Оружие"
	hud.controls.text += "     ↑  Телефон"
	if active_car!=null or services.riding():
		hud.controls.text += "     M  Станция     R  Питание радио"
	if public_transport.riding(): hud.controls.text="E  Выйти на остановке     ↑  Телефон"
	hud.controls.text = format_controls(hud.controls.text)+"     Esc  Настройки"
	if phone_open: hud.controls.text = "↑ или Esc  Закрыть телефон"
	if pilot_mode: hud.controls.text = airport.light_airfield.CONTROLS
	var law = PackedVector3Array()
	for officer in officers:
		if not officer.defeated and officer.riding_car==null: law.append(officer.global_position)
	var from = controlled_position()
	var forward = -active_car.global_basis.z if active_car!=null else -Basis(Vector3.UP,yaw).z
	var police_cars = PackedVector3Array()
	for patrol in patrols:
		if not patrol.disabled: police_cars.append(patrol.global_position)
	if wanted==0:
		for patrol in traffic.observers:
			if patrol.durability>0: police_cars.append(patrol.global_position)
	var navigation = streets.delivery_route(from,destination,active_car!=null)
	if not place.is_empty() and active_car!=null and route_distance>25.0:
		navigation = streets.pursuit_route(from,target_road_heading(),destination)
	var own: Vector3 = services.personal_position()
	var called: Vector3 = services.called_car.global_position if services.called_car!=null and not services.city_tow else Vector3.INF
	var food: Vector3 = services.food_position if not services.food_key.is_empty() else Vector3.INF
	var guide: String = place.get("id","")
	hud.minimap.show_scene(from,forward,destination,HOME,navigation,law,police_cars,ARMORY,guide,own,called,food)
	if phone_open:
		hud.phone.refresh(city.clock_face(),job_data()[0],job_data()[2],carrying,not waypoint_id.is_empty(),city.weather.label(),city.weather.forecast(),taxi_work.status())
		hud.phone.chart.show_scene(from,forward,destination,HOME,navigation,law,police_cars,ARMORY,guide,own,called,food)
		if hud.phone.current_page=="transit": hud.phone.transit.refresh(from)

func format_controls(hint: String) -> String:
	var movement = "/".join(PackedStringArray([Session.key_name(KEY_W),Session.key_name(KEY_A),Session.key_name(KEY_S),Session.key_name(KEY_D)]))
	return hint.replace("WASD",movement).replace("Shift ",Session.key_name(KEY_SHIFT)+" ").replace("Пробел ",Session.key_name(KEY_SPACE)+" ").replace("F  ",Session.key_name(KEY_F)+"  ").replace("E  ",Session.key_name(KEY_E)+"  ").replace("Tab ",Session.key_name(KEY_TAB)+" ")

func update_crosshair() -> void:
	var showing = weapons.selected>0 and player.active and active_car==null and not phone_open and menu_kind.is_empty() and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	hud.sight.visible = showing and not scope_active
	if showing:
		hud.sight.text = "×" if weapons.hit_flash>0 else "+"
		hud.sight.modulate = Color("ffd17d") if weapons.hit_flash>0 else Color("f6f3e6")

func load_progress() -> void:
	if not persistence_enabled:
		return
	var save = ConfigFile.new()
	if save.load(Session.progress_path()) == OK:
		city.restore_clock(float(save.get_value("world","phase_seconds",0.0)))
		airport.light_airfield.security.cleared = bool(save.get_value("airfield","fergana_permit",false))
		city.restore_weather(float(save.get_value("world","weather_elapsed",0.0)))
		radio.tune(int(save.get_value("world","radio_station",0)))
		wallet = maxi(0,int(save.get_value("courier","wallet",STARTING_DOLLARS)))
		services.read_save(save)
		deliveries = maxi(0,int(save.get_value("courier","deliveries",0)))
		weapons.restore_inventory(save,owns)
		Wardrobe.restore(save,clothes_owned,clothes_worn)
		feminine_hero = bool(save.get_value("wardrobe","feminine_hero",false))
		apply_outfit()
		medkits = maxi(0,int(save.get_value("supplies","medkits",0)))
		repair_kits = maxi(0,int(save.get_value("supplies","repair_kits",0)))

func queue_progress_save() -> void:
	if save_pending<0: save_pending = .60

func _process(delta: float) -> void:
	if save_pending<0: return
	save_pending -= delta
	if save_pending<=0: save_progress()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_APPLICATION_PAUSED] and persistence_enabled and city!=null and weapons!=null:
		save_progress()

func save_progress() -> void:
	save_pending = -1.0
	if not persistence_enabled:
		return
	var save = ConfigFile.new()
	save.load(Session.progress_path())
	save.set_value("courier","wallet",wallet)
	save.set_value("courier","deliveries",deliveries)
	weapons.save_inventory(save,owns)
	save.set_value("wardrobe","items",clothes_owned)
	save.set_value("wardrobe","equipped",clothes_worn)
	save.set_value("wardrobe","feminine_hero",feminine_hero)
	save.set_value("world","phase_seconds",city.phase_seconds)
	save.set_value("airfield","fergana_permit",airport.light_airfield.security.cleared)
	save.set_value("world","weather_elapsed",city.weather.elapsed)
	save.set_value("world","radio_station",radio.station)
	services.write_save(save)
	save.set_value("supplies","medkits",medkits)
	save.set_value("supplies","repair_kits",repair_kits)
	save.save(Session.progress_path())
