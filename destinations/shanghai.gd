extends Node3D
const DayCycle = preload("res://game_day_cycle.gd")
const RenderBudget = preload("res://game_render_budget.gd")
const AimCamera = preload("res://game_aim_camera.gd")
var aim_camera = AimCamera.new()

const Family = preload("res://game_family.gd")
const Story = preload("res://game_story.gd")

const Layout = preload("res://destinations/shanghai_layout.gd")
const OldTown = preload("res://destinations/shanghai_old_town.gd")
const Geo = preload("res://destinations/shanghai_geography.gd")
const MapChart = preload("res://destinations/shanghai_map.gd")
const Player = preload("res://game_player.gd")
const Outcome = preload("res://game_player_outcome.gd")
const Hud = preload("res://game_hud.gd")
const Motion = preload("res://game_motion.gd")
const Wardrobe = preload("res://game_wardrobe.gd")
const Session = preload("res://game_session.gd")
const Settings = preload("res://game_settings.gd")
const Travel = preload("res://game_intercity.gd")
const Weapons = preload("res://game_weapons.gd")
const Armory = preload("res://game_moscow_armory.gd")
const Traffic = preload("res://destinations/shanghai_traffic.gd")
const Police = preload("res://game_moscow_law.gd")
const Escalation = preload("res://game_escalation.gd")
const Weather = preload("res://game_weather.gd")
const Radio = preload("res://game_radio.gd")
const Crowd = preload("res://destinations/shanghai_crowd.gd")
const Driving = preload("res://game_player_driving.gd")
const VehicleAccess = preload("res://game_vehicle_access.gd")
const TOUCH_SCRIPT = "res://destinations/shanghai_touch.gd"
const DAY_SECONDS := 900.0
const STARTING_YUAN := 1000
const CAMERA_FOV := 78.0

var player: CharacterBody3D
var outcome := Outcome.new()
var city_layout: Node3D
var traffic: Node3D
var crowd: Node3D
var weather := Weather.new()
var radio := Radio.new()
var driving_system := Driving.new()
var vehicle_access := VehicleAccess.new()
var active_car: CharacterBody3D
var personal_car: CharacterBody3D
var saved_weather := 0.0
var saved_radio := 0
var dry_asphalt := Color.WHITE
var law: Node3D
var weapons: Node3D
var owns: Array[int] = [0, 1]
var yuan := STARTING_YUAN
var time_index := 0
var ammo_save_in := -1.0
var notice_time := 0.0
var exit_capsule := CapsuleShape3D.new()
var camera: Camera3D
var light: DirectionalLight3D
var atmosphere: Environment
var sky: ProceduralSkyMaterial
var settings: Control
var hud: CanvasLayer
var touch_controls: Control
var departures: PanelContainer
var map_panel: PanelContainer
var map_chart: Control
var phone_rail: Control
var phone_bus: Control
var phone_open := false
var public_transport: Node3D
var map_points: Array[Dictionary] = []
var shop_panel: PanelContainer
var shop_title: Label
var offer_buttons: Array[Button] = []
var current_shop: Dictionary = {}
var armory_panel: PanelContainer
var armory_rows: Array[Dictionary] = []
var landmark := -1
var location: Label
var status: Label
var transit_status: Label
var funds: Label
var wanted_status: Label
var held_item: Label
var notice: Label
var sight: Label
var scope: Control
var scope_active := false
var fps: Label
var rail_ride: RefCounted
var rail_exit_requested := false
var yaw := -PI * .5
var pitch := -.18
var jump_pending := false
var overview := false
var persistence_enabled := true
var clock := 400.0
var last_ground := Layout.CITY_SPAWN
var hud_timer := 0.0
var family: Node3D
var professions: Node3D
var first_person: Node
var tank_controls: Node
var aviation: Node3D
var football: Node3D
var story: Node3D

func _ready() -> void:
	Session.record_city(scene_file_path)
	Session.load_preferences()
	city_layout = get_node("CityLayout")
	dry_asphalt = city_layout.mat_asphalt.albedo_color
	var arrival := Travel.arrive(get_tree(), "shanghai")
	persistence_enabled = bool(arrival.get("persistent", true))
	var room = get_node_or_null("/root/FfcLan")
	if room!=null and room.is_room(): persistence_enabled = false
	player = Player.new()
	player.name = "Player"
	add_child(player)
	weapons = Weapons.new()
	weapons.name = "Weapons"
	add_child(weapons)
	weapons.assemble(player)
	weapons.ammo_changed.connect(func(): ammo_save_in = .60)
	weapons.empty_magazine.connect(func(): show_notice("Нет боеприпасов"))
	weapons.headshot_landed.connect(func(): show_notice("Попадание в голову"))
	restore_progress(arrival)
	build_view()
	add_child(weather)
	weather.install(camera)
	weather.set_particle_budget(Session.performance==Session.HIGH_FPS)
	weather.set_elapsed(saved_weather,true)
	add_child(radio)
	radio.tune(saved_radio)
	build_services()
	add_child(driving_system)
	driving_system.install(self,Vector3(207.0,.15,85.0))
	build_hud()
	add_child(outcome)
	family = Family.new()
	add_child(family)
	family.install(self)
	story = Story.new()
	add_child(story)
	story.install(self,"shanghai")
	football = preload("res://game_football_sites.gd").mount(self)
	aviation = preload("res://game_aviation.gd").mount(self)
	var lan = get_node_or_null("/root/FfcLan")
	if lan!=null and lan.is_room(): lan.register_city(self)
	sync_mouse()
	update_view()
	refresh_hud()
	RenderBudget.mount(self,light)
	DayCycle.mount(self)
	preload("res://game_housing.gd").mount(self,Vector3(214,.2,115))
	if arrival.is_empty():
		preload("res://game_resume.gd").restore(self)
		update_view()

func restore_progress(arrival: Dictionary) -> void:
	var spawn := Layout.CITY_SPAWN
	var save := ConfigFile.new()
	if persistence_enabled and save.load(Session.progress_path()) == OK:
		var owned: Array = []
		var worn: Array[int] = []
		Wardrobe.restore(save, owned, worn)
		player.set_body_profile(bool(save.get_value("wardrobe", "feminine_hero", false)))
		player.avatar.dress(worn)
		yuan = maxi(0, int(save.get_value("shanghai", "yuan", STARTING_YUAN)))
		weapons.restore_inventory(save, owns)
		var saved: Variant = save.get_value("shanghai", "position", spawn)
		if saved is Vector3 and saved.is_finite() and saved.y >= 0.0 and saved.y < 10.0:
			if absf(saved.x) < 1950.0 and absf(saved.z) < 1950.0:
				spawn = saved
				yaw = float(save.get_value("shanghai", "yaw", yaw))
				if not save.get_value("shanghai", "old_town", false):
					var site := OldTown.site_at(Vector2(spawn.x, spawn.z))
					if site >= 0:
						spawn = OldTown.PLACES[site]["at"]
		clock = float(save.get_value("shanghai", "clock", clock))
		saved_weather = float(save.get_value("shanghai","weather_elapsed",0.0))
		saved_radio = int(save.get_value("shanghai","radio",0))
	if not arrival.is_empty():
		spawn = Layout.AIRPORT_SPAWN
		yaw = 0.0
		clock = float(arrival.get("clock", clock))
	clock = fposmod(clock, DAY_SECONDS * 2.0)
	last_ground = spawn
	player.stand_at(spawn + Vector3.UP * .08)

func save_progress() -> void:
	ammo_save_in = -1.0
	if not persistence_enabled or player == null or weapons == null:
		return
	var save := ConfigFile.new()
	save.load(Session.progress_path())
	save.set_value("shanghai", "position", last_ground)
	save.set_value("shanghai", "yaw", yaw)
	save.set_value("shanghai", "clock", clock)
	save.set_value("shanghai", "old_town", true)
	save.set_value("shanghai", "yuan", yuan)
	save.set_value("shanghai","weather_elapsed",weather.elapsed)
	save.set_value("shanghai","radio",radio.station)
	weapons.save_inventory(save, owns)
	if family!=null: family.write_to(save)
	save.save(Session.progress_path())

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED]:
		save_progress()

func build_services() -> void:
	public_transport = city_layout.public_transport
	map_points.assign(Geo.PLACES)
	for stop in public_transport.map_points():
		map_points.append({"name":stop["name"],"icon":"bus","at":stop["at"]})
	var armory := Armory.new()
	armory.name = "ShanghaiArmory"
	add_child(armory)
	armory.install(Geo.ARMORY_SITE)
	exit_capsule.radius = .34
	exit_capsule.height = 1.76
	traffic = Traffic.new()
	traffic.name = "ShanghaiTraffic"
	add_child(traffic)
	traffic.install(self)
	crowd = Crowd.new()
	add_child(crowd)
	crowd.install(self)
	law = Police.new()
	law.name = "ShanghaiPolice"
	add_child(law)
	law.install(self,crowd)
	law.extra_witness = traffic.witness_incident
	law.response_range = 218.0
	law.foot_approach_range = 116.0
	weapons.used_weapon.connect(law.report)

func build_view() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.current = true
	camera.fov = CAMERA_FOV
	add_child(camera)
	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42.0, -38.0, 0.0)
	light.shadow_enabled = true
	add_child(light)
	sky = ProceduralSkyMaterial.new()
	var skybox := Sky.new()
	skybox.sky_material = sky
	atmosphere = Environment.new()
	atmosphere.background_mode = Environment.BG_SKY
	atmosphere.sky = skybox
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.fog_enabled = true
	atmosphere.fog_density = .00058
	var world := WorldEnvironment.new()
	world.environment = atmosphere
	add_child(world)
	apply_performance()

func build_hud() -> void:
	var touch_enabled := (OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args()) and ResourceLoader.exists(TOUCH_SCRIPT)
	hud = Hud.new()
	if hud.get("mobile_layout")!=null: hud.set("mobile_layout",touch_enabled)
	var radar := MapChart.new()
	radar.overview = false
	radar.points = map_points
	radar.footprints.assign(city_layout.building_footprints)
	hud.minimap = radar
	add_child(hud)
	var screen: Control = hud.minimap.get_parent()
	var left: Control = hud.objective.get_parent()
	location = hud.text(left,"",15,Color("f7ce86"))
	location.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	transit_status = hud.text(left,"",14,Color("b6ccd8"))
	funds = hud.cash
	wanted_status = hud.pursuit
	held_item = hud.equipment
	notice = hud.toast
	status = hud.interaction
	sight = hud.sight
	scope = hud.scope
	fps = hud.text(funds.get_parent(),"",14,Color("b6ccd8"))
	fps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	build_phone()

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	departures = PanelContainer.new()
	departures.add_theme_stylebox_override("panel", Settings.panel())
	departures.custom_minimum_size.x = 354.0
	center.add_child(departures)
	var flights := VBoxContainer.new()
	departures.add_child(flights)
	Settings.title(flights, "Пудун · Вылеты", 23, Settings.ACCENT)
	Settings.button(flights, "1   Фергана").pressed.connect(fly_to.bind(Travel.FERGANA, "fergana"))
	Settings.button(flights, "2   Москва · Внуково").pressed.connect(fly_to.bind(Travel.MOSCOW, "moscow"))
	Settings.button(flights, "Закрыть").pressed.connect(show_departures.bind(false))
	departures.hide()
	build_landmark_menu(center)
	build_armory_menu(center)
	build_shop_menu(center)

	var overlay := CanvasLayer.new()
	overlay.layer = 18
	add_child(overlay)
	settings = Settings.new()
	settings.context_world=self
	settings.menu_exit = return_to_menu
	overlay.add_child(settings)
	settings.visibility_changed.connect(refresh_after_settings)
	if touch_enabled:
		touch_controls = load(TOUCH_SCRIPT).new()
		touch_controls.game = self
		screen.add_child(touch_controls)
		touch_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func build_phone() -> void:
	var phone_map := MapChart.new()
	phone_map.show_rail = false
	phone_map.points = map_points
	phone_map.footprints.assign(city_layout.building_footprints)
	var places: Array[Dictionary] = []
	for i in map_points.size():
		var site: Dictionary = map_points[i]
		places.append({"id":str(i),"name":site["name"],"detail":site["name"],"position":site["at"]})
	hud.phone.install_local_chart(phone_map,places)
	hud.phone.find_child("App_jobs",true,false).hide()
	phone_rail = build_transport_app("maglev","rail","⇄\nМаглев",Color("3e527c"))
	phone_bus = build_transport_app("bus","bus","▣\nАвтобусы",Color("285b51"))
	phone_bus.bus_routes.assign(public_transport.map_routes())
	hud.phone.route_requested.connect(func(id: String): select_landmark(int(id) if id.is_valid_int() else -1))
	hud.phone.close_requested.connect(set_phone_open.bind(false))

func build_transport_app(id: String,icon: String,caption: String,color: Color) -> Control:
	var apps: Control = hud.phone.find_child("App_transit",true,false).get_parent()
	hud.phone.add_app(apps,id,caption,color)
	var page: VBoxContainer = hud.phone.add_page(hud.phone.pages["transit"].get_parent(),id)
	var chart := MapChart.new()
	chart.transport_filter = icon
	chart.show_rail = icon=="rail"
	chart.points = map_points
	chart.footprints.assign(city_layout.building_footprints)
	chart.custom_minimum_size.y = 214
	page.add_child(chart)
	var stops := OptionButton.new()
	stops.custom_minimum_size.y = 35
	page.add_child(stops)
	for i in map_points.size():
		if map_points[i]["icon"]==icon: stops.add_item(map_points[i]["name"].trim_prefix("Маглев · "),i)
	stops.selected = -1
	stops.text = "Выбрать станцию" if icon=="rail" else "Выбрать остановку"
	var route: Button = hud.phone.button(page,"Поставить метку",true)
	route.disabled = true
	var select_station = func(index: int):
		var row := stops.get_item_index(index)
		if row<0: return
		stops.select(row)
		chart.waypoint = index
		chart.queue_redraw()
		route.disabled = false
	chart.point_selected.connect(select_station)
	stops.item_selected.connect(func(row): select_station.call(stops.get_item_id(row)))
	route.pressed.connect(func(): select_landmark(stops.get_selected_id()))
	return chart

func build_landmark_menu(center: CenterContainer) -> void:
	map_panel = PanelContainer.new()
	map_panel.add_theme_stylebox_override("panel", Settings.panel())
	center.add_child(map_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	map_panel.add_child(column)
	Settings.title(column, "Шанхай · Карта", 24, Settings.ACCENT)
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	column.add_child(content)
	map_chart = MapChart.new()
	map_chart.points = map_points
	map_chart.custom_minimum_size = Vector2(500, 410)
	map_chart.footprints.assign(city_layout.building_footprints)
	map_chart.point_selected.connect(select_landmark)
	content.add_child(map_chart)
	var sidebar := VBoxContainer.new()
	sidebar.custom_minimum_size.x = 295
	sidebar.add_theme_constant_override("separation", 8)
	content.add_child(sidebar)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for index in map_points.size():
		Settings.button(list, map_points[index]["name"]).pressed.connect(select_landmark.bind(index))
	var transport := CheckButton.new()
	transport.text = "Кольцо маглева"
	transport.button_pressed = true
	transport.toggled.connect(func(enabled: bool):
		map_chart.show_rail = enabled
		map_chart.queue_redraw())
	sidebar.add_child(transport)
	var footer := HBoxContainer.new()
	sidebar.add_child(footer)
	Settings.button(footer, "Снять метку").pressed.connect(select_landmark.bind(-1))
	Settings.button(footer, "Закрыть").pressed.connect(show_landmarks.bind(false))
	map_panel.hide()

func build_armory_menu(center: CenterContainer) -> void:
	armory_panel = PanelContainer.new()
	armory_panel.add_theme_stylebox_override("panel", Settings.panel())
	armory_panel.custom_minimum_size.x = 525
	center.add_child(armory_panel)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	armory_panel.add_child(list)
	Settings.title(list, "Оружейный магазин", 24, Settings.ACCENT)
	for slot in range(1, Weapons.ITEMS.size()):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		list.add_child(row)
		var title := Settings.title(row, Weapons.ITEMS[slot]["name"], 16, Settings.INK)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var purchase := Settings.button(row, "")
		purchase.custom_minimum_size.x = 98
		purchase.size_flags_horizontal = Control.SIZE_SHRINK_END
		purchase.pressed.connect(buy_equipment.bind(slot, false))
		var ammo := Settings.button(row, "")
		ammo.custom_minimum_size.x = 112
		ammo.size_flags_horizontal = Control.SIZE_SHRINK_END
		ammo.pressed.connect(buy_equipment.bind(slot, true))
		armory_rows.append({"purchase": purchase, "ammo": ammo})
	Settings.button(list, "Закрыть").pressed.connect(set_armory_open.bind(false))
	armory_panel.hide()

func build_shop_menu(center: CenterContainer) -> void:
	shop_panel = PanelContainer.new()
	shop_panel.add_theme_stylebox_override("panel",Settings.panel())
	shop_panel.custom_minimum_size.x = 370
	center.add_child(shop_panel)
	var offers := VBoxContainer.new()
	offers.add_theme_constant_override("separation",8)
	shop_panel.add_child(offers)
	shop_title = Settings.title(offers,"",23,Settings.ACCENT)
	for i in 2:
		var offer := Settings.button(offers,"")
		offer.pressed.connect(buy_shop_item.bind(i))
		offer_buttons.append(offer)
	Settings.button(offers,"Закрыть").pressed.connect(set_shop.bind({}))
	shop_panel.hide()

func nearby_shop() -> Dictionary:
	if not player.active: return {}
	for shop in Geo.SHOPS:
		if player.global_position.distance_squared_to(Geo.shop_counter(shop))<3.2*3.2: return shop
	return {}

func set_shop(shop: Dictionary) -> void:
	if not shop.is_empty() and law.level>0:
		show_notice("Сначала уйди от погони")
		return
	current_shop = shop
	shop_panel.visible = not shop.is_empty()
	weapons.release_trigger()
	if touch_controls!=null: touch_controls.cancel_gestures()
	if shop_panel.visible:
		shop_title.text = shop["name"]
		var stock: Array = shop["stock"]
		for i in offer_buttons.size():
			offer_buttons[i].text = "%s   ·   %d ¥    +%d ОЗ" % [stock[i][0],stock[i][1],stock[i][2]]
	sync_mouse()

func buy_shop_item(index: int) -> void:
	if not shop_panel.visible or current_shop!=nearby_shop() or law.level>0: return
	var offer: Array = current_shop["stock"][index]
	var food := str(current_shop.get("finish",""))!="shop_pharmacy"
	if player.health>=player.MAX_HEALTH and (not food or player.satiety>=100):
		show_notice("Здоровье и сытость уже полные" if food else "Здоровье уже полное")
		return
	if not Session.can_pay(yuan,int(offer[1])):
		show_notice("Не хватает юаней")
		return
	yuan = Session.charge(yuan,int(offer[1]))
	player.restore_health(int(offer[2]))
	if food: player.eat(40)
	save_progress()
	set_shop({})
	show_notice("%s · −%d ¥" % [offer[0],offer[1]])
	refresh_hud()

func at_armory() -> bool:
	return player.active and not overview and player.position.distance_squared_to(Geo.ARMORY_ENTRANCE) < 3.5 * 3.5

func set_armory_open(open: bool) -> void:
	if open and (not at_armory() or departures.visible or map_panel.visible or phone_open or shop_panel.visible):
		return
	if open and law.level > 0:
		show_notice("Сначала уйди от погони")
		return
	weapons.release_trigger()
	if touch_controls != null:
		touch_controls.cancel_gestures()
	armory_panel.visible = open
	if open:
		refresh_armory()
	sync_mouse()

func refresh_armory() -> void:
	for slot in range(1, Weapons.ITEMS.size()):
		var row := armory_rows[slot - 1]
		var grenade := slot == Weapons.GRENADE_SLOT
		var owned := owns.has(slot)
		row["purchase"].visible = not grenade
		row["purchase"].disabled = owned
		row["purchase"].text = "Куплено" if owned else "%d ¥" % Weapons.PRICES[slot]
		row["ammo"].disabled = not owned and not grenade
		row["ammo"].text = "×%d · %d ¥" % [Weapons.AMMO_PACKS[slot], Weapons.AMMO_PRICES[slot]]

func buy_equipment(slot: int, ammunition: bool) -> void:
	if not armory_panel.visible or not at_armory() or law.level > 0 or slot <= 0 or slot >= Weapons.ITEMS.size():
		return
	var grenade := slot == Weapons.GRENADE_SLOT
	var owned := owns.has(slot)
	if not grenade and owned != ammunition:
		show_notice("Сначала купи оружие" if ammunition else "Оружие уже в твоём снаряжении")
		return
	var stack := ammunition or grenade
	var price: int = Weapons.AMMO_PRICES[slot] if stack else Weapons.PRICES[slot]
	if not Session.can_pay(yuan,price):
		show_notice("Не хватает юаней")
		return
	if not weapons.preload_equipment(slot):
		show_notice("Товар сейчас недоступен")
		return
	yuan = Session.charge(yuan,price)
	if stack:
		weapons.reserves[slot] = mini(9999, weapons.reserves[slot] + Weapons.AMMO_PACKS[slot])
	if not owned:
		owns.append(slot)
	save_progress()
	refresh_armory()
	refresh_hud()
	show_notice("Оплачено · %d ¥" % price)

func equip_weapon(slot: int) -> bool:
	if not owns.has(slot):
		show_notice("Доступно в оружейном магазине")
		return false
	return weapons.select_slot(slot)

func weapon_usable() -> bool:
	return player.active and not outcome.visible and not overview and not phone_open and player.phone_phase<=.01 and not departures.visible and not map_panel.visible and not armory_panel.visible and not shop_panel.visible

func update_weapons(delta: float) -> void:
	var usable: bool = weapon_usable() and (touch_controls == null or not touch_controls.gear)
	var aiming: bool = touch_controls.aim if touch_controls != null else Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	scope_active = usable and aiming and weapons.selected == Weapons.SNIPER_SLOT
	player.avatar.visible = not scope_active and not (first_person!=null and first_person.active())
	update_view()
	weapons.tick(delta, camera, usable, aiming)
	aim_camera.advance(delta,weapons.aimed and not scope_active and weapons.selected!=Weapons.GRENADE_SLOT)
	scope.visible = scope_active
	camera.fov = lerpf(camera.fov,20.0 if scope_active else lerpf(CAMERA_FOV,50.0,aim_camera.blend),minf(1.0,delta*10.0))
	if scope_active:
		weapons.mount.hide()
	sight.visible = usable and not scope_active and weapons.selected > 0
	sight.text = "×" if weapons.hit_flash > 0 else "+"

func controlled_position() -> Vector3:
	return active_car.global_position if active_car!=null else player.global_position

func ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, Motion.WORLD)
	return get_world_3d().direct_space_state.intersect_ray(query)

func exit_space_is_clear(point: Vector3,ignore_player: bool = false) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = exit_capsule
	query.collision_mask = Motion.WORLD | Motion.PLAYER | Motion.RESIDENT | Motion.CAR
	query.transform.origin = point + Vector3.UP * .89
	if ignore_player: query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func show_notice(message: String) -> void:
	notice.text = message
	notice_time = 3.0
	notice.show()

func apply_performance() -> void:
	var low: bool = Session.performance == Session.HIGH_FPS
	camera.far = 1050.0 if low else 1650.0
	light.directional_shadow_max_distance = [40.0,70.0,140.0][Session.performance]
	if weather.rain!=null: weather.set_particle_budget(low)
	var scale := float(ProjectSettings.get_setting("rendering/scaling_3d/scale", 1.0))
	get_viewport().scaling_3d_scale = RenderBudget.scale_for_profile()

func _unhandled_input(event: InputEvent) -> void:
	if football!=null and football.consume_input(event): return
	if first_person!=null and first_person.consume_input(event): return
	if tank_controls!=null and tank_controls.consume_input(event): return
	if professions!=null and professions.consume_input(event): return
	if aviation!=null and aviation.consume_input(event): return
	if story!=null and story.consume_input(event): return
	if family!=null and family.switching>=0: return
	if outcome.visible:
		get_viewport().set_input_as_handled()
		return
	if touch_controls != null and touch_controls.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.screen_relative, .0031)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and touch_controls == null:
		if weapon_usable():
			weapons.set_trigger(event.pressed)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		touch_key(Session.command(key))

func touch_look(relative: Vector2) -> void:
	if first_person!=null and first_person.car_look(relative):return
	look(relative, .0042)

func look(relative: Vector2, sensitivity: float) -> void:
	if outcome.visible or phone_open or map_panel.visible or departures.visible or armory_panel.visible or shop_panel.visible: return
	var factor: float = sensitivity * Session.camera_sensitivity / 100.0 * (.37 if scope_active else 1.0)
	if tank_controls!=null: factor*=tank_controls.look_scale()
	yaw = wrapf(yaw - relative.x * factor, -PI, PI)
	pitch = clampf(pitch - relative.y * factor, -1.35 if first_person!=null and first_person.enabled else -1.32,1.30 if first_person!=null and first_person.enabled else .48)

func touch_key(key: Key) -> void:
	if story!=null and story.handle_key(key): return
	if outcome.visible: return
	if vehicle_access.active: return
	if shop_panel.visible:
		if key in [KEY_F,KEY_ESCAPE]: set_shop({})
		elif key in [KEY_1,KEY_2]: buy_shop_item(key-KEY_1)
		return
	if phone_open:
		if key in [KEY_UP,KEY_ESCAPE]:
			set_phone_open(false)
		elif key in [KEY_ENTER,KEY_KP_ENTER] and hud.phone.current_page=="map" and not hud.phone.selected_place.is_empty():
			hud.phone.route_requested.emit(hud.phone.selected_place)
		return
	if armory_panel.visible:
		if key in [KEY_ESCAPE, KEY_F]:
			set_armory_open(false)
		elif key >= KEY_2 and key <= KEY_9:
			buy_equipment(key - KEY_1, Session.held(KEY_SHIFT))
		return
	if map_panel.visible:
		if key in [KEY_ESCAPE, KEY_M]:
			show_landmarks(false)
		return
	if departures.visible:
		match key:
			KEY_1, KEY_ENTER, KEY_KP_ENTER: fly_to(Travel.FERGANA, "fergana")
			KEY_2: fly_to(Travel.MOSCOW, "moscow")
			KEY_ESCAPE, KEY_F: show_departures(false)
		return
	if active_car!=null and key in [KEY_M,KEY_R]:
		radio.tune(radio.next_station() if key==KEY_M else radio.power_station())
		refresh_hud()
		return
	match key:
		KEY_ESCAPE, KEY_F10: open_pause()
		KEY_M: show_landmarks(true)
		KEY_UP: set_phone_open(true)
		KEY_F: interact()
		KEY_E: use_car()
		KEY_R:
			if weapon_usable():
				weapons.begin_reload()
		KEY_X: weapons.select_slot(-1)
		KEY_SPACE: jump_pending = not overview and active_car==null
		KEY_TAB:
			family.request_switch()
		KEY_F6:
			if not player.active:
				return
			overview = not overview
			pitch = -.70 if overview else -.18
			if overview:
				camera.global_position = player.global_position + Vector3(0, 90, 60)
			refresh_hud()
		_:
			if key >= KEY_1 and key <= KEY_9 and weapon_usable():
				equip_weapon(key - KEY_1)

func _physics_process(delta: float) -> void:
	if football!=null and football.advance(delta): return
	if professions!=null and professions.advance(delta): return
	if aviation!=null and aviation.advance(delta): return
	if family!=null and family.advance(delta): return
	if story!=null and story.advance(delta): return
	if outcome.advance(delta): return
	if player.health<=0:
		recover_player(false)
		return
	# Clock is advanced by the shared real-time DayCycle.
	time_index = 2 if clock >= DAY_SECONDS else 0
	weather.advance(delta)
	traffic.tick(delta)
	public_transport.tick(delta,player)
	crowd.tick(delta,player)
	law.tick(delta)
	if outcome.visible: return
	if player.health<=0:
		recover_player(false)
		return
	if armory_panel.visible and (not at_armory() or law.level > 0):
		set_armory_open(false)
	if shop_panel.visible and (nearby_shop().is_empty() or law.level>0): set_shop({})
	for station in city_layout.maglev_stations:
		station.tick_lift(delta)
	if rail_ride != null:
		player.global_position = rail_ride.cars[1].global_position
		if rail_exit_requested and rail_ride.stopped_at >= 0:
			exit_maglev()
	var direction := Vector2.ZERO
	var sprint := false
	var walk_allowed: bool = (not phone_open or hud.phone.device.walk_camera()) and not departures.visible and not map_panel.visible and not armory_panel.visible and not shop_panel.visible
	walk_allowed = walk_allowed and (touch_controls == null or not touch_controls.gear)
	if walk_allowed:
		direction = Vector2(float(Session.held(KEY_D)) - float(Session.held(KEY_A)),
			float(Session.held(KEY_S)) - float(Session.held(KEY_W)))
		sprint = Session.held(KEY_SHIFT)
		if touch_controls != null:
			direction += touch_controls.axis
			sprint = sprint or touch_controls.run
	if hud.phone.device.walk_camera(): direction += hud.phone.device.camera_stick.axis
	var input := direction.limit_length()
	var movement := Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, input.y)
	if vehicle_access.active:
		driving_system.advance_access(delta)
	elif active_car!=null:
		var gas := -input.y
		var handbrake := Session.held(KEY_SPACE)
		if touch_controls!=null:
			gas = touch_controls.throttle() if walk_allowed else 0.0
			handbrake = handbrake or touch_controls.held("brake")
		active_car.drive(delta,clampf(gas,-1,1),input.x,handbrake,time_index==2,true,false,touch_controls.service_brake() if touch_controls!=null else 0.0)
		player.global_position = active_car.global_position
	elif overview:
		var rise := 0.0
		if not map_panel.visible:
			rise = float(Session.held(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_CTRL))
			if touch_controls != null:
				rise += float(touch_controls.held("up")) - float(touch_controls.held("down"))
		camera.global_position += (movement + Vector3.UP * rise) * 74.0 * delta
		camera.position.y = clampf(camera.position.y, 4.0, 750.0)
	else:
		player.move_player(delta, movement, sprint, jump_pending and walk_allowed)
		if player.active and player.is_on_floor() and player.position.y >= 0.0 and player.position.y < 9.0:
			last_ground = player.position
		if player.health<=0:
			recover_player(false)
			return
		if player.active and player.position.y < -2.0:
			player.stand_at(last_ground + Vector3.UP * .08)
			player.heal()
	jump_pending = false
	radio.sync(active_car!=null and not vehicle_access.active)
	update_weapons(delta)
	if ammo_save_in >= 0.0:
		ammo_save_in -= delta
		if ammo_save_in <= 0.0:
			save_progress()
	notice_time = maxf(0, notice_time - delta)
	notice.visible = notice_time > 0
	hud_timer -= delta
	if hud_timer <= 0.0:
		hud_timer = .25
		refresh_hud()

func arrest_player() -> void:
	recover_player(true)

func recover_player(caught: bool) -> void:
	if story!=null: story.fail("Герой задержан" if caught else "Герой пострадал")
	outcome.play(caught,touch_controls)
	driving_system.reset()
	weapons.release_trigger()
	rail_ride = null
	public_transport.cancel_ride()
	rail_exit_requested = false
	jump_pending = false
	overview = false
	pitch = -.18
	if phone_open: set_phone_open(false)
	law.clear()
	player.stand_at(Layout.CITY_SPAWN if caught else last_ground+Vector3.UP*.08)
	player.heal()
	if departures.visible: show_departures(false)
	if map_panel.visible: show_landmarks(false)
	if armory_panel.visible: set_armory_open(false)
	if shop_panel.visible: set_shop({})
	update_weapons(1.0)
	refresh_hud()

func update_view() -> void:
	if tank_controls!=null and tank_controls.apply_view(): return
	camera.rotation = Vector3(pitch, yaw, 0.0)
	if overview:
		return
	if scope_active:
		camera.global_position = player.global_position+Vector3.UP*1.60
		camera.rotation.x += weapons.recoil
		return
	if first_person!=null and first_person.view(Vector3(pitch+weapons.recoil,yaw,0)): return
	if aim_camera.blend>0 and active_car==null and player.active and not public_transport.riding and rail_ride==null:
		aim_camera.apply(camera,player,Vector3(pitch+weapons.recoil,yaw,0))
		return
	var eye := controlled_position() + Vector3.UP * 1.55
	var back := camera.basis.z
	var range_m=7.8 if active_car!=null else (9.0 if rail_ride!=null or public_transport.riding else 5.0)
	if active_car!=null and tank_controls!=null:range_m=tank_controls.camera_distance(range_m)
	var target:Vector3=eye+back*range_m
	var ray := PhysicsRayQueryParameters3D.create(eye, target, Motion.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		target = eye + back * maxf(.18, eye.distance_to(hit.position) - .22)
	camera.global_position = target

func near_departures() -> bool:
	return not overview and active_car==null and player.active and player.position.distance_to(Layout.AIRPORT_ENTRANCE) < 12.0

func action_caption() -> String:
	if overview:
		return ""
	if public_transport.riding:
		var prompt: String = public_transport.prompt(player.global_position)
		return prompt.trim_prefix("F   ") if prompt.begins_with("F   ") else ""
	if rail_ride != null:
		if rail_ride.stopped_at >= 0:
			return "Выйти"
		return "" if rail_exit_requested else "Выйти на следующей"
	if not player.active:
		return ""
	if at_armory():
		return "Оружейный магазин"
	var shop := nearby_shop()
	if not shop.is_empty(): return shop["name"]
	var station: Node3D = city_layout.closest_station(player.global_position)
	if station != null:
		var lift_text: String = station.lift_action(player.global_position)
		if not lift_text.is_empty():
			return lift_text
		if station.on_platform(player.global_position) and city_layout.train_at_station(station) != null:
			return "Сесть в маглев"
	var prompt: String = public_transport.prompt(player.global_position)
	if prompt.begins_with("F   "): return prompt.trim_prefix("F   ")
	return "Рейсы" if near_departures() else ""

func interact() -> void:
	var home = self.get_node_or_null("CareerHousing")
	if home!=null and home.interact(): return
	if story!=null and story.interact(): return
	if overview:
		return
	if active_car!=null or vehicle_access.active: return
	if public_transport.riding:
		var notice_text: String = public_transport.interact(player)
		if not notice_text.is_empty(): show_notice(notice_text)
		return
	if rail_ride != null:
		if rail_ride.stopped_at >= 0:
			exit_maglev()
		else:
			rail_exit_requested = true
		return
	if not player.active:
		return
	if at_armory():
		set_armory_open(true)
		return
	var shop := nearby_shop()
	if not shop.is_empty():
		set_shop(shop)
		return
	var station: Node3D = city_layout.closest_station(player.global_position)
	if station != null:
		if station.lift_floor(player.global_position) >= 0:
			station.use_lift(player)
			return
		if station.on_platform(player.global_position):
			var train: Variant = city_layout.train_at_station(station)
			if train != null:
				rail_ride = train
				rail_exit_requested = false
				player.set_seated(true)
				player.global_position = train.cars[1].global_position
				return
	var bus: Dictionary = public_transport.nearby_stop(player.global_position)
	if not bus.is_empty():
		var bus_message: String = public_transport.interact(player)
		if not bus_message.is_empty():
			show_notice(bus_message)
			return
	if near_departures():
		show_departures(true)

func exit_maglev() -> void:
	var station: Node3D = city_layout.maglev_stations[rail_ride.stopped_at]
	player.stand_at(station.exit_point())
	last_ground = station.ground_access()
	rail_ride = null
	rail_exit_requested = false

func refresh_hud() -> void:
	funds.text = "∞ ¥" if Session.world_rules().unlimited_money else "%d ¥" % yuan
	hud.health.text = "ОЗ   %d / %d" % [player.health,player.MAX_HEALTH]
	hud.health_bar.value = player.health
	var local_time := fposmod(360.0 + clock * .8, 1440.0)
	var minutes := floori(local_time)
	var time_text := "%02d:%02d" % [minutes/60,minutes%60]
	hud.clock.text = "%s   ·   %s   ·   %s" % [DayCycle.phase_name(clock),time_text,weather.label()]
	hud.objective.text = "Шанхай · "+("Пудун" if player.position.x>=0 else "Пуси")
	wanted_status.text = Escalation.stars(law.level, law.hidden_for > 1.0)
	if law.arrest_for>0.0: wanted_status.text = "Задержание   %d%%" % roundi(law.arrest_for/Police.ARREST_TIME*100.0)
	var slot: int = weapons.selected
	held_item.visible = slot >= 0 and player.active
	if held_item.visible:
		var rounds := ""
		if slot == Weapons.GRENADE_SLOT:
			rounds = " · %d шт." % weapons.reserves[slot]
		elif slot > 0:
			rounds = " · %d / %d" % [weapons.rounds[slot], weapons.reserves[slot]]
		held_item.text = Weapons.ITEMS[slot]["name"] + rounds
	var day := DayCycle.daylight(clock)
	var cycle = get_node_or_null("DayCycle")
	if cycle!=null: cycle.apply_lighting()
	city_layout.mat_asphalt.roughness = lerpf(.90,.26,weather.wetness)
	city_layout.mat_asphalt.albedo_color = dry_asphalt.darkened(weather.wetness*.22)
	hud.vehicle_health.visible = active_car!=null
	hud.fuel.visible = active_car!=null
	hud.radio_station.visible = active_car!=null
	if active_car!=null:
		hud.vehicle_health.text = "МАШИНА   %d%%" % roundi(active_car.durability*100.0/active_car.durability_limit())
		hud.fuel.text = "БЕНЗИН   %.1f л" % active_car.fuel
		hud.radio_station.text = radio.station_name()
	city_layout.pearl.update_lights(local_time)
	var target: Vector3 = Layout.AIRPORT_ENTRANCE if landmark < 0 else map_points[landmark]["at"]
	var title: String = "Пудун" if landmark < 0 else map_points[landmark]["name"]
	var distance := roundi(Vector2(player.position.x - target.x, player.position.z - target.z).length())
	location.text = "%s · %d м" % [title, distance]
	update_maps(time_text)
	var action := action_caption()
	status.text = ""
	if not action.is_empty() and not phone_open and not map_panel.visible and not departures.visible and not armory_panel.visible and not shop_panel.visible:
		status.text = action if touch_controls!=null else "%s   %s" % [Session.key_name(KEY_F),action]
	if vehicle_access.active: status.text = "Захват машины" if vehicle_access.driver_sequence else "Посадка / выход"
	elif active_car!=null:
		status.text = "%s   Выйти   ·   %d км/ч" % [Session.key_name(KEY_E),roundi(absf(active_car.speed)*3.6)]
		if active_car.drifting: status.text += "   ·   ДРИФТ %.0f м" % active_car.drift_distance
	elif action.is_empty() and (nearby_car()!=null or traffic.nearby_takeover(player.position)!=null): status.text = "%s   Сесть / захватить машину" % Session.key_name(KEY_E)
	hud.controls.visible = touch_controls==null
	var movement = "/".join(PackedStringArray([Session.key_name(KEY_W),Session.key_name(KEY_A),Session.key_name(KEY_S),Session.key_name(KEY_D)]))
	hud.controls.text = "%s   Ходьба   ·   %s   Герой   ·   M   Карта   ·   ↑   Телефон   ·   Esc   Настройки" % [movement,Session.key_name(KEY_TAB)]
	if active_car!=null: hud.controls.text = "%s   Руль и педали   ·   %s   Ускорение   ·   %s + руль   Дрифт   ·   M / R   Радио   ·   ↑   Телефон" % [movement,Session.key_name(KEY_SHIFT),Session.key_name(KEY_SPACE)]
	transit_status.text = ""
	var station: Node3D = city_layout.closest_station(player.global_position)
	if public_transport.riding:
		var destination: Dictionary = public_transport.riding_bus.route["stops"][public_transport.riding_bus.next_stop]
		transit_status.text = "Автобус %s · %s" % [public_transport.riding_bus.route["name"],destination["title"]]
	elif rail_ride != null:
		var next: Node3D = city_layout.maglev_stations[rail_ride.next_stop]
		transit_status.text = "Выход на следующей остановке" if rail_exit_requested else "Следующая · " + next.title.trim_prefix("Маглев · ")
	elif not player.active and active_car==null:
		transit_status.text = "Лифт движется"
	elif not public_transport.nearby_stop(player.global_position).is_empty():
		transit_status.text = public_transport.prompt(player.global_position).trim_prefix("F   ")
	elif station != null:
		var access: Vector3 = station.ground_access()
		var gap := roundi(Vector2(access.x - player.position.x, access.z - player.position.z).length())
		if station.on_platform(player.position) and city_layout.train_at_station(station) == null:
			transit_status.text = "Платформа · ждём поезд"
		else:
			transit_status.text = "%s · %d м" % [station.title, gap]
	fps.visible = Session.show_fps
	if fps.visible:
		fps.text = "%d FPS" % Engine.get_frames_per_second()

func update_maps(time_text: String) -> void:
	var heading := -camera.basis.z
	var train_positions: Array[Vector3] = []
	for train in city_layout.maglev_services:
		train_positions.append(train.cars[0].global_position)
	hud.minimap.visible = not map_panel.visible and not overview and not phone_open
	if hud.minimap.visible:
		hud.minimap.view_camera = camera
		hud.minimap.update_player(player.position,heading,landmark)
		hud.minimap.update_trains(train_positions)
	if map_panel.visible:
		map_chart.view_camera = camera
		map_chart.update_player(player.position,heading,landmark)
		map_chart.update_trains(train_positions)
	if phone_open:
		hud.phone.refresh(time_text,"",0,false,landmark>=0,weather.label(),weather.forecast(),"")
		if hud.phone.current_page=="map":
			hud.phone.chart.view_camera = camera
			hud.phone.chart.update_player(player.position,heading,hud.phone.chart.waypoint)
		if hud.phone.current_page=="maglev":
			phone_rail.view_camera = camera
			phone_rail.update_player(player.position,heading,phone_rail.waypoint)
			phone_rail.update_trains(train_positions)
		elif hud.phone.current_page=="bus":
			phone_bus.active_buses.clear()
			for bus in public_transport.buses:
				phone_bus.active_buses.append({"at":bus.global_position,"ink":bus.route["ink"]})
			phone_bus.view_camera = camera
			phone_bus.update_player(player.position,heading,phone_bus.waypoint)

func set_phone_open(open: bool) -> void:
	if open==phone_open: return
	if open and (overview or departures.visible or map_panel.visible or armory_panel.visible or shop_panel.visible or vehicle_access.active): return
	weapons.release_trigger()
	if touch_controls!=null: touch_controls.cancel_gestures()
	phone_open = open
	player.phone_in_use = open and player.active
	hud.phone.present(open)
	if not open: hud.phone.place_picker.get_popup().hide()
	sync_mouse()
	refresh_hud()

func show_departures(open: bool) -> void:
	departures.visible = open
	sync_mouse()

func show_landmarks(open: bool) -> void:
	if open and (departures.visible or armory_panel.visible or phone_open or shop_panel.visible):
		return
	if touch_controls != null:
		touch_controls.cancel_gestures()
	map_panel.visible = open
	sync_mouse()
	refresh_hud()

func select_landmark(index: int) -> void:
	if index< -1 or index>=map_points.size(): return
	landmark = index
	if phone_open: set_phone_open(false)
	show_landmarks(false)

func fly_to(scene: String, destination: String) -> void:
	if not departures.visible:
		return
	if law.level > 0:
		show_notice("Сначала уйди от погони")
		return
	save_progress()
	if Travel.travel(get_tree(), scene, destination, persistence_enabled, clock) != OK:
		show_departures(false)
		location.text = "Рейс недоступен"

func sync_mouse() -> void:
	var ui_open := phone_open or departures.visible or map_panel.visible or armory_panel.visible or shop_panel.visible or touch_controls != null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if ui_open else Input.MOUSE_MODE_CAPTURED

func open_pause() -> void:
	weapons.release_trigger()
	if touch_controls != null:
		touch_controls.cancel_gestures()
	settings.open()

func refresh_after_settings() -> void:
	if not settings.visible:
		apply_performance()
		sync_mouse()
		refresh_hud()

func return_to_menu() -> void:
	preload("res://game_resume.gd").leave(self)

func use_car() -> void:
	driving_system.use_car()

func nearby_car() -> CharacterBody3D:
	return driving_system.nearby()
