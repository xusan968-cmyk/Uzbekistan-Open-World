extends Node

var chart: Control
var factor := 1.0
var pan := Vector2.ZERO
var down := Vector2.ZERO
var last := Vector2.ZERO
var moving := false
var pressed := false
var replay := false
var fingers := {}
var pinch := 0.0
var dirty := false
var timer: Timer
var overlay: Control
var preview := PackedVector3Array()
var projected_size := Vector2.ZERO
var projected_pan := Vector2.INF
var projected_factor := -1.0

static func install(target: Control) -> void:
	if target.has_meta("phone_navigation"): return
	var nav = load("res://game_phone_map.gd").new()
	nav.chart = target; target.set_meta("phone_navigation",nav); target.add_child(nav)

func _ready() -> void:
	overlay = Control.new(); overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE; chart.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(func():
		if preview.size()<2: return
		var path := PackedVector2Array()
		for at in preview:
			path.append(chart.plot(at.x,at.z) if chart.get("phone_mode")!=null else chart.plot(Vector2(at.x,at.z)))
		overlay.draw_polyline(path,Color("66cce5"),3,true))
	var row := HBoxContainer.new(); chart.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	row.offset_left = 5; row.offset_top = 5; row.offset_right = 116; row.offset_bottom = 37
	for entry in [["−",.7],["+",1.43],["⌖",0]]:
		var b := Button.new(); b.text = entry[0]; b.custom_minimum_size = Vector2(32,32)
		row.add_child(b); b.pressed.connect(func():
			if entry[1]==0: factor = 1; pan = Vector2.ZERO; changed()
			else: magnify(float(entry[1]),chart.size*.5))
	timer = Timer.new(); timer.wait_time = .2; add_child(timer)
	timer.timeout.connect(func():
		if dirty and chart.is_visible_in_tree(): chart.queue_redraw(); dirty = false)
	chart.visibility_changed.connect(func():
		pressed = false; moving = false; fingers.clear(); pinch = 0
		if chart.is_visible_in_tree(): timer.start(); chart.queue_redraw()
		else: timer.stop())
	if chart.is_visible_in_tree(): timer.start()

func changed() -> void:
	overlay.queue_redraw()
	if chart.has_method("rebuild"): chart.rebuild()
	elif chart.has_method("update_pins"): chart.update_pins()
	else: chart.queue_redraw()

func magnify(multiplier: float,at: Vector2) -> void:
	var old := factor; factor = clampf(factor*multiplier,1,16)
	pan = at-chart.size*.5-(at-chart.size*.5-pan)*(factor/old)
	changed()

func tap(at: Vector2) -> void:
	var click := InputEventMouseButton.new(); click.position = at; click.button_index = MOUSE_BUTTON_LEFT; click.pressed = true
	replay = true; chart._gui_input(click); replay = false

func handle(event: InputEvent) -> bool:
	if replay: return false
	if event is InputEventMagnifyGesture: magnify(event.factor,event.position); return true
	if event is InputEventScreenTouch:
		if event.pressed:
			fingers[event.index] = event.position; down = event.position; last = down
			if fingers.size()==2: pinch = fingers.values()[0].distance_to(fingers.values()[1]); moving = true
		else:
			fingers.erase(event.index)
			if fingers.is_empty():
				if not moving: tap(event.position)
				moving = false; pinch = 0
		return true
	if event is InputEventScreenDrag:
		var old_center := Vector2.ZERO
		if fingers.size()==2: old_center = (fingers.values()[0]+fingers.values()[1])*.5
		fingers[event.index] = event.position
		if fingers.size()==2:
			pan += (fingers.values()[0]+fingers.values()[1])*.5-old_center
			var distance: float = fingers.values()[0].distance_to(fingers.values()[1])
			if pinch>1: magnify(distance/pinch,(fingers.values()[0]+fingers.values()[1])*.5)
			pinch = distance
		else:
			if event.position.distance_to(down)>6: moving = true
			if moving: pan += event.relative; changed()
		return true
	if event is InputEventMouseButton:
		if event.device==-1: return true
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			magnify(1.3 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1/1.3,event.position); return true
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed: down = event.position; last = down; pressed = true; moving = false
			else:
				pressed = false
				if not moving: tap(event.position)
			return true
	if event is InputEventMouseMotion and pressed:
		if event.position.distance_to(down)>6: moving = true
		if moving: pan += event.position-last; changed()
		last = event.position; return true
	return false

static func icon_for(point: Dictionary) -> String:
	var id = str(point.get("id",""))
	if id=="-13": return "flag"
	if id=="445879492": return "civic"
	return str(point.get("icon",point.get("type",point.get("kind","office"))))

static func important(point: Dictionary) -> bool:
	return str(point.get("id","")) in ["-13","445879492"] or icon_for(point) in ["home","airport","armory","stadium","flag","mosque","worship","garden","lighthouse","kremlin","landmark","tower","palace"]

static func visible_pin(map: Control,point: Dictionary,selected: bool) -> bool:
	if not map.has_meta("phone_navigation"): return true
	var nav = map.get_meta("phone_navigation")
	return selected or important(point) or (nav.factor>=1.7 and icon_for(point) in ["bank","government","civic"]) or nav.factor>=2.6
