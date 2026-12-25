extends "res://game_minimap.gd"

signal line_tapped(number: int)
signal stop_tapped(index: int)

const Routes = preload("res://game_bus_routes.gd")
const DARK = Color("10202c")
const PAPER = Color("eff7f3")

var buses: Array = []
var paths: Dictionary = {}
var map_bounds = Rect2(-320,-280,540,568)
var active_bus: AnimatableBody3D
var picked_stop = -1
var player_point = Vector3.INF

func set_network(data: Dictionary, vehicles: Array) -> void:
	configure(data)
	buses = vehicles
	paths.clear()
	for bus in buses:
		var path = PackedVector3Array()
		for curve in bus.legs:
			for i in range(curve.point_count):
				var p: Vector3 = curve.get_point_position(i)
				if path.is_empty() or p.distance_squared_to(path[-1])>.01: path.append(p)
		paths[bus.number] = path
	display_line(null)

func display_line(bus: AnimatableBody3D) -> void:
	active_bus = bus
	picked_stop = -1
	if bus==null:
		map_bounds = Rect2(-320,-280,540,568)
	else:
		var start: Vector3 = paths[bus.number][0]
		map_bounds = Rect2(Vector2(start.x,start.z),Vector2.ZERO)
		for p in paths[bus.number]: map_bounds = map_bounds.expand(Vector2(p.x,p.z))
		for stop in bus.stops:
			var p = Routes.stop_position(stop)
			map_bounds = map_bounds.expand(Vector2(p.x,p.z))
		map_bounds = map_bounds.grow(14)
	queue_redraw()

func zoom() -> float:
	return maxf(.01,minf((size.x-28)/map_bounds.size.x,(size.y-24)/map_bounds.size.y))

func plot(world: Vector3) -> Vector2:
	return (Vector2(world.x,world.z)-map_bounds.get_center())*zoom()+size*.5

func screen_path(number: int) -> PackedVector2Array:
	var points = PackedVector2Array()
	for p in paths[number]: points.append(plot(p))
	return points

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT: return
	if not Rect2(Vector2.ZERO,size).grow(-6).has_point(event.position): return
	var nearest = -1
	var limit = 100.0
	if active_bus!=null:
		for stop in active_bus.stops:
			var distance = event.position.distance_squared_to(plot(Routes.stop_position(stop)))
			if distance<limit:
				limit = distance
				nearest = stop
		if nearest>=0: stop_tapped.emit(nearest)
	else:
		for bus in buses:
			var path = screen_path(bus.number)
			for i in range(1,path.size()):
				var point = Geometry2D.get_closest_point_to_segment(event.position,path[i-1],path[i])
				var distance = event.position.distance_squared_to(point)
				if distance<=limit:
					limit = distance
					nearest = bus.number
		if nearest>=0: line_tapped.emit(nearest)
	accept_event()

func _draw() -> void:
	if map_frame==null: return
	var area = Rect2(Vector2.ZERO,size).grow(-8)
	draw_base_map(area)
	draw_rect(area,Color(.03,.09,.13,.54))
	for bus in buses:
		if active_bus!=null and bus!=active_bus: continue
		var points = screen_path(bus.number)
		var tint = Color(Routes.LINES[bus.number-1][1]).lightened(.24)
		if active_bus!=null: draw_polyline(points,DARK,5.4,true)
		draw_polyline(points,tint,3.0 if active_bus!=null else 1.45,true)
	if active_bus==null:
		for i in range(Routes.STOPS.size()):
			draw_circle(plot(Routes.stop_position(i)),2.2,PAPER,true,-1,true)
	else:
		for leg in active_bus.legs:
			var halfway: float = leg.get_baked_length()*.5
			var middle = plot(leg.sample_baked(halfway))
			var direction = (plot(leg.sample_baked(halfway+1))-plot(leg.sample_baked(halfway-1))).normalized()
			var tip = middle+direction*2.9
			var tail = middle-direction*2.9
			draw_polyline(PackedVector2Array([tail+direction.orthogonal()*2.4,tip,tail-direction.orthogonal()*2.4]),PAPER,1.25,true)
		for stop in active_bus.stops:
			var point = plot(Routes.stop_position(stop))
			draw_circle(point,4.1,DARK,true,-1,true)
			draw_circle(point,2.7,PAPER,true,-1,true)
		if picked_stop>=0:
			var point = plot(Routes.stop_position(picked_stop))
			draw_circle(point,7.1,Color("ffdc91"),false,1.8,true)
			draw_circle(point,3.0,Color("ffdc91"),true,-1,true)
	if player_point.is_finite() and area.grow(-5).has_point(plot(player_point)):
		var point = plot(player_point)
		draw_circle(point,4.5,PAPER,true,-1,true)
		draw_circle(point,3.2,Color("338acc"),true,-1,true)
	if active_bus!=null:
		Icons.paint(self,"bus",plot(active_bus.global_position),6.1)
