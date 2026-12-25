extends Control

const RIM = Color("586061")
const INK = Color(.025,.031,.032,.94)

func _draw() -> void:
	var center = size*.5
	var radius = minf(size.x,size.y)*.446
	var mask = Color(.017,.023,.026,.98)
	draw_rect(Rect2(0,0,size.x,center.y-radius),mask)
	draw_rect(Rect2(0,center.y+radius,size.x,center.y-radius),mask)
	draw_rect(Rect2(0,center.y-radius,center.x-radius,radius*2),mask)
	draw_rect(Rect2(center.x+radius,center.y-radius,center.x-radius,radius*2),mask)
	for i in range(96):
		var a = Vector2.from_angle(TAU*i/96)
		var b = Vector2.from_angle(TAU*(i+1)/96)
		var outer_a = a/maxf(absf(a.x),absf(a.y))
		var outer_b = b/maxf(absf(b.x),absf(b.y))
		var polygon = PackedVector2Array([center+a*radius])
		if not a.is_equal_approx(outer_a):
			polygon.append(center+outer_a*radius)
		polygon.append(center+outer_b*radius)
		if not b.is_equal_approx(outer_b):
			polygon.append(center+b*radius)
		draw_colored_polygon(polygon,mask)
	draw_arc(center,radius,0,TAU,120,RIM,2.8,true)
	draw_arc(center,radius-6,0,TAU,120,Color(.12,.15,.16,.52),1.3,true)
	for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
		draw_line(center+direction*8,center+direction*radius*.91,INK,1.35,true)
		draw_line(center+direction*radius*.52,center+direction*radius*.91,INK,3.2,true)
		var across = Vector2(-direction.y,direction.x)
		for tick in range(1,5):
			var anchor = center+direction*(tick*radius*.082)
			var width = 4.5 if tick%2==0 else 2.8
			draw_line(anchor-across*width,anchor+across*width,INK,1.05,true)
	draw_circle(center,1.6,Color("ff9769"),true,-1,true)
