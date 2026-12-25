extends PanelContainer

signal close_requested
signal route_requested(id: String)
signal call_requested(service: String)
signal courier_requested
signal driver_requested

const CityMap = preload("res://game_minimap.gd")
const Places = preload("res://game_locations.gd")
const TransitApp = preload("res://game_transit_app.gd")
const PALE = Color("d9e6ed")
const MUTED = Color("9bb2c2")
const GOLD = Color("ffe0a7")

var main: VBoxContainer
var app_grid: GridContainer
var home_dock: HBoxContainer
var lens_dot: Panel
var home_bar: Button
var battery_status: Control
var device: Node
var navigation: Array[String]=[]
var cached_refresh: Array=[]

var local_points: Array[Dictionary] = []
var transport_charts: Dictionary = {}
var custom_map = false
var map_tools: Node
var chart: Control
var transit: VBoxContainer
var place_picker: OptionButton
var description: Label
var status_line: Label
var job_title: Label
var job_detail: Label
var clear_route: Button
var selected_place = ""
var selected_point = Vector3.INF
var pages: Dictionary = {}
var current_page = "home"
var page_title: Label
var home_time: Label
var home_weather: Label
var map_route: Button
var map_taxi: Button
var taxi_address: Label
var driver_info: Label
var driver_button: Button
var weather_now: Label
var weather_next: Label
var reveal_tween: Tween
var reveal = 0.0
const PAGE_NAMES = {"home":"","map":"Карты","jobs":"Работа","contacts":"Звонки","weather":"Погода","transit":"Транспорт","metro":"Метро","bus":"Автобусы","river":"Речной транспорт","maglev":"Маглев","story":"Сюжет","family":"Семья","camera":"Камера","photos":"Фото","music":"Музыка","settings":"Настройки"}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(348,650)
	var shell = panel_style(Color("111c28"),Color("4b5966"),28,15)
	shell.set_border_width_all(3)
	shell.shadow_color = Color(0,0,0,.52)
	shell.shadow_size = 10
	add_theme_stylebox_override("panel",shell)
	main = VBoxContainer.new()
	main.add_theme_constant_override("separation",8)
	add_child(main)
	var status = HBoxContainer.new()
	main.add_child(status)
	status_line = label(status,"06:00",13,PALE)
	status_line.custom_minimum_size.x = 73
	var island = PanelContainer.new()
	island.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lens = CenterContainer.new()
	island.add_child(lens)
	lens_dot = Panel.new()
	lens_dot.custom_minimum_size = Vector2(52,15)
	lens_dot.add_theme_stylebox_override("panel",panel_style(Color("070e17"),Color("1c2c38"),9,0))
	lens.add_child(lens_dot)
	status.add_child(island)
	battery_status=preload("res://game_phone_status.gd").new(); status.add_child(battery_status)
	var nav = HBoxContainer.new()
	main.add_child(nav)
	var back = button(nav,"‹")
	back.name = "PhoneBack"
	back.hide()
	var spacer=Control.new(); spacer.custom_minimum_size.x=36; nav.add_child(spacer)
	back.custom_minimum_size.x = 36
	back.pressed.connect(func():
		if current_page=="transit" and transit.map.active_bus!=null: transit.show_catalogue()
		else: go_back()
	)
	page_title = label(nav,"",21,PALE)
	page_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var close = button(nav,"×")
	close.name="PhoneClose"
	close.custom_minimum_size.x = 36
	close.pressed.connect(func(): close_requested.emit())
	var viewport_body=ScrollContainer.new()
	viewport_body.name="PhonePageScroll"; viewport_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	viewport_body.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; main.add_child(viewport_body)
	var body=VBoxContainer.new(); body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	viewport_body.add_child(body)
	build_home_page(add_page(body,"home"))
	build_map_page(add_page(body,"map"))
	build_jobs_page(add_page(body,"jobs"))
	build_contacts_page(add_page(body,"contacts"))
	build_weather_page(add_page(body,"weather"))
	transit = TransitApp.new()
	add_page(body,"transit").add_child(transit)
	transit.build(self)
	transit.route_to_stop.connect(func(id):
		select_place(id)
		route_requested.emit(id)
	)
	var dock = CenterContainer.new()
	main.add_child(dock)
	home_bar = button(dock,"")
	home_bar.name = "PhoneHome"
	home_bar.custom_minimum_size = Vector2(112,10)
	home_bar.tooltip_text = "Домашний экран"
	home_bar.add_theme_stylebox_override("normal",panel_style(Color("a7b3bf"),Color("a7b3bf"),5,0))
	home_bar.add_theme_stylebox_override("hover",panel_style(Color.WHITE,Color.WHITE,5,0))
	home_bar.pressed.connect(func(): show_page("home"))
	device=preload("res://game_phone_device.gd").new(); add_child(device); device.install(self)
	show_page("home")
	hide()

func add_page(parent: VBoxContainer, id: String) -> VBoxContainer:
	var page = VBoxContainer.new()
	page.add_theme_constant_override("separation",7)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.visible = id==current_page
	parent.add_child(page)
	pages[id] = page
	return page

func present(open: bool) -> void:
	if reveal_tween!=null: reveal_tween.kill()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if open else Control.MOUSE_BEHAVIOR_DISABLED
	if open: show()
	if open and not cached_refresh.is_empty(): refresh.callv(cached_refresh)
	if device!=null: device.set_open(open)
	draw_reveal(reveal)
	var target = 1.0 if open else 0.0
	reveal_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	reveal_tween.tween_method(draw_reveal,reveal,target,maxf(.01,absf(target-reveal)*(.31 if open else .19)))
	if not open: reveal_tween.tween_callback(hide)
	if open: fit_to_viewport.call_deferred()

func fit_to_viewport() -> void:
	if not is_inside_tree(): return
	var screen=get_viewport_rect().size
	var fixed=Vector2(minf(348,screen.x-24),minf(650,screen.y-32))
	custom_minimum_size=fixed
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left=-fixed.x-16; offset_right=-16; offset_top=-fixed.y-16; offset_bottom=-16

func draw_reveal(value: float) -> void:
	reveal = value
	pivot_offset = Vector2(size.x*.5,size.y)
	scale = Vector2.ONE*lerpf(.955,1.0,value)
	rotation = lerpf(.022,0,value)
	modulate.a = value

func go_back() -> void:
	if current_page=="home": close_requested.emit()
	elif not navigation.is_empty(): show_page(navigation.pop_back(),false)
	else: show_page("home",false)

func show_page(id: String,remember: bool=true) -> void:
	if not pages.has(id): return
	if remember and id!=current_page:
		navigation.append(current_page)
		if navigation.size()>20: navigation.pop_front()
	current_page = id
	var scroll=find_child("PhonePageScroll",true,false) as ScrollContainer
	if scroll!=null: scroll.scroll_vertical=0
	page_title.text = PAGE_NAMES.get(id,id)
	for key in pages:
		pages[key].visible = key==id
	fit_to_viewport.call_deferred()
	if device!=null: device.on_page(id)
	constrain_page(pages[id])
	if id=="map" and map_tools!=null: map_tools.refresh()
	if id=="transit" and not custom_map:
		transit.show_catalogue()
		transit.refresh(chart.altitude_center)

func build_home_page(page: VBoxContainer) -> void:
	home_time = label(page,"06:00",46,Color("f5f4ed"))
	home_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	home_weather = label(page,"",15,Color("acc6db"))
	home_weather.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var apps = GridContainer.new()
	apps.columns = 4
	app_grid=apps
	apps.add_theme_constant_override("h_separation",8)
	apps.add_theme_constant_override("v_separation",8)
	page.add_child(apps)
	for item in [
		["map","⌖\nКарты","29546a"],["contacts","☎\nТелефон","285749"],
		["jobs","▤\nРабота","584568"],["weather","☁\nПогода","374e72"],
		["transit","⇄\nТранспорт","226066"]
	]:
		add_app(apps,item[0],item[1],Color(item[2]))
	home_dock=HBoxContainer.new(); home_dock.add_theme_constant_override("separation",8); page.add_child(home_dock)

func add_app(apps: Container,key: String,caption: String,color: Color) -> void:
	if key in ["family","football"]: return
	var app=make_app(apps,key,caption.split("\n")[-1])
	app.find_child("Icon",true,false).color=color

func make_app(apps: Container,key: String,caption: String) -> Button:
	var app=Button.new(); app.name="App_"+key; app.focus_mode=Control.FOCUS_NONE
	app.custom_minimum_size=Vector2(64,82); app.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var plain=StyleBoxFlat.new(); plain.bg_color=Color(0,0,0,0)
	app.add_theme_stylebox_override("normal",plain); app.add_theme_stylebox_override("hover",plain); app.add_theme_stylebox_override("pressed",plain)
	apps.add_child(app)
	var icon=preload("res://game_phone_icon.gd").new(); icon.name="Icon"; icon.kind=key; icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if device!=null: icon.samsung=device.model=="samsung"
	app.add_child(icon); icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	icon.offset_left=-25; icon.offset_right=25; icon.offset_top=0; icon.offset_bottom=50
	var title=Label.new(); title.name="Caption"; title.text=caption; title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.set_meta("phone_ru",caption)
	if device!=null: title.text=device.text(caption)
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; title.add_theme_font_size_override("font_size",12)
	title.add_theme_color_override("font_outline_color",Color("10202a")); title.add_theme_constant_override("outline_size",3)
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE; app.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); title.offset_top=-28; title.offset_bottom=0
	app.pressed.connect(func(): show_page(key))
	return app

func build_map_page(page: VBoxContainer) -> void:
	chart = CityMap.new()
	chart.overview = true
	chart.custom_minimum_size.y = 280
	page.add_child(chart)
	chart.marker_selected.connect(select_place)
	chart.point_selected.connect(select_point)
	place_picker = OptionButton.new()
	place_picker.fit_to_longest_item=false; place_picker.clip_text=true
	place_picker.custom_minimum_size.y = 32
	place_picker.add_theme_font_size_override("font_size",15)
	place_picker.add_theme_stylebox_override("normal",panel_style(Color("233b4a"),Color("43606e"),7,7))
	for spot in Places.map_points(): add_map_place(spot)
	place_picker.selected = -1
	place_picker.text = "Выбрать место"
	page.add_child(place_picker)
	place_picker.item_selected.connect(func(index): select_place(str(place_picker.get_item_metadata(index))))
	description = label(page,"Кликни по карте, чтобы поставить метку.",14,MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.y = 44
	var actions = HBoxContainer.new()
	page.add_child(actions)
	map_route = button(actions,"Проложить маршрут",true)
	map_route.name = "RouteToPlace"
	map_route.disabled = true
	map_route.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_route.pressed.connect(func():
		if map_tools!=null: map_tools.start()
		else: route_requested.emit(selected_place))
	clear_route = button(actions,"Сбросить")
	clear_route.custom_minimum_size.x=80
	clear_route.pressed.connect(func():
		clear_selection()
		route_requested.emit("")
	)
	map_taxi = button(page,"Вызвать такси · $28")
	map_taxi.name = "MapTaxi"
	map_taxi.disabled = true
	map_taxi.pressed.connect(func():
		if map_tools!=null and custom_map: map_tools.call_taxi()
		else: call_requested.emit("taxi"))
	map_tools = preload("res://game_phone_travel.gd").new()
	map_tools.name = "PhoneTravel"
	add_child(map_tools)
	map_tools.install(self)
	preload("res://game_phone_map.gd").install(chart)

func build_jobs_page(page: VBoxContainer) -> void:
	label(page,"Курьерская служба",21,GOLD)
	job_title = label(page,"",18,PALE)
	job_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	job_detail = label(page,"",15,MUTED)
	job_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var route = button(page,"Маршрут к доставке",true)
	route.name = "CourierRoute"
	route.pressed.connect(func():
		if custom_map: courier_requested.emit()
		else: route_requested.emit(""))
	label(page,"Работа в такси",21,GOLD)
	driver_info = label(page,"Сядь в личную машину и возьми заказ. Забери пассажира и отвези его к месту назначения.",14,MUTED)
	driver_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	driver_button = button(page,"Взять заказ такси")
	driver_button.name = "StartTaxiWork"
	driver_button.pressed.connect(func(): driver_requested.emit())

func build_contacts_page(page: VBoxContainer) -> void:
	label(page,"Контакты города",21,GOLD)
	var calls = [
		["pizza","Заказать пиццу · $18"],
		["meal","Заказать горячий обед · $12"],
		["taxi","Вызвать такси · $28"],
		["tow","Эвакуатор и ремонт · $45"],
	]
	for entry in calls:
		var service: String = entry[0]
		var call = button(page,entry[1])
		call.name = "Call_"+service
		call.pressed.connect(func(): call_requested.emit(service))
	taxi_address = label(page,"Адрес для такси выбирается в Картах.",13,MUTED)
	taxi_address.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var jobs = button(page,"Курьерская служба  ·  текущее задание")
	jobs.pressed.connect(func(): show_page("jobs"))
	for item in [["home_garage","Личный гараж · на карте"],["car_market","Авторынок · на карте"]]:
		var destination: String = item[0]
		var contact = button(page,item[1])
		contact.pressed.connect(func(): show_contact(destination))

func build_weather_page(page: VBoxContainer) -> void:
	weather_now = label(page,"",31,PALE)
	weather_next = label(page,"",15,MUTED)

func show_contact(id: String) -> void:
	select_place(id)
	show_page("map")

func add_map_place(point: Dictionary) -> void:
	place_picker.add_item(point["name"])
	place_picker.set_item_metadata(place_picker.item_count-1,point["id"])

func install_local_chart(new_chart: Control,points: Array[Dictionary]) -> void:
	custom_map = true
	description.hide()
	place_picker.fit_to_longest_item = false
	place_picker.clip_text = true
	place_picker.get_popup().max_size = Vector2i(600,360)
	local_points.assign(points)
	var parent = chart.get_parent()
	chart.queue_free()
	chart = new_chart
	chart.custom_minimum_size.y = 280
	parent.add_child(chart)
	parent.move_child(chart,0)
	chart.point_selected.connect(func(index): select_place(str(index)))
	place_picker.clear()
	for index in points.size():
		if chart.shows_point(chart.points[index]):
			add_map_place(points[index])
	preload("res://game_phone_map.gd").install(chart)
	map_taxi.hide()
	find_child("App_contacts",true,false).show()
	var previous_app = find_child("App_transit",true,false)
	previous_app.hide()
	show_page("home")
	clear_selection()

func use_local_map(new_chart: Control,points: Array[Dictionary],routes: Array[Dictionary],geometry: Dictionary) -> void:
	install_local_chart(new_chart,points)
	var icons = find_child("App_transit",true,false).get_parent()
	var handset_pages = pages["transit"].get_parent()
	for app in [["metro","М\nМетро","3c497e"],["bus","▣\nАвтобусы","285b51"],["river","≈\nРечной транспорт","225a77"]]:
		var id: String = app[0]
		add_app(icons,id,app[1],Color(app[2]))
		var network = routes.filter(func(route): return route["type"]==id)
		build_transport_page(add_page(handset_pages,id),id,network,geometry.get(id,[]))

func build_transport_page(page: VBoxContainer,id: String,routes: Array,geometry: Array) -> void:
	var network_map = chart.get_script().new()
	network_map.overview = true
	network_map.transport_filter = id
	network_map.points = chart.points
	network_map.surface_routes.assign(geometry)
	network_map.custom_minimum_size.y = 171
	page.add_child(network_map)
	transport_charts[id] = network_map
	var picker = OptionButton.new()
	picker.custom_minimum_size.y = 36
	page.add_child(picker)
	var timetable = label(page,"",13,MUTED)
	timetable.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var stops = ItemList.new()
	stops.custom_minimum_size.y = 107
	stops.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stops.allow_reselect = true
	stops.add_theme_font_size_override("font_size",14)
	page.add_child(stops)
	for route in routes: picker.add_item(route["name"])
	var navigate = button(page,"Путь к остановке",true)
	navigate.disabled = true
	var load_stops = func(index: int):
		network_map.marked_line = routes[index]["number"]
		network_map.queue_redraw()
		timetable.text = routes[index].get("note","")
		timetable.visible = not timetable.text.is_empty()
		stops.clear()
		navigate.disabled = true
		for stop in routes[index]["stops"]: stops.add_item(stop["name"])
	picker.item_selected.connect(load_stops)
	load_stops.call(0)
	stops.item_selected.connect(func(index):
		select_place(routes[picker.selected]["stops"][index]["id"])
		navigate.disabled = false)
	network_map.point_selected.connect(func(point_index):
		for i in routes.size():
			var members: Array = routes[i]["stops"]
			var row = members.find_custom(func(stop): return int(stop["id"])==point_index)
			if row<0: continue
			picker.select(i)
			load_stops.call(i)
			stops.select(row)
			select_place(str(point_index))
			navigate.disabled = false
			return)
	navigate.pressed.connect(func():
		var items = stops.get_selected_items()
		if not items.is_empty():
			route_requested.emit(routes[picker.selected]["stops"][items[0]]["id"]))

func update_transport_marker(at: Vector3,facing: Vector3,waypoint: int) -> void:
	var network_map = transport_charts.get(current_page)
	if network_map!=null:
		var marker = int(selected_place) if selected_place.is_valid_int() else waypoint
		network_map.update_marker(at,facing,marker)


func phone_points() -> Array:
	return local_points if custom_map else Places.map_points()

func select_place(id: String) -> void:
	var points = phone_points()
	for index in range(points.size()):
		var point: Dictionary = points[index]
		if point["id"]!=id: continue
		selected_place = id
		selected_point = Vector3.INF
		var visible_index = -1
		for row in place_picker.item_count:
			if place_picker.get_item_metadata(row)==id:
				visible_index = row
				break
		place_picker.select(visible_index)
		if visible_index<0: place_picker.text = "Выбрать место"
		description.text = point["detail"]
		update_destination()
		return

func select_point(point: Vector3) -> void:
	if not point.is_finite() or point.x< -370.0 or point.x>265.0 or absf(point.z)>317.0:
		description.text = "Поставь метку на суше в пределах города."
		return
	selected_point = point
	selected_place = Places.PIN_ID
	place_picker.select(-1)
	place_picker.text = "Метка на карте"
	description.text = "Такси остановится у ближайшей к метке дороги."
	update_destination()

func clear_selection() -> void:
	selected_place = ""
	selected_point = Vector3.INF
	place_picker.select(-1)
	place_picker.text = "Выбрать место"
	description.text = "Кликни по карте, чтобы поставить метку."
	update_destination()

func selected_destination() -> Dictionary:
	if selected_place==Places.PIN_ID and selected_point.is_finite():
		return {"id":Places.PIN_ID,"name":"Метка на карте","position":selected_point}
	if custom_map:
		for point in local_points:
			if point["id"]==selected_place: return point
		return {}
	return Places.find(selected_place)

func update_destination() -> void:
	if custom_map:
		chart.waypoint = int(selected_place) if selected_place.is_valid_int() else -1
	else:
		chart.selection_id = selected_place
		chart.selected_pin = selected_point
	chart.queue_redraw()
	map_route.disabled = selected_place.is_empty()
	map_taxi.disabled = selected_place.is_empty()
	if map_tools!=null: map_tools.refresh()
	var target = selected_destination()
	taxi_address.text = "Адрес для такси выбирается в Картах." if target.is_empty() else "Куда едем · "+str(target["name"])

func refresh(clock: String, destination: String, reward: int, carrying: bool, marked: bool, weather: String, next_weather: String, driver: String, rubles: bool = false) -> void:
	cached_refresh=[clock,destination,reward,carrying,marked,weather,next_weather,driver,rubles]
	if not is_visible_in_tree(): return
	status_line.text = clock
	home_time.text = clock
	home_weather.text = device.text(weather) if device!=null else weather
	weather_now.text = home_weather.text
	weather_next.text = (device.text("Дальше · ") if device!=null else "Дальше · ")+(device.text(next_weather) if device!=null else next_weather)
	job_title.text = destination
	var payment = "%d ₽" % reward if rubles else "$%d" % reward
	job_detail.text = ("Передай посылку у отмеченного входа. Оплата %s." if carrying else "Возьми посылку на курьерской стоянке. Оплата за доставку %s.") % payment
	clear_route.disabled = not marked and selected_place.is_empty()
	driver_info.text = driver if not driver.is_empty() else "Сядь в личную машину, забери пассажира и отвези его по адресу."
	driver_button.text = "Взять заказ такси" if driver.is_empty() else "Отменить заказ такси"
	if device!=null: driver_button.text=device.text(driver_button.text)

func label(parent: Container, string: String, font_size: int, color: Color) -> Label:
	var result = Label.new()
	result.text = string
	result.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	result.add_theme_font_size_override("font_size",font_size)
	result.add_theme_color_override("font_color",color)
	parent.add_child(result)
	return result

func button(parent: Container, string: String, primary: bool = false) -> Button:
	var control = Button.new()
	control.text = string
	control.clip_text=true
	control.custom_minimum_size.y = 31
	control.add_theme_font_size_override("font_size",14)
	control.add_theme_stylebox_override("normal",panel_style(Color("e8c081") if primary else Color("233a48"),Color("48606f"),7,6))
	control.add_theme_stylebox_override("hover",panel_style(Color("fddba4") if primary else Color("375667"),Color("7997a2"),7,6))
	control.add_theme_stylebox_override("pressed",panel_style(Color("b38958") if primary else Color("19323d"),Color("7997a2"),7,6))
	control.add_theme_stylebox_override("disabled",panel_style(Color("1b2e3b"),Color("364d5a"),7,6))
	control.add_theme_color_override("font_color",Color("122733") if primary else PALE)
	control.add_theme_color_override("font_hover_color",Color("122733") if primary else Color.WHITE)
	control.add_theme_color_override("font_disabled_color",Color("9eb8c5"))
	parent.add_child(control)
	return control

func constrain_page(node: Node) -> void:
	if node is OptionButton: node.fit_to_longest_item=false; node.clip_text=true
	elif node is Button: node.clip_text=true
	elif node is Label: node.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for child in node.get_children(): constrain_page(child)

func panel_style(fill: Color, rim: Color, radius: int, margin: int) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = rim
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin; style.content_margin_right = margin
	style.content_margin_top = margin; style.content_margin_bottom = margin
	return style
