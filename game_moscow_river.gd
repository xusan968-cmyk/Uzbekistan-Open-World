extends "res://city_builder.gd"

const Geo = preload("res://game_moscow_geography.gd")
const Model = preload("res://game_moscow_river_boat.gd")
const WATER = Geo.RIVER_WATER
const DWELL = 7.0
const TURN_TIME = 8.4
const CRUISE_SPEED = 8.4
const DECK_Y = WATER+.72

const LINES = [
	{"id":"Р1","name":"Киевский — Парк Фили","ship":"Синичка","ink":Color("4ac9ff"),"stops":[0,1,2,3],"start":2},
	{"id":"Р2","name":"ЗИЛ — Печатники","ship":"Иволга","ink":Color("7cd0ed"),"stops":[7,8,9,10],"start":0},
	{"id":"Р3","name":"Новоспасский — ЗИЛ","ship":"Чайка","ink":Color("8fb8ff"),"stops":[5,6,7],"start":0},
	{"id":"Р4","name":"Лужники — Киевский","ship":"Снегирь","ink":Color("69e0da"),"stops":[3,4],"start":0},
]

class Vessel:
	var route: Dictionary
	var visual: Node3D
	var index = 0
	var elapsed = 0.0
	var display_timer = 0.0

	func stage() -> Dictionary:
		return route["schedule"][index]

	func dock_open() -> bool:
		var step = stage()
		return step["kind"]=="dock" and step["duration"]-elapsed>.4

	func advance(delta: float) -> bool:
		elapsed += delta
		var changed = false
		while elapsed>=float(stage()["duration"]):
			elapsed -= float(stage()["duration"])
			index = (index+1)%route["schedule"].size()
			changed = true
		return changed

	func upcoming_dock() -> int:
		var i = index
		for turn in route["schedule"].size():
			i = (i+1)%route["schedule"].size()
			var step: Dictionary = route["schedule"][i]
			if step["kind"]=="dock": return step["dock"]
		return -1

	func time_to(dock: int) -> float:
		if dock_open() and stage()["dock"]==dock: return 0.0
		var time = float(stage()["duration"])-elapsed
		var i = index
		for turn in route["schedule"].size():
			i = (i+1)%route["schedule"].size()
			var step: Dictionary = route["schedule"][i]
			if step["kind"]=="dock" and step["dock"]==dock: return time
			time += float(step["duration"])
		return INF

var docks: Array[Dictionary] = []
var routes: Array[Dictionary] = []
var vessels: Array[Vessel] = []
var riding_vessel: Vessel
var riding: bool:
	get: return riding_vessel!=null
var exit_requested = false

func install() -> void:
	palette.merge({
		"river_deck":"8498a2","river_deck_line":"dce2df","river_hull":"142e45","river_trim":"50c0df",
		"river_iron":"304c5c","river_shelter":"3c5b71","river_sign":"112536",
		"river_land":"aebcb9","river_light":"c5f8ff","river_life":"ff804b"
	})
	var lamp = mat("river_light") as StandardMaterial3D
	lamp.emission_enabled = true
	lamp.emission = lamp.albedo_color
	lamp.emission_energy_multiplier = .65
	for i in Geo.RIVER_DOCKS.size():
		var record: Array = Geo.RIVER_DOCKS[i]
		var x: float = record[1]
		var bank: int = record[2]
		var origin_at = Vector3(x,0,Geo.banks(x)[bank])
		var along = Vector3(2.0,0,Geo.banks(x+1.0)[bank]-Geo.banks(x-1.0)[bank]).normalized()
		var inward = along.cross(Vector3.UP)*(1.0 if bank==0 else -1.0)
		var access = origin_at-inward*5.25+Vector3.UP*.22
		var waiting = origin_at+inward*12.65+Vector3.UP*(DECK_Y+.04)
		var size = 57.0 if i in [3,7] else 29.0
		docks.append({"id":i,"name":record[0],"edge":origin_at,"along":along,"waterward":inward,"access":access,"waiting":waiting,"size":size})
		build_dock(docks[-1])
	origin = Vector3.ZERO
	yaw = 0.0
	flush()
	batches.clear()
	for spec in LINES:
		var route = build_route(spec)
		routes.append(route)
		var boat = Vessel.new()
		boat.route = route
		boat.visual = Model.new()
		boat.visual.name = "ElectricVessel_%s" % route["id"]
		add_child(boat.visual)
		boat.visual.build(route["ink"],route["id"],route["ship"])
		for i in route["schedule"].size():
			var step: Dictionary = route["schedule"][i]
			if step["kind"]=="dock" and step["dock"]==spec["stops"][spec["start"]]:
				boat.index = i
				break
		vessels.append(boat)
		pose(boat)
		update_sign(boat)

func build_dock(dock: Dictionary) -> void:
	origin = dock["edge"]
	var tangent: Vector3 = dock["along"]
	yaw = atan2(-tangent.z,tangent.x)
	var inland = 1.0 if tangent.cross(Vector3.UP).dot(dock["waterward"])>0.0 else -1.0
	var length: float = dock["size"]
	var landing_z = -inland*5.25
	var pontoon_z = inland*12.65
	solid_box(Vector3(0,.085,landing_z),Vector3(12.1,.202,5.4),"river_land")
	box(Vector3(0,.18,landing_z),Vector3(4.15,.018,4.88),"river_deck_line")
	plate("ПРИЧАЛ  "+str(dock["name"]).to_upper(),Vector3(0,2.67,landing_z-inland*.32),8.1,0.0 if inland<0.0 else PI)
	for side in [-1.0,1.0]:
		box(Vector3(side*4.8,1.44,landing_z),Vector3(.12,2.56,.16),"river_iron")
		box(Vector3(side*2.7,.81,landing_z+.40*inland),Vector3(.16,1.22,.14),"river_trim")
	box(Vector3(0,2.72,landing_z),Vector3(9.8,.52,.40),"river_sign")
	solid_box(Vector3(0,DECK_Y-.12,pontoon_z),Vector3(length,.245,4.28),"river_deck")
	box(Vector3(0,DECK_Y-.48,pontoon_z),Vector3(length,.58,4.38),"river_hull")
	box(Vector3(0,DECK_Y+.011,pontoon_z+inland*2.02),Vector3(length-.28,.022,.12),"river_deck_line")
	for x in [-length*.5+1.1,length*.5-1.1]:
		cylinder(Vector3(x,DECK_Y+.45,pontoon_z),.13,.85,"river_iron",8)
		box(Vector3(x,DECK_Y+.94,pontoon_z),Vector3(.26,.145,.15),"river_light")
	for x in [-4.65,4.65]:
		box(Vector3(x,DECK_Y+1.25,pontoon_z-inland*1.75),Vector3(.16,2.50,.18),"river_iron")
		box(Vector3(x,DECK_Y+.55,pontoon_z-inland*1.68),Vector3(.35,.41,.30),"river_life")
	box(Vector3(0,DECK_Y+2.52,pontoon_z-inland*.79),Vector3(9.80,.17,2.82),"river_shelter")
	box(Vector3(0,DECK_Y+.80,pontoon_z-inland*1.78),Vector3(4.54,.16,.24),"river_iron")
	plate(str(dock["name"]),Vector3(0,DECK_Y+2.44,pontoon_z-inland*2.24),8.1,0.0 if inland<0.0 else PI)
	solid_box(Vector3(0,.108,-inland*1.43),Vector3(3.24,.149,2.90),"river_deck")
	build_gangway(Vector3(0,.183,0.0),Vector3(0,DECK_Y,pontoon_z-inland*1.90))

func build_gangway(high: Vector3,low: Vector3) -> void:
	var axis = (low-high).normalized()
	if axis.z<0.0: axis = -axis
	var basis = Basis(Vector3.RIGHT,axis.cross(Vector3.RIGHT),axis)
	var at = (high+low)*.5
	var size = Vector3(3.2,.15,high.distance_to(low)+.32)
	add_shape("box",at-Vector3.UP*.073,size,"river_deck",0.0,basis)
	var base = solid(at-Vector3.UP*.073,size) as StaticBody3D
	base.basis = Basis(Vector3.UP,yaw)*basis
	for side in [-1.0,1.0]:
		var edge = Vector3(side*1.54,0,0)
		beam(high+edge+Vector3.UP*.88,low+edge+Vector3.UP*.88,.10,.12,"river_iron")
		for i in range(5):
			box(high.lerp(low,float(i)/4)+edge+Vector3.UP*.48,Vector3(.10,.88,.10),"river_iron")

func plate(text: String,at: Vector3,width: float,heading: float) -> void:
	var label = Label3D.new()
	label.text = text
	label.font_size = 48
	var bounds = ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size)
	label.pixel_size = minf(width/maxf(1.0,bounds.x),.37/maxf(1.0,bounds.y))
	label.position = origin+Basis(Vector3.UP,yaw)*at
	label.rotation.y = yaw+heading
	label.modulate = Color("dff9ff")
	label.outline_size = 2
	add_child(label)

func berth(dock_id: int,route: String) -> Vector3:
	var dock: Dictionary = docks[dock_id]
	var shift = 0.0
	if dock_id==3: shift = -14.0 if route=="Р1" else 14.0
	if dock_id==7: shift = -14.0 if route=="Р3" else 14.0
	var point: Vector3 = dock["edge"]+dock["waterward"]*17.28+dock["along"]*shift
	point.y = WATER
	return point

func heading_at(dock_id: int,direction: int) -> Vector3:
	return docks[dock_id]["along"]*direction

func build_route(spec: Dictionary) -> Dictionary:
	var route = spec.duplicate()
	var stops: Array = route["stops"]
	var schedule: Array[Dictionary] = []
	for heading in [1,-1]:
		var orders = range(stops.size()-1) if heading==1 else range(stops.size()-1,0,-1)
		for index in orders:
			var dock: int = stops[index]
			var target: int = stops[index+heading]
			if index not in [0,stops.size()-1]: schedule.append(dwell(dock,heading))
			var path = leg(berth(dock,route["id"]),berth(target,route["id"]))
			schedule.append({"kind":"leg","to":target,"dock":dock,"direction":heading,"curve":path,
				"duration":3.4+path.get_baked_length()/CRUISE_SPEED})
		var terminal: int = stops[-1] if heading==1 else stops[0]
		schedule.append(dwell(terminal,heading))
		schedule.append({"kind":"turn","dock":terminal,"duration":TURN_TIME,"direction":heading})
	route["schedule"] = schedule
	var trace = PackedVector3Array()
	var cycle = 0.0
	for step in schedule:
		cycle += float(step["duration"])
		if step["kind"]=="leg" and step["direction"]==1:
			var curve: Curve3D = step["curve"]
			for i in curve.point_count:
				if trace.is_empty() or trace[-1].distance_squared_to(curve.get_point_position(i))>.01:
					trace.append(curve.get_point_position(i))
	route["cycle"] = cycle
	route["points"] = trace
	return route

func dwell(dock: int,direction: int) -> Dictionary:
	return {"kind":"dock","dock":dock,"direction":direction,"duration":DWELL}

func leg(a: Vector3,b: Vector3) -> Curve3D:
	var count = maxi(3,ceili(absf(b.x-a.x)/4.0))
	var path = Curve3D.new()
	path.bake_interval = .8
	var limits_a = Geo.banks(a.x)
	var limits_b = Geo.banks(b.x)
	var fraction_a = inverse_lerp(limits_a.x,limits_a.y,a.z)
	var fraction_b = inverse_lerp(limits_b.x,limits_b.y,b.z)
	for i in range(count+1):
		var t = float(i)/count
		var x = lerpf(a.x,b.x,t)
		var banks = Geo.banks(x)
		var start_distance = absf(x-a.x)
		var end_distance = absf(b.x-x)
		var channel = .31
		var start_blend = 1.0-smoothstep(3.0,45.0,start_distance)
		var finish_blend = 1.0-smoothstep(3.0,45.0,end_distance)
		var offset = channel+(fraction_a-channel)*start_blend+(fraction_b-channel)*finish_blend
		for bridge in Geo.BRIDGES:
			var clearance = float(bridge[1])*.5+Model.LENGTH*.5+3.0
			var around = smoothstep(clearance,clearance+9.0,absf(x-float(bridge[0])))
			offset = lerpf(channel,offset,around)
		if i==0: offset = fraction_a
		if i==count: offset = fraction_b
		path.add_point(Vector3(x,WATER,lerpf(banks.x,banks.y,offset)))
	return path

func pose(boat: Vessel) -> void:
	var step = boat.stage()
	var progress = clampf(boat.elapsed/float(step["duration"]),0.0,1.0)
	var position = berth(step["dock"],boat.route["id"])
	var forward = heading_at(step["dock"],step["direction"])
	match step["kind"]:
		"leg":
			var path: Curve3D = step["curve"]
			var length = path.get_baked_length()
			var distance = length*smoothstep(0.0,1.0,progress)
			position = path.sample_baked(distance)
			forward = (path.sample_baked(minf(length,distance+3.5))-path.sample_baked(maxf(0.0,distance-3.5))).normalized()
			var blend = smoothstep(0.0,7.0,distance)*smoothstep(0.0,7.0,length-distance)
			var end_heading = heading_at(step["to"] if distance>length*.5 else step["dock"],step["direction"])
			forward = end_heading.slerp(forward,blend).normalized()
		"turn":
			var waterward: Vector3 = docks[step["dock"]]["waterward"]
			position += waterward*(sin(PI*progress)*13.4)
			var rotation = PI*smoothstep(.21,.79,progress)*signf(forward.cross(waterward).y)
			forward = forward.rotated(Vector3.UP,rotation)
	boat.visual.global_transform = Transform3D(Basis.looking_at(forward),position)
	boat.visual.underway(step["kind"]=="leg" and progress>.1 and progress<.9)

func update_sign(boat: Vessel) -> void:
	var dock = boat.upcoming_dock()
	if dock>=0: boat.visual.set_destination(str(boat.route["id"])+" · "+str(docks[dock]["name"]))

func tick(delta: float,player: CharacterBody3D,view_position: Vector3) -> void:
	if not can_process(): return
	for boat in vessels:
		var changed = boat.advance(delta)
		if changed: update_sign(boat)
		boat.display_timer -= delta
		if boat==riding_vessel or changed or boat.display_timer<=0.0:
			pose(boat)
			boat.display_timer = 0.0 if boat.visual.global_position.distance_squared_to(view_position)<205.0*205.0 else .14
	if not riding: return
	if exit_requested and riding_vessel.dock_open():
		leave(player)
	else:
		player.global_position = riding_vessel.visual.global_position+Vector3.UP*1.05

func map_points() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for dock in docks:
		result.append({"name":"Причал · "+str(dock["name"]),"at":dock["access"],"type":"river"})
	return result

func map_routes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for route in routes:
		result.append({"name":route["id"],"ink":route["ink"],"points":route["points"]})
	return result

func nearby_pier(at: Vector3,land: bool = false) -> Dictionary:
	if at.y>3.0 or at.y<WATER-.55: return {}
	var result: Dictionary = {}
	var closest = 6.2*6.2
	for dock in docks:
		var center: Vector3 = dock["access"] if land else dock["waiting"]
		if absf(at.y-center.y)>.95: continue
		var gap = at-center
		if not land:
			var along: Vector3 = dock["along"]
			var length: float = dock["size"]*.5
			var advance = gap.dot(along)
			if absf(advance)>length+.35: continue
			gap -= along*advance
			if gap.length_squared()>10.24: continue
		var distance = gap.length_squared()
		if distance<closest:
			result = dock
			closest = distance
	return result

func boarding_vessel(dock: int,at: Vector3) -> Vessel:
	var board: Vessel
	var best = INF
	for boat in vessels:
		if not boat.dock_open() or boat.stage()["dock"]!=dock: continue
		var gap = at.distance_squared_to(boat.visual.global_position)
		if gap>=best: continue
		best = gap
		board = boat
	return board

func prompt(at: Vector3) -> String:
	if riding:
		if riding_vessel.dock_open(): return "F   Сойти на причале · "+str(docks[riding_vessel.stage()["dock"]]["name"])
		var next: int = riding_vessel.upcoming_dock()
		return ("Сход на следующем причале · " if exit_requested else "F   Сойти на следующем причале · ")+str(docks[next]["name"])
	var dock = nearby_pier(at)
	if dock.is_empty():
		var entrance = nearby_pier(at,true)
		return ("Причал «%s» · Спуск по трапу" % entrance["name"]) if not entrance.is_empty() else ""
	var board = boarding_vessel(dock["id"],at)
	if board!=null: return "F   Сесть на электросудно "+str(board.route["id"])
	var eta = INF
	var route = ""
	for boat in vessels:
		var time = boat.time_to(dock["id"])
		if time<eta:
			eta = time
			route = boat.route["id"]
	if not is_finite(eta): return ""
	var seconds = ceili(eta)
	return "%s · прибытие через %d:%02d" % [route,seconds/60,seconds%60]

func interact(player: CharacterBody3D) -> String:
	if riding:
		if riding_vessel.dock_open(): return leave(player)
		exit_requested = true
		return "Сход на следующем причале"
	var dock = nearby_pier(player.global_position)
	if dock.is_empty(): return ""
	var vessel = boarding_vessel(dock["id"],player.global_position)
	if vessel==null: return "Электросудно ещё не подошло"
	riding_vessel = vessel
	exit_requested = false
	player.set_seated(true)
	player.global_position = vessel.visual.global_position+Vector3.UP*1.05
	return "Электросудно · "+str(vessel.route["id"])

func leave(player: CharacterBody3D) -> String:
	var dock = docks[riding_vessel.stage()["dock"]]
	var along: Vector3 = dock["along"]
	var berth_dx = along.dot(riding_vessel.visual.global_position-dock["waiting"])
	player.stand_at(dock["waiting"]+along*berth_dx)
	riding_vessel = null
	exit_requested = false
	return "Причал · "+str(dock["name"])
