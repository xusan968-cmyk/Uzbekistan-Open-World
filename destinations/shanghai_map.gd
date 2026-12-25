extends Control

var view_camera: Camera3D


var story_goal = Vector3.INF
var story_route = PackedVector3Array()

signal point_selected(index: int)

const Layout = preload("res://destinations/shanghai_layout.gd")
const OldTown = preload("res://destinations/shanghai_old_town.gd")
const Geo = preload("res://destinations/shanghai_geography.gd")
const PhoneMap = preload("res://game_phone_map.gd")
const Icons = preload("res://game_map_icons.gd")
const MAP_EDGE := 850.0
const ROAD := Color("536c76")
const GOLD := Color("f2ca80")
const RAIL := Color("a490d9")

var player := Vector3.ZERO
var heading := Vector3.FORWARD
var waypoint := -1
var overview := true
var transport_filter := ""
var points := Geo.PLACES
var panel: StyleBoxFlat
var footprints: Array[Rect2] = []
var ring := PackedVector2Array()
var pins: Array[Vector2] = []
var trains := PackedVector3Array()
var bus_routes: Array[Dictionary] = []
var active_buses: Array[Dictionary] = []
var show_rail := true

func _ready() -> void:
	add_child(preload("res://game_map_pointer.gd").new())
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP if overview else MOUSE_FILTER_IGNORE
	if overview: mouse_default_cursor_shape = CURSOR_POINTING_HAND
	panel = StyleBoxFlat.new()
	panel.bg_color = Color("122536")
	panel.set_corner_radius_all(12)
	panel.set_border_width_all(1)
	panel.border_color = Color("4d6170")
	var curve := Geo.rail_curve()
	var length := curve.get_baked_length()
	for i in 129:
		var at := curve.sample_baked(length * i / 128.0)
		ring.append(Vector2(at.x, at.z))
	resized.connect(update_pins)
	update_pins()

func scale_factor() -> float:
	if not overview: return .69
	return (maxf(.001, minf(size.x - 26.0, size.y - 26.0) / (MAP_EDGE * 2.0))) * (get_meta("phone_navigation").factor if has_meta("phone_navigation") else 1.0)

func plot(position: Vector2) -> Vector2:
	var center := Vector2.ZERO if overview else Vector2(player.x,player.z)
	return size * .5 + (position-center) * scale_factor()+(get_meta("phone_navigation").pan if has_meta("phone_navigation") else Vector2.ZERO)

func point(index: int) -> Vector2:
	return pins[index] if overview and index < pins.size() else anchor(index)

func anchor(index: int) -> Vector2:
	var position: Vector3 = points[index]["at"]
	return plot(Vector2(position.x, position.z))

func update_pins() -> void:
	pins.clear()
	if not overview:
		queue_redraw()
		return
	for i in points.size():
		var at := anchor(i)
		if not shows_point(points[i]) or not PhoneMap.visible_pin(self,points[i],i==waypoint):
			pins.append(at)
			continue
		for offset in [Vector2.ZERO, Vector2(14, -12), Vector2(15, 11), Vector2(-14, -12),
				Vector2(-14, 12), Vector2(0, 20), Vector2(24, 0), Vector2(-24, 0)]:
			at = anchor(i) + offset
			var crowded := false
			for j in pins.size():
				if shows_point(points[j]) and pins[j].distance_squared_to(at)<196.0:
					crowded = true
					break
			if not crowded: break
		pins.append(at)
	queue_redraw()

func update_player(at: Vector3, forward: Vector3, goal: int) -> void:
	player = at
	heading = forward
	waypoint = goal
	if has_meta("phone_navigation"): get_meta("phone_navigation").dirty = true
	else: queue_redraw()

func update_trains(positions: Array[Vector3]) -> void:
	trains = PackedVector3Array(positions)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if has_meta("phone_navigation") and get_meta("phone_navigation").handle(event): accept_event(); return
	if not overview or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var nearest := -1
	var distance := 15.0
	for i in points.size():
		if not shows_point(points[i]) or not PhoneMap.visible_pin(self,points[i],i==waypoint):
			continue
		var gap := point(i).distance_to(event.position)
		if gap < distance:
			distance = gap
			nearest = i
	if nearest >= 0:
		point_selected.emit(nearest)
		accept_event()

func _draw_city() -> void:
	if panel==null: return
	var frame := Rect2(Vector2.ZERO,size)
	draw_style_box(panel,frame)
	var inside := frame.grow(-8)
	if not inside.has_area(): return
	var map_size := Vector2(MAP_EDGE * 2.0, MAP_EDGE * 2.0)
	var factor := scale_factor()
	paint_area(Rect2(plot(-map_size*.5),map_size*factor),inside,Color("233e43"))
	paint_area(Rect2(plot(Vector2(-100.0,-MAP_EDGE)),Vector2(200.0,map_size.y)*factor),inside,Color("2f657e"))
	for footprint in footprints:
		var shade := Color("426169") if footprint.position.x > 0 else Color("52635f")
		paint_area(Rect2(plot(footprint.position),footprint.size*factor),inside,shade)
	for x in range(-800, 801, int(Layout.ROAD_GRID_STEP)):
		if x != 0:
			stroke(plot(Vector2(x,-800)),plot(Vector2(x,800)),inside,ROAD,1.6)
	for z in range(-800, 801, int(Layout.ROAD_GRID_STEP)):
		for side in [-1.0, 1.0]:
			stroke(plot(Vector2(side*800.0,z)),plot(Vector2(side*200.0,z)),inside,ROAD,1.6)
	for z in [-200.0, 200.0]:
		stroke(plot(Vector2(-200,z)),plot(Vector2(200,z)),inside,Color("96aaad"),2.0)
	for i in OldTown.SITES.size():
		var site: Rect2 = OldTown.SITES[i]
		paint_area(Rect2(plot(site.position),site.size*factor),inside,Color("487568") if i==0 else Color("765d52"))
	for park in Geo.PARKS:
		var bounds: Rect2 = park["bounds"]
		paint_area(Rect2(plot(bounds.position),bounds.size*factor),inside,Color("487568"))
	var airport: Vector3 = Geo.AIRPORT
	paint_area(Rect2(plot(Vector2(airport.x-99,airport.z-45)),Vector2(143,95)*factor),inside,Color("587079"))
	if show_rail:
		for i in range(1,ring.size()):
			stroke(plot(ring[i-1]),plot(ring[i]),inside,RAIL,1.65)
	if transport_filter=="bus":
		for route in bus_routes:
			var ink: Color = route["ink"]
			var route_points: PackedVector3Array = route["points"]
			for i in range(1,route_points.size()):
				var previous := route_points[i-1]
				var next := route_points[i]
				stroke(plot(Vector2(previous.x,previous.z)),plot(Vector2(next.x,next.z)),inside,ink,1.6)
	var font := ThemeDB.fallback_font
	if overview and size.x>360:
		draw_string(font,plot(Vector2(-690,-742)),tr("ПУСИ"),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("b1c7cc"))
		draw_string(font,plot(Vector2(205,-742)),tr("ПУДУН"),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("b1c7cc"))
		draw_string(font,plot(Vector2(-87,535)),tr("Хуанпу"),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("a5d1e3"))
	var player_point := plot(Vector2(player.x,player.z))
	if waypoint>=0 and waypoint<points.size() and (not overview or shows_point(points[waypoint])):
		stroke(player_point,anchor(waypoint),inside,GOLD,2.0)
	for i in points.size():
		if (not shows_point(points[i]) or not PhoneMap.visible_pin(self,points[i],i==waypoint)) and i!=waypoint:
			continue
		var at := point(i)
		var pin_bounds := inside.grow(-7)
		if not pin_bounds.has_point(at):
			if i!=waypoint: continue
			at = at.clamp(pin_bounds.position,pin_bounds.end)
		if at.distance_squared_to(anchor(i)) > 1.0:
			draw_line(anchor(i), at, Color("9eb9bc"), 1.0, true)
		if i == waypoint:
			draw_circle(at, 13.0, GOLD, false, 2.0, true)
		draw_pin(i, at)
	if show_rail:
		for train in trains:
			var at := plot(Vector2(train.x, train.z))
			if not inside.grow(-6).has_point(at): continue
			draw_circle(at, 6.1, Color("202031"), true, -1, true)
			draw_circle(at, 4.4, Color("ffdc89"), true, -1, true)
	if transport_filter=="bus":
		for bus in active_buses:
			var position: Vector3 = bus["at"]
			var at := plot(Vector2(position.x,position.z))
			if inside.grow(-5).has_point(at):
				draw_circle(at,5.0,Color("1c2835"),true,-1,true)
				draw_circle(at,3.45,bus["ink"],true,-1,true)
	var marker := player_point.clamp(inside.position+Vector2.ONE*8,inside.end-Vector2.ONE*8)

	draw_string(ThemeDB.fallback_font, Vector2(size.x - 21, 20), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("d0e4e7"))

func shows_point(pin: Dictionary) -> bool:
	if not transport_filter.is_empty(): return pin["icon"]==transport_filter
	return show_rail or pin["icon"]!="rail"

func paint_area(area: Rect2,inside: Rect2,color: Color) -> void:
	var clipped := area.intersection(inside)
	if clipped.has_area(): draw_rect(clipped,color)

func stroke(start: Vector2,finish: Vector2,inside: Rect2,color: Color,width: float) -> void:
	var delta := finish-start
	var low := 0.0
	var high := 1.0
	for axis in [0,1]:
		if absf(delta[axis])<.001:
			if start[axis]<inside.position[axis] or start[axis]>inside.end[axis]: return
			continue
		var entry := (inside.position[axis]-start[axis])/delta[axis]
		var exit := (inside.end[axis]-start[axis])/delta[axis]
		low = maxf(low,minf(entry,exit))
		high = minf(high,maxf(entry,exit))
	if low<=high: draw_line(start+delta*low,start+delta*high,color,width,true)

func draw_pin(index: int, at: Vector2) -> void:
	var icon: String = points[index]["icon"]
	match icon:
		"rail":
			draw_circle(at, 7.1, RAIL, true, -1, true)
			draw_rect(Rect2(at - Vector2(3, 4), Vector2(6, 6)), Icons.INK)
			draw_rect(Rect2(at - Vector2(2, 3), Vector2(4, 2)), Color("e7dcfc"))
			for side in [-1.0, 1.0]:
				draw_circle(at + Vector2(side * 2.0, 3), 1.0, Icons.INK)
		"bridge", "river":
			var line_color := Color("dcf4f9")
			draw_circle(at, 7.2, Color("407c98"), true, -1, true)
			draw_line(at + Vector2(-4, 1), at + Vector2(4, 1), line_color, 1.6, true)
			draw_arc(at + Vector2(0, 3), 4.1, PI, TAU, 10, line_color, 1.1, true)
		_:
			if has_meta("phone_navigation"): Icons.paint_place(self, icon, at, 4.65 if icon=="bus" and index!=waypoint else 7.0)
			else: Icons.paint(self, icon, at, 4.65 if icon=="bus" and index!=waypoint else 7.0)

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
	return plot(Vector2(player.x,player.z))
