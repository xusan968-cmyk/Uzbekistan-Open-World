extends Control
var level := 100
var charging := false
func _ready():
	custom_minimum_size=Vector2(98,18); mouse_filter=Control.MOUSE_FILTER_IGNORE
func _draw():
	for i in 4: draw_rect(Rect2(i*4,12-i*2,3,3+i*2),Color("d9e6ed"))
	var ink=Color("9de8c2") if charging else (Color("f39889") if level<20 else Color("d9e6ed"))
	draw_rect(Rect2(22,3,22,11),ink,false,1); draw_rect(Rect2(44,6,2,5),ink)
	draw_rect(Rect2(24,5,18*level/100.0,7),ink)
	draw_string(ThemeDB.fallback_font,Vector2(51,14),str(level)+"%",HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
