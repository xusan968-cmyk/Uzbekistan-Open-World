extends Control
var controller: Node3D
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func plot(at: Vector3) -> Vector2:
	var m = controller.match_state
	return Vector2(8+(at.x/m.half_length+1)*(size.x-16)*.5,8+(at.z/m.half_width+1)*(size.y-16)*.5)
func _draw() -> void:
	if controller==null: return
	var m = controller.match_state
	draw_rect(Rect2(Vector2.ZERO,size),Color(.04,.14,.10,.82))
	draw_rect(Rect2(Vector2.ONE*8,size-Vector2.ONE*16),Color("b1cbbd"),false,1)
	draw_line(Vector2(size.x*.5,8),Vector2(size.x*.5,size.y-8),Color("b1cbbd"),1,true)
	draw_arc(size*.5,11,0,TAU,24,Color("b1cbbd"),1,true)
	for i in 22:
		var p = plot(m.positions[i])
		draw_circle(p,2.7,Color("5de687") if i<11 else Color("69a7f9"))
		if i==controller.local_slot: draw_arc(p,5,0,TAU,16,Color("ffdf7e"),2,true)
	var ball = plot(m.ball)
	draw_circle(ball,4.1,Color("27332d")); draw_circle(ball,2.7,Color.WHITE)
