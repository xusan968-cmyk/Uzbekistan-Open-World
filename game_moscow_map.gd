extends Control

var view_camera: Camera3D


var story_goal = Vector3.INF
var story_route = PackedVector3Array()

signal point_selected(index: int)

const PhoneMap = preload("res://game_phone_map.gd")
const Icons = preload("res://game_map_icons.gd")
const Geo = preload("res://game_moscow_geography.gd")
const BOUNDS = Geo.AREA
const M_MARK = Color("fa6c7f")
const HIGHLIGHT = Color("f2ca80")
const TEXT = Color("dce9ed")
var points: Array[Dictionary] = []
var surface_routes: Array[Dictionary] = []
var transport_filter = ""
var marked_line = ""
var overview = false
var player = Vector3.ZERO
var facing = Vector3.FORWARD
var waypoint = -1
var work_goal = Vector3.INF
var underground = false
var panel: StyleBoxFlat
var outline = PackedVector2Array()
var streets: Array[PackedVector2Array] = []
var crossings: Array[PackedVector2Array] = []

func _ready() -> void:
	add_child(preload("res://game_map_pointer.gd").new())
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP if overview else Control.MOUSE_FILTER_IGNORE
	panel = StyleBoxFlat.new()
	panel.bg_color = Color("122536")
	panel.set_corner_radius_all(12)
	panel.set_border_width_all(1)
	panel.border_color = Color("4d6170")
	resized.connect(queue_redraw)
	build_surface_data()

func update_marker(at: Vector3,direction: Vector3,selected: int) -> void:
	player = at
	facing = direction
	waypoint = selected
	underground = at.y<-4.5
	if has_meta("phone_navigation"): get_meta("phone_navigation").dirty = true
	else: queue_redraw()

func zoom() -> float:
	return (minf((size.x-30)/BOUNDS.size.x,(size.y-30)/BOUNDS.size.y) if overview else .74) * (get_meta("phone_navigation").factor if has_meta("phone_navigation") else 1.0)

func plot(point: Vector2) -> Vector2:
	var center = BOUNDS.get_center() if overview else Vector2(player.x,player.z)
	return (point-center)*zoom()+size*.5+(get_meta("phone_navigation").pan if has_meta("phone_navigation") else Vector2.ZERO)

func transport_layer() -> String:
	if not overview and underground and transport_filter.is_empty():
		return "metro"
	return transport_filter

func shows_point(point: Dictionary) -> bool:
	var layer = transport_layer()
	return point["type"] not in ["metro","bus","river"] if layer.is_empty() else point["type"]==layer

func _gui_input(event: InputEvent) -> void:
	if has_meta("phone_navigation") and get_meta("phone_navigation").handle(event): accept_event(); return
	if not overview or not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT or not event.pressed:
		return
	var best = -1
	var distance = 17.0
	for i in range(points.size()):
		if not shows_point(points[i]) or not PhoneMap.visible_pin(self,points[i],i==waypoint): continue
		var at = plot(flat(points[i]["at"]))
		var gap = at.distance_to(event.position)
		if gap<distance:
			distance = gap
			best = i
	if best>=0:
		point_selected.emit(best)
		accept_event()

func _draw_city() -> void:
	if panel==null or zoom()<=0: return
	var frame = Rect2(Vector2.ZERO,size)
	draw_style_box(panel,frame)
	var inside = frame.grow(-9)
	if not underground or overview:
		draw_surface(inside)
	match transport_layer():
		"bus","river": draw_transport_routes(inside)
		"metro": draw_transit(inside)
	if waypoint>=0 and waypoint<points.size() and (transport_filter.is_empty() or shows_point(points[waypoint])):
		var start = plot(flat(player))
		var target = plot(flat(points[waypoint]["at"]))
		stroke(start,target,inside,HIGHLIGHT,2.0)
		if not shows_point(points[waypoint]):
			var marker = target.clamp(inside.position+Vector2.ONE*8,inside.end-Vector2.ONE*8)
			draw_circle(marker,4.2,HIGHLIGHT,true,-1,true)
	if waypoint<0 and transport_layer().is_empty() and work_goal.is_finite():
		var end = plot(flat(work_goal))
		stroke(plot(flat(player)),end,inside,HIGHLIGHT,2.0)
		draw_circle(end.clamp(inside.position+Vector2.ONE*8,inside.end-Vector2.ONE*8),4.2,HIGHLIGHT,true,-1,true)
	for i in range(points.size()):
		var point: Dictionary = points[i]
		if not shows_point(point) or not PhoneMap.visible_pin(self,point,i==waypoint): continue
		var at = plot(flat(point["at"]))
		if not inside.grow(-8).has_point(at):
			if i!=waypoint: continue
			at = at.clamp(inside.position+Vector2.ONE*8,inside.end-Vector2.ONE*8)
		if i==waypoint: draw_circle(at,12.5,HIGHLIGHT,false,2.2,true)
		if point["type"]=="metro":
			draw_circle(at,7.5,Color("632b39"),true,-1,true)
			draw_circle(at,6.4,M_MARK,false,1.5,true)
			draw_string(ThemeDB.fallback_font,at+Vector2(-4,3),"М",HORIZONTAL_ALIGNMENT_LEFT,-1,10,Color.WHITE)
		elif point["type"]=="river":
			draw_circle(at,7.0,Color("225071"),true,-1,true)
			draw_arc(at,6.4,0,TAU,20,Color("8be6ff"),1.35,true)
			var hull = PackedVector2Array([at+Vector2(-4,0),at+Vector2(4,0),at+Vector2(2.4,2.9),at+Vector2(-2.4,2.9)])
			draw_colored_polygon(hull,Color("dff7ff"))
			draw_rect(Rect2(at+Vector2(-1.5,-2.6),Vector2(3.2,2.1)),Color("dff7ff"))
		else:
			if has_meta("phone_navigation"): Icons.paint_place(self,point["type"],at,4.65 if point["type"]=="bus" and i!=waypoint else 6.85)
			else: Icons.paint(self,point["type"],at,4.65 if point["type"]=="bus" and i!=waypoint else 6.85)
	var marker = plot(flat(player)).clamp(inside.position+Vector2.ONE*9,inside.end-Vector2.ONE*9)

	if not overview:
		draw_string(ThemeDB.fallback_font,Vector2(size.x-21,24),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,12,TEXT)

func build_surface_data() -> void:
	for x in range(-600,601,16): outline.append(Vector2(x,Geo.banks(x).x))
	for x in range(600,-601,-16): outline.append(Vector2(x,Geo.banks(x).y))
	for x in Geo.STREETS_X:
		var edges = Geo.banks(x)
		streets.append(PackedVector2Array([Vector2(x,-432),Vector2(x,edges.x-9)]))
		streets.append(PackedVector2Array([Vector2(x,edges.y+9),Vector2(x,315 if x<-458 else 450)]))
	for z in Geo.STREETS_Z:
		var west = -455 if z>=325 else -591
		if z==38:
			for limits in [[-591,-255],[58,112],[485,591]]:
				streets.append_array(Geo.dry_sections(Vector2(limits[0],z),Vector2(limits[1],z),13.0))
		else:
			streets.append_array(Geo.dry_sections(Vector2(west,z),Vector2(591,z),13.0))
	for bridge in Geo.BRIDGES:
		var x: float = bridge[0]
		var edges = Geo.banks(x)
		crossings.append(PackedVector2Array([Vector2(x,edges.x-11),Vector2(x,edges.y+11)]))
	streets.append(PackedVector2Array([Geo.BOULEVARD_BEGIN,Geo.BOULEVARD_END]))
	streets.append(PackedVector2Array([Vector2(-532,429),Vector2(-455,425)]))

func draw_surface(inside: Rect2) -> void:
	var shore = PackedVector2Array()
	for point in outline: shore.append(plot(point))
	var boundary = PackedVector2Array([inside.position,Vector2(inside.end.x,inside.position.y),inside.end,Vector2(inside.position.x,inside.end.y)])
	for bend in Geometry2D.intersect_polygons(shore,boundary):
		if bend.size()>=3: draw_colored_polygon(bend,Color("265b78"))
	for zone in [Rect2(-460,-190,155,79),Rect2(-241,17,300,38),Rect2(176,-27,168,166),Rect2(-574,355,84,59),Rect2(120,-29,38,170),Geo.LUZHNIKI_SITE]:
		var shape = Rect2(plot(zone.position),zone.size*zoom()).intersection(inside)
		if shape.has_area(): draw_rect(shape,Color("324d59"))
	var width = 1.9 if overview else 3.3
	for road in streets:
		stroke(plot(road[0]),plot(road[1]),inside,Color("5b7580"),width)
	for bridge in crossings:
		stroke(plot(bridge[0]),plot(bridge[1]),inside,Color("a2a89a"),width)

func draw_transport_routes(inside: Rect2) -> void:
	for line in surface_routes:
		var route: PackedVector3Array = line["points"]
		var ink: Color = line["ink"]
		var strong = marked_line.is_empty() or line["name"]==marked_line
		for i in range(1,route.size()):
			stroke(plot(flat(route[i-1])),plot(flat(route[i])),inside,ink if strong else ink.darkened(.31),2.65 if strong else 1.65)

func draw_transit(inside: Rect2) -> void:
	for line in Geo.METRO_LINES:
		var stops: Array = line["stops"]
		var count = stops.size() if line["loop"] else stops.size()-1
		for i in count:
			var start: Vector3 = stops[i][1]
			var finish: Vector3 = stops[(i+1)%stops.size()][1]
			var ink: Color = line["color"]
			var strong = marked_line.is_empty() or line["number"]==marked_line
			stroke(plot(flat(start)),plot(flat(finish)),inside,ink if strong else ink.darkened(.31),2.65 if strong else 1.65)

func stroke(start: Vector2,finish: Vector2,frame: Rect2,color: Color,width: float) -> void:
	var delta = finish-start
	var start_t = 0.0
	var end_t = 1.0
	for axis in [0,1]:
		if absf(delta[axis])<.001:
			if start[axis]<frame.position[axis] or start[axis]>frame.end[axis]: return
			continue
		var a = (frame.position[axis]-start[axis])/delta[axis]
		var b = (frame.end[axis]-start[axis])/delta[axis]
		start_t = maxf(start_t,minf(a,b))
		end_t = minf(end_t,maxf(a,b))
	if start_t<=end_t:
		draw_line(start+delta*start_t,start+delta*end_t,color,width,true)

func flat(point: Vector3) -> Vector2:
	return Vector2(point.x,point.z)


func _draw() -> void:
	_draw_city()
	if not story_goal.is_finite(): return
	var trace = PackedVector2Array()
	for at in story_route: trace.append(plot(Vector2(at.x,at.z)))
	if trace.size()>1: draw_polyline(trace,Color("f7d67e"),2.5,true)
	var at = story_goal
	var pin = plot(Vector2(at.x,at.z))
	draw_circle(pin,8,Color("182b35"))
	draw_colored_polygon(PackedVector2Array([pin+Vector2(0,-7),pin+Vector2(6,0),pin+Vector2(0,7),pin+Vector2(-6,0)]),Color("f7d67e"))

func pointer_position() -> Vector2:
	return plot(flat(player))
