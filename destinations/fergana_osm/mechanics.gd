extends Node3D
const DayCycle = preload("res://game_day_cycle.gd")

const Weapons = preload("res://game_weapons.gd")
const Crowd = preload("res://destinations/fergana_osm/crowd.gd")
const Law = preload("res://destinations/fergana_osm/law.gd")
const Buses = preload("res://destinations/fergana_osm/buses.gd")
const Outcome = preload("res://game_player_outcome.gd")
const Access = preload("res://game_vehicle_access.gd")
const Chart = preload("res://destinations/fergana_osm/area_map.gd")
const Session = preload("res://game_session.gd")
const Settings = preload("res://game_settings.gd")
const Escalation = preload("res://game_escalation.gd")
const Radio = preload("res://game_radio.gd")
const Weather = preload("res://game_weather.gd")
const AirportService = preload("res://destinations/fergana_osm/airport_service.gd")
const ARMORY := Vector3(912,.04,643)

var world: Node3D
var owns: Array[int] = [0,1]
var weapons: Node3D
var crowd: Node3D
var law: Node3D
var buses: Node3D
var access := Access.new()
var outcome := Outcome.new()
var phone_open := false
var aiming := false
var scoped := false
var armory: PanelContainer
var inventory: PanelContainer
var inventory_buttons: Array[Button] = []
var rows: Array[Dictionary] = []
var save_in := -1.0
var frame: Control
var trigger_button: Button
var boost_button: Button
var boosting = false
var aim_button: Button
var phone_button: Button
var bus_chart: Control
var radio := Radio.new()
var weather := Weather.new()
var settings: Control
var clock := 420.0
var airport: Node

func install(city: Node3D) -> void:
	world = city
	weapons = Weapons.new()
	add_child(weapons)
	weapons.assemble(world.player)
	var saved := ConfigFile.new()
	if saved.load(world.progress_file) == OK:
		weapons.restore_inventory(saved,owns)
		clock = fposmod(float(saved.get_value("fergana_centre","clock",clock)),1800.0)
	add_child(radio)
	add_child(weather)
	weather.install(world.camera)
	weather.set_particle_budget(Session.performance==Session.HIGH_FPS)
	if saved.has_section("fergana_centre"):
		radio.tune(int(saved.get_value("fergana_centre","radio",0)))
		weather.set_elapsed(float(saved.get_value("fergana_centre","weather",0.0)),true)
	weapons.ammo_changed.connect(func(): save_in = .6)
	weapons.empty_magazine.connect(world.show_notice.bind("Нет патронов"))
	weapons.headshot_landed.connect(world.show_notice.bind("Попадание в голову"))
	world.weapons = weapons
	crowd = Crowd.new()
	add_child(crowd)
	crowd.install(world)
	world.crowd = crowd
	law = Law.new()
	add_child(law)
	law.install(world,crowd)
	law.extra_witness = func(point: Vector3):
		for driver in world.traffic.evicted_drivers:
			if not driver.defeated and driver.global_position.distance_squared_to(point)<48.0*48.0 and world.ray(driver.global_position+Vector3.UP*1.5,point).is_empty(): return true
		return false
	law.response_range = 218.0
	world.law = law
	weapons.used_weapon.connect(law.report)
	world.car.character_struck.connect(func(_actor,_speed): law.report(true,true))
	buses = Buses.new()
	add_child(buses)
	buses.install(world)
	if world.data.has("airport"):
		airport = AirportService.new()
		add_child(airport)
		airport.install(world)
	add_child(outcome)

func build_interface() -> void:
	var hud: CanvasLayer = world.hud
	frame = hud.minimap.get_parent()
	if airport!=null: airport.build_interface(frame)
	var phone_map := Chart.new()
	phone_map.phone_mode = true
	var points: Array[Dictionary] = []
	var sites: Array[Dictionary] = world.landmarks.duplicate()
	if not sites.any(func(place): return place.get("id")==-101): sites.append({"id":-101,"title":"Оружейный магазин","icon":"armory","at":ARMORY})
	sites.append({"title":"Курьер · почтамт","at":world.courier.DEPOT.at})
	phone_map.install(world.data,sites)
	for i in sites.size():
		points.append({"id":str(i),"name":sites[i].title,"detail":sites[i].title,"position":sites[i].at})
	hud.phone.install_local_chart(phone_map,points)
	preload("res://destinations/fergana_osm/places.gd").install_directory(hud.phone,phone_map,points)
	hud.phone.route_requested.connect(func(id):
		if id == "courier":
			world.track_courier()
		elif str(id).is_valid_int():
			world.set_destination(points[int(id)].position)
		set_phone(false))
	hud.phone.courier_requested.connect(func():
		world.track_courier()
		set_phone(false)
		world.toggle_map())
	hud.phone.close_requested.connect(set_phone.bind(false))
	hud.phone.driver_button.hide()
	hud.phone.driver_info.hide()
	for child in hud.phone.pages.jobs.get_children():
		if child is Label and child.text=="Работа в такси": child.hide()
	var apps: Control = hud.phone.find_child("App_transit",true,false).get_parent()
	hud.phone.add_app(apps,"bus","▣\nАвтобусы",Color("285b51"))
	var page: VBoxContainer = hud.phone.add_page(hud.phone.pages.transit.get_parent(),"bus")
	build_bus_app(page)
	build_armory()
	var storefront = load("res://destinations/fergana_osm/armory_shop.gd").new()
	world.add_child(storefront)
	storefront.install(ARMORY)
	build_inventory()
	var label := Label3D.new()
	label.name = "ArmoryMarker"
	label.text = "ОРУЖЕЙНЫЙ МАГАЗИН"
	label.position = ARMORY + Vector3.UP*5.0
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 44
	label.pixel_size = .008
	label.visibility_range_end = 110
	world.add_child(label)
	if world.mobile: build_touch()

func build_bus_app(page: VBoxContainer) -> void:
	var lines := OptionButton.new()
	lines.name = "FerganaBusLines"
	lines.fit_to_longest_item = false
	lines.add_item("Все маршруты")
	for route: Dictionary in buses.routes: lines.add_item("%s · %s" % [route.name,route.destination])
	page.add_child(lines)
	bus_chart = Chart.new()
	bus_chart.phone_mode = true
	bus_chart.custom_minimum_size.y = 220
	page.add_child(bus_chart)
	var markers: Array[Dictionary] = []
	bus_chart.install(world.data,markers)
	var station_picker := OptionButton.new()
	station_picker.name = "FerganaBusStops"
	station_picker.fit_to_longest_item = false
	page.add_child(station_picker)
	var go := Settings.button(page,"Путь к остановке")
	go.disabled = true
	go.pressed.connect(func():
		var player_stop: Vector3 = station_picker.get_selected_metadata()
		world.set_destination(player_stop)
		set_phone(false))
	station_picker.item_selected.connect(func(index: int): go.disabled = index==0)
	bus_chart.point_selected.connect(func(index):
		world.set_destination(bus_chart.points[index].at)
		set_phone(false))
	var scope: Label = Settings.title(page,"Остановки в границах игровой карты",12,Settings.SOFT)
	scope.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lines.item_selected.connect(func(index: int): refresh_bus_app(index,station_picker,go))
	refresh_bus_app(0,station_picker,go)

func refresh_bus_app(index: int, station_picker: OptionButton, go: Button) -> void:
	var selected: Dictionary = buses.routes[index-1] if index>0 else {}
	var number := str(selected.get("name",""))
	var marks: Array[Dictionary] = []
	for platform: Dictionary in buses.stations.values():
		if number.is_empty() or number in platform.lines:
			marks.append({"title":platform.title,"at":platform.at,"icon":"bus_stop"})
	bus_chart.landmarks = marks
	bus_chart.waypoint = -1
	bus_chart.bus_routes.assign(buses.map_routes().filter(func(route): return number.is_empty() or route.name==number))
	bus_chart.queue_redraw()
	station_picker.clear()
	station_picker.add_item("Выберите остановку" if index>0 else "Выберите маршрут")
	station_picker.disabled = index==0
	go.disabled = true
	if index==0: return
	for service: Array in selected.services:
		if service.is_empty(): continue
		station_picker.add_separator(service[0].destination)
		for stop: Dictionary in service:
			station_picker.add_item(stop.title)
			station_picker.set_item_metadata(station_picker.item_count-1,stop.at)

func build_touch() -> void:
	world.touch_controls = preload("res://destinations/fergana_osm/touch.gd").new()
	world.touch_controls.game = world
	frame.add_child(world.touch_controls)
	world.touch_controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func build_armory() -> void:
	armory = PanelContainer.new()
	armory.add_theme_stylebox_override("panel",Settings.panel())
	frame.add_child(armory)
	armory.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	armory.offset_left = -280
	armory.offset_right = 280
	armory.offset_top = -247
	var stack := VBoxContainer.new()
	armory.add_child(stack)
	Settings.title(stack,"Оружие и патроны",24,Settings.ACCENT)
	for slot in range(1,Weapons.ITEMS.size()):
		var row := HBoxContainer.new()
		stack.add_child(row)
		var title := Settings.title(row,Weapons.ITEMS[slot].name,16,Settings.INK)
		title.custom_minimum_size.x = 220
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var buy := Settings.button(row,"Купить")
		buy.pressed.connect(purchase.bind(slot,false))
		var ammo := Settings.button(row,"Патроны")
		ammo.pressed.connect(purchase.bind(slot,true))
		rows.append({"buy":buy,"ammo":ammo})
	Settings.button(stack,"Закрыть").pressed.connect(show_armory.bind(false))
	armory.hide()

func build_inventory() -> void:
	inventory = PanelContainer.new()
	inventory.add_theme_stylebox_override("panel",Settings.panel())
	frame.add_child(inventory)
	inventory.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	inventory.offset_left = -200
	inventory.offset_right = 200
	inventory.offset_top = -238
	var stack := VBoxContainer.new()
	inventory.add_child(stack)
	Settings.title(stack,"Снаряжение",23,Settings.ACCENT)
	for slot in Weapons.ITEMS.size():
		var button := Settings.button(stack,Weapons.ITEMS[slot].name)
		button.pressed.connect(equip.bind(slot))
		inventory_buttons.append(button)
	Settings.button(stack,"Перезарядить").pressed.connect(func():
		weapons.begin_reload()
		show_inventory(false))
	Settings.button(stack,"Убрать оружие").pressed.connect(func():
		weapons.select_slot(-1)
		show_inventory(false))
	Settings.button(stack,"Закрыть").pressed.connect(show_inventory.bind(false))
	inventory.hide()
	var layer := CanvasLayer.new()
	layer.layer = 18
	add_child(layer)
	settings = Settings.new()
	settings.context_world=world
	settings.menu_exit = world.leave
	layer.add_child(settings)
	settings.visibility_changed.connect(func():
		if settings.visible: weapons.release_trigger()
		else:
			world.camera.far = 420.0 if Session.performance==Session.HIGH_FPS else 670.0
			world.sun.directional_shadow_max_distance = 50.0 if Session.performance==Session.HIGH_FPS else 95.0
			weather.set_particle_budget(Session.performance==Session.HIGH_FPS))
	var preferences := Settings.button(frame,"Настройки")
	preferences.position = Vector2(651,20)
	preferences.pressed.connect(settings.open)

func blocked() -> bool:
	return phone_open or world.map_view.visible or armory.visible or inventory.visible or outcome.visible or settings.visible or (airport!=null and airport.blocked())

func usable() -> bool:
	return not blocked() and not world.driving and not buses.riding and not access.active and world.player.phone_phase<=.01

func set_phone(open: bool) -> void:
	if open and airport!=null and airport.blocked(): return
	if open and (world.map_view.visible or access.active or armory.visible or inventory.visible): return
	phone_open = open
	world.player.phone_in_use = open and world.player.active
	weapons.release_trigger()
	world.hud.phone.present(open)
	world.touch_motion = Vector2.ZERO
	world.update_mouse()

func show_inventory(open: bool) -> void:
	if open and (blocked() or access.active): return
	inventory.visible = open
	for i in inventory_buttons.size(): inventory_buttons[i].disabled = not owns.has(i)
	weapons.release_trigger()
	world.touch_motion = Vector2.ZERO
	world.update_mouse()

func equip(slot: int) -> void:
	if not owns.has(slot):
		world.show_notice("Купи оружие в магазине")
		return
	weapons.select_slot(slot)
	show_inventory(false)

func show_armory(open: bool) -> void:
	if open and (blocked() or world.controlled_position().distance_to(ARMORY)>4.0 or world.driving): return
	if open and law.level>0:
		world.show_notice("Сначала уйди от погони")
		return
	armory.visible = open
	refresh_armory()
	weapons.release_trigger()
	world.update_mouse()

func refresh_armory() -> void:
	for i in rows.size():
		var slot := i+1
		rows[i].buy.visible = slot!=Weapons.GRENADE_SLOT
		rows[i].buy.disabled = owns.has(slot)
		rows[i].buy.text = "Куплено" if owns.has(slot) else "$%d" % Weapons.PRICES[slot]
		rows[i].ammo.text = "×%d · $%d" % [Weapons.AMMO_PACKS[slot],Weapons.AMMO_PRICES[slot]]
		rows[i].ammo.disabled = not owns.has(slot) and slot!=Weapons.GRENADE_SLOT

func purchase(slot: int, ammunition: bool) -> void:
	if not armory.visible or world.player.position.distance_to(ARMORY)>4.0 or law.level>0: return
	if slot<1 or slot>=Weapons.ITEMS.size(): return
	var grenade := slot==Weapons.GRENADE_SLOT
	if not grenade and owns.has(slot)!=ammunition: return
	var price: int = Weapons.AMMO_PRICES[slot] if ammunition or grenade else Weapons.PRICES[slot]
	if not Session.can_pay(world.courier.wallet,price):
		world.show_notice("Не хватает денег")
		return
	if not weapons.preload_equipment(slot): return
	var previous: Array = [owns.duplicate(),weapons.reserves.duplicate()]
	if not owns.has(slot): owns.append(slot)
	if ammunition or grenade: weapons.reserves[slot] = mini(9999,weapons.reserves[slot]+Weapons.AMMO_PACKS[slot])
	if not save_inventory(-price):
		owns.assign(previous[0])
		weapons.reserves.assign(previous[1])
		return
	refresh_armory()
	world.refresh_hud()
	world.show_notice("Оплачено · $%d" % price)

func save_inventory(balance_change: int = 0) -> bool:
	if balance_change<0 and Session.world_rules().unlimited_money: balance_change = 0
	var data := ConfigFile.new()
	var error := data.load(world.progress_file)
	if error!=OK and error!=ERR_FILE_NOT_FOUND: return false
	var balance := maxi(0,int(data.get_value("courier","wallet",Session.STARTING_DOLLARS)))
	if balance+balance_change<0: return false
	weapons.save_inventory(data,owns)
	if world.get("family")!=null: world.family.write_to(data)
	data.set_value("courier","wallet",balance+balance_change)
	data.set_value("fergana_centre","clock",clock)
	data.set_value("fergana_centre","weather",weather.elapsed)
	data.set_value("fergana_centre","radio",radio.station)
	if not world.courier.write_state(data):
		world.show_notice("Не удалось сохранить снаряжение")
		return false
	world.courier.read_state(data)
	save_in = -1.0
	return true

func interact() -> void:
	var home = world.get_node_or_null("CareerHousing")
	if home!=null and home.interact(): return
	if world.get("story")!=null and world.story.interact(): return
	if phone_open or world.map_view.visible or inventory.visible: return
	if armory.visible:
		show_armory(false)
		return
	if buses.riding:
		world.show_notice(buses.interact(world.player))
		return
	if access.active or world.driving: return
	if airport!=null and airport.interact(): return
	if world.player.position.distance_to(ARMORY)<4.0:
		show_armory(true)
		return
	if world.courier.at_counter(world.player.global_position):
		world.interact_courier()
		return
	if not buses.nearby_stop(world.player.position).is_empty():
		var message: String = buses.interact(world.player)
		if not message.is_empty(): world.show_notice(message)
		return
	world.interact_courier()

func advance(delta: float) -> bool:
	if airport!=null and airport.flying:
		airport.advance(delta)
		return true
	if outcome.advance(delta): return true
	if world.player.health<=0:
		recover(false)
		return true
	if access.active:
		world.car.drive(delta,0,0,true,false)
		if access.advance(world,delta):
			world.driving = access.entering
			if not world.driving: world.active_car = null
		return true
	return false

func tick(delta: float) -> void:
	# The shared real-time DayCycle owns clock advancement.
	world.time_index = 2 if clock>=900.0 else 0
	weather.advance(delta)
	if airport!=null and airport.flying:
		radio.sync(false)
		return
	radio.sync(world.driving)
	buses.tick(delta,world.player)
	crowd.tick(delta,world.player)
	law.tick(delta)
	if world.player.health<=0: return
	var wants_aim := aiming if world.mobile else Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	scoped = usable() and wants_aim and weapons.selected==Weapons.SNIPER_SLOT
	world.player.avatar.visible = not scoped and not (world.first_person!=null and world.first_person.active())
	if scoped or world.first_person!=null and world.first_person.active(): world.update_camera(delta)
	weapons.tick(delta,world.camera,usable(),wants_aim)
	world.aim_camera.advance(delta,weapons.aimed and not scoped and weapons.selected!=Weapons.GRENADE_SLOT)
	world.hud.scope.visible = scoped
	world.hud.sight.visible = usable() and weapons.selected>0 and not scoped
	world.hud.sight.text = "×" if weapons.hit_flash>0 else "+"
	world.camera.fov = lerpf(world.camera.fov,20.0 if scoped else lerpf(71.0,50.0,world.aim_camera.blend),minf(delta*10.0,1.0))
	if scoped: weapons.mount.hide()
	if save_in>=0:
		save_in -= delta
		if save_in<=0: save_inventory()

func refresh() -> void:
	var hud: CanvasLayer = world.hud
	hud.cash.text = "$∞" if Session.world_rules().unlimited_money else "$%d" % world.courier.wallet
	var minutes := posmod(360+floori(clock*.8),1440)
	var time := "%02d:%02d" % [minutes/60,minutes%60]
	hud.clock.text = "%s · %s · %s" % [DayCycle.phase_name(clock),time,Weather.NAMES[weather.phase]]
	var cycle = world.get_node_or_null("DayCycle")
	if cycle!=null: cycle.apply_lighting()
	for finish in world.surface_finishes.values():
		finish.set_shader_parameter("wetness",weather.wetness)
		finish.set_shader_parameter("snow_cover",weather.snow_cover)
	hud.health.text = "ОЗ   %d / 100" % world.player.health
	hud.health_bar.value = world.player.health
	hud.pursuit.text = Escalation.stars(law.level,law.hidden_for>1.0)
	hud.equipment.visible = weapons.selected>=0
	if weapons.selected>=0:
		var slot: int = weapons.selected
		hud.equipment.text = Weapons.ITEMS[slot].name + (" · %d / %d" % [weapons.rounds[slot],weapons.reserves[slot]] if slot>0 else "")
	hud.vehicle_health.visible = world.driving
	hud.vehicle_health.text = "МАШИНА  %d%%" % roundi(world.car.durability*100.0/world.car.durability_limit())
	hud.fuel.visible = world.driving
	hud.fuel.text = "БЕНЗИН  %.1f л" % world.car.fuel
	hud.radio_station.visible = world.driving
	hud.radio_station.text = radio.station_name()
	hud.minimap.view_camera = world.camera
	hud.minimap.player_at = world.controlled_position()
	hud.minimap.courier_at = world.courier.destination().at
	hud.minimap.courier_label = world.courier.caption()
	hud.minimap.route = world.map_view.route
	hud.minimap.rebuild()
	if phone_open:
		hud.phone.refresh(time,world.courier.destination().title,world.courier.payout(),not world.courier.active.is_empty(),world.target.visible,Weather.NAMES[weather.phase],Weather.NAMES[(weather.phase+1)%weather.schedule.size()],"")
		if hud.phone.current_page=="map":
			hud.phone.chart.view_camera = world.camera
			hud.phone.chart.player_at = world.controlled_position()
			hud.phone.chart.rebuild()
		if hud.phone.current_page=="bus":
			bus_chart.view_camera = world.camera
			bus_chart.player_at = world.controlled_position()
			bus_chart.rebuild()
	var action: String = buses.prompt(world.controlled_position())
	if airport!=null and airport.nearby(): action = "F · Табло рейсов"
	if airport!=null and airport.flying: action = airport.phase
	if not action.is_empty(): hud.interaction.text = action
	elif world.player.position.distance_to(ARMORY)<5.0: hud.interaction.text = "F · Оружейный магазин"
	else: hud.interaction.text = ""
	if world.mobile:
		pass # The shared touch controller owns action visibility.

func recover(caught: bool) -> void:
	if world.get("story")!=null: world.story.fail("Герой задержан" if caught else "Герой пострадал")
	outcome.play(caught)
	law.clear()
	access.cancel()
	buses.cancel_ride()
	world.driving = false
	world.active_car = null
	world.player.heal()
	world.player.stand_at(world.spawn+Vector3.UP*.10)
	weapons.release_trigger()
	if phone_open: set_phone(false)
	show_armory(false)
	show_inventory(false)
	save_inventory()

func input(event: InputEvent) -> bool:
	if outcome.visible: return true
	if airport!=null and airport.flying: return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not world.mobile and usable():
		weapons.set_trigger(event.pressed)
	if not event is InputEventKey or not event.pressed or event.echo: return false
	var key := Session.command(event.physical_keycode)
	match key:
		KEY_UP:
			set_phone(not phone_open)
			return true
		KEY_F:
			interact()
			return true
		KEY_R:
			if world.driving: radio.tune(radio.power_station())
			elif usable(): weapons.begin_reload()
			return true
		KEY_M:
			if not world.driving: return false
			radio.tune(radio.next_station())
			return true
		KEY_X:
			weapons.select_slot(-1)
			return true
		KEY_ESCAPE:
			if airport!=null and airport.panel.visible: airport.close()
			elif phone_open: set_phone(false)
			elif armory.visible: show_armory(false)
			elif inventory.visible: show_inventory(false)
			else: settings.open()
			return true
	if key>=KEY_1 and key<=KEY_9 and usable():
		equip(key-KEY_1)
		return true
	return false
