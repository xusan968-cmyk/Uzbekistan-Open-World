extends Control

signal marker_selected(id: String)
signal point_selected(point: Vector3)

const Places = preload("res://game_locations.gd")
const Icons = preload("res://game_map_icons.gd")
const SCALE = .89
const GOLD = Color("ffc977")
const GUIDE = Color("79e4de")
const OVERVIEW_CENTER = Vector2(-47,118)
var overview = false
var guide_id = ""
var selection_id = ""
var selected_pin = Vector3.INF
var map_frame: StyleBoxFlat
var altitude_center = Vector3.ZERO
var forward = Vector3.FORWARD
var goal = Vector3.ZERO
var home = Vector3.ZERO
var route = PackedVector3Array()
var law = PackedVector3Array()
var patrol_positions = PackedVector3Array()
var armory_position = Vector3.ZERO
var personal_car = Vector3.INF
var called_vehicle = Vector3.INF
var food_order = Vector3.INF
var road_x: Array = []
var road_z: Array = []
var footprints: Array[Rect2] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if overview else Control.MOUSE_FILTER_IGNORE
	map_frame = StyleBoxFlat.new()
	map_frame.bg_color = Color("132737")
	map_frame.border_color = Color("587386")
	map_frame.set_border_width_all(1)
	map_frame.set_corner_radius_all(11)

func configure(data: Dictionary) -> void:
	road_x = data.get("road_x",[])
	road_z = data.get("road_z",[])
	footprints.clear()
	for building in data.get("buildings",[]):
		var p: Array = building["position"]
		var angle: float = building["rotation"]
		var w: float = building["width"]
		var d: float = building["depth"]
		var dimensions = Vector2(absf(cos(angle))*w+absf(sin(angle))*d,absf(cos(angle))*d+absf(sin(angle))*w)
		footprints.append(Rect2(Vector2(p[0],p[2])-dimensions*.5,dimensions))
	var terminal = Places.AIRPORT_TERMINAL
	footprints.append(Rect2(Vector2(terminal.x-38,terminal.z-16),Vector2(76,32)))

func show_scene(player: Vector3, heading: Vector3, destination: Vector3, home_position: Vector3, navigation: PackedVector3Array, police: PackedVector3Array, patrols: PackedVector3Array, armory: Vector3, selected_route: String = "", own_car: Vector3 = Vector3.INF, service_car: Vector3 = Vector3.INF, order: Vector3 = Vector3.INF) -> void:
	altitude_center = player
	forward = heading
	goal = destination
	home = home_position
	route = navigation
	law = police
	patrol_positions = patrols
	armory_position = armory
	guide_id = selected_route
	personal_car = own_car
	called_vehicle = service_car
	food_order = order
	queue_redraw()

func plot(world: Vector3) -> Vector2:
	var center = OVERVIEW_CENTER if overview else Vector2(altitude_center.x,altitude_center.z)
	return (Vector2(world.x,world.z)-center)*zoom()+size*.5

func world_point(screen: Vector2) -> Vector3:
	var location = (screen-size*.5)/zoom()+OVERVIEW_CENTER
	return Vector3(location.x,.13,location.y)

func zoom() -> float:
	return maxf(.01,minf((size.x-20)/670,(size.y-29)/831)) if overview else SCALE

func spot(place: Dictionary) -> Vector2:
	if place["id"]=="home": return plot(home)
	if place["id"]=="armory": return plot(armory_position)
	return plot(place["position"])

func _gui_input(event: InputEvent) -> void:
	if not overview or not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT: return
	if not Rect2(Vector2.ZERO,size).grow(-8).has_point(event.position):
		return
	var nearest = ""
	var limit = 8.0
	for place in Places.map_points():
		var distance = spot(place).distance_to(event.position)
		if distance<limit:
			nearest = place["id"]
			limit = distance
	if not nearest.is_empty():
		marker_selected.emit(nearest)
	else:
		point_selected.emit(world_point(event.position))
	accept_event()

func draw_base_map(area: Rect2) -> void:
	draw_style_box(map_frame,Rect2(Vector2.ZERO,size))
	var shore = plot(Vector3(265,0,0)).x
	if shore < area.end.x:
		draw_rect(Rect2(Vector2(maxf(shore,area.position.x),area.position.y),Vector2(area.end.x-maxf(shore,area.position.x),area.size.y)),Color("225775"))
	for outline in footprints:
		var local = plot(Vector3(outline.position.x,0,outline.position.y))
		var visible_part = Rect2(local,outline.size*zoom()).intersection(area)
		if visible_part.has_area(): draw_rect(visible_part,Color("314e57"))
	for x in road_x:
		var lane = plot(Vector3(x,0,0)).x
		if lane>=area.position.x and lane<=area.end.x:
			clipped_line(Vector2(lane,plot(Vector3(0,0,-289)).y),Vector2(lane,plot(Vector3(0,0,280)).y),area,Color("60757e"),2.8 if overview else 4.5)
	for z in road_z+ [289.0]:
		var lane = plot(Vector3(0,0,z)).y
		if lane>=area.position.y and lane<=area.end.y:
			clipped_line(Vector2(plot(Vector3(-329,0,0)).x,lane),Vector2(plot(Vector3(191,0,0)).x,lane),area,Color("60757e"),2.8 if overview else 4.5)
	var exit_road = Places.AIRPORT_ROAD
	clipped_line(plot(Vector3(exit_road.x,0,289)),plot(exit_road),area,Color("60757e"),2.8 if overview else 4.5)
	var runway = Places.AIRPORT_RUNWAY
	clipped_line(plot(runway-Vector3.RIGHT*465),plot(runway+Vector3.RIGHT*465),area,Color("60757e"),4.5 if overview else 30.0)

func _draw() -> void:
	if map_frame==null: return
	var area = Rect2(Vector2.ZERO,size).grow(-8)
	draw_base_map(area)
	var cursor = plot(altitude_center)
	var points = PackedVector2Array([cursor])
	for step in route: points.append(plot(step))
	points.append(plot(goal))
	var route_ink = GOLD if guide_id.is_empty() else GUIDE
	for i in range(points.size()-1): clipped_line(points[i],points[i+1],area,route_ink,2.0)
	var mission = edge_position(plot(goal),area.grow(-7))
	if guide_id.is_empty():
		draw_circle(mission,4.9,Color("342b22"))
		draw_circle(mission,3.2,GOLD)
	var icon_area = area.grow(-10)
	if guide_id==Places.PIN_ID:
		draw_pin(edge_position(plot(goal),icon_area),GUIDE)
	if overview and selected_pin.is_finite() and (guide_id!=Places.PIN_ID or selected_pin.distance_squared_to(goal)>1.0):
		draw_pin(edge_position(plot(selected_pin),icon_area),Color("efb478"))
	var places = Places.map_points()
	var featured: Array[Dictionary] = []
	for index in range(places.size()-1,-1,-1):
		var place: Dictionary = places[index]
		var id: String = place["id"]
		var pin = spot(place)
		if id=="courier" and guide_id.is_empty() and plot(goal).distance_to(pin)<5 and not overview: continue
		if not icon_area.has_point(pin):
			if overview or (id!="home" and id!="armory" and id!=guide_id): continue
			pin = edge_position(pin,icon_area)
		if id==selection_id or id==guide_id:
			featured.append({"pin":pin,"icon":place["icon"]})
			continue
		var radius = 7.4 if overview else 8.25
		if place["icon"]=="bus" and id!=guide_id and id!=selection_id:
			radius=4.2 if overview else 4.8
		Icons.paint(self,place["icon"],pin,radius)
	for marker in featured:
		draw_circle(marker["pin"],12.5,GUIDE,false,1.45,true)
		Icons.paint(self,marker["icon"],marker["pin"],7.4 if overview else 8.25)
	for officer in law:
		var dot = plot(officer)
		if area.grow(-5).has_point(dot):
			draw_circle(dot,5.1,Color("222f44"))
			draw_circle(dot,3.3,Color("6ebfef"))
	for patrol_position in patrol_positions:
		var vehicle = plot(patrol_position)
		if area.grow(-8).has_point(vehicle):
			draw_rect(Rect2(vehicle-Vector2(5,5),Vector2(10,10)),Color("dfedff"))
			draw_rect(Rect2(vehicle-Vector2(3,3),Vector2(6,6)),Color("478bff"))
	for marker in [[personal_car,"personal_car"],[called_vehicle,"taxi"],[food_order,"food"]]:
		var location: Vector3 = marker[0]
		if location.is_finite():
			var pin = edge_position(plot(location),icon_area)
			if pin.distance_to(cursor)<13:
				pin = edge_position(pin+Vector2(15,-12),icon_area)
			Icons.paint(self,marker[1],pin,8.3)
	cursor = edge_position(cursor,area.grow(-8))
	var needle = Vector2(forward.x,forward.z).normalized()
	var across = needle.orthogonal()
	draw_circle(cursor,8.9,Color("0f1f2c"))
	draw_colored_polygon(PackedVector2Array([cursor+needle*9,cursor-needle*5+across*5,cursor-needle*5-across*5]),Color("f0f2ec"))
	draw_string(ThemeDB.fallback_font,Vector2(size.x-22,21),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("95bac8"))

func draw_pin(at: Vector2,tint: Color) -> void:
	draw_circle(at,9.1,Color("0a1e2b"),true,-1,true)
	draw_circle(at,6.9,tint,false,1.8,true)
	draw_circle(at,2.15,tint,true,-1,true)

func edge_position(point: Vector2, area: Rect2) -> Vector2:
	var start = size*.5
	if area.has_point(point): return point
	var delta = point-start
	var half = area.size*.5
	return start+delta/maxf(absf(delta.x)/half.x,absf(delta.y)/half.y)

func clipped_line(start: Vector2, finish: Vector2, limit: Rect2, ink: Color, thickness: float) -> void:
	var endpoints: Array[Vector2] = []
	if limit.has_point(start): endpoints.append(start)
	if limit.has_point(finish): endpoints.append(finish)
	if endpoints.size()<2:
		var b = limit.end
		var a = limit.position
		var corners = [a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]
		for i in range(4):
			var crossing = Geometry2D.segment_intersects_segment(start,finish,corners[i],corners[(i+1)%4])
			if crossing!=null: endpoints.append(crossing)
	if endpoints.size()>=2:
		draw_line(endpoints[0],endpoints[1],ink,thickness,true)
