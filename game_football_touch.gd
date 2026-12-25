extends Control
var controller: Node3D
var move_finger = -1
var look_finger = -1
var axis = Vector2.ZERO
var origin = Vector2.ZERO
var buttons: Array[Dictionary] = []
var base_center=Vector2.ZERO
var stick_scale=1.0
var press_ids: Dictionary={}
var run=false
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(rebuild)
	rebuild()
func layout_specs() -> Dictionary:
	var points={"shot":Vector2(size.x-105,size.y-132),"pass":Vector2(size.x-215,size.y-90),"tackle":Vector2(size.x-92,size.y-247),"request":Vector2(size.x-215,size.y-205),"menu":Vector2(size.x-48,45),"catch":Vector2(size.x-325,size.y-135),"run":Vector2(size.x-325,size.y-245)}
	var result={"stick":Rect2(Vector2(46,size.y-184),Vector2(128,128))}
	for id in points:result[id]=Rect2(points[id]-Vector2(41,41),Vector2(82,82))
	return result
func rebuild() -> void:
	if size.x<=0 or size.y<=0:return
	var specs=layout_specs();var stick_rect=controller.controls.bounds("stick",specs.stick,size)
	base_center=stick_rect.get_center();origin=base_center;stick_scale=stick_rect.size.x/128.0
	buttons.clear()
	for id in specs:
		if id=="stick" or (id=="catch" and (controller.local_slot<0 or controller.match_state.role(controller.local_slot)!="keeper")):continue
		var rect=controller.controls.bounds(id,specs[id],size);buttons.append({"at":rect.get_center(),"kind":id,"scale":rect.size.x/82.0})
	move_finger=-1;look_finger=-1;axis=Vector2.ZERO;press_ids.clear();run=false
	queue_redraw()
func input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			if press_ids.has(event.index) or event.index==move_finger or event.index==look_finger:return
			for button in buttons:
				if event.position.distance_to(button.at)<44*button.scale:
					press_ids[event.index]=button.kind
					if button.kind=="menu": controller.open_lobby()
					elif button.kind=="run":run=not run
					else: controller.action(button.kind)
					return
			if move_finger<0 and ((controller.controls.values.floating_stick and event.position.x<size.x*.45) or event.position.distance_to(base_center)<80*stick_scale):
				move_finger=event.index;origin=event.position if controller.controls.values.floating_stick else base_center
				axis=controller.controls.stick((event.position-origin)/(64*stick_scale))
			elif event.position.x>size.x*.45 and look_finger<0: look_finger = event.index
		else:
			press_ids.erase(event.index)
			if event.index==move_finger: move_finger = -1; axis = Vector2.ZERO;origin=base_center
			if event.index==look_finger: look_finger = -1
	elif event is InputEventScreenDrag:
		if event.index==move_finger: axis = controller.controls.stick((event.position-origin)/(64*stick_scale))
		elif event.index==look_finger: controller.look(event.relative)
	queue_redraw()
func clear() -> void:
	move_finger=-1; look_finger=-1; axis=Vector2.ZERO;origin=base_center;press_ids.clear();run=false; queue_redraw()
func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]: clear()
func _draw() -> void:
	var center = origin if move_finger>=0 else base_center
	draw_circle(center,64*stick_scale,Color(.08,.15,.20,.65)); draw_arc(center,64*stick_scale,0,TAU,40,Color("a0d7c4"),2,true)
	draw_circle(center+axis*42*stick_scale,23*stick_scale,Color(.65,.90,.78,.8))
	for button in buttons:
		draw_set_transform(button.at,0,Vector2.ONE*button.scale)
		var p=Vector2.ZERO
		draw_circle(p,41,Color(.07,.17,.22,.82)); draw_arc(p,41,0,TAU,32,Color("a0d7c4"),2,true)
		if button.kind=="menu":
			for y in [-8,0,8]: draw_line(p+Vector2(-14,y),p+Vector2(14,y),Color.WHITE,3,true)
		elif button.kind=="run":
			for y in [-7,7]:draw_polyline(PackedVector2Array([p+Vector2(-14,y+5),p+Vector2(0,y-8),p+Vector2(14,y+5)]),Color("a0d7c4") if run else Color.WHITE,3,true)
		elif button.kind=="tackle":
			draw_polyline(PackedVector2Array([p+Vector2(-18,-15),p+Vector2(-5,8),p+Vector2(19,8),p+Vector2(21,16),p+Vector2(-11,16)]),Color.WHITE,4,true)
			draw_line(p+Vector2(-24,25),p+Vector2(23,25),Color("a0d7c4"),2,true)
		elif button.kind=="request":
			draw_circle(p+Vector2(-8,-17),6,Color.WHITE)
			draw_polyline(PackedVector2Array([p+Vector2(-12,20),p+Vector2(-8,-7),p+Vector2(4,-1),p+Vector2(10,-19),p+Vector2(10,-29)]),Color.WHITE,4,true)
			draw_line(p+Vector2(5,-29),p+Vector2(16,-29),Color.WHITE,3,true)
		elif button.kind=="catch":
			draw_polyline(PackedVector2Array([p+Vector2(-18,20),p+Vector2(-21,-2),p+Vector2(-15,-4),p+Vector2(-10,3),p+Vector2(-10,-20),p+Vector2(-4,-23),p+Vector2(1,-21),p+Vector2(5,-24),p+Vector2(12,-22),p+Vector2(18,-17),p+Vector2(17,9),p+Vector2(10,20),p+Vector2(-18,20)]),Color.WHITE,3,true)
		else:
			draw_arc(p+Vector2(-4,0),15,0,TAU,20,Color.WHITE,2,true)
			var pentagon = PackedVector2Array()
			for j in 5: pentagon.append(p+Vector2(-4,0)+Vector2(cos(TAU*j/5),sin(TAU*j/5))*7)
			draw_colored_polygon(pentagon,Color.WHITE)
			var length = 28 if button.kind=="shot" else 20
			draw_line(p+Vector2(4,-18),p+Vector2(length,-18),Color.WHITE,3,true)
			draw_line(p+Vector2(length,-18),p+Vector2(length-6,-24),Color.WHITE,3,true)
			draw_line(p+Vector2(length,-18),p+Vector2(length-6,-12),Color.WHITE,3,true)
	draw_set_transform(Vector2.ZERO)
