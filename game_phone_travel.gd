extends Node

var phone: Control
var mode: OptionButton
var detail: Label
var plan := {}
var target_cache := Vector3.INF
var origin_cache := Vector3.INF
var taxi: Node3D
var network: Array = []
var guide := PackedVector3Array()

func install(handset: Control) -> void:
	phone = handset
	mode = OptionButton.new(); mode.name = "TravelMode"
	for text in ["Пешком","Общественный транспорт","Такси"]: mode.add_item(text)
	var page = phone.pages.map
	page.add_child(mode); page.move_child(mode,phone.map_route.get_parent().get_index())
	detail = Label.new(); detail.name = "TravelDetails"; detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size",13)
	page.add_child(detail); page.move_child(detail,mode.get_index()+1)
	mode.item_selected.connect(func(_i): refresh())
	phone.description.custom_minimum_size.y = 18

func world() -> Node3D:
	return get_tree().current_scene as Node3D

func origin() -> Vector3:
	var city = world()
	return city.controlled_position() if city!=null and city.has_method("controlled_position") else Vector3.ZERO

func currency() -> String:
	var city = world()
	if city!=null and city.get("rubles")!=null: return "₽"
	if city!=null and city.get("yuan")!=null: return "¥"
	return "$"

func navigate(at: Vector3) -> void:
	var city = world()
	if city.has_method("set_destination"): city.set_destination(at)
	else:
		var best = -1; var gap = INF
		for i in phone.local_points.size():
			var distance: float = phone.local_points[i].position.distance_squared_to(at)
			if distance<gap: gap = distance; best = i
		if city.has_method("select_destination"): city.select_destination(best)
		elif city.has_method("select_landmark"): city.select_landmark(best)
	close_phone()

func close_phone() -> void:
	var city = world()
	if city.has_method("set_phone_open"): city.set_phone_open(false)
	elif city.get("mechanics")!=null: city.mechanics.set_phone(false)

func lines() -> Array:
	if not network.is_empty(): return network
	var city = world(); var result: Array = []
	if city==null: return result
	var buses = city.get("buses")
	if buses==null: buses = city.get("public_transport")
	if buses==null and city.get("mechanics")!=null: buses = city.mechanics.buses
	if buses!=null:
		for route in buses.routes:
			for service: Array in route.get("services",[route.stops]):
				var stops: Array = []
				for stop in service:
					if stop is Dictionary and stop.has("at"):
						stops.append({"at":stop.at,"title":stop.get("title",""),"offset":stop.get("distance",-1.0)})
				if stops.size()>1:
					result.append({"name":"Автобус "+str(route.name),"stops":stops,"speed":route.get("planning_speed",7.0),"circular":true,
						"directional":route.has("services"),"curve":route.get("curve")})
	if city.has_method("phone_routes"):
		for line in city.phone_routes():
			if line.type=="bus": continue
			var stops: Array = []
			for stop in line.stops:
				for point in phone.local_points:
					if point.id==stop.id: stops.append({"at":point.position,"title":stop.name}); break
			var course: Curve3D
			if line.type=="river" and city.get("river")!=null:
				for trace in city.river.map_routes():
					if str(line.name).begins_with(str(trace.name)+" ·"):
						course = Curve3D.new()
						for at in trace.points: course.add_point(at)
						break
			if stops.size()>1: result.append({"name":line.name,"stops":stops,"speed":14.0 if line.type=="metro" else 6.0,"circular":false,"curve":course})
	if city.scene_file_path.contains("shanghai"):
		var geo = load("res://destinations/shanghai_geography.gd")
		var curve: Curve3D = geo.rail_curve(); var stops: Array = []
		for point in phone.chart.points:
			if point.get("icon","")=="rail": stops.append({"at":point.at,"title":point.name,"offset":curve.get_closest_offset(point.at)})
		stops.sort_custom(func(a,b): return a.offset<b.offset)
		if stops.size()>1: result.append({"name":"Маглев","stops":stops,"speed":18.0,"circular":true,"curve":curve})
	network = result
	return result

func transit_plan(from: Vector3,to: Vector3) -> Dictionary:
	var best := {}; var score := INF
	for line in lines():
		var stops: Array = line.stops
		var curve: Curve3D = line.get("curve")
		var offsets: Array[float] = []
		var prefix: Array[float] = [0.0]
		for i in stops.size():
			var known_offset: float = stops[i].get("offset",-1.0)
			offsets.append(known_offset if known_offset>=0 else (curve.get_closest_offset(stops[i].at) if curve!=null else 0.0))
			if i>0: prefix.append(prefix[-1]+stops[i-1].at.distance_to(stops[i].at))
		for i in stops.size():
			for j in stops.size():
				if i==j or (line.get("directional",false) and j<i) or from.distance_to(stops[i].at)>900 or to.distance_to(stops[j].at)>900: continue
				var ride: float = fposmod(offsets[j]-offsets[i],curve.get_baked_length()) if curve!=null else absf(prefix[j]-prefix[i])
				var walk: float = from.distance_to(stops[i].at)+to.distance_to(stops[j].at)
				var seconds: float = walk/1.4+ride/line.speed+90
				if seconds<score:
					score = seconds; best = {"line":line.name,"board":stops[i],"exit":stops[j],"walk":roundi(walk),"minutes":maxi(1,ceili(seconds/60)),"curve":curve,"offset":offsets[i],"ride":ride,"stops":stops,"i":i,"j":j}
	if best.is_empty(): return best
	var path := PackedVector3Array([best.board.at])
	var curve: Curve3D = best.curve
	if curve!=null:
		var steps = clampi(ceili(best.ride/12),1,256)
		for k in range(1,steps+1): path.append(curve.sample_baked(fposmod(best.offset+best.ride*k/steps,curve.get_baked_length())))
	else:
		var direction = 1 if best.j>best.i else -1
		for k in range(best.i,best.j,direction): path.append(best.stops[k+direction].at)
	best.path = path
	return best

func refresh() -> void:
	if mode==null: return
	var destination: Dictionary = phone.selected_destination()
	phone.map_route.get_parent().visible = mode.selected!=2
	phone.map_taxi.visible = mode.selected==2
	phone.map_route.visible = mode.selected!=2
	phone.map_route.disabled = destination.is_empty()
	if destination.is_empty():
		detail.text = "Выберите место на карте."
		if phone.chart.has_meta("phone_navigation"):
			var nav = phone.chart.get_meta("phone_navigation"); nav.preview = PackedVector3Array(); nav.overlay.queue_redraw()
		return
	var at: Vector3 = destination.position; var from := origin()
	var nav = phone.chart.get_meta("phone_navigation",null)
	if at!=target_cache or from.distance_squared_to(origin_cache)>400:
		plan = transit_plan(from,at); target_cache = at; origin_cache = from
		guide = PackedVector3Array([from])
		var city = world()
		if city.has_method("route_between"): guide.append_array(city.route_between(from,at))
		else:
			var curve = preload("res://game_phone_taxi.gd").road_route(city,from,at)
			if curve!=null:
				var count = clampi(ceili(curve.get_baked_length()/8),1,256)
				for i in range(count+1): guide.append(curve.sample_baked(curve.get_baked_length()*i/count))
		guide.append(at)
	if mode.selected==0:
		if nav!=null: nav.preview = guide; nav.overlay.queue_redraw()
		detail.text = "Пешком · примерно %d мин. Время ориентировочное." % maxi(1,ceili(from.distance_to(at)/84))
		phone.map_route.text = "Идти к месту"
	elif mode.selected==1:
		if nav!=null:
			nav.preview = PackedVector3Array()
			if not plan.is_empty(): nav.preview.append(from); nav.preview.append_array(plan.path); nav.preview.append(at)
			nav.overlay.queue_redraw()
		if plan.is_empty(): detail.text = "Прямой рейс не найден. Выберите пеший путь или такси."
		else: detail.text = "%s · ≈%d мин\n%s → %s · пешком ≈%d м" % [plan.line,plan.minutes,plan.board.title,plan.exit.title,plan.walk]
		phone.map_route.text = "Идти к остановке"; phone.map_route.disabled = plan.is_empty()
	else:
		if nav!=null: nav.preview = guide; nav.overlay.queue_redraw()
		detail.text = "Такси к выбранному месту · 28 "+currency()
		phone.map_taxi.text = "Сесть в такси" if is_instance_valid(taxi) else "Вызвать такси · 28 "+currency()

func start() -> void:
	if mode.selected==1:
		if not plan.is_empty(): navigate(plan.board.at)
	else: phone.route_requested.emit(phone.selected_place)

func call_taxi() -> void:
	var destination: Dictionary = phone.selected_destination()
	if destination.is_empty(): return
	if is_instance_valid(taxi):
		if taxi.destination.distance_to(destination.position)<1: taxi.board(); return
		taxi.finish_trip(false); taxi = null
	taxi = load("res://game_phone_taxi.gd").new()
	taxi.city = world(); taxi.advisor = self
	world().add_child(taxi)
	if not taxi.dispatch(destination.position): taxi.queue_free(); taxi = null
	refresh()
