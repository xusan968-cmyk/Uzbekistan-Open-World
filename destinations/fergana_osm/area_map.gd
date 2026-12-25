extends Control

var view_camera: Camera3D


var story_goal = Vector3.INF
var story_route = PackedVector3Array()

signal destination_chosen(at: Vector3)
signal courier_chosen
signal point_selected(index: int)

const STREET_MAP := "res://destinations/fergana_osm/street_map.svg"
const PhoneMap = preload("res://game_phone_map.gd")
const Icons = preload("res://game_map_icons.gd")
const Places = preload("res://destinations/fergana_osm/places.gd")
var category_filter = ""
var name_filter = ""
var visible_indices: Array[int] = []

var landmarks: Array[Dictionary] = []
var area := Rect2()
var map_view := Rect2()
var world_scale := 1.0
var player_at := Vector3.ZERO
var route := PackedVector3Array()
var courier_route := PackedVector3Array()
var courier_at := Vector3.ZERO
var courier_label := ""
var compact := false
var phone_mode := false
var waypoint := -1
var bus_routes: Array[Dictionary] = []
var map_insets: Array = []
var street_texture: Texture2D
var points: Array[Dictionary]:
	get: return landmarks

func install(data: Dictionary, sites: Array[Dictionary]) -> void:
	landmarks = sites
	var source: String = data.get("map_texture",STREET_MAP)
	street_texture = load(source if ResourceLoader.exists(source) else STREET_MAP)
	map_insets = data.get("map_insets",[])
	area = Rect2(Vector2(data.bounds[0], data.bounds[1]), Vector2(data.bounds[2] - data.bounds[0], data.bounds[3] - data.bounds[1]))
	clip_contents = true
	resized.connect(rebuild)
	rebuild()

func rebuild() -> void:
	if area.size.x <= 0.0 or size.x <= 12.0 or size.y <= 12.0:
		return
	if has_meta("phone_navigation"):
		var nav = get_meta("phone_navigation")
		if nav.projected_size==size and nav.projected_pan==nav.pan and nav.projected_factor==nav.factor: return
		nav.projected_size = size; nav.projected_pan = nav.pan; nav.projected_factor = nav.factor
	world_scale = minf((size.x - 12.0) / area.size.x, (size.y - 12.0) / area.size.y)
	map_view = Rect2((size - area.size * world_scale) * .5, area.size * world_scale)
	if has_meta("phone_navigation"):
		var nav = get_meta("phone_navigation")
		world_scale *= nav.factor
		map_view = Rect2((size-area.size*world_scale)*.5+nav.pan,area.size*world_scale)
	if compact:
		world_scale = minf(size.x,size.y)/260.0
		map_view = Rect2(size*.5-(Vector2(player_at.x,player_at.z)-area.position)*world_scale,area.size*world_scale)
	queue_redraw()

func plot(x: float, z: float) -> Vector2:
	return map_view.position + (Vector2(x,z) - area.position) * world_scale

func _draw_city() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color("112331"))
	draw_texture_rect(street_texture, map_view, false)
	for surface in map_insets:
		var polygon := PackedVector2Array()
		for p in surface.points: polygon.append(plot(p[0],p[1]))
		if polygon.size()>=3: draw_colored_polygon(polygon,Color(surface.color))
	for bus in bus_routes:
		var shape := PackedVector2Array()
		for at in bus.points: shape.append(plot(at.x,at.z))
		if shape.size()>1: draw_polyline(shape,bus.ink,2.5,true)
	var path := route if not route.is_empty() else courier_route
	if path.size() > 1:
		var trace := PackedVector2Array()
		for at in path:
			trace.append(plot(at.x, at.z))
		draw_polyline(trace, Color("f2ba74"), 3.5, true)
	var font := ThemeDB.fallback_font
	var occupied = {}
	visible_indices.clear()
	var order: Array[int] = []
	if waypoint>=0 and waypoint<landmarks.size(): order.append(waypoint)
	for i in landmarks.size():
		if i!=waypoint and not landmarks[i].get("catalogue",false): order.append(i)
	for i in landmarks.size():
		if i!=waypoint and landmarks[i].get("catalogue",false): order.append(i)
	for index in order:
		var landmark: Dictionary = landmarks[index]
		if index!=waypoint and not shows_point(landmark): continue
		if not PhoneMap.visible_pin(self,landmark,index==waypoint or not category_filter.is_empty() or not name_filter.is_empty()): continue
		var at: Vector3 = landmark.at
		var pin := plot(at.x,at.z)
		if not Rect2(Vector2.ZERO,size).grow(-6).has_point(pin): continue
		var cell = Vector2i((pin/(22.0 if not compact else 18.0)).floor())
		if index!=waypoint and landmark.get("catalogue",false) and occupied.has(cell): continue
		occupied[cell] = true
		visible_indices.append(index)
		if has_meta("phone_navigation"):
			Icons.paint_place(self,PhoneMap.icon_for(landmark),pin,8)
			if index==waypoint: draw_arc(pin,12,0,TAU,24,Color("ffe1a1"),2,true)
			continue
		if landmark.get("catalogue",false):
			var kind: String = landmark.get("kind","")
			var ink = Places.ink(kind)
			draw_circle(pin,9,Color("112331"))
			draw_circle(pin,7.5,ink)
			var glyph: String = Places.TYPES.get(kind,["","","•"])[2]
			if has_meta("phone_navigation"): Icons.paint(self,kind,pin,7.5)
			else: draw_string(font,pin+Vector2(-4,4),glyph,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("17323d"))
			if index==waypoint:
				draw_arc(pin,12,0,TAU,24,Color("ffe1a1"),2,true)
			continue
		if landmark.get("icon","")=="bus_stop":
			draw_circle(pin,4.2,Color("172832"),true,-1,true)
			draw_circle(pin,2.4,Color("cee8f3"),true,-1,true)
			continue
		if landmark.get("icon","")=="airport":
			if compact and pin.distance_to(plot(player_at.x,player_at.z))<22: continue
			draw_circle(pin,12,Color("173e52"))
			draw_line(pin+Vector2(0,-8),pin+Vector2(0,8),Color("e0f9ff"),3,true)
			draw_line(pin+Vector2(-8,1),pin+Vector2(8,1),Color("e0f9ff"),2.5,true)
			draw_line(pin+Vector2(-4,7),pin+Vector2(4,7),Color("e0f9ff"),2,true)
			if not compact and not phone_mode:
				draw_string_outline(font,pin+Vector2(14,-8),tr("Аэропорт Фергана"),HORIZONTAL_ALIGNMENT_LEFT,-1,15,5,Color("193140"))
				draw_string(font,pin+Vector2(14,-8),tr("Аэропорт Фергана"),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("e0f9ff"))
			continue
		if landmark.get("icon","")=="armory":
			draw_circle(pin,11,Color("112331"))
			draw_circle(pin,8,Color("f3c47c"))
			draw_line(pin+Vector2(-5,0),pin+Vector2(5,0),Color("233d4b"),3)
			draw_line(pin+Vector2(1,0),pin+Vector2(3,5),Color("233d4b"),3)
			if not compact:
				var label_at = pin+Vector2(13,38)
				draw_line(pin+Vector2(5,8),label_at+Vector2(-3,-5),Color("f3c47c"),1,true)
				draw_string_outline(font,label_at,tr(landmark.title),HORIZONTAL_ALIGNMENT_LEFT,-1,15,5,Color("193140"))
				draw_string(font,label_at,tr(landmark.title),HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("ffe1a1"))
			continue
		draw_circle(pin, 7, Color("9de1c9"))
		draw_circle(pin, 3, Color("203f47"))
		if not compact and not phone_mode:
			draw_string_outline(font, pin + Vector2(10,4), tr(landmark.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color("193140"))
			draw_string(font, pin + Vector2(10,4), tr(landmark.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("e4f3e8"))
	if not courier_label.is_empty():
		var pin := plot(courier_at.x, courier_at.z)
		draw_circle(pin, 9.0, Color("112331"))
		draw_circle(pin, 6.5, Color("ffc37b"))
		if not compact:
			draw_string_outline(font, pin+Vector2(11, -11), tr(courier_label), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 5, Color("193140"))
			draw_string(font, pin+Vector2(11, -11), tr(courier_label), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ffdea5"))

	draw_string(font, Vector2(size.x - 31,27), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("fef4de"))
	if not compact and waypoint>=0 and waypoint<landmarks.size():
		var place: Dictionary = landmarks[waypoint]
		draw_rect(Rect2(8,size.y-37,size.x-16,32),Color("142a38"))
		draw_string(font,Vector2(18,size.y-16),str(tr(place.title)).left(85),HORIZONTAL_ALIGNMENT_LEFT,size.x-40,15,Color("f5dfb6"))

func _gui_input(event: InputEvent) -> void:
	if has_meta("phone_navigation") and get_meta("phone_navigation").handle(event): accept_event(); return
	if event is InputEventMouseMotion:
		var nearest = closest_visible(event.position,14)
		tooltip_text = str(landmarks[nearest].title) if nearest>=0 else ""
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT and click.pressed and map_view.has_point(click.position):
		var closest = closest_visible(click.position,16)
		if closest>=0:
			waypoint = closest; queue_redraw(); point_selected.emit(closest)
		elif phone_mode:
			pass
		elif not courier_label.is_empty() and click.position.distance_squared_to(plot(courier_at.x, courier_at.z)) < 14.0*14.0:
			courier_chosen.emit()
		else:
			var local := (click.position - map_view.position) / world_scale + area.position
			destination_chosen.emit(Vector3(local.x, 0.0, local.y))
		accept_event()

func closest_visible(at: Vector2,radius: float) -> int:
	var found = -1; var distance = radius*radius
	for index in visible_indices:
		var point: Vector3 = landmarks[index].at
		var gap = at.distance_squared_to(plot(point.x,point.z))
		if gap<distance: found = index; distance = gap
	return found

func shows_point(point: Dictionary) -> bool:
	if not category_filter.is_empty() and point.get("kind","")!=category_filter: return false
	if name_filter.is_empty(): return true
	var query: String = name_filter.to_lower()
	var caption := str(point.title)
	return caption.to_lower().contains(query) or String(tr(caption)).to_lower().contains(query)

func _draw() -> void:
	_draw_city()
	if not story_goal.is_finite(): return
	var trace = PackedVector2Array()
	for at in story_route: trace.append(plot(at.x,at.z))
	if trace.size()>1: draw_polyline(trace,Color("f7d67e"),2.5,true)
	var at = story_goal
	var pin = plot(at.x,at.z)
	draw_circle(pin,8,Color("182b35"))
	draw_colored_polygon(PackedVector2Array([pin+Vector2(0,-7),pin+Vector2(6,0),pin+Vector2(0,7),pin+Vector2(-6,0)]),Color("f7d67e"))

func _ready() -> void:
	add_child(preload("res://game_map_pointer.gd").new())
	if not compact and not phone_mode: build_filters()

func build_filters() -> void:
	var row = HBoxContainer.new(); row.name = "CityMapFilters"; add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = 12; row.offset_right = -50; row.offset_top = 8; row.offset_bottom = 44
	var category = OptionButton.new(); category.name = "PlaceCategory"; category.custom_minimum_size.x = 200
	category.add_item("Все места"); category.set_item_metadata(0,"")
	for kind in Places.TYPES:
		category.add_item(Places.title(kind)); category.set_item_metadata(category.item_count-1,kind)
	row.add_child(category)
	var search = LineEdit.new(); search.name = "PlaceSearch"; search.placeholder_text = "Найти магазин, учреждение или другое место"
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(search)
	category.item_selected.connect(func(index): category_filter = str(category.get_item_metadata(index)); queue_redraw())
	search.text_changed.connect(func(value): name_filter = value.strip_edges(); queue_redraw())

func pointer_position() -> Vector2:
	return plot(player_at.x,player_at.z)
