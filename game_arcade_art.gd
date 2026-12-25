extends Control
## Static vector title art. Redraw only on layout/theme changes, never every frame.
var mode="football"
var ink=Color("75ddaa")

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE; resized.connect(queue_redraw)

func _draw() -> void:
	var old=Transform2D.IDENTITY
	draw_set_transform(Vector2(size.x*.5,size.y*.5),0,Vector2.ONE*minf(size.x/420,size.y/155))
	var dim=Color(ink,.16)
	if mode=="race":
		for i in 4: draw_line(Vector2(-194,4+10*i),Vector2(-114,4+10*i),dim,5)
		draw_colored_polygon(PackedVector2Array([Vector2(-125,30),Vector2(-119,-7),Vector2(-80,-13),Vector2(-44,-43),Vector2(29,-43),Vector2(77,-13),Vector2(135,0),Vector2(143,30)]),ink)
		draw_colored_polygon(PackedVector2Array([Vector2(-64,-13),Vector2(-39,-35),Vector2(25,-35),Vector2(61,-13)]),Color("192336"))
		for x in [-72,87]:
			draw_circle(Vector2(x,29),24,Color("192336"))
			draw_circle(Vector2(x,29),15,ink,false,5)
		for row in 3:
			for col in 6:
				if (row+col)%2==0: draw_rect(Rect2(105+col*11,-65+row*11,11,11),ink)
	elif mode=="football":
		draw_rect(Rect2(-190,-65,380,130),dim); draw_rect(Rect2(-190,-65,380,130),ink,false,2)
		draw_line(Vector2(0,-65),Vector2(0,65),ink,2); draw_arc(Vector2.ZERO,27,0,TAU,48,ink,2)
		draw_rect(Rect2(-190,-37,55,74),ink,false,2); draw_rect(Rect2(135,-37,55,74),ink,false,2)
		draw_circle(Vector2.ZERO,10,Color("f1f5f1")); draw_circle(Vector2.ZERO,4,Color("24383a"))
	elif mode=="tank":
		draw_style_box(track(),Rect2(-130,18,240,37))
		for i in 7: draw_circle(Vector2(-108+i*31,36),12,ink,false,3)
		draw_colored_polygon(PackedVector2Array([Vector2(-145,12),Vector2(-113,-8),Vector2(90,-8),Vector2(125,20)]),ink)
		draw_colored_polygon(PackedVector2Array([Vector2(-65,-12),Vector2(-50,-48),Vector2(35,-48),Vector2(65,-12)]),ink)
		draw_line(Vector2(35,-37),Vector2(180,-49),ink,9); draw_circle(Vector2(180,-49),7,ink)
	elif mode=="air":
		for i in 4: draw_line(Vector2(-195,45+i*7),Vector2(-90,45+i*7),dim,2)
		draw_colored_polygon(PackedVector2Array([Vector2(0,-72),Vector2(16,-10),Vector2(170,36),Vector2(170,50),Vector2(18,21),Vector2(18,49),Vector2(55,68),Vector2(55,75),Vector2(0,64),Vector2(-55,75),Vector2(-55,68),Vector2(-18,49),Vector2(-18,21),Vector2(-170,50),Vector2(-170,36),Vector2(-16,-10)]),ink)
		draw_line(Vector2(0,-35),Vector2(0,38),Color("203b50"),9)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-170,0),Vector2(-125,-20),Vector2(20,-20),Vector2(20,-32),Vector2(60,-32),Vector2(60,-17),Vector2(160,-17),Vector2(160,-6),Vector2(60,-6),Vector2(30,8),Vector2(46,47),Vector2(22,47),Vector2(3,9),Vector2(-43,9),Vector2(-60,44),Vector2(-87,38),Vector2(-65,9),Vector2(-126,9),Vector2(-170,30)]),ink)
		draw_circle(Vector2(0,0),70,dim,false,2); draw_line(Vector2(-195,65),Vector2(190,65),ink,2)
	draw_set_transform_matrix(old)

func track() -> StyleBoxFlat:
	var s=StyleBoxFlat.new(); s.bg_color=Color(ink,.2); s.border_color=ink; s.set_border_width_all(3); s.set_corner_radius_all(18); return s
