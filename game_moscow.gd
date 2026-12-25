extends Node3D
const DayCycle = preload("res://game_day_cycle.gd")
const RenderBudget = preload("res://game_render_budget.gd")
const AimCamera = preload("res://game_aim_camera.gd")
var aim_camera = AimCamera.new()

const Family = preload("res://game_family.gd")
const Story = preload("res://game_story.gd")

const Weather = preload("res://game_weather.gd")
const Hud = preload("res://game_hud.gd")
const Outcome = preload("res://game_player_outcome.gd")
var outcome = Outcome.new()
const STARTING_RUBLES = 1000
const Session = preload("res://game_session.gd")
const Settings = preload("res://game_settings.gd")
var settings: Control
var hud: CanvasLayer
var family: Node3D
var professions: Node3D
var first_person: Node
var tank_controls: Node
var aviation: Node3D
var football: Node3D
var story: Node3D
var phone_open = false
var rubles = STARTING_RUBLES
var safe_position = Terminal.SPAWN
var safe_yaw = PI

const City = preload("res://game_moscow_city.gd")
const Landmarks = preload("res://game_moscow_landmarks.gd")
const Luzhniki = preload("res://game_moscow_luzhniki.gd")
const Metro = preload("res://game_moscow_metro.gd")
const RiverSystem = preload("res://game_moscow_river.gd")
const BusSystem = preload("res://game_moscow_buses.gd")
const CityTraffic = preload("res://game_moscow_traffic.gd")
const Crowd = preload("res://game_moscow_crowd.gd")
const Terminal = preload("res://game_moscow_terminal.gd")
const CityMap = preload("res://game_moscow_map.gd")
const Player = preload("res://game_player.gd")
const Car = preload("res://game_car.gd")
const Apartment = preload("res://game_player_apartment.gd")
const VehicleAccess = preload("res://game_vehicle_access.gd")
const Radio = preload("res://game_radio.gd")
const Wardrobe = preload("res://game_wardrobe.gd")
const Travel = preload("res://game_intercity.gd")
const Motion = preload("res://game_motion.gd")
const Geo = preload("res://game_moscow_geography.gd")
const Courier = preload("res://game_moscow_courier.gd")
const TaxiWork = preload("res://game_moscow_taxi_work.gd")
const PERSONAL_PARKING = Vector3(-388,.108,-96)
const Weapons = preload("res://game_weapons.gd")
const Escalation = preload("res://game_escalation.gd")
const Law = preload("res://game_moscow_law.gd")
const Armory = preload("res://game_moscow_armory.gd")
const RUBLES_PER_PRICE = 6
const PHONE_TOUCH = "res://game_moscow_touch.gd"
const DAY_SECONDS = 900.0
const RETURN_TIME = 10.0
const APARTMENT_SITE = Vector3(-374,.12,-128)
const POINTS: Array[Dictionary] = [
	{"name":"Внуково","at":Terminal.SPAWN,"type":"airport"},
	{"name":"Москва-Сити","at":Vector3(-386,.19,-108),"type":"office"},
	{"name":"Старый Арбат","at":Vector3(-102,.15,38),"type":"store"},
	{"name":"Красная площадь","at":Vector3(286,.15,37),"type":"flag"},
	{"name":"Кремль · Спасская башня","at":Vector3(239,.15,79),"type":"garden"},
	{"name":"Собор Василия Блаженного","at":Vector3(305,.15,118),"type":"mosque"},
	{"name":"ГУМ","at":Vector3(344,.15,38),"type":"store"},
	{"name":"Большой театр","at":Vector3(339,.15,-52),"type":"bank"},
	{"name":"Мост Багратион","at":Vector3(-400,.25,-32),"type":"garden"},
	{"name":"Парк Горького","at":Vector3(78,.15,371),"type":"garden"},
	{"name":"Дом Пашкова","at":Vector3(-89,.15,105),"type":"office"},
	{"name":"Александровский сад","at":Geo.GARDEN+Vector3(2,.14,-65),"type":"garden"},
	{"name":"Храм Христа Спасителя","at":Geo.CATHEDRAL+Vector3(0,.17,-19),"type":"office"},
	{"name":"Патриарший мост","at":Vector3(58,.23,199),"type":"garden"},
	{"name":"Большой Москворецкий мост","at":Vector3(378,.23,195),"type":"garden"},
	{"name":"Новый Арбат","at":Vector3(-203,.10,-94),"type":"office"},
	{"name":"Квартира игрока","at":APARTMENT_SITE+Vector3(0,.05,11.3),"type":"home"},
	{"name":"Оружейный магазин","at":Armory.ENTRY,"type":"armory"},
	{"name":"Курьерская стоянка","at":Courier.DEPOT,"type":"store"},
	{"name":"Личная машина","at":PERSONAL_PARKING,"type":"personal_car"},
	{"name":"Лёгкие самолёты · КПП","at":Terminal.LIGHT_CHECKPOINT,"type":"airport"},
	{"name":"Лужники · Большая спортивная арена","at":Geo.LUZHNIKI_GATE,"type":"stadium"},
	{"name":"Исторический музей","at":Landmarks.MUSEUM+Vector3(0,.02,17.3),"type":"bank"},
	{"name":"Мавзолей","at":Landmarks.MAUSOLEUM+Vector3(8.8,.02,0),"type":"office"},
]

var layout: Node3D
var landmarks: Node3D
var metro: Node3D
var buses: Node3D
var river: Node3D
var apartment: Node3D
var traffic: Node3D
var crowd: Node3D
var map_points: Array[Dictionary] = []
var terminal: Node3D
var player: CharacterBody3D
var camera: Camera3D
var weather: Node3D
var time_text = "06:00"
var sun: DirectionalLight3D
var scene_environment: Environment
var sky: ProceduralSkyMaterial
var origin_notice: Label
var district_label: Label
var destination_label: Label
var clock_label: Label
var interaction: Label
var control_label: Label
var minimap: Control
var map: Control
var map_panel: PanelContainer
var map_list: ItemList
var flight_panel: PanelContainer
var fade: ColorRect
var touch_controls: Control
var persistence_enabled = true
var keyboard = true
var yaw = PI
var look_cooldown = 0.0
var active_car: CharacterBody3D
var personal_car: CharacterBody3D
var personal_save: Dictionary = {}
var personal_marker = -1
var courier = Courier.new()
var taxi_work: Node3D
var tracked_work = ""
var rng = RandomNumberGenerator.new()
var parked_cars: Array[CharacterBody3D] = []
var parking_origins: Dictionary[CharacterBody3D,Transform3D] = {}
var vehicle_access = VehicleAccess.new()
var radio = Radio.new()
var weapons: Node3D
var law: Node3D
var owns: Array[int] = [0,1]
var armory_panel: PanelContainer
var armory_rows: Array[Dictionary] = []
var scope_active = false
var ammo_save_pending = -1.0
var exit_capsule = CapsuleShape3D.new()
var pitch = -.20
var clock = 420.0
var time_index = 0
var hud_timer = 0.0
var notice_timer = 0.0
var selected_point = -1
var jump_queued = false
var flight_time = -1.0
var flight_destination := "fergana"
var overview = false

func _ready() -> void:
	Session.record_city(scene_file_path)
	var lan = get_node_or_null("/root/FfcLan")
	if lan!=null and lan.is_room(): persistence_enabled = false
	Session.load_preferences()
	var arrival = Travel.arrive(get_tree(),"moscow")
	if not arrival.is_empty():
		persistence_enabled = bool(arrival["persistent"])
		clock = fposmod(float(arrival["clock"]),DAY_SECONDS*2.0)
	layout = City.new()
	layout.name = "MoscowStreets"
	add_child(layout)
	layout.install()
	landmarks = Landmarks.new()
	landmarks.name = "RedSquare"
	add_child(landmarks)
	landmarks.install()
	var arena = Luzhniki.new()
	add_child(arena)
	arena.install()
	apartment = Apartment.new()
	apartment.name = "PlayerApartment"
	apartment.position = APARTMENT_SITE
	add_child(apartment)
	apartment.install()
	var armory = Armory.new()
	armory.name = "MoscowArmory"
	add_child(armory)
	armory.install()
	terminal = Terminal.new()
	terminal.name = "Vnukovo"
	add_child(terminal)
	terminal.install()
	metro = Metro.new()
	metro.name = "MoscowMetro"
	add_child(metro)
	metro.install()
	atmosphere()
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.stand_at(Terminal.SPAWN)
	restore_wardrobe()
	weapons = Weapons.new()
	weapons.name = "Weapons"
	add_child(weapons)
	weapons.assemble(player)
	weapons.ammo_changed.connect(func(): ammo_save_pending = .60)
	weapons.headshot_landed.connect(func(): show_notice("Попадание в голову"))
	weapons.empty_magazine.connect(func(): show_notice("Боеприпасы закончились · оружейный магазин"))
	camera = Camera3D.new()
	camera.fov = 65
	camera.near = .13
	camera.far = 2100
	add_child(camera)
	camera.make_current()
	weather = Weather.new()
	weather.name = "MoscowWeather"
	add_child(weather)
	weather.install(camera,true)
	buses = BusSystem.new()
	buses.name = "MoscowElectricBuses"
	add_child(buses)
	buses.install(self)
	traffic = CityTraffic.new()
	traffic.name = "MoscowTraffic"
	add_child(traffic)
	traffic.install(self)
	buses.signals = traffic.signals
	river = RiverSystem.new()
	river.name = "MoscowRiverService"
	add_child(river)
	river.install()
	add_child(radio)
	restore_city_progress(arrival.is_empty())
	exit_capsule.height = 1.76
	exit_capsule.radius = .32
	install_parked_cars()
	crowd = Crowd.new()
	crowd.name = "MoscowPedestrians"
	add_child(crowd)
	crowd.install(self)
	law = Law.new()
	law.name = "MoscowPursuit"
	add_child(law)
	law.install(self,crowd)
	rng.randomize()
	taxi_work = TaxiWork.new()
	taxi_work.name = "MoscowTaxiWork"
	taxi_work.game = self
	add_child(taxi_work)
	weapons.used_weapon.connect(law.report)
	map_points.assign(POINTS)
	personal_marker = map_points.find_custom(func(point): return point["type"]=="personal_car")
	map_points.append_array(metro.markers())
	map_points.append_array(buses.map_points())
	map_points.append_array(river.map_points())
	var want_touch = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch-preview")
	make_interface(want_touch)
	if want_touch and ResourceLoader.exists(PHONE_TOUCH):
		var layer = CanvasLayer.new()
		layer.layer = 7
		add_child(layer)
		touch_controls = load(PHONE_TOUCH).new()
		touch_controls.game = self
		layer.add_child(touch_controls)
		touch_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		keyboard = false
	settings = Settings.mount(self)
	sync_mouse()
	update_lighting()
	follow_player()
	family = Family.new()
	add_child(family)
	family.install(self)
	story = Story.new()
	add_child(story)
	story.install(self,"moscow")
	football = preload("res://game_football_sites.gd").mount(self)
	aviation = preload("res://game_aviation.gd").mount(self)
	if lan!=null and lan.is_room(): lan.register_city(self)
	if not arrival.is_empty(): show_notice("Внуково · Прибытие в Москву")
	RenderBudget.mount(self,sun)
	DayCycle.mount(self)
	if arrival.is_empty():
		preload("res://game_resume.gd").restore(self)
		follow_player()
	update_hud()

func restore_wardrobe() -> void:
	if not persistence_enabled: return
	var save = ConfigFile.new()
	if save.load(Session.progress_path())!=OK: return
	var owned: Array = []
	var worn: Array[int] = []
	Wardrobe.restore(save,owned,worn)
	player.set_body_profile(bool(save.get_value("wardrobe","feminine_hero",false)))
	player.avatar.dress(worn)

func restore_city_progress(from_menu: bool) -> void:
	if not persistence_enabled: return
	var save = ConfigFile.new()
	save.load(Session.progress_path())
	var vehicle = save.get_value("moscow","personal_car",{})
	if vehicle is Dictionary: personal_save = vehicle
	courier.deliveries = maxi(0,int(save.get_value("moscow","deliveries",0)))
	courier.carrying = bool(save.get_value("moscow","carrying",false))
	if courier.carrying: tracked_work = "courier"
	weather.set_elapsed(float(save.get_value("moscow","weather_elapsed",Weather.MOSCOW_START)),true)
	terminal.light_airfield.security.cleared = bool(save.get_value("airfield","moscow_permit",false))
	rubles = maxi(0,int(save.get_value("moscow","rubles",STARTING_RUBLES)))
	weapons.restore_inventory(save,owns)
	radio.tune(int(save.get_value("moscow","radio_station",0)))
	if not from_menu or Session.active_career.is_empty(): return
	var position = save.get_value("moscow","position",POINTS[1]["at"])
	if position is Vector3 and position.is_finite() and Geo.AREA.has_point(Vector2(position.x,position.z)) and position.y>=-.3:
		player.stand_at(position)
		safe_position = position
		yaw = float(save.get_value("moscow","yaw",PI))
		safe_yaw = yaw
	clock = fposmod(float(save.get_value("moscow","clock",clock)),DAY_SECONDS*2.0)

func save_progress() -> void:
	ammo_save_pending = -1.0
	if not persistence_enabled or player==null: return
	var save = ConfigFile.new()
	save.load(Session.progress_path())
	save.set_value("moscow","position",safe_position)
	save.set_value("moscow","yaw",safe_yaw)
	save.set_value("moscow","clock",clock)
	save.set_value("moscow","radio_station",radio.station)
	if is_instance_valid(personal_car):
		var car_at: Vector3 = personal_car.global_position
		if car_at.y>=-.12 and car_at.y<=6.0 and Geo.AREA.has_point(Vector2(car_at.x,car_at.z)):
			personal_save["position"] = car_at
			personal_save["heading"] = personal_car.rotation.y
		personal_save["fuel"] = personal_car.fuel
		personal_save["durability"] = personal_car.durability
		save.set_value("moscow","personal_car",personal_save)
	save.set_value("moscow","deliveries",courier.deliveries)
	save.set_value("moscow","carrying",courier.carrying)
	weapons.save_inventory(save,owns)
	if family!=null: family.write_to(save)
	save.set_value("moscow","weather_elapsed",weather.elapsed)
	save.set_value("airfield","moscow_permit",terminal.light_airfield.security.cleared)
	save.set_value("moscow","rubles",rubles)
	save.save(Session.progress_path())

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_APPLICATION_PAUSED]: save_progress()

func open_pause() -> void:
	if settings!=null: settings.open()

func atmosphere() -> void:
	sky = ProceduralSkyMaterial.new()
	sky.sky_curve = .17
	sky.sun_angle_max = 18
	sky.ground_bottom_color = Color("8b9594")
	var canvas = Sky.new()
	canvas.sky_material = sky
	scene_environment = Environment.new()
	scene_environment.background_mode = Environment.BG_SKY
	scene_environment.sky = canvas
	scene_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	scene_environment.ambient_light_color = Color("cee0e8")
	scene_environment.ambient_light_sky_contribution = .0
	scene_environment.fog_enabled = true
	scene_environment.fog_density = .00042
	scene_environment.fog_aerial_perspective = .22
	var atmosphere_node = WorldEnvironment.new()
	atmosphere_node.environment = scene_environment
	add_child(atmosphere_node)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees.y = 40
	sun.light_color = Color("ffe4c6")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 122
	sun.shadow_bias = .31
	sun.shadow_normal_bias = 1.3
	add_child(sun)

func update_lighting() -> void:
	time_index = 2 if clock>=DAY_SECONDS else (1 if clock>DAY_SECONDS-70.0 else 0)
	var dawn = smoothstep(0,57,clock)
	var dusk = smoothstep(DAY_SECONDS-70,DAY_SECONDS,clock)
	var light = DayCycle.daylight(clock)
	var cycle = get_node_or_null("DayCycle")
	if cycle!=null: cycle.apply_lighting()
	layout.set_snow_cover(weather.snow_cover)
	var minutes = posmod(360+floori(clock*.8),1440)
	landmarks.update_appearance(smoothstep(.28,.83,1.0-light),weather.snow_cover,minutes)
	time_text = "%02d:%02d" % [minutes/60,minutes%60]
	clock_label.text = "%s · %s · %s" % [DayCycle.phase_name(clock),time_text,weather.label()]

func make_interface(want_touch: bool) -> void:
	hud = Hud.new()
	if hud.get("mobile_layout")!=null: hud.set("mobile_layout",want_touch)
	add_child(hud)
	add_child(outcome)
	var screen: Control = hud.minimap.get_parent()
	hud.minimap.hide()
	hud.pursuit.show()
	clock_label = hud.clock
	district_label = hud.objective
	destination_label = make_text(district_label.get_parent(),"",15,Color("f7ce86"))
	destination_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	origin_notice = hud.toast
	interaction = hud.interaction
	control_label = hud.controls
	minimap = CityMap.new()
	minimap.points = map_points
	place(minimap,screen,Control.PRESET_BOTTOM_LEFT,Rect2(24,-268,201,176))

	var phone_map = CityMap.new()
	phone_map.overview = true
	phone_map.points = map_points
	var phone_points: Array[Dictionary] = []
	for i in map_points.size():
		var point = map_points[i]
		phone_points.append({"id":str(i),"name":point["name"],"position":point["at"],"detail":point["name"]})
	hud.phone.use_local_map(phone_map,phone_points,phone_routes(),{"bus":buses.map_routes(),"river":river.map_routes()})
	hud.phone.route_requested.connect(func(id):
		select_destination(int(id) if id.is_valid_int() else -1)
		set_phone_open(false))
	hud.phone.courier_requested.connect(func():
		track_work("courier")
		set_phone_open(false))
	hud.phone.driver_requested.connect(func():
		taxi_work.toggle()
		set_phone_open(false))
	hud.phone.close_requested.connect(func(): set_phone_open(false))

	var map_box = make_panel(screen,Control.PRESET_CENTER,Rect2(-397,-273,794,546))
	map_panel = map_box.get_parent()
	var map_top = HBoxContainer.new()
	map_box.add_child(map_top)
	var headline_map = make_text(map_top,"Москва",25,Color("ffe0a7"))
	headline_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	make_button(map_top,"Закрыть").pressed.connect(func(): set_map(false))
	var map_parts = HBoxContainer.new()
	map_parts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_parts.add_theme_constant_override("separation",14)
	map_box.add_child(map_parts)
	map = CityMap.new()
	map.overview = true
	map.points = map_points
	map.custom_minimum_size = Vector2(491,430)
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_parts.add_child(map)
	map.point_selected.connect(select_destination)
	map_list = ItemList.new()
	map_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_list.custom_minimum_size.x = 236
	map_list.add_theme_constant_override("v_separation",12)
	map_list.add_theme_font_size_override("font_size",15)
	map_parts.add_child(map_list)
	for point in POINTS: map_list.add_item(point["name"])
	map_list.item_selected.connect(select_destination)
	var map_row = HBoxContainer.new()
	map_box.add_child(map_row)
	map_row.alignment = BoxContainer.ALIGNMENT_END
	make_button(map_row,"Снять метку").pressed.connect(func(): select_destination(-1))
	map_panel.hide()

	var flight = make_panel(screen,Control.PRESET_CENTER,Rect2(-232,-106,464,0))
	flight_panel = flight.get_parent()
	make_text(flight,"Внуково · Вылеты",25,Color("ffdda2"))
	var departure = make_button(flight,"1    Фергана · Посадка")
	departure.pressed.connect(begin_return)
	make_button(flight,"2    Шанхай · Пудун").pressed.connect(begin_return.bind("shanghai"))
	make_button(flight,"Закрыть").pressed.connect(func(): set_flight_menu(false))
	flight_panel.hide()

	build_armory_panel(screen,want_touch)

	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(fade,screen,Control.PRESET_FULL_RECT,Rect2())
	fade.hide()

func phone_routes() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	for line in Geo.METRO_LINES:
		var stations: Array[Dictionary] = []
		for stop in line["stops"]:
			var index = map_points.find_custom(func(point): return point["name"]=="Метро · "+str(stop[0]))
			stations.append({"id":str(index),"name":stop[0]})
		results.append({"name":str(line["number"])+" · "+str(line["name"]),"number":line["number"],"type":"metro","stops":stations,
			"note":"Вход в метро · %d ₽" % Metro.FARE})
	for route in buses.routes:
		var stops: Array[Dictionary] = []
		for stop in route["stops"]:
			var index = map_points.find_custom(func(point): return point["name"]==str(route["name"])+" · "+str(stop["title"]))
			stops.append({"id":str(index),"name":stop["title"]})
		results.append({"name":str(route["name"])+" · Электробус","number":route["name"],"type":"bus","stops":stops})
	for route in river.routes:
		var piers: Array[Dictionary] = []
		for pier in route["stops"]:
			var name = str(river.docks[pier]["name"])
			var index = map_points.find_custom(func(point): return point["name"]=="Причал · "+name)
			piers.append({"id":str(index),"name":name})
		var seconds = roundi(float(route["cycle"]))
		results.append({"name":str(route["id"])+" · "+str(route["name"]),"number":route["id"],"type":"river","stops":piers,
			"note":"Полный оборот рейса · %d мин %02d с" % [seconds/60,seconds%60]})
	return results

func make_panel(parent: Control,anchor: int,rect: Rect2) -> VBoxContainer:
	var panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	place(panel,parent,anchor,rect)
	var theme = StyleBoxFlat.new()
	theme.bg_color = Color(.036,.075,.116,.96)
	theme.set_corner_radius_all(12)
	theme.set_border_width_all(1)
	theme.border_color = Color("46616f")
	theme.content_margin_left = 16
	theme.content_margin_top = 12
	theme.content_margin_right = 16
	theme.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel",theme)
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation",7)
	panel.add_child(stack)
	return stack

func place(node: Control,parent: Control,anchor: int,rect: Rect2) -> void:
	parent.add_child(node)
	node.set_anchors_and_offsets_preset(anchor)
	node.offset_left = rect.position.x
	node.offset_top = rect.position.y
	node.offset_right = rect.end.x
	node.offset_bottom = rect.end.y

func make_text(parent: Control,value: String,point: int,ink: Color) -> Label:
	var label = Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",point)
	label.add_theme_color_override("font_color",ink)
	parent.add_child(label)
	return label

func make_button(parent: Control,value: String) -> Button:
	var button = Button.new()
	button.text = value
	button.custom_minimum_size.y = 39
	button.add_theme_font_size_override("font_size",16)
	parent.add_child(button)
	return button

func _input(event: InputEvent) -> void:
	if football!=null and football.consume_input(event): return
	if first_person!=null and first_person.consume_input(event): return
	if tank_controls!=null and tank_controls.consume_input(event): return
	if professions!=null and professions.consume_input(event): return
	if aviation!=null and aviation.consume_input(event): return
	if story!=null and story.consume_input(event): return
	if family!=null and family.switching>=0: return
	if camera==null: return
	if outcome.visible:
		get_viewport().set_input_as_handled()
		return
	if touch_controls!=null and touch_controls.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if phone_open and code!=KEY_ESCAPE:
			var focus=get_viewport().gui_get_focus_owner()
			if focus!=null and hud.phone.is_ancestor_of(focus): return
		if code==KEY_F10 or (code==KEY_ESCAPE and not phone_open and not map_panel.visible and not flight_panel.visible and not armory_panel.visible):
			open_pause()
			get_viewport().set_input_as_handled()
		elif handle_key(Session.command(code)): get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and keyboard and event.button_index==MOUSE_BUTTON_LEFT:
		if weapon_usable():
			weapons.set_trigger(event.pressed)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and keyboard and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		look(event.screen_relative,.0031)

func touch_key(code: Key, _shift: bool = false) -> void:
	handle_key(code)

func touch_look(motion: Vector2) -> void:
	if first_person!=null and first_person.car_look(motion):return
	look(motion,.0042)

func handle_key(code: Key) -> bool:
	if story!=null and story.handle_key(code): return true
	if outcome.visible: return true
	if flight_time>=0 or vehicle_access.active or apartment.travelling: return true
	if terminal.light_airfield.piloted!=null:
		if code==KEY_E: terminal.light_airfield.exit_plane(self)
		return true
	if armory_panel.visible:
		if code in [KEY_F,KEY_ESCAPE]: set_armory_open(false)
		elif code>=KEY_2 and code<=KEY_9: buy_equipment(code-KEY_1,Session.held(KEY_SHIFT))
		return true
	if code==KEY_UP and not map_panel.visible and not flight_panel.visible:
		set_phone_open(not phone_open)
		return true
	if phone_open:
		if code==KEY_ESCAPE: set_phone_open(false)
		elif code==KEY_ENTER and hud.phone.current_page=="jobs":
			track_work("courier")
			set_phone_open(false)
		elif code==KEY_ENTER and not hud.phone.selected_place.is_empty():
			hud.phone.route_requested.emit(hud.phone.selected_place)
		return true
	if active_car!=null and not map_panel.visible and code in [KEY_M,KEY_R]:
		radio.tune(radio.next_station() if code==KEY_M else radio.power_station())
		show_notice(radio.station_name())
		return true
	if code==KEY_M:
		if not flight_panel.visible: set_map(not map_panel.visible)
		return true
	if code==KEY_ESCAPE:
		if map_panel.visible: set_map(false)
		elif flight_panel.visible: set_flight_menu(false)
		else: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		return true
	if map_panel.visible: return false
	if flight_panel.visible:
		if code in [KEY_1,KEY_ENTER,KEY_KP_ENTER]: begin_return()
		elif code==KEY_2: begin_return("shanghai")
		elif code==KEY_F: set_flight_menu(false)
		return true
	if code>=KEY_1 and code<=KEY_9 and not overview and active_car==null and not riding_transport():
		equip_weapon(code-KEY_1)
		return true
	match code:
		KEY_F: interact()
		KEY_E:
			if riding_transport(): interact()
			elif not overview and (active_car!=null or not terminal.light_airfield.enter(self)): use_car()
		KEY_SPACE: jump_queued = active_car==null
		KEY_R:
			if weapon_usable(): weapons.begin_reload()
		KEY_X: weapons.select_slot(-1)
		KEY_TAB: family.request_switch()
		KEY_F6: set_overview(not overview)
		_: return false
	return true

func look(motion: Vector2,scale_factor: float) -> void:
	if outcome.visible: return
	if phone_open or map_panel.visible or flight_panel.visible or armory_panel.visible or flight_time>=0 or vehicle_access.active or apartment.travelling: return
	if touch_controls!=null and touch_controls.editor_open: return
	scale_factor *= Session.camera_sensitivity/100.0
	if tank_controls!=null: scale_factor*=tank_controls.look_scale()
	yaw = wrapf(yaw-motion.x*scale_factor,-PI,PI)
	pitch = clampf(pitch-motion.y*scale_factor*.903,-1.35 if first_person!=null and first_person.enabled else -1.09,1.30 if first_person!=null and first_person.enabled else (1.11 if overview else .48))
	look_cooldown = 1.4

func _physics_process(delta: float) -> void:
	if football!=null and football.advance(delta): return
	if professions!=null and professions.advance(delta): return
	if aviation!=null and aviation.advance(delta): return
	if family!=null and family.advance(delta): return
	if story!=null and story.advance(delta): return
	if outcome.advance(delta): return
	if player.health<=0:
		recover_at_terminal()
		return
	# Clock is advanced by the shared real-time DayCycle.
	weather.advance(delta)
	terminal.light_airfield.tick(delta,controlled_position(),flight_time>=0)
	if flight_time>=0:
		advance_return(delta)
		return
	terminal.light_airfield.security.tick(delta,self,terminal.light_airfield.piloted!=null)
	if outcome.visible: return
	if active_car==null and not overview: metro.tick(delta,player,charge_metro_ticket)
	buses.tick(delta,player)
	river.tick(delta,player,camera.global_position)
	if terminal.light_airfield.piloted!=null:
		terminal.light_airfield.control_inputs(delta,self,camera,touch_controls)
		law.tick(delta)
		notice_timer = maxf(0,notice_timer-delta)
		hud_timer -= delta
		if hud_timer<=0:
			hud_timer = .10
			update_lighting()
			update_hud()
		return
	if apartment.animate_ride(delta,self,camera): return
	traffic.tick(delta)
	crowd.tick(delta,player)
	if armory_panel.visible and (not at_armory() or law.level>0): set_armory_open(false)
	var direction = Vector2(
		float(Session.held(KEY_D))-float(Session.held(KEY_A)),
		float(Session.held(KEY_S))-float(Session.held(KEY_W)))
	var sprint = Session.held(KEY_SHIFT)
	var gas = -direction.y
	var handbrake = Session.held(KEY_SPACE)
	if touch_controls!=null:
		direction += touch_controls.axis
		sprint = sprint or touch_controls.run
		gas += touch_controls.throttle() if active_car!=null else 0.0
		handbrake = handbrake or touch_controls.held("brake")
	direction = direction.limit_length()
	if hud.phone.device.walk_camera(): direction = (direction+hud.phone.device.camera_stick.axis).limit_length()
	var blocked = (phone_open and not hud.phone.device.walk_camera()) or map_panel.visible or flight_panel.visible or armory_panel.visible or (touch_controls!=null and (touch_controls.editor_open or touch_controls.gear))
	if blocked:
		direction = Vector2.ZERO
		gas = 0.0
		handbrake = false
	if overview:
		var altitude = float(Session.held(KEY_SPACE))-float(Input.is_physical_key_pressed(KEY_CTRL))
		if touch_controls!=null:
			altitude += float(touch_controls.held("up"))-float(touch_controls.held("down"))
		camera.global_position += (Basis(Vector3.UP,yaw)*Vector3(direction.x,0.0 if blocked else altitude,direction.y))*delta*48
		camera.rotation = Vector3(pitch,yaw,0)
	elif active_car!=null:
		if active_car.global_position.y<-.17: restore_car_on_road(active_car)
		if vehicle_access.active:
			advance_vehicle_access(delta)
		else:
			active_car.drive(delta,clampf(gas,-1,1),direction.x,handbrake,time_index==2,true,false,touch_controls.service_brake() if touch_controls!=null else 0.0)
			look_cooldown = maxf(0.0,look_cooldown-delta)
			if look_cooldown==0 and active_car.speed>3.0:
				yaw = lerp_angle(yaw,active_car.rotation.y,minf(delta*2.45,1.0))
			if active_car.global_position.y<-9.0:
				recover_at_terminal()
	elif not riding_transport():
		player.move_player(delta,Basis(Vector3.UP,yaw)*Vector3(direction.x,0,direction.y),sprint,jump_queued and not blocked)
		var fall_limit = float(metro.active_line.line["depth"])-7.0 if metro.active_line!=null else -21.0
		if player.global_position.y < fall_limit or player.health<=0:
			recover_at_terminal()
			if outcome.visible: return
		elif player.is_on_floor() and player.global_position.y>=-.2 and Geo.AREA.has_point(Vector2(player.global_position.x,player.global_position.z)):
			safe_position = player.global_position
			safe_yaw = yaw
	law.tick(delta)
	taxi_work.tick(delta)
	update_weapons(delta)
	if ammo_save_pending>=0:
		ammo_save_pending -= delta
		if ammo_save_pending<=0: save_progress()
	radio.sync(active_car!=null and not vehicle_access.active)
	jump_queued = false
	notice_timer = maxf(0,notice_timer-delta)
	hud_timer -= delta
	if hud_timer<=0:
		hud_timer = .15
		update_lighting()
		update_hud()

func riding_transport() -> bool:
	return metro.riding or buses.riding or river.riding

func follow_player() -> void:
	if tank_controls!=null and tank_controls.apply_view(): return
	if scope_active:
		camera.global_position = player.global_position+Vector3.UP*1.60
		camera.rotation = Vector3(pitch+weapons.recoil,yaw,0)
		return
	if first_person!=null and first_person.view(Vector3(pitch+weapons.recoil,yaw,0)): return
	if metro.riding:
		camera.global_position = player.global_position+Vector3.UP*1.50
		camera.rotation = Vector3(pitch,yaw,0)
		return
	if aim_camera.blend>0 and active_car==null and not riding_transport() and not overview:
		aim_camera.apply(camera,player,Vector3(pitch+weapons.recoil,yaw,0))
		return
	var inside = metro.active_line!=null or metro.on_entry_stairs(player.global_position)
	var pivot = controlled_position()+Vector3.UP*(1.24 if active_car!=null else (1.28 if inside else 1.46))
	if river.riding:
		pivot = river.riding_vessel.visual.global_position+Vector3.UP*2.8
	elif buses.riding and is_instance_valid(buses.riding_bus):
		pivot = buses.riding_bus.global_position+Vector3.UP*2.9
	var direction = Basis.from_euler(Vector3(pitch,yaw,0))*Vector3.BACK
	var distance = 16.8 if river.riding else (10.5 if buses.riding else (7.5 if active_car!=null else (3.2 if inside else 5.0)))
	if active_car!=null and tank_controls!=null:distance=tank_controls.camera_distance(distance)
	if vehicle_access.active:
		pivot = (player.global_position+Vector3.UP*1.46).lerp(pivot,vehicle_access.seat_blend)
		distance = lerpf(5.0,7.5,vehicle_access.seat_blend)
	var target = pivot+direction*distance
	var hit = ray(pivot,target)
	if not hit.is_empty(): target = pivot+direction*maxf(.14,pivot.distance_to(hit.position)-.20)
	camera.global_position = target
	camera.look_at(pivot)

func set_overview(enabled: bool) -> void:
	if active_car!=null or riding_transport() or player.global_position.y<-5: return
	overview = enabled
	if enabled:
		camera.global_position = player.global_position+Vector3(0,25,23)
		pitch = -.60
	else:
		pitch = -.20
		follow_player()
	update_hud()

func sync_mouse() -> void:
	if get_viewport()!=get_tree().root: return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if keyboard and not phone_open and not map_panel.visible and not flight_panel.visible and not armory_panel.visible else Input.MOUSE_MODE_VISIBLE

func set_phone_open(open: bool) -> void:
	if phone_open==open or (open and overview): return
	weapons.release_trigger()
	phone_open = open
	player.phone_in_use = open and player.active
	hud.phone.present(open)
	if not open: hud.phone.place_picker.get_popup().hide()
	sync_mouse()
	update_hud()

func set_map(open: bool) -> void:
	weapons.release_trigger()
	map_panel.visible = open
	sync_mouse()
	if open: update_hud()

func select_destination(index: int) -> void:
	if index<-1 or index>=map_points.size(): return
	selected_point = index
	if index>=0 and index<map_list.item_count: map_list.select(index)
	else: map_list.deselect_all()
	update_hud()

func track_work(kind: String) -> void:
	tracked_work = kind
	select_destination(-1)

func work_destination() -> Dictionary:
	if tracked_work=="taxi": return taxi_work.destination()
	if tracked_work=="courier": return courier.destination()
	return {}

func update_personal_marker() -> void:
	if not is_instance_valid(personal_car) or personal_marker<0: return
	var at: Vector3 = personal_car.global_position
	var pin = map_points[personal_marker].duplicate()
	pin["at"] = at
	map_points[personal_marker] = pin
	hud.phone.local_points[personal_marker]["position"] = at

func show_notice(message: String) -> void:
	origin_notice.text = message
	notice_timer = 3.55

func update_hud() -> void:
	origin_notice.visible = notice_timer>0
	hud.cash.text = "∞ ₽" if Session.world_rules().unlimited_money else "%s ₽" % rubles
	hud.pursuit.text = Escalation.stars(law.level,law.hidden_for>1.0)
	if law.arrest_for>0.0: hud.pursuit.text = "Задержание   %d%%" % roundi(law.arrest_for/Law.ARREST_TIME*100.0)
	update_weapon_hud()
	hud.health.text = "ОЗ   %d / %d" % [player.health,player.MAX_HEALTH]
	hud.health_bar.value = player.health
	hud.vehicle_health.visible = active_car!=null
	hud.fuel.visible = active_car!=null
	if active_car!=null:
		hud.vehicle_health.text = "МАШИНА   %d%%" % roundi(active_car.durability*100.0/active_car.durability_limit())
		hud.fuel.text = "БЕНЗИН   %.1f л" % active_car.fuel
	update_personal_marker()
	var at = controlled_position()
	var station: String = metro.current_station_name(at)
	if river.riding:
		district_label.text = "Электросудно · "+str(river.riding_vessel.route["id"])
	elif buses.riding:
		district_label.text = "Электробус"
	elif metro.riding:
		district_label.text = "Метро · В пути"
	elif not station.is_empty():
		district_label.text = "Метро · "+station
	elif Geo.LUZHNIKI_SITE.has_point(Vector2(at.x,at.z)):
		district_label.text = "Лужники"
	elif Geo.SOUTHWEST.has_point(Vector2(at.x,at.z)):
		district_label.text = "Внуково"
	elif at.x<-262 and at.z<80:
		district_label.text = "Пресненский район"
	elif at.x>112 and at.z<194:
		district_label.text = "Исторический центр"
	elif at.z>Geo.banks(at.x).y:
		district_label.text = "Южная набережная"
	else:
		district_label.text = "Арбат"
	var job = work_destination()
	var target: Dictionary = map_points[selected_point] if selected_point>=0 else job
	destination_label.visible = not target.is_empty()
	if destination_label.visible:
		var point: Vector3 = target["at"] if selected_point>=0 else target["position"]
		var offset: Vector3 = (point-at)*Vector3(1,0,1)
		destination_label.text = "%s   ·   %d м" % [target["name"],roundi(offset.length())]
	var heading = -Basis(Vector3.UP,yaw).z
	for chart in [minimap,map,hud.phone.chart]:
		if not chart.is_visible_in_tree(): continue
		chart.work_goal = job.get("position",Vector3.INF)
		chart.view_camera = camera
		chart.update_marker(at,heading,selected_point)
	if phone_open:
		hud.phone.update_transport_marker(at,heading,selected_point)
		hud.phone.refresh(time_text,courier.job()[0],courier.job()[2],courier.carrying,selected_point>=0,
			weather.label(),weather.forecast(),taxi_work.status(),true)
	interaction.text = ""
	if not overview and not phone_open and not map_panel.visible and not flight_panel.visible and not armory_panel.visible:
		var action: String = river.prompt(at) if river.riding else (buses.prompt(at) if buses.riding else metro.prompt(at))
		if action.is_empty() and not riding_transport():
			action = apartment.prompt(at)
			if action.is_empty():
				action = "F   Оружейный магазин" if at_armory() else ("F   Вылеты из Внуково" if at.distance_to(Terminal.COUNTER)<4.0 else river.prompt(at))
			if action.is_empty(): action = buses.prompt(at)
		if active_car!=null:
			action = ("E   Выйти    ·    " if keyboard else "")+"%d км/ч" % roundi(absf(active_car.speed)*3.6)
			if active_car.drifting: action += "   ·   ДРИФТ %.0f м" % active_car.drift_distance
		elif action.is_empty() and not riding_transport():
			if traffic.nearby_takeover(player.global_position)!=null:
				action = "E   Захватить машину" if keyboard else "Захватить машину"
			elif nearby_car()!=null:
				action = ("E   " if keyboard else "")+("Личная машина" if nearby_car()==personal_car else "Сесть за руль")
		var work_action: String = taxi_work.prompt()
		if work_action.is_empty(): work_action = courier.prompt(at,active_car!=null)
		if not work_action.is_empty() and not riding_transport() and player.global_position.y>-.4:
			action = work_action
		if vehicle_access.driver!=null: action = "Захват машины"
		if action.begins_with("F "):
			action = Session.key_name(KEY_F)+action.substr(1) if keyboard else action.substr(1).strip_edges()
		elif action.begins_with("E "):
			action = Session.key_name(KEY_E)+action.substr(1)
		interaction.text = action
	if terminal.light_airfield.piloted!=null:
		interaction.text = terminal.light_airfield.status(keyboard,Session.key_name(KEY_E))
		district_label.text = "Свободный полёт"
	elif not overview and not phone_open and not map_panel.visible and not flight_panel.visible and not armory_panel.visible:
		var security_hint: String = terminal.light_airfield.security.prompt(self)
		if not security_hint.is_empty():
			interaction.text = (Session.key_name(KEY_F) if keyboard else "")+security_hint.substr(1) if security_hint.begins_with("F ") else security_hint
		elif interaction.text.is_empty() and player.active and terminal.light_airfield.nearby(player.global_position)!=null:
			interaction.text = ((Session.key_name(KEY_E)+"   " if keyboard else "")+"Сесть за штурвал") if terminal.light_airfield.security.has_access(self) else "Доступ к самолётам через КПП"
	control_label.visible = keyboard
	var movement = "/".join(PackedStringArray([Session.key_name(KEY_W),Session.key_name(KEY_A),Session.key_name(KEY_S),Session.key_name(KEY_D)]))
	if terminal.light_airfield.piloted!=null:
		control_label.text = terminal.light_airfield.CONTROLS
	elif overview:
		control_label.text = "%s   Камера    ·    F6   К герою    ·    Esc   Настройки" % movement
	elif active_car!=null:
		control_label.text = "%s   Руль и педали   ·   %s   Ускорение   ·   %s   Ручник   ·   ↑   Телефон   ·   Esc   Настройки" % [movement,Session.key_name(KEY_SHIFT),Session.key_name(KEY_SPACE)]
	elif weapons.selected>=0 and not riding_transport():
		control_label.text = "%s   Ходьба    ·    ЛКМ   Огонь    ·    ПКМ   Прицел    ·    1–9   Оружие    ·    %s   Перезарядка    ·    %s   Убрать" % [movement,Session.key_name(KEY_R),Session.key_name(KEY_X)]
	else:
		control_label.text = "%s   Ходьба    ·    %s   Бег    ·    %s   Прыжок    ·    ↑   Телефон    ·    Esc   Настройки" % [movement,Session.key_name(KEY_SHIFT),Session.key_name(KEY_SPACE)]

func weapon_usable() -> bool:
	return player.active and active_car==null and not riding_transport() and not phone_open and not overview and not map_panel.visible and not flight_panel.visible and not armory_panel.visible and flight_time<0 and not vehicle_access.active and not apartment.travelling and player.phone_phase<=.01 and (not keyboard or Input.mouse_mode==Input.MOUSE_MODE_CAPTURED)

func update_weapons(delta: float) -> void:
	var usable = weapon_usable() and (touch_controls==null or not (touch_controls.editor_open or touch_controls.gear))
	var aiming = touch_controls.aim if touch_controls!=null else Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	scope_active = usable and aiming and weapons.selected==Weapons.SNIPER_SLOT
	player.avatar.visible = not scope_active and not (first_person!=null and first_person.active())
	if not overview: follow_player()
	weapons.tick(delta,camera,usable,aiming)
	aim_camera.advance(delta,weapons.aimed and not scope_active and weapons.selected!=Weapons.GRENADE_SLOT)
	hud.scope.visible = scope_active
	camera.fov = lerpf(camera.fov,20.0 if scope_active else lerpf(65.0,50.0,aim_camera.blend),minf(1.0,delta*10.0))
	if scope_active: weapons.mount.hide()
	hud.sight.visible = usable and not scope_active and weapons.selected>0
	hud.sight.text = "×" if weapons.hit_flash>0 else "+"

func update_weapon_hud() -> void:
	var slot: int = weapons.selected
	hud.equipment.visible = slot>=0 and active_car==null and not riding_transport()
	if not hud.equipment.visible: return
	var ammo = ""
	if slot==Weapons.GRENADE_SLOT:
		ammo = "   ·   %d шт." % weapons.reserves[slot]
	elif slot>0:
		ammo = "   ·   %d / %d" % [weapons.rounds[slot],weapons.reserves[slot]]
		if weapons.reload_left>0: ammo = "   ·   Перезарядка"
	hud.equipment.text = Weapons.ITEMS[slot]["name"]+ammo

func equip_weapon(slot: int) -> bool:
	if not owns.has(slot):
		show_notice("Доступно в оружейном магазине")
		return false
	if not weapons.select_slot(slot):
		show_notice("Оружие сейчас недоступно")
		return false
	update_weapon_hud()
	return true

func at_armory() -> bool:
	return active_car==null and player.active and player.global_position.distance_squared_to(Armory.ENTRY)<3.1*3.1

func build_armory_panel(screen: Control,want_touch: bool) -> void:
	var stack = make_panel(screen,Control.PRESET_CENTER,Rect2(-257,-225,514,0))
	armory_panel = stack.get_parent()
	make_text(stack,"Оружейный магазин",22,Color("ffe0a7"))
	for slot in range(1,Weapons.ITEMS.size()):
		var row = HBoxContainer.new()
		stack.add_child(row)
		var item = make_text(row,"%d  %s" % [slot+1,Weapons.ITEMS[slot]["name"]],15,Color("dce6e9"))
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var purchase = make_button(row,"")
		purchase.custom_minimum_size = Vector2(101,33)
		purchase.pressed.connect(buy_equipment.bind(slot,false))
		var ammo_button = make_button(row,"")
		ammo_button.custom_minimum_size = Vector2(127,33)
		ammo_button.pressed.connect(buy_equipment.bind(slot,true))
		armory_rows.append({"buy":purchase,"ammo":ammo_button})
	if not want_touch:
		make_text(stack,"2–9 — купить    ·    Shift + 2–9 — боеприпасы",13,Color("bacecf"))
	make_button(stack,"Закрыть").pressed.connect(set_armory_open.bind(false))
	armory_panel.hide()

func refresh_armory() -> void:
	for slot in range(1,Weapons.ITEMS.size()):
		var row = armory_rows[slot-1]
		var grenade = slot==Weapons.GRENADE_SLOT
		var owned = owns.has(slot)
		row["buy"].visible = not grenade
		row["buy"].disabled = owned
		row["buy"].text = "Куплено" if owned else "%d ₽" % (Weapons.PRICES[slot]*RUBLES_PER_PRICE)
		row["ammo"].text = "×%d  ·  %d ₽" % [Weapons.AMMO_PACKS[slot],Weapons.AMMO_PRICES[slot]*RUBLES_PER_PRICE]
		row["ammo"].disabled = not owned and not grenade

func set_armory_open(open: bool) -> void:
	if open and (not at_armory() or law.level>0): return
	armory_panel.visible = open
	weapons.release_trigger()
	if open: refresh_armory()
	sync_mouse()
	update_hud()

func buy_equipment(slot: int,ammunition: bool) -> void:
	if not armory_panel.visible or not at_armory() or law.level>0 or slot<1 or slot>=Weapons.ITEMS.size(): return
	var grenade = slot==Weapons.GRENADE_SLOT
	var owned = owns.has(slot)
	if not grenade and owned!=ammunition:
		show_notice("Сначала купи оружие" if ammunition else "Это оружие уже у тебя")
		return
	var price: int = (Weapons.AMMO_PRICES[slot] if ammunition or grenade else Weapons.PRICES[slot])*RUBLES_PER_PRICE
	if not Session.can_pay(rubles,price):
		show_notice("Не хватает рублей")
		return
	if not weapons.preload_equipment(slot):
		show_notice("Товар сейчас недоступен")
		return
	rubles = Session.charge(rubles,price)
	if ammunition or grenade:
		weapons.reserves[slot] = mini(9999,weapons.reserves[slot]+Weapons.AMMO_PACKS[slot])
	if not owned: owns.append(slot)
	show_notice("Покупка оплачена · %d ₽" % price)
	save_progress()
	refresh_armory()
	update_hud()

func interact() -> void:
	if story!=null and story.interact(): return
	if overview or phone_open or map_panel.visible or flight_panel.visible or armory_panel.visible or flight_time>=0 or vehicle_access.active: return
	if not riding_transport() and (taxi_work.interact() or courier.interact(self)): return
	if active_car!=null: return
	if terminal.light_airfield.security.issue_pass(self): return
	if at_armory():
		if law.level>0: show_notice("Сначала уйди от погони")
		else: set_armory_open(true)
		return
	if not riding_transport() and player.global_position.distance_to(Terminal.COUNTER)<4.0:
		set_flight_menu(true)
		return
	if not riding_transport() and apartment.start_ride(self): return
	var old_position = player.global_position
	var was_in_train: bool = metro.riding
	var message: String
	if river.riding: message = river.interact(player)
	elif buses.riding: message = buses.interact(player)
	else: message = metro.interact(player)
	if metro.riding and not was_in_train:
		yaw = metro.passenger_yaw()
		pitch = .0
	if message.is_empty() and not riding_transport():
		message = river.interact(player)
		if message.is_empty(): message = buses.interact(player)
	if not message.is_empty(): show_notice(message)
	if not metro.riding and old_position.distance_squared_to(player.global_position)>6.0: pitch = -.18
	update_hud()

func charge_metro_ticket(price: int) -> bool:
	if not Session.can_pay(rubles,price): return false
	rubles = Session.charge(rubles,price)
	save_progress()
	return true

func install_parked_cars() -> void:
	for spot in Terminal.PARKING:
		add_parked_car(spot[0],Terminal.CENTER+spot[1],spot[2])
	var stored = personal_save.get("position",PERSONAL_PARKING)
	var at = PERSONAL_PARKING
	if stored is Vector3 and stored.is_finite() and stored.y>=-.12 and stored.y<=6.0 and Geo.AREA.has_point(Vector2(stored.x,stored.z)):
		at = stored
	var heading = float(personal_save.get("heading",PI*.5))
	personal_car = add_parked_car("sedan",at,heading if is_finite(heading) else PI*.5)
	if personal_car!=null:
		personal_car.name = "PersonalCar"
		personal_car.fuel = Car.saved_fuel(personal_save.get("fuel"),"sedan")
		personal_car.set_condition(int(personal_save.get("durability",Car.MAX_DURABILITY)))
	add_parked_car("sedan",Vector3(-213,.04,-80),-PI*.5)
	add_parked_car("muscle",Vector3(370,.04,-79),PI*.5)
	add_parked_car("pickup",Vector3(82,.04,413),0.0)
	preload("res://game_street_fleet.gd").park.call_deferred(self,parked_cars)

func add_parked_car(model: String,at: Vector3,heading: float) -> CharacterBody3D:
	var visual: Node3D = traffic.load_moscow_car(model)
	if visual==null: return null
	var car = Car.new()
	car.set_meta("model_id",model)
	car.name = "MoscowParked_"+model
	car.assemble(visual,model)
	car.position = at
	car.rotation.y = heading
	add_child(car)
	register_car(car)
	return car

func register_car(car: CharacterBody3D) -> void:
	car.fuel_empty.connect(func(): show_notice("Бензин закончился"))
	car.engine_stopped.connect(func(): show_notice("Двигатель сломан"))
	parked_cars.append(car)
	parking_origins[car] = car.global_transform

func controlled_position() -> Vector3:
	return active_car.global_position if active_car!=null else player.global_position

func ray(from_point: Vector3,to_point: Vector3) -> Dictionary:
	var query = PhysicsRayQueryParameters3D.create(from_point,to_point,Motion.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query)

func restore_car_on_road(car: CharacterBody3D) -> bool:
	var road_level = Vector3(car.global_position.x,0,car.global_position.z)
	var ground = ray(road_level+Vector3.UP*.64,road_level-Vector3.UP*.08)
	if ground.is_empty() or not ground.collider.has_meta("moscow_road"): return false
	var restored = car.global_transform
	restored.origin.y = ground.position.y+.04
	if car.test_move(restored,Vector3.UP*.04,null,.004,true): return false
	car.global_transform = restored
	car.velocity = Vector3.ZERO
	car.speed = 0.0
	car.lateral_speed = 0.0
	return true

func exit_space_is_clear(point: Vector3,ignore_player: bool = false) -> bool:
	var query = PhysicsShapeQueryParameters3D.new()
	query.shape = exit_capsule
	query.collision_mask = Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR
	query.transform.origin = point+Vector3.UP*.89
	if ignore_player: query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func nearby_car() -> CharacterBody3D:
	var best: CharacterBody3D
	var distance = 3.65*3.65
	for car in parked_cars:
		var gap = player.global_position.distance_squared_to(car.global_position)
		if gap<distance:
			best = car
			distance = gap
	return best

func use_car() -> void:
	if vehicle_access.active or apartment.travelling: return
	if active_car==null and nearby_car()!=personal_car:
		var source: AnimatableBody3D = traffic.nearby_takeover(player.global_position)
		if source!=null:
			take_over_car(source)
			return
	if active_car!=null and Vector2(active_car.speed,active_car.lateral_speed).length()>2.4:
		show_notice("Останови машину перед выходом")
		return
	var entering = active_car==null
	var car = nearby_car() if entering else active_car
	if car==null: return
	if entering and car.disabled:
		show_notice("Двигатель сломан. Найди другую машину.")
		return
	var plan = vehicle_access.choose(self,car,entering)
	if plan.is_empty():
		show_notice("Подойди к свободной двери" if entering else "Двери перекрыты. Переставь машину.")
		return
	active_car = car
	car.uses_fuel = false
	vehicle_access.start(self,car,plan,entering)
	if entering: pitch = -.24
	look_cooldown = 0.0
	update_hud()

func take_over_car(source: AnimatableBody3D) -> void:
	var takeover: Dictionary = traffic.prepare_takeover(self,source)
	if takeover.is_empty():
		show_notice("Для двери и водителя нужно свободное место")
		return
	var car: CharacterBody3D = takeover["car"]
	car.set_meta("model_id",source.model_id)
	car.name = "Taken_"+source.model_id
	register_car(car)
	var driver: CharacterBody3D = traffic.make_evicted_driver(self)
	traffic.replace_taken_car(source)
	active_car = car
	car.collision_layer = Motion.CAR
	vehicle_access.start(self,car,takeover["plan"],true,driver)
	pitch = -.24
	look_cooldown = 0.0
	update_hud()

func advance_vehicle_access(delta: float) -> void:
	active_car.drive(delta,0.0,0.0,true,time_index==2)
	var entering: bool = vehicle_access.entering
	if not vehicle_access.advance(self,delta): return
	active_car.uses_fuel = entering
	if not entering:
		var was_personal = active_car==personal_car
		active_car.headlight.hide()
		active_car = null
		if was_personal: save_progress()
	update_hud()

func airport_wanted_level() -> int:
	return law.level

func detain_at_airport(point: Vector3) -> void:
	show_player_outcome(true)
	if phone_open: set_phone_open(false)
	if map_panel.visible: set_map(false)
	if active_car!=null:
		var car = active_car
		vehicle_access.cancel()
		car.global_transform = parking_origins.get(car,car.global_transform)
		car.velocity = Vector3.ZERO
		car.speed = 0.0
		car.lateral_speed = 0.0
		car.uses_fuel = false
		car.headlight.hide()
		active_car = null
	player.stand_at(point)
	weapons.release_trigger()
	pitch = -.20
	show_notice("Задержание · охрана вернула тебя за КПП")

func arrest_player() -> void:
	recover_at_terminal(true)

func show_player_outcome(caught: bool) -> void:
	jump_queued = false
	weapons.release_trigger()
	outcome.play(caught,touch_controls)

func recover_at_terminal(caught: bool = false) -> void:
	if story!=null: story.fail("Герой задержан" if caught else "Герой пострадал")
	if caught or player.health<=0:
		show_player_outcome(caught)
		if phone_open: set_phone_open(false)
		if map_panel.visible: set_map(false)
		if armory_panel.visible: set_armory_open(false)
	law.clear()
	weapons.select_slot(-1)
	metro.close_line()
	buses.riding_bus = null
	buses.exit_requested = false
	river.riding_vessel = null
	river.exit_requested = false
	if active_car!=null:
		var car = active_car
		var parking = parking_origins[car]
		var occupied = parked_cars.any(func(other): return other!=car and other.global_position.distance_squared_to(parking.origin)<23.0)
		vehicle_access.cancel()
		if occupied:
			parked_cars.erase(car)
			parking_origins.erase(car)
			car.queue_free()
		else:
			car.global_transform = parking
			car.velocity = Vector3.ZERO
			car.speed = 0.0
			car.lateral_speed = 0.0
			car.uses_fuel = false
			car.headlight.hide()
		active_car = null
	player.heal()
	player.stand_at(Terminal.SPAWN)
	yaw = PI
	pitch = -.20
	show_notice("Возвращение к терминалу Внуково")

func set_flight_menu(open: bool) -> void:
	flight_panel.visible = open
	sync_mouse()

func begin_return(destination: String = "fergana") -> void:
	var lan = get_node_or_null("/root/FfcLan")
	if lan!=null and lan.is_room():
		show_notice("Город комнаты выбирается в меню игры по Wi-Fi")
		return
	if not flight_panel.visible or flight_time>=0: return
	if law.level>0:
		show_notice("Сначала уйди от погони")
		return
	set_flight_menu(false)
	weapons.release_trigger()
	weapons.mount.hide()
	hud.scope.hide()
	hud.sight.hide()
	player.set_seated(true)
	minimap.hide()
	origin_notice.hide()
	control_label.hide()
	flight_destination = destination
	flight_time = 0.0
	advance_return(0)

func advance_return(delta: float) -> void:
	flight_time += delta
	var t = clampf(flight_time/RETURN_TIME,0,1)
	var at = Terminal.PARKED+Vector3(535*pow(t,1.45),104*pow(maxf(0,(t-.20)/.8),1.54),65*t*t)
	terminal.plane.position = at
	terminal.plane.basis = Basis.looking_at(Vector3(1,.19*smoothstep(.16,.52,t),.14*t))
	camera.global_position = at+Vector3(-31,14,43)
	camera.look_at(at+Vector3.UP*3.7)
	fade.show()
	fade.modulate.a = maxf(1.0-smoothstep(0,.54,flight_time),smoothstep(RETURN_TIME-.54,RETURN_TIME,flight_time))
	var to_shanghai := flight_destination == "shanghai"
	var destination_name := "Шанхай" if to_shanghai else "Фергана"
	interaction.text = "Москва → %s · Airbus A320" % destination_name
	if t>=1.0:
		save_progress()
		var destination_scene := Travel.SHANGHAI if to_shanghai else Travel.FERGANA
		var result = Travel.travel(get_tree(),destination_scene,flight_destination,persistence_enabled,clock)
		if result!=OK:
			flight_time = -1.0
			fade.hide()
			minimap.show()
			player.stand_at(Terminal.SPAWN)
			terminal.plane.position = Terminal.PARKED
			terminal.plane.rotation.y = PI*.5
			show_notice("Не удалось открыть город назначения")
			sync_mouse()

