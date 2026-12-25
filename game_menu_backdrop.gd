extends Control
func _ready() -> void:mouse_filter=Control.MOUSE_FILTER_IGNORE;resized.connect(queue_redraw)
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("080e17"))
	for i in 40:
		var amount=float(i)/40;draw_rect(Rect2(Vector2(size.x*amount,0),Vector2(size.x/40+1,size.y)),Color("132b3b").lerp(Color("080e17"),amount))
	for i in 22:
		var width=size.x/22;var height=50+fmod(i*61,155);draw_rect(Rect2(Vector2(i*width,size.y-height),Vector2(width*.8,height)),Color("0a121d"))
	for y in range(0,int(size.y),80):draw_line(Vector2(0,y),Vector2(size.x,y),Color(1,1,1,.015))
