extends Control
var track := -1
func _draw() -> void:
	var rect := Rect2(Vector2.ZERO,size); var style := StyleBoxFlat.new()
	style.bg_color = Color("453837") if track%2==0 else Color("293f4c"); style.set_corner_radius_all(12); draw_style_box(style,rect)
	var c := size*.5
	draw_circle(c,size.x*.36,Color("181b20"))
	for r in [float(size.x*.24),float(size.x*.29),float(size.x*.33)]: draw_arc(c,r,0,TAU,64,Color("34383e"),1,true)
	draw_circle(c,size.x*.12,Color("a5d7cb")); draw_circle(c,3,Color("2a353b"))
	draw_line(Vector2(size.x*.83,size.y*.1),Vector2(size.x*.73,size.y*.56),Color("d9c1a4"),3,true)
