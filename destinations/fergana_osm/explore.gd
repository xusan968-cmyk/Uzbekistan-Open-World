extends Node3D
const DayCycle = preload("res://game_day_cycle.gd")
const RenderBudget = preload("res://game_render_budget.gd")

const Family = preload("res://game_family.gd")
const Story = preload("res://game_story.gd")
const AimCamera = preload("res://game_aim_camera.gd")
var aim_camera = AimCamera.new()

const Player = preload("res://game_player.gd")
const Car = preload("res://game_car.gd")
const Motion = preload("res://game_motion.gd")
const Session = preload("res://game_session.gd")
const Settings = preload("res://game_settings.gd")
const Wardrobe = preload("res://game_wardrobe.gd")
const AreaMap = preload("res://destinations/fergana_osm/area_map.gd")
const Traffic = preload("res://destinations/fergana_osm/traffic.gd")
const Courier = preload("res://destinations/fergana_osm/courier.gd")
const Mechanics = preload("res://destinations/fergana_osm/mechanics.gd")
const Hud = preload("res://game_hud.gd")
const Travel = preload("res://game_intercity.gd")
const Citywide = preload("res://destinations/fergana_osm/citywide.gd")
const AREA := "res://destinations/fergana_osm/"
const LANDMARKS := {445879492:"Дворец искусств", 84969065:"Парк Аль-Фергани", 163579871:"Краеведческий музей", 163590770:"Почтамт"}

var data: Dictionary
var districts: Node3D
var professions: Node3D
var first_person: Node
var tank_controls: Node
var aviation: Node3D
var football: Node3D
var landmarks: Array[Dictionary] = []
var route_graph := AStar3D.new()
var street_names: Dictionary = {}
var player: CharacterBody3D
var car: CharacterBody3D
var camera: Camera3D
var driving := false
var time_index := 0
var traffic: Node3D
var courier: Node3D
var mechanics: Node3D
var hud: CanvasLayer
var weapons: Node3D
var crowd: Node3D
var law: Node3D
var overview := false
var active_car: CharacterBody3D
var personal_car: CharacterBody3D
var parked_cars: Array[CharacterBody3D] = []
var vehicle_access: RefCounted
var sun: DirectionalLight3D
var environment: Environment
var sky_material: ProceduralSkyMaterial
var surface_finishes: Dictionary = {}
var yaw := .4
var pitch := .27
var map_view: Control
var route_main_ids := PackedInt64Array()
var route_anchor_cache: Dictionary = {}
var hud_status: Label
var touch_hint: Label
var target: Node3D
var return_button: Button
var drive_button: Button
var courier_button: Button
var courier_text: Label
var courier_notice: Label
var courier_notice_time := 0.0
var mobile := false
var steer_finger := -1
var view_finger := -1
var touch_origin := Vector2.ZERO
var touch_motion := Vector2.ZERO
var touch_controls: Control
var brake := false
var jump := false
var spawn := Vector3.ZERO
var refresh_in := 0.0
var persistence_enabled := true
var progress_file := ""
var family: Node3D
var story: Node3D

func _ready() -> void:
	Session.record_city(scene_file_path)
	progress_file = Session.progress_path()
	var room := get_node_or_null("/root/FfcLan")
	if room!=null and room.is_room():
		persistence_enabled = false
		var snapshot := ConfigFile.new()
		snapshot.load(progress_file)
		progress_file = "user://lan-fergana-%d.cfg" % OS.get_process_id()
		snapshot.save(progress_file)
	data = Citywide.read_variant(0)
	var city: Node3D = load(AREA + "fergana_geometry.scn").instantiate()
	add_child(city)
	var material: Material = city.get_meta("road_surface") if city.has_meta("road_surface") else null
	if material is ShaderMaterial:
		surface_finishes["streets"] = material
	else:
		for sector in city.get_children():
			var geometry := sector.get_node_or_null("Geometry") as MeshInstance3D
			if geometry!=null and geometry.material_override is ShaderMaterial:
				surface_finishes["streets"] = geometry.material_override
				break
	prepare_map_data()
	prepare_world()
	prepare_player()
	if data.has("citywide"):
		districts = Citywide.new()
		add_child(districts)
		districts.install(self)
	traffic = Traffic.new()
	traffic.name = "FerganaTraffic"
	add_child(traffic)
	traffic.install(self)
	courier = Courier.new()
	add_child(courier)
	courier.install(progress_file)
	mobile = OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args()
	mechanics = Mechanics.new()
	add_child(mechanics)
	mechanics.install(self)
	vehicle_access = mechanics.access
	build_hud()
	mechanics.build_interface()
	var arrival := Travel.arrive(get_tree(),"fergana")
	if not arrival.is_empty() and mechanics.airport!=null:
		mechanics.clock = fposmod(float(arrival.clock),1800.0)
		player.stand_at(mechanics.airport.counter()+Vector3(1.4,0,0))
		yaw = float(data.airport.yaw)
	traffic.signals.elapsed = fposmod(mechanics.clock/1.5,36.0)
	traffic.signals.refresh()
	family = Family.new()
	add_child(family)
	family.install(self)
	story = Story.new()
	add_child(story)
	story.install(self,"fergana")
	football = preload("res://game_football_sites.gd").mount(self)
	aviation = preload("res://game_aviation.gd").mount(self)
	var lan := get_node_or_null("/root/FfcLan")
	if lan!=null and lan.is_room(): lan.register_city(self)
	courier.changed.connect(refresh_courier_map)
	courier.notice.connect(show_courier_notice)
	refresh_courier_map()
	update_mouse()
	update_camera(1.0)
	RenderBudget.mount(self,sun)
	DayCycle.mount(self)
	preload("res://game_housing.gd").mount(self,preload("res://game_housing.gd").FERGANA_HOME)
	if arrival.is_empty():
		preload("res://game_resume.gd").restore(self)
		update_camera(1.0)
	if districts!=null:
		districts.prime(Citywide.plane(controlled_position()))

func fit_resume_to_map(state: Dictionary) -> Dictionary:
	var area := Citywide.rectangle(data.bounds)
	var outside := not area.has_point(Citywide.plane(state.at))
	if outside:
		state.at = spawn
		state.velocity = Vector3.ZERO
		state.knockback = Vector3.ZERO
		state.dazed = 0.0
		state.seated = false
		state.erase("activity")
		state.erase("football")
	if state.get("personal") is Dictionary:
		var pose = state.personal.get("transform")
		if pose is Transform3D and not area.has_point(Citywide.plane(pose.origin)):
			state.personal.transform = personal_car.global_transform
			state.personal.speed = 0.0
			state.personal.lateral_speed = 0.0
			state.personal.velocity = Vector3.ZERO
	if state.get("vehicle") is Dictionary:
		var pose = state.vehicle.get("transform")
		if pose is Transform3D and not area.has_point(Citywide.plane(pose.origin)):
			state.seated = false
	return state

func prepare_map_data() -> void:
	landmarks.append({"id":-102,"title":"Дом семьи","icon":"home","at":preload("res://game_housing.gd").FERGANA_HOME+Vector3(11,0,0)})
	route_main_ids = PackedInt64Array(data.get("route_main_component",[]))
	if data.has("stadium"):
		landmarks.append({"id":6233447,"title":"Стадион Истиклол · Нефтчи","icon":"stadium","at":Vector3(data.stadium.entry[0],.14,data.stadium.entry[1])})
	landmarks.append({"id":-101,"title":"Оружейный магазин","icon":"armory","at":Mechanics.ARMORY})
	if data.has("airport"):
		landmarks.append({"id":173796164,"title":"Ферганский аэропорт","icon":"airport","at":Vector3(data.airport.entry[0],.15,data.airport.entry[1])})
	for footprint in data.buildings:
		if LANDMARKS.has(int(footprint[0])):
			add_landmark(int(footprint[0]), footprint[4], footprint[3] + 2.0)
	for park in data.parks:
		if LANDMARKS.has(int(park[0])):
			add_landmark(int(park[0]), park[3], 2.8)
	for site in data.get("cityscape_places",[]):
		landmarks.append({"id":int(site.id),"title":site.title,"at":Vector3(site.point[0],0,site.point[1])})
	for site in data.get("regional_places",[]):
		landmarks.append({"id":int(site.id),"title":site.title,"icon":site.get("icon",""),"kind":site.get("kind",""),
			"catalogue":site.get("catalogue",false),"at":Vector3(site.point[0],0,site.point[1])})
	for model in data.get("landmark_models",[]):
		if int(model.id)==459731396:
			landmarks.append({"id":459731396,"title":"Школа №13","at":Vector3(model.gate[0],.05,model.gate[1])})
		if int(model.id)==4418428289:
			landmarks.append({"id":4418428289,"title":"Osiyo Market","at":Vector3(model.point[0],.05,model.point[1])})
		if model.has("flag_at"):
			var palace := get_node("FerganaGeometry/SanatSaroyi") as Node3D
			landmarks.append({"id":-13,"title":"Флаг Узбекистана","at":palace.to_global(Vector3(model.flag_at[0],0,model.flag_at[2]))})
	preload("res://destinations/fergana_osm/places.gd").mount_landmarks(self)
	var bounds := Rect2(Vector2(data.bounds[0],data.bounds[1]), Vector2(data.bounds[2]-data.bounds[0],data.bounds[3]-data.bounds[1]))
	for road in data.roads:
		if road[6]:
			continue
		var previous := -1
		for point in road[5]:
			var at := Vector2(point[1], point[2])
			if not bounds.has_point(at):
				previous = -1
				continue
			var id: int = int(point[0])
			if not route_graph.has_point(id):
				route_graph.add_point(id, Vector3(at.x, 0, at.y))
			if not str(road[1]).is_empty():
				street_names[id] = road[1]
			if previous >= 0 and previous != id:
				if road[4] == -1:
					route_graph.connect_points(id,previous,false)
				else:
					route_graph.connect_points(previous,id,road[4] == 0)
			previous = id

func add_landmark(id: int, outline: Array, height: float) -> void:
	var center := Vector3.ZERO
	for point in outline:
		center += Vector3(point[0], 0, point[1])
	center /= outline.size()
	landmarks.append({"id":id,"title":LANDMARKS[id],"at":center})

func prepare_world() -> void:
	var sky := Sky.new()
	var material := ProceduralSkyMaterial.new()
	material.sky_top_color = Color("4f94bf")
	material.sky_horizon_color = Color("c5dee1")
	sky_material = material
	sky.sky_material = material
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d5e3ee")
	environment.ambient_light_energy = .57
	environment.fog_enabled = true
	environment.fog_density = .00075
	environment.fog_light_color = Color("c5dee1")
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-44,-40,0)
	sun.light_color = Color("ffe3bb")
	sun.light_energy = .90
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 50.0 if Session.performance == Session.HIGH_FPS else 95.0
	add_child(sun)
	camera = Camera3D.new()
	camera.fov = 71.0
	camera.near = .52
	camera.far = 420.0 if Session.performance == Session.HIGH_FPS else 670.0
	camera.current = true
	add_child(camera)
	var profile_scale := .70 if Session.performance == Session.HIGH_FPS else 1.0
	get_viewport().scaling_3d_scale = minf(profile_scale, float(ProjectSettings.get_setting("rendering/scaling_3d/scale",1.0)))

func prepare_player() -> void:
	player = Player.new()
	add_child(player)
	var profile := ConfigFile.new()
	if profile.load(progress_file) == OK:
		var owned: Array = []
		var worn: Array[int] = []
		Wardrobe.restore(profile, owned, worn)
		player.set_body_profile(bool(profile.get_value("wardrobe", "feminine_hero", false)))
		player.avatar.dress(worn)
	var destination := Vector2(preload("res://game_housing.gd").FERGANA_HOME.x,preload("res://game_housing.gd").FERGANA_HOME.z)
	var best := INF
	var parking := Vector3.ZERO
	var forward := Vector3.FORWARD
	for road in data.roads:
		if road[6] or road[3] < 7.0: continue
		var points: Array = road[5]
		for i in range(1,points.size()):
			var a := Vector2(points[i - 1][1], points[i - 1][2])
			var b := Vector2(points[i][1], points[i][2])
			if a.distance_to(b) < 13.0: continue
			var middle := a.lerp(b,clampf((destination-a).dot(b-a)/(b-a).length_squared(),.12,.88))
			var distance := middle.distance_squared_to(destination)
			if distance >= best: continue
			best = distance
			var along := (b-a).normalized() * (-1.0 if road[4] == -1 else 1.0)
			var right := Vector2(-along.y,along.x)
			var curb := middle + right * (float(road[3]) * .5 - 1.2)
			parking = Vector3(curb.x,.04,curb.y)
			forward = Vector3(along.x,0,along.y)
	spawn = preload("res://game_housing.gd").FERGANA_HOME+Vector3(15.5,.12,0)
	yaw = atan2(-forward.x,-forward.z)
	player.stand_at(spawn + Vector3.UP * .05)
	car = Car.new()
	var visual: Node3D = load("res://assets/cars/sedan.glb").instantiate()
	car.assemble(visual,"sedan")
	car.uses_fuel = true
	car.position = parking
	car.top_speed = Car.ROAD_SPEED
	add_child(car)
	car.basis = Basis.looking_at(forward)
	personal_car = car
	parked_cars.append(car)
	preload("res://game_street_fleet.gd").park.call_deferred(self,parked_cars)

func build_hud() -> void:
	hud = Hud.new()
	if hud.get("mobile_layout")!=null: hud.set("mobile_layout",mobile)
	var radar := AreaMap.new()
	radar.compact = true
	radar.install(data,landmarks)
	hud.minimap = radar
	add_child(hud)
	var ui: Control = hud.minimap.get_parent()
	var labels: VBoxContainer = hud.objective.get_parent()
	hud.clock.text = "Фергана · центр"
	hud_status = hud.objective
	touch_hint = hud.controls
	courier_text = Settings.title(labels,"",15,Color("ffc789"))
	courier_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	courier_notice = Settings.title(labels,"",14,Settings.INK)
	courier_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	courier_notice.hide()
	var credit := LinkButton.new()
	credit.text = "© OpenStreetMap contributors"
	if int(data.get("satellite_building_count",0))>0:
		credit.text += " · Microsoft building footprints"
	credit.uri = "https://www.openstreetmap.org/copyright"
	credit.add_theme_font_size_override("font_size",14)
	ui.add_child(credit)
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	credit.offset_left = -244
	credit.offset_right = -15
	credit.offset_top = -32
	credit.offset_bottom = -10
	map_view = AreaMap.new()
	ui.add_child(map_view)
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.offset_top = 150
	map_view.offset_bottom = -44
	map_view.offset_left = 15
	map_view.offset_right = -15
	map_view.install(data,landmarks)
	map_view.destination_chosen.connect(set_destination)
	map_view.point_selected.connect(func(index):
		show_notice(landmarks[index].title)
		set_destination(landmarks[index].at))
	map_view.courier_chosen.connect(track_courier)
	map_view.hide()
	var arrow := Label3D.new()
	arrow.text = "▼"
	arrow.modulate = Color("ffd08f")
	arrow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	arrow.font_size = 85
	arrow.pixel_size = .019
	target = arrow
	add_child(target)
	target.hide()

func _physics_process(delta: float) -> void:
	if football!=null and football.advance(delta): return
	if professions!=null and professions.advance(delta): return
	if aviation!=null and aviation.advance(delta): return
	if family!=null and family.advance(delta): return
	if story!=null and story.advance(delta): return
	var entering_or_exiting: bool = mechanics.advance(delta)
	if mechanics.airport!=null and mechanics.airport.flying:
		mechanics.tick(delta)
		mechanics.refresh()
		update_camera(delta)
		return
	if mechanics.outcome.visible:
		update_camera(delta)
		return
	var axes := Vector2.ZERO
	if not mechanics.blocked() or hud.phone.device.walk_camera():
		axes = touch_motion if mobile else Vector2(float(Session.held(KEY_D)) - float(Session.held(KEY_A)), float(Session.held(KEY_S)) - float(Session.held(KEY_W)))
	if hud.phone.device.walk_camera(): axes += hud.phone.device.camera_stick.axis
	if entering_or_exiting:
		pass
	elif driving:
		car.drive(delta,-axes.y,axes.x,brake or Session.held(KEY_SPACE),time_index==2,true,false,touch_controls.service_brake() if touch_controls!=null else 0.0)
	elif not mechanics.buses.riding:
		var movement := Basis(Vector3.UP,yaw) * Vector3(axes.x,0,axes.y).limit_length()
		player.move_player(delta,movement,Session.held(KEY_SHIFT) or (mobile and axes.length() > .9),(jump or Session.held(KEY_SPACE)) and not mechanics.phone_open)
		if player.health <= 0 or player.position.y < -5:
			player.heal()
			player.stand_at(spawn + Vector3.UP*.14)
	jump = false
	traffic.tick(delta)
	mechanics.tick(delta)
	update_camera(delta)
	if courier_notice_time > 0.0:
		courier_notice_time -= delta
		if courier_notice_time <= 0.0: courier_notice.hide()
	refresh_in -= delta
	if refresh_in <= 0.0:
		refresh_in = .16
		refresh_hud()

func update_camera(delta: float) -> void:
	if tank_controls!=null and tank_controls.apply_view(): return
	if mechanics!=null and mechanics.airport!=null and mechanics.airport.flying:
		mechanics.airport.view()
		return
	if mechanics!=null and mechanics.scoped:
		camera.global_position = player.global_position+Vector3.UP*1.60
		camera.rotation = Vector3(-pitch+weapons.recoil,yaw,0)
		return
	if first_person!=null and first_person.view(Vector3(-pitch+weapons.recoil,yaw,0)): return
	if aim_camera.blend>0 and not driving and mechanics.usable():
		aim_camera.apply(camera,player,Vector3(-pitch+weapons.recoil,yaw,0))
		return
	var focus := (car.global_position + Vector3.UP*1.65) if driving else player.global_position + Vector3.UP*1.53
	var orbit := Basis.from_euler(Vector3(-pitch,yaw,0)) * Vector3.BACK
	var range_m=7.9 if driving else 5.0
	if driving and tank_controls!=null:range_m=tank_controls.camera_distance(range_m)
	var ideal:Vector3=focus+orbit*range_m
	var query := PhysicsRayQueryParameters3D.create(focus,ideal,Motion.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty(): ideal = hit.position - orbit * .61
	camera.position = camera.position.lerp(ideal, minf(delta * 19.0, 1.0))
	if camera.position.distance_squared_to(focus)>.02: camera.look_at(focus)

func controlled_position() -> Vector3:
	return car.global_position if driving else player.global_position

func network_pose() -> Dictionary:
	if aviation!=null and aviation.piloted!=null:
		return {"at":player.global_position,"heading":float(aviation.piloted.rotation.y),"bank":aviation.piloted.visual.rotation,"model":"","mode":"plane","nickname":Session.nickname,"character":family.active,"speed":0.0,"air":true}
	var vehicle := car if driving else null
	return {"at":controlled_position(),"heading":float(vehicle.rotation.y if vehicle!=null else player.avatar.rotation.y),
		"bank":Vector3.ZERO,"model":str(vehicle.get_meta("model_id","sedan")) if vehicle!=null else "",
		"mode":"car" if vehicle!=null else "foot","nickname":Session.nickname,"character":family.active if family!=null else "bakhtiyor",
		"speed":float(clampf(player.get_real_velocity().length(),0,9)),"air":player.velocity.y>.7}

func network_clock() -> Vector2:
	return Vector2(mechanics.clock,mechanics.weather.elapsed)

func apply_network_clock(time: float,weather_at: float) -> void:
	if absf(mechanics.clock-time)>1.6: mechanics.clock = fposmod(time,1800.0)
	var signal_time := fposmod(time/1.5,36.0)
	if absf(wrapf(traffic.signals.elapsed-signal_time,-18.0,18.0))>1.6:
		traffic.signals.elapsed = signal_time
		traffic.signals.refresh()
	mechanics.weather.set_elapsed(weather_at)

func _exit_tree() -> void:
	if not persistence_enabled and not progress_file.is_empty(): DirAccess.remove_absolute(progress_file)

func refresh_hud() -> void:
	var current := car.global_position if driving else player.global_position
	var distance := roundi(Vector2(current.x-target.position.x,current.z-target.position.z).length())
	if target.visible and distance < 12:
		target.hide()
		map_view.route.clear()
	var street: String = street_names.get(route_graph.get_closest_point(current), "")
	if target.visible:
		hud_status.text = "Метка · %d м" % distance
	elif street.is_empty():
		hud_status.text = "ОЗ %d / %d" % [player.health,player.MAX_HEALTH]
	else:
		hud_status.text = street
	if driving:
		touch_hint.text = "%d км/ч   ·   %s" % [roundi(absf(car.speed)*3.6), "⇈ · Ускорение   Ручник + руль — дрифт" if mobile else "E · Выйти   Shift · Ускорение   Пробел + руль · Дрифт"]
		if car.drifting: touch_hint.text += "   ·   ДРИФТ %.0f м" % car.drift_distance
	elif traffic.nearby_takeover(player.global_position)!=null:
		touch_hint.text = "Захватить машину" if mobile else "E · Захватить машину"
	elif nearby_car()!=null:
		touch_hint.text = "Сесть в машину" if mobile else "E · Сесть в машину"
	else:
		touch_hint.text = "Слева — движение   Справа — камера" if mobile else "WASD · Ходьба   Shift · Бег   Мышь · Камера"
	if drive_button != null:
		drive_button.text = "Выйти" if driving else ("Захватить" if traffic.nearby_takeover(player.global_position)!=null else "Сесть")
		drive_button.disabled = not driving and nearby_car()==null and traffic.nearby_takeover(player.global_position)==null
	var order: Dictionary = courier.destination()
	var distance_to_order := roundi(current.distance_to(order.at))
	if courier.at_counter(current):
		var caption: String = "Выйди из машины" if driving else courier.caption()
		var action := caption if mobile or driving else "%s · %s" % [Session.key_name(KEY_F), caption]
		courier_text.text = "%s  ·  оплата $%d  ·  баланс $%d" % [action, courier.payout(), courier.wallet]
	else:
		courier_text.text = "Курьер · %s · %d м  ·  $%d" % [order.title, distance_to_order, courier.wallet]
	if courier_button != null:
		courier_button.visible = not driving and not mechanics.blocked() and courier.at_counter(current)
		courier_button.text = courier.caption()
	if mechanics!=null and mechanics.armory!=null: mechanics.refresh()

func interact_car() -> void:
	if mechanics.blocked() or mechanics.access.active or mechanics.buses.riding: return
	if not driving:
		var source: AnimatableBody3D = traffic.nearby_takeover(player.global_position)
		if source!=null:
			take_over_car(source)
			return
		var closest := nearby_car()
		if closest==null: return
		car = closest
	elif absf(car.speed) > 2.0: return
	var plan: Dictionary = mechanics.access.choose(self,car,not driving)
	if plan.is_empty():
		show_notice("Рядом с дверью нет места")
		return
	active_car = car
	mechanics.access.start(self,car,plan,not driving)

func nearby_car() -> CharacterBody3D:
	var nearest: CharacterBody3D
	var distance := 3.7*3.7
	for vehicle in parked_cars:
		if not is_instance_valid(vehicle): continue
		var gap := player.global_position.distance_squared_to(vehicle.global_position)
		if gap<distance:
			distance = gap
			nearest = vehicle
	return nearest

func take_over_car(source: AnimatableBody3D) -> void:
	var result: Dictionary = traffic.prepare_takeover(self,source)
	if result.is_empty():
		show_notice("Подойди к свободной водительской двери")
		return
	car = result.car
	car.name = "Taken_"+source.model_id
	car.set_meta("model_id",source.model_id)
	car.uses_fuel = true
	car.collision_layer = Motion.CAR
	car.character_struck.connect(func(_actor,_speed): law.report(true,true))
	parked_cars.append(car)
	var driver: CharacterBody3D = traffic.make_evicted_driver(self)
	traffic.replace_taken_car(source)
	active_car = car
	vehicle_access.start(self,car,result.plan,true,driver)

func set_destination(at: Vector3) -> void:
	var from := controlled_position()
	map_view.route = route_between(from, at)
	if not map_view.route.is_empty() and map_view.route[-1].distance_to(at)>1:
		map_view.route.append(at)
	target.position = at + Vector3.UP * 5.0
	target.show()
	map_view.queue_redraw()
	refresh_hud()

func route_between(from: Vector3, to: Vector3) -> PackedVector3Array:
	var first := route_graph.get_closest_point(from)
	var last := route_graph.get_closest_point(to)
	if first<0 or last<0: return PackedVector3Array()
	var path := route_graph.get_point_path(first,last)
	if not path.is_empty() or route_main_ids.is_empty(): return path
	# Isolated service yards must not make the route button silently fail.
	return route_graph.get_point_path(route_anchor(first),route_anchor(last))

func route_anchor(id: int) -> int:
	if route_anchor_cache.has(id): return route_anchor_cache[id]
	var at := route_graph.get_point_position(id)
	var nearest := id; var distance := INF
	for candidate in route_main_ids:
		if not route_graph.has_point(candidate): continue
		var gap := route_graph.get_point_position(candidate).distance_squared_to(at)
		if gap<distance: distance = gap; nearest = candidate
	route_anchor_cache[id] = nearest
	return nearest

func refresh_courier_map() -> void:
	map_view.courier_at = courier.destination().at
	map_view.courier_label = courier.caption()
	if map_view.visible:
		var path := route_between(controlled_position(), map_view.courier_at)
		if not path.is_empty(): path.append(map_view.courier_at)
		map_view.courier_route = path
		map_view.queue_redraw()
	refresh_hud()

func track_courier() -> void:
	target.hide()
	map_view.route.clear()
	refresh_courier_map()

func interact_courier() -> void:
	if not map_view.visible:
		courier.interact(controlled_position(), driving)

func show_courier_notice(message: String) -> void:
	courier_notice.text = message
	courier_notice_time = 3.65
	courier_notice.show()

func toggle_map() -> void:
	if mechanics.phone_open or mechanics.armory.visible or mechanics.inventory.visible or mechanics.access.active: return
	map_view.visible = not map_view.visible
	map_view.view_camera = camera
	map_view.player_at = car.global_position if driving else player.global_position
	refresh_courier_map()
	touch_motion = Vector2.ZERO
	steer_finger = -1
	view_finger = -1
	update_mouse()

func update_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if mobile or (mechanics!=null and mechanics.armory!=null and mechanics.blocked()) or map_view.visible else Input.MOUSE_MODE_CAPTURED

func leave() -> void:
	preload("res://game_resume.gd").leave(self)

func turn_camera(by: Vector2) -> void:
	if mechanics.blocked(): return
	var speed: float = .0033 * Session.camera_sensitivity / 100.0
	if tank_controls!=null: speed*=tank_controls.look_scale()
	yaw -= by.x * speed
	pitch = clampf(pitch + by.y * speed, -1.35 if first_person!=null and first_person.enabled else -.22,1.30 if first_person!=null and first_person.enabled else .91)

func _unhandled_input(event: InputEvent) -> void:
	if football!=null and football.consume_input(event): return
	if first_person!=null and first_person.consume_input(event): return
	if tank_controls!=null and tank_controls.consume_input(event): return
	if professions!=null and professions.consume_input(event): return
	if aviation!=null and aviation.consume_input(event): return
	if story!=null and story.consume_input(event): return
	if family!=null and family.switching>=0: return
	if touch_controls!=null and touch_controls.handle(event): return
	if event is InputEventKey and event.pressed and not event.echo:
		var command = Session.command(event.physical_keycode)
		if story!=null and story.handle_key(command): return
		if command==KEY_TAB and not mechanics.blocked():
			family.request_switch()
			get_viewport().set_input_as_handled()
			return
	if mechanics.input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := Session.command(event.physical_keycode)
		if key == KEY_M: toggle_map()
		if key == KEY_ESCAPE:
			if map_view.visible: toggle_map()
			else: leave()
		if key == KEY_E: interact_car()
	if mechanics.blocked(): return
	if event is InputEventMouseMotion and not mobile:
		turn_camera(event.relative)
	if mobile and event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < get_viewport().get_visible_rect().size.x*.48 and steer_finger < 0:
				steer_finger = event.index
				touch_origin = event.position
			elif view_finger < 0: view_finger = event.index
		else:
			if event.index == steer_finger:
				steer_finger = -1
				touch_motion = Vector2.ZERO
			if event.index == view_finger: view_finger = -1
	if mobile and event is InputEventScreenDrag:
		if event.index == steer_finger: touch_motion = ((event.position-touch_origin)/65.0).limit_length()
		if event.index == view_finger: turn_camera(event.relative)

func ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,Motion.WORLD))

func exit_space_is_clear(at: Vector3, ignore_player: bool = false) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = .32
	shape.height = 1.76
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = at+Vector3.UP*.90
	query.collision_mask = Motion.WORLD | Motion.CAR | Motion.RESIDENT | (0 if ignore_player else Motion.PLAYER)
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func show_notice(message: String) -> void:
	show_courier_notice(message)

func arrest_player() -> void:
	mechanics.recover(true)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST,NOTIFICATION_APPLICATION_PAUSED] and mechanics!=null and is_node_ready():
		mechanics.save_inventory()

func touch_look(relative: Vector2) -> void:
	if first_person!=null and first_person.car_look(relative):return
	turn_camera(relative)
