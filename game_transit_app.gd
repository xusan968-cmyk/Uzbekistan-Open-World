extends VBoxContainer

signal route_to_stop(id: String)

const Routes = preload("res://game_bus_routes.gd")
const RouteMap = preload("res://game_transit_map.gd")
const TEXT = Color("edf4f2")
const MUTED = Color("a9c2ca")

var phone: Control
var map: Control
var catalogue: ScrollContainer
var rows: VBoxContainer
var detail: VBoxContainer
var badge: Label
var title: Label
var service: Label
var stop_list: ItemList
var gps: Button

func build(handset: Control) -> void:
	phone = handset
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation",5)
	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation",8)
	add_child(header)
	badge = phone.label(header,"",15,TEXT)
	title = phone.label(header,"",17,TEXT)
	map = RouteMap.new()
	map.name = "TransitMap"
	map.overview = true
	map.custom_minimum_size.y = 174
	add_child(map)
	map.line_tapped.connect(open_line)
	map.stop_tapped.connect(select_stop)
	catalogue = ScrollContainer.new()
	catalogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	catalogue.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	catalogue.follow_focus = true
	add_child(catalogue)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",3)
	catalogue.add_child(rows)
	detail = VBoxContainer.new()
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation",5)
	add_child(detail)
	service = phone.label(detail,"",13,Color("9ee0df"))
	service.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	service.clip_text = true
	stop_list = ItemList.new()
	stop_list.name = "LineStops"
	stop_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stop_list.custom_minimum_size.y = 70
	stop_list.allow_reselect = true
	stop_list.add_theme_font_size_override("font_size",14)
	stop_list.add_theme_constant_override("v_separation",4)
	stop_list.add_theme_stylebox_override("panel",phone.panel_style(Color("172c38"),Color("3b5261"),8,6))
	stop_list.item_selected.connect(func(index): select_stop(map.active_bus.stops[index]))
	detail.add_child(stop_list)
	gps = phone.button(detail,"Путь к остановке",true)
	gps.name = "TransitGPS"
	gps.pressed.connect(func():
		if map.picked_stop>=0: route_to_stop.emit(Routes.map_point(map.picked_stop)["id"])
	)
	show_catalogue()

func configure(data: Dictionary, buses: Array) -> void:
	map.set_network(data,buses)
	for bus in buses:
		var row: Button = phone.button(rows,"")
		row.name = "TransitLine%02d" % bus.number
		row.custom_minimum_size.y = 45
		var content = HBoxContainer.new()
		row.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 8
		content.offset_right = -8
		content.add_theme_constant_override("separation",9)
		content.alignment = BoxContainer.ALIGNMENT_BEGIN
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var chip: Label = phone.label(content,"",15,TEXT)
		set_badge(chip,bus)
		var labels = VBoxContainer.new()
		labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		labels.alignment = BoxContainer.ALIGNMENT_CENTER
		labels.add_theme_constant_override("separation",-2)
		labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(labels)
		var name_label: Label = phone.label(labels,bus.line_name,15,TEXT)
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var first: String = Routes.STOPS[bus.stops[0]][0]
		var across: String = Routes.STOPS[bus.stops[floori(bus.stops.size()*.5)]][0]
		var via: Label = phone.label(labels,"%s · %s" % [first,across],12,MUTED)
		via.clip_text = true
		via.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		via.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.pressed.connect(open_line.bind(bus.number))

func set_badge(chip: Label, bus: AnimatableBody3D) -> void:
	var ink = Color(Routes.LINES[bus.number-1][1]).lightened(.15)
	chip.text = "%02d" % bus.number
	chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.custom_minimum_size = Vector2(36,24)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_color_override("font_color",Color("14212b") if ink.srgb_to_linear().get_luminance()>.26 else Color.WHITE)
	chip.add_theme_stylebox_override("normal",phone.panel_style(ink,ink,6,1))

func show_catalogue() -> void:
	map.display_line(null)
	badge.hide()
	title.text = "%d маршрутов · %d остановок" % [Routes.LINES.size(),Routes.STOPS.size()]
	detail.hide()
	catalogue.show()

func open_line(number: int) -> void:
	for bus in map.buses:
		if bus.number!=number: continue
		map.display_line(bus)
		set_badge(badge,bus)
		badge.show()
		title.text = bus.line_name
		stop_list.clear()
		var nearest: int = bus.stops[0]
		var shortest = INF
		for i in range(bus.stops.size()):
			var stop: int = bus.stops[i]
			stop_list.add_item("%02d   %s" % [i+1,Routes.STOPS[stop][0]])
			var distance = Routes.stop_position(stop).distance_squared_to(map.player_point)
			if distance<shortest:
				shortest = distance
				nearest = stop
		catalogue.hide()
		detail.show()
		select_stop(nearest)
		refresh(map.player_point)
		return

func select_stop(stop: int) -> void:
	var index: int = map.active_bus.stops.find(stop)
	if index<0: return
	stop_list.select(index)
	stop_list.ensure_current_is_visible()
	map.picked_stop = stop
	map.queue_redraw()

func refresh(player_position: Vector3) -> void:
	var moved: bool = map.player_point!=player_position
	map.player_point = player_position
	var bus: AnimatableBody3D = map.active_bus
	if bus!=null:
		var waiting: bool = bus.doors_open()
		var stop: int = bus.stop_id() if waiting else bus.next_stop_id()
		service.text = ("Автобус на остановке · " if waiting else "Следующая · ")+str(Routes.STOPS[stop][0])
	if bus!=null or moved: map.queue_redraw()
