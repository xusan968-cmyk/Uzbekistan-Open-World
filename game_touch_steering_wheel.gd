extends RefCounted
## Finger rotation around the rim, with wrap-safe deltas and optional return.
const LOCK=PI*.75
var angle=0.0
var previous=0.0
var grabbed=false
var valid_angle=false
func begin(at: Vector2,centre: Vector2,radius=100.0) -> void:
	previous=(at-centre).angle();grabbed=true;valid_angle=at.distance_to(centre)>radius*.18
func drag(at: Vector2,centre: Vector2,radius: float,sensitivity: float) -> void:
	if not grabbed:return
	if at.distance_to(centre)<radius*.18:valid_angle=false;return
	var next=(at-centre).angle()
	if not valid_angle:previous=next;valid_angle=true;return
	angle=clampf(angle+wrapf(next-previous,-PI,PI)*sensitivity,-LOCK,LOCK);previous=next
func release() -> void:grabbed=false
func clear() -> void:grabbed=false;angle=0.0;valid_angle=false
func advance(delta: float,autocentre: bool,speed: float) -> bool:
	var before=angle
	if not grabbed and autocentre:angle=move_toward(angle,0,delta*(1.7+1.8*clampf(absf(speed)/22.0,0,1)))
	return not is_equal_approx(angle,before)
func value() -> float:return angle/LOCK
func paint(canvas: CanvasItem,rect: Rect2,selected=false) -> void:
	var centre=rect.get_center();var r=rect.size.x*.44
	canvas.draw_circle(centre,r+12,Color(.025,.045,.065,.66),true,-1,true)
	canvas.draw_arc(centre,r,0,TAU,64,Color("18252d"),18,true)
	canvas.draw_arc(centre,r+9,0,TAU,64,Color("d6b779") if selected else Color("91b6bd"),2,true)
	canvas.draw_arc(centre,r-9,0,TAU,64,Color("3e5861"),2,true)
	canvas.draw_set_transform(centre,angle)
	for direction in [Vector2.LEFT,Vector2.RIGHT,Vector2.DOWN]:
		var side=direction.orthogonal()
		canvas.draw_colored_polygon(PackedVector2Array([direction*16-side*11,direction*(r-7)-side*7,direction*(r-7)+side*7,direction*16+side*11]),Color("516873"))
	canvas.draw_circle(Vector2.ZERO,25,Color("172730"),true,-1,true)
	canvas.draw_arc(Vector2.ZERO,25,0,TAU,32,Color("8babb1"),1.5,true)
	canvas.draw_line(Vector2(0,-r-3),Vector2(0,-r+9),Color("eed5a4"),5,true)
	canvas.draw_string(ThemeDB.fallback_font,Vector2(-15,5),"FFC",HORIZONTAL_ALIGNMENT_CENTER,30,12,Color("d6e4e9"))
	canvas.draw_set_transform(Vector2.ZERO)
