extends Control
var railway: Node3D
var player: Node3D
var bounds = Rect2()
var line = PackedVector2Array()
var refresh_in = 0.0

func install(track: Node3D,hero: Node3D) -> void:
	railway=track; player=hero; custom_minimum_size=Vector2(290,340)
	for i in railway.curve.point_count:
		var p: Vector3=railway.curve.get_point_position(i); var point=Vector2(p.x,p.z)
		line.append(point)
		bounds=Rect2(point,Vector2.ZERO) if i==0 else bounds.expand(point)
	bounds=bounds.grow(120)
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())

func project(point: Vector2) -> Vector2:
	var factor=minf((size.x-36)/maxf(1,bounds.size.x),(size.y-45)/maxf(1,bounds.size.y))
	return (point-bounds.get_center())*factor+size*.5

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	refresh_in-=delta
	if refresh_in<=0: refresh_in=.25; queue_redraw()

func _draw() -> void:
	if railway==null: return
	draw_rect(Rect2(Vector2.ZERO,size),Color("102638"))
	var points=PackedVector2Array()
	for point in line: points.append(project(point))
	if points.size()>1: draw_polyline(points,Color("e1bb74"),3,true)
	for stop in railway.stops:
		var at=project(Vector2(stop.at.x,stop.at.z))
		draw_circle(at,7,Color("dce7e8"))
		draw_string(ThemeDB.fallback_font,at+Vector2(10,-8),stop.name,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color.WHITE)
	var here=player.global_position
	draw_circle(project(Vector2(here.x,here.z)),5,Color("7ad4bc"))
