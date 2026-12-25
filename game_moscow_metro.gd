extends "res://city_builder.gd"

const Geo = preload("res://game_moscow_geography.gd")
const Underground = preload("res://game_moscow_metro_line.gd")
const Stairs = preload("res://game_moscow_metro_stairs.gd")
const FARE = 50

var stations: Array[Dictionary] = []
var active_line: Node3D
var active_index = -1
var motor: AudioStreamWAV
var gate_denied = false
var riding: bool:
	get: return active_line!=null and active_line.riding

func install() -> void:
	palette.merge({
		"metro_blue":"416277","metro_metal":"8198a4","metro_night_sign":"182c47",
		"metro_red":"cb3340","metro_warning":"d2a544","metro_cool_light":"c3f5ff",
		"metro_turquoise":"2e9ca6","metro_floor":"9d9788","metro_exit_gold":"ffd266",
	})
	mat("metro_exit_gold").emission_enabled = true
	mat("metro_exit_gold").emission = Color("ffd266")
	mat("metro_exit_gold").emission_energy_multiplier = .35
	for line_index in Geo.METRO_LINES.size():
		var routes: Array = Geo.METRO_LINES[line_index]["stops"]
		for stop_index in routes.size():
			var stop: Array = routes[stop_index]
			var station = station_named(stop[0])
			if station.is_empty():
				station = {"name":stop[0],"point":stop[1],"connections":{}}
				stations.append(station)
			station["connections"][line_index] = stop_index
	for station in stations:
		origin = station["point"]
		var line_ids = PackedStringArray()
		for id in station["connections"]:
			line_ids.append(Geo.METRO_LINES[id]["number"])
		build_pavilion(station["name"],"ЛИНИИ  "+" / ".join(line_ids) if line_ids.size()>1 else "ЛИНИЯ  "+line_ids[0])
		station["gate"] = Stairs.top(self)
	origin = Vector3.ZERO
	flush()
	batches.clear()

func station_named(station_name: String) -> Dictionary:
	for site in stations:
		if site["name"]==station_name: return site
	return {}

func surface_station(position: Vector3) -> Dictionary:
	if position.y<-3.42 or position.y>2.8: return {}
	for station in stations:
		var local: Vector3 = position-station["point"]
		if Geo.METRO_WELL.grow(3.0).has_point(Vector2(local.x,local.z)): return station
	return {}

func markers() -> Array[Dictionary]:
	var points: Array[Dictionary] = []
	for station in stations:
		points.append({"name":"Метро · "+str(station["name"]),"at":station["point"]+Stairs.ENTRY,"type":"metro"})
	return points

func tick(delta: float,player: CharacterBody3D,pay_fare: Callable) -> void:
	if not can_process(): return
	var at := player.global_position
	if active_line!=null:
		if at.y>=-.05 and not on_entry_stairs(at):
			close_line()
		else:
			active_line.tick(delta,player)
		return
	gate_denied = false
	if not player.active or at.y>-2.4 or at.y<-3.3: return
	var entry := surface_station(at)
	if entry.is_empty() or not Stairs.reserving_gate(at,entry["point"]): return
	if not pay_fare.call(FARE):
		gate_denied = true
		return
	var line_index: int = entry["connections"].keys()[0]
	open_line(line_index,entry["connections"][line_index])

func on_entry_stairs(at: Vector3) -> bool:
	var site := surface_station(at)
	if site.is_empty(): return false
	var local: Vector3 = at-site["point"]
	return Geo.METRO_WELL.has_point(Vector2(local.x,local.z))

func current_station_name(position: Vector3) -> String:
	if active_line==null: return ""
	var index: int = active_line.station_at(position)
	return active_line.stops[index][0] if index>=0 else ""

func open_line(line_index: int,entry: int) -> void:
	close_line()
	active_index = line_index
	var data: Dictionary = Geo.METRO_LINES[line_index]
	var connections = {}
	for i in data["stops"].size():
		var station = station_named(data["stops"][i][0])
		var other := transfer_line(station,line_index)
		if other>=0: connections[i] = line_caption(other)
	if motor==null: motor = Underground.rolling_loop()
	active_line = Underground.new()
	active_line.name = "UndergroundLine_%s" % data["number"]
	add_child(active_line)
	active_line.install(data,connections,entry,motor)
	set_line_gates(line_index,true)

func close_line() -> void:
	if not is_instance_valid(active_line): return
	var leaving = active_line
	set_line_gates(active_index,false)
	active_line = null
	active_index = -1
	leaving.stop_sound()
	remove_child(leaving)
	leaving.queue_free()

func set_line_gates(index: int,open: bool) -> void:
	for station in stations:
		if not station["connections"].has(index): continue
		var gate: StaticBody3D = station["gate"]
		gate.collision_layer = 0 if open else 1
		gate.get_node("Barrier").visible = not open

func transfer_line(station: Dictionary,from: int) -> int:
	for id in station["connections"]:
		if id!=from: return id
	return -1

func line_caption(index: int) -> String:
	var line = Geo.METRO_LINES[index]
	return str(line["number"])+" · "+str(line["name"])

func passenger_yaw() -> float:
	return active_line.passenger_yaw()

func prompt(position: Vector3) -> String:
	if active_line==null:
		var entrance := surface_station(position)
		if entrance.is_empty(): return ""
		return "Для прохода нужно 50 ₽" if gate_denied else "Метро · вход по лестнице · 50 ₽"
	if riding: return active_line.ride_prompt(position,-1)
	var index: int = active_line.station_at(position)
	if index<0: return "Выход в город · вверх по лестнице"
	if at_platform_point(index,Underground.TRANSFER,position):
		var other := transfer_line(station_named(active_line.stops[index][0]),active_index)
		if other>=0: return "F   Пересадка · "+line_caption(other)
	var train: String = active_line.ride_prompt(position,index)
	return train if not train.is_empty() else "Выход в город · по жёлтым указателям"

func at_platform_point(index: int,point: Vector3,position: Vector3) -> bool:
	return position.distance_squared_to(active_line.platform_point(index,point))<2.35*2.35

func interact(player: CharacterBody3D) -> String:
	var position := player.global_position
	if active_line==null: return ""
	if riding: return active_line.ride_interact(player,-1)
	var index: int = active_line.station_at(position)
	if index<0: return ""
	var station = station_named(active_line.stops[index][0])
	if at_platform_point(index,Underground.TRANSFER,position):
		var other := transfer_line(station,active_index)
		if other>=0:
			var stop: int = station["connections"][other]
			open_line(other,stop)
			player.stand_at(active_line.platform_point(stop,Underground.ARRIVAL))
			return "Пересадка · "+line_caption(other)
	return active_line.ride_interact(player,index)

func text_on_panel(text: String,at: Vector3,width: float,height: float,ink: Color) -> void:
	var label = Label3D.new()
	label.text = text
	label.font_size = 64
	var font := ThemeDB.fallback_font
	var bounds := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)
	label.pixel_size = minf(width/maxf(1.0,bounds.x),height/maxf(1.0,bounds.y))
	label.modulate = ink
	label.position = origin+at
	add_child(label)

func build_pavilion(name: String,line_names: String) -> void:
	solid_box(Vector3(-3.8,.079,7.35),Vector3(3.2,.162,2.33),"paving")
	solid_box(Vector3(0,1.31,-6.27),Vector3(11.0,2.72,.19),"metro_blue")
	for side in [-1.0,1.0]:
		solid_box(Vector3(side*5.49,1.31,0),Vector3(.18,2.72,12.47),"metro_blue")
		box(Vector3(side*5.60,1.59,.29),Vector3(.08,1.33,9.2),"glass_blue")
	solid_box(Vector3(1.68,1.31,6.27),Vector3(7.73,2.72,.20),"metro_blue")
	box(Vector3(1.68,1.46,6.39),Vector3(6.98,1.63,.08),"glass_blue")
	solid_box(Vector3(0,3.07,.17),Vector3(11.55,.36,13.1),"metro_night_sign")
	box(Vector3(0,3.26,6.77),Vector3(11.35,.16,.27),"metro_red")
	box(Vector3(0,2.77,6.65),Vector3(11.05,.43,.17),"metro_night_sign")
	text_on_panel(name.to_upper(),Vector3(.45,2.77,6.75),9.4,.31,Color("f6edf1"))
	box(Vector3(-4.52,4.0,6.05),Vector3(1.29,1.18,.23),"metro_red")
	text_on_panel("М",Vector3(-4.52,4.0,6.20),1.03,.84,Color("fff9eb"))
	box(Vector3(-3.8,2.48,6.4),Vector3(3.03,.34,.14),"metro_night_sign")
	text_on_panel("↓   ВХОД   ·   50 ₽",Vector3(-3.8,2.48,6.48),2.84,.24,Color("ffd266"))
	text_on_panel(line_names,Vector3(1.62,1.60,6.45),5.5,.29,Color("e3f7ff"))
	box(Vector3(-3.8,.17,7.1),Vector3(2.96,.019,.17),"metro_exit_gold")
	box(Vector3(-3.8,2.82,.3),Vector3(1.55,.11,7.1),"metro_cool_light")
	for side in [-1.0,1.0]:
		box(Stairs.TURNSTILE+Vector3(0,.64,side*1.44),Vector3(.46,1.28,.32),"metro_metal")
		box(Stairs.TURNSTILE+Vector3(0,1.32,side*1.44),Vector3(.16,.07,.18),"metro_turquoise")

