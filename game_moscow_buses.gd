extends "res://city_builder.gd"

const BusVisual = preload("res://game_moscow_electric_visual.gd")
const CityBusVisual = preload("res://game_bus_visual.gd")
const Geo = preload("res://game_moscow_geography.gd")
const Motion = preload("res://game_motion.gd")
const LANE_OFFSET = 3.8
const BOARDING_RADIUS = 5.5

# Stop records contain a street segment, metres along it, a name and the road half-width.
const LINES = [
	{
		"number": 1, "name": "М1", "destination": "АЛЕКСАНДРОВСКИЙ САД", "ink": Color("69caed"),
		"vertices": [Vector2(-455,-94),Vector2(105,-94),Vector2(105,-198),Vector2(-455,-198)],
		"stops": [[0,67.0,"Москва-Сити",11.0],[0,377.0,"Арбатская",11.0],
			[0,542.0,"Александровский сад",11.0],[2,289.0,"Пресненский район",7.5]]
	},
	{
		"number": 2, "name": "М2", "destination": "ПАРК ГОРЬКОГО", "ink": Color("b194f0"),
		"vertices": [Vector2(35,-94),Vector2(490,-94),Vector2(490,325),Vector2(35,325),Vector2(35,425),
			Vector2(565,425),Vector2(565,325),Vector2(490,325),Vector2(490,-198),Vector2(35,-198)],
		"stops": [[0,315.0,"Большой театр",11.0],[1,242.0,"Китай-город",9.0],
			[2,407.0,"Парк Горького",7.5],[4,307.0,"Южная набережная",7.5],
			[7,384.0,"Северная набережная",9.0]]
	}
]

class ElectricBus extends AnimatableBody3D:
	const LENGTH = 10.9
	const DRIVING_HEIGHT = 3.05
	const OPEN_TIME = 9.5
	const PLANAR = Vector3(1,0,1)
	var route: Dictionary
	var visual: Node3D
	var vehicle_length := LENGTH
	var vehicle_height := DRIVING_HEIGHT
	var cruise_speed := 10.2
	var corner_speed := 5.4
	var stop_time := OPEN_TIME
	var progress = 0.0
	var parked_stop = -1
	var next_stop = 0
	var dwell = 0.0
	var speed = 0.0
	var forward = Vector3.FORWARD
	var sensor_time = 0.0
	var clear_distance = INF

	func configure(selected_route: Dictionary, departure_index: int, initial_wait: float, initial_progress := -1.0) -> void:
		route = selected_route
		cruise_speed = route.get("cruise_speed",cruise_speed)
		corner_speed = route.get("corner_speed",corner_speed)
		stop_time = route.get("stop_time",stop_time)
		var appearance: Array = route.get("appearance", [])
		if not appearance.is_empty():
			vehicle_length = appearance[3]
			vehicle_height = appearance[4]
		collision_layer = Motion.CAR
		collision_mask = 0
		sync_to_physics = false
		var collider = CollisionShape3D.new()
		var hull = BoxShape3D.new()
		hull.size = Vector3(BusVisual.WIDTH-.10,vehicle_height-.29,vehicle_length-.16)
		collider.position.y = .22 + hull.size.y*.5
		collider.shape = hull
		add_child(collider)

		parked_stop = departure_index if initial_progress<0.0 else -1
		next_stop = (departure_index+1)%route.stops.size()
		progress = route.stops[departure_index].distance if initial_progress<0.0 else initial_progress
		dwell = initial_wait
		update_pose()
		if not route.get("stream_models",false): ensure_visual()

	func ensure_visual() -> void:
		if visual!=null: return
		if route.has("livery"):
			var appearance: Array = route.get("appearance", [])
			visual = CityBusVisual.new()
			visual.name = "BusVisual"
			var previous: int = posmod(next_stop-1,route.stops.size())
			var heading: String = route.stops[previous].get("destination",route.destination)
			visual.build(route.number,appearance if not appearance.is_empty() else [route.name,route.livery[0],route.livery[1],vehicle_length,vehicle_height],heading)
			add_child(visual)
		else:
			build_electric_visual()
		visual.animate_motion(0,dwell>.65,1.0)

	func build_electric_visual() -> void:
		visual = BusVisual.new()
		visual.build(route["number"],[route["name"],"23a4cf","207aaa",LENGTH,DRIVING_HEIGHT],route["destination"])
		add_child(visual)
		var title = "Это электробус"
		var title_font = FontVariation.new()
		title_font.base_font = ThemeDB.fallback_font
		title_font.variation_embolden = .85
		var title_height = 72
		var title_width = title_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_height).x
		# Place the lettering just outside the outer pane of each side.
		for side in [-1.0,1.0]:
			var lettering: Label3D = visual.label(title,Vector3(side*1.258,2.11,.22),7.8/maxf(title_width,1.0),side*PI*.5)
			lettering.name = "ElectricBusLetteringLeft" if side<0 else "ElectricBusLetteringRight"
			lettering.font = title_font
			lettering.font_size = title_height
			lettering.scale.y = .83
			lettering.modulate = Color("f5fbff")
			lettering.outline_size = 3
			lettering.visibility_range_end = 145

	func doors_open() -> bool:
		return parked_stop>=0 and dwell>.65 and visual!=null and visual.door_blend>.52

	func tick(delta: float,signals: Node3D = null,detailed := true) -> void:
		if dwell>0:
			dwell = maxf(0,dwell-delta)
			if visual!=null and visual.visible: visual.animate_motion(0,dwell>.65,delta)
			return
		parked_stop = -1
		var length: float = route["length"]
		var curve: Curve3D = route["curve"]
		var target: float = route["stops"][next_stop]["distance"]
		var remaining = fposmod(target-progress,length)
		var ahead = curve.sample_baked(fposmod(progress+8.0,length))
		var turn = forward.dot(((ahead-position)*PLANAR).normalized())
		var limit = cruise_speed if turn>.84 else corner_speed
		var target_speed = minf(limit,sqrt(6.7*maxf(.06,remaining)))
		sensor_time -= delta
		if not detailed:
			sensor_time = 0.0
			clear_distance = INF
		elif sensor_time<=0:
			sensor_time = .13
			clear_distance = clearance()
		else:
			clear_distance = maxf(0,clear_distance-speed*delta)
		var signal_gap = INF
		if signals!=null: signal_gap = signals.distance_to_red(position,forward,vehicle_length*.5+.20,speed)
		var allowed = minf(clear_distance-.70,signal_gap)
		target_speed = minf(target_speed,sqrt(6.8*maxf(0,allowed)))
		speed = move_toward(speed,target_speed,delta*(2.35 if speed<target_speed else 4.3))
		var traveled = minf(minf(speed*delta,remaining),maxf(0,minf(clear_distance-.38,signal_gap)))
		progress = fposmod(progress+traveled,length)
		if remaining<=traveled+.005:
			progress = target
			parked_stop = next_stop
			next_stop = (next_stop+1)%route["stops"].size()
			if visual!=null and route["stops"][parked_stop].has("destination"):
				visual.set_destination(route.number,route["stops"][parked_stop].destination)
			speed = 0.0
			dwell = stop_time
		update_pose()
		if visual!=null and visual.visible: visual.animate_motion(traveled,dwell>.65,delta)

	func clearance() -> float:
		var from = position+Vector3.UP*.86+forward*(vehicle_length*.5-.08)
		var side = forward.cross(Vector3.UP)
		var reach = maxf(3.4,speed*speed/8.6+3.2)
		var space = get_world_3d().direct_space_state
		var result = INF
		for n in [0.0,-.58,.58]:
			var eye = from+side*n
			var scan = PhysicsRayQueryParameters3D.create(eye,eye+forward*reach,Motion.CAR | Motion.PLAYER | Motion.RESIDENT,[get_rid()])
			var hit = space.intersect_ray(scan)
			if not hit.is_empty():
				result = minf(result,eye.distance_to(hit.position))
		return result

	func update_pose() -> void:
		var curve: Curve3D = route["curve"]
		var length: float = route["length"]
		var ahead = curve.sample_baked(fposmod(progress+2.25,length))
		var behind = curve.sample_baked(fposmod(progress-2.25,length))
		var heading = ((ahead-behind)*PLANAR).normalized()
		if heading.length_squared()>.1: forward = heading
		position = curve.sample_baked(progress)
		rotation.y = atan2(-forward.x,-forward.z)

var routes: Array[Dictionary] = []
var stops: Array[Dictionary] = []
var buses: Array[ElectricBus] = []
var riding_bus: ElectricBus
var riding: bool:
	get: return is_instance_valid(riding_bus)
var exit_requested = false
var signals: Node3D
var lane_offset: float = LANE_OFFSET
var vehicle_name := "Электробус"

func install(_world: Node3D) -> void:
	name = "MoscowPublicTransport"
	install_routes(LINES,3)

func install_routes(lines: Array,fleet_size: int) -> void:
	palette.merge({"stop_navy":"153b5b","stop_pole":"3e5c70","stop_cyan":"76caee","stop_glass":"bed8e4",
		"stop_silver":"a6c4cf","stop_seat":"506f83","stop_marking":"efd79a"})
	mat("stop_glass").transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat("stop_glass").albedo_color.a = .32
	for line in lines:
		var route = build_route(line)
		routes.append(route)
		stops.append_array(route["stops"])
		for stop in route["stops"]: build_stop(stop)
		for index in range(fleet_size):
			var bus = ElectricBus.new()
			bus.name = ("%s_%s_%d" % ["CityBus" if route.has("livery") else "ElectricBus",route["name"],index+1])
			add_child(bus)
			var departure: int = index if fleet_size==3 else floori(float(index*route["stops"].size())/fleet_size)
			departure = (departure+int(line.get("starting_stop",0)))%route["stops"].size()
			bus.configure(route,departure,12.0+float(index)*2.6)
			buses.append(bus)
	flush()
	batches.clear()

func build_route(line: Dictionary) -> Dictionary:
	var corners: Array = line["vertices"]
	var path = Curve3D.new()
	path.bake_interval = .45
	var route_stops: Array[Dictionary] = []
	var plan = PackedVector3Array()
	var corner_count = corners.size()
	for segment in range(corner_count):
		var current: Vector2 = corners[segment]
		var next: Vector2 = corners[(segment+1)%corner_count]
		var heading = (next-current).normalized()
		var side = Vector2(-heading.y,heading.x)
		var length = current.distance_to(next)
		var end = next-heading*10+side*lane_offset
		var selected: Array = []
		for stop in line["stops"]:
			if stop[0]==segment: selected.append(stop)
		var peg: Array[float] = [10.0]
		for index in range(1,ceili((length-20.0)/2.5)):
			peg.append(10.0+float(index)*2.5)
		peg.append(length-10.0)
		for stop in selected: peg.append(float(stop[1]))
		peg.sort()
		for along in peg:
			var bank = 0.0
			for stop in selected:
				var half_width: float = stop[3]
				var curb_offset = half_width-lane_offset-BusVisual.WIDTH*.5-.34
				bank = maxf(bank,curb_offset*(1.0-smoothstep(0.0,15.0,absf(along-float(stop[1])))))
			var lane = current+heading*along+side*(lane_offset+bank)
			add_path_point(path,road_point(lane))
			for stop in selected:
				if is_equal_approx(along,float(stop[1])) and not route_stops.any(func(p): return p["title"]==stop[2]):
					var waiting = current+heading*along+side*(float(stop[3])+1.2)
					route_stops.append({"title":stop[2],"at":Vector3(waiting.x,.11,waiting.y),"lane":road_point(lane),
						"heading":Vector3(heading.x,0,heading.y),"route":line["name"]})
		# Arc between the incoming and outgoing lanes at each intersection.
		var later: Vector2 = corners[(segment+2)%corner_count]
		var after_heading = (later-next).normalized()
		var emerge = next+after_heading*10+Vector2(-after_heading.y,after_heading.x)*lane_offset
		for frame in range(1,9):
			var turn = end.bezier_interpolate(end+heading*6.5,emerge-after_heading*6.5,emerge,float(frame)/8)
			add_path_point(path,road_point(turn))
	for stop in route_stops: stop["distance"] = path.get_closest_offset(stop["lane"])
	route_stops.sort_custom(func(a,b): return a["distance"]<b["distance"])
	var total = path.get_baked_length()
	for index in range(ceili(total/10.0)):
		plan.append(path.sample_baked(minf(total,float(index)*10.0)))
	plan.append(plan[0])
	var route := {"name":line["name"],"number":line["number"],"destination":line["destination"],
		"ink":line["ink"],"curve":path,"length":total,"stops":route_stops,"points":plan}
	if line.has("livery"): route["livery"] = line["livery"]
	return route

func road_point(at: Vector2) -> Vector3:
	var pavement = .075
	if absf(at.x-490.0)<9.8:
		var banks = Geo.banks(490)
		var onto_deck = smoothstep(banks.x-12.0,banks.x-8.0,at.y)
		var off_deck = 1.0-smoothstep(banks.y+8.0,banks.y+12.0,at.y)
		pavement = lerpf(pavement,.19,onto_deck*off_deck)
	return Vector3(at.x,pavement,at.y)

func add_path_point(path: Curve3D,point: Vector3) -> void:
	if path.point_count==0 or path.get_point_position(path.point_count-1).distance_squared_to(point)>.00002:
		path.add_point(point)

func build_stop(stop: Dictionary) -> void:
	var direction: Vector3 = stop["heading"]
	var side = direction.cross(Vector3.UP)
	origin = stop["at"]+side*.82
	yaw = atan2(-direction.x,-direction.z)
	box(Vector3(.2,2.55,.05),Vector3(1.70,.17,4.88),"stop_navy")
	box(Vector3(.2,2.64,.05),Vector3(1.68,.041,4.80),"stop_cyan")
	box(Vector3(-.32,2.48,.06),Vector3(.13,.05,4.58),"stop_silver")
	for forward in [-2.12,2.12]:
		box(Vector3(.99,1.21,forward),Vector3(.09,2.43,.09),"stop_pole")
		box(Vector3(.20,1.23,forward),Vector3(1.51,2.16,.07),"stop_glass")
	box(Vector3(.99,1.23,.08),Vector3(.073,2.16,4.24),"stop_glass")
	box(Vector3(.74,.52,.07),Vector3(.46,.11,2.36),"stop_seat")
	for forward in [-.75,.84]:
		box(Vector3(.77,.267,forward),Vector3(.23,.49,.15),"stop_pole")
	box(Vector3(-.72,2.39,.06),Vector3(.073,.31,4.42),"stop_navy")
	sign_text(str(stop["route"])+"   "+str(stop["title"]),Vector3(-.764,2.39,.06),4.12,Color("def5ff"),-PI*.5)
	box(Vector3(-.81,.018,-.62),Vector3(.45,.035,2.2),"stop_marking")
	origin = Vector3.ZERO
	yaw = 0.0

func map_points() -> Array[Dictionary]:
	var markers: Array[Dictionary] = []
	for stop in stops:
		markers.append({"name":str(stop["route"])+" · "+str(stop["title"]),"at":stop["at"],"type":"bus"})
	return markers

func map_routes() -> Array[Dictionary]:
	var traces: Array[Dictionary] = []
	for route in routes:
		traces.append({"name":route["name"],"ink":route["ink"],"points":route["points"]})
	return traces

func nearby_stop(at: Vector3) -> Dictionary:
	if at.y<-1.0 or at.y>4.0: return {}
	var nearest: Dictionary = {}
	var radius = BOARDING_RADIUS*BOARDING_RADIUS
	for stop in stops:
		var distance = at.distance_squared_to(stop["at"])
		if distance<radius:
			nearest = stop
			radius = distance
	return nearest

func boarding_bus(stop: Dictionary) -> ElectricBus:
	for bus in buses:
		if bus.doors_open() and bus.route["stops"][bus.parked_stop]==stop:
			return bus
	return null

func prompt(at: Vector3) -> String:
	if riding:
		var following: Dictionary = riding_bus.route["stops"][riding_bus.next_stop]
		if riding_bus.doors_open(): return "F   Выйти · "+str(riding_bus.route["stops"][riding_bus.parked_stop]["title"])
		return ("Выход на следующей · " if exit_requested else "F   Выход на следующей · ")+str(following["title"])
	var stop = nearby_stop(at)
	if stop.is_empty(): return ""
	if boarding_bus(stop)!=null: return "F   Сесть · "+vehicle_name.to_lower()+" "+str(stop["route"])
	return str(stop["route"])+" · "+str(stop["title"])+" · Ожидание"

func interact(player: CharacterBody3D) -> String:
	if riding:
		if riding_bus.doors_open(): return leave_bus(player)
		exit_requested = true
		return "Выход на следующей остановке"
	var stop = nearby_stop(player.global_position)
	if stop.is_empty(): return ""
	var bus = boarding_bus(stop)
	if bus==null: return ""
	riding_bus = bus
	exit_requested = false
	player.set_seated(true)
	player.global_position = bus.global_position+Vector3.UP*1.12
	return vehicle_name+" "+str(bus.route["name"])

func tick(delta: float,player: CharacterBody3D) -> void:
	if not can_process(): return
	for bus in buses: bus.tick(delta,signals)
	if not riding: return
	if exit_requested and riding_bus.doors_open():
		leave_bus(player)
		return
	player.global_position = riding_bus.global_position+Vector3.UP*1.12

func leave_bus(player: CharacterBody3D) -> String:
	var stop: Dictionary = riding_bus.route["stops"][riding_bus.parked_stop]
	player.stand_at(stop["at"])
	cancel_ride()
	return str(stop["title"])

func cancel_ride() -> void:
	riding_bus = null
	exit_requested = false

