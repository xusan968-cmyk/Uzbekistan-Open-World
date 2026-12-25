extends Control
## Static aim marker; redraws only when the viewport changes size.
func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
func _draw() -> void:
	var centre=size*.5
	for axis in [Vector2.RIGHT,Vector2.DOWN]:
		draw_line(centre-axis*7,centre+axis*7,Color(0,0,0,.65),4)
		draw_line(centre-axis*6,centre+axis*6,Color(1,1,1,.9),2)
