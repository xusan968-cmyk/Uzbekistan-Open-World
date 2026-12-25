extends Control
var kind := "settings"
var color := Color("438ba4")
var samsung := false
func _draw() -> void:
	var box=StyleBoxFlat.new(); box.bg_color=color; box.set_corner_radius_all(18 if samsung else 12)
	draw_style_box(box,Rect2(Vector2.ZERO,size))
	var c=Color.WHITE; var center=size*.5; var k=size.x/50.0
	draw_set_transform(center,0,Vector2.ONE*k)
	match kind:
		"camera":
			draw_rect(Rect2(-16,-11,32,24),c,false,2); draw_rect(Rect2(-9,-15,12,5),c)
			draw_circle(Vector2.ZERO,7,c,false,2); draw_circle(Vector2(11,-6),2,c)
		"photos":
			for i in 8: draw_circle(Vector2(0,-9).rotated(i*TAU/8),6,Color.from_hsv(i/8.0,.65,1))
			draw_circle(Vector2.ZERO,5,c)
		"music":
			draw_line(Vector2(-4,-13),Vector2(-4,9),c,3); draw_line(Vector2(12,-16),Vector2(12,6),c,3)
			draw_line(Vector2(-4,-13),Vector2(12,-16),c,4); draw_circle(Vector2(-9,10),5,c); draw_circle(Vector2(7,7),5,c)
		"contacts":
			draw_arc(Vector2(1,-1),13,.45,3.4,16,c,5,true)
			draw_line(Vector2(-11,-7),Vector2(-7,-15),c,7); draw_line(Vector2(8,11),Vector2(16,6),c,7)
		"settings":
			for i in 8: draw_line(Vector2(0,-10).rotated(i*TAU/8),Vector2(0,-16).rotated(i*TAU/8),c,5)
			draw_circle(Vector2.ZERO,11,c,false,4); draw_circle(Vector2.ZERO,4,c,false,2)
		"map":
			draw_polyline(PackedVector2Array([Vector2(-17,14),Vector2(-7,9),Vector2(5,14),Vector2(17,8),Vector2(17,-14),Vector2(5,-8),Vector2(-7,-14),Vector2(-17,-8),Vector2(-17,14)]),c,2)
			draw_circle(Vector2(3,-3),5,c); draw_colored_polygon(PackedVector2Array([Vector2(-1,0),Vector2(7,0),Vector2(3,9)]),c)
		"weather":
			draw_circle(Vector2(7,-7),9,Color("ffdb7b")); draw_circle(Vector2(-6,3),8,c); draw_circle(Vector2(4,5),8,c); draw_rect(Rect2(-13,4,24,8),c)
		"jobs":
			draw_rect(Rect2(-15,-9,30,23),c,false,2); draw_rect(Rect2(-6,-14,12,5),c,false,2); draw_line(Vector2(-15,0),Vector2(15,0),c,2)
		"bus","transit","metro","river","maglev":
			draw_rect(Rect2(-13,-15,26,28),c,false,2); draw_rect(Rect2(-9,-10,18,11),c,false,2)
			draw_circle(Vector2(-7,9),2,c); draw_circle(Vector2(7,9),2,c)
			for x in [-8,8]: draw_line(Vector2(x,13),Vector2(x,17),c,3)
		_:
			draw_rect(Rect2(-11,-15,22,30),c,false,2)
			for y in [-7,0,7]: draw_line(Vector2(-6,y),Vector2(6,y),c,2)
