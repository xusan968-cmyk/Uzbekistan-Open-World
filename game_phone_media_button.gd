extends Button
var glyph := "play"
var lit := false
func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	for state in ["normal","hover","pressed","focus"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
func _draw() -> void:
	var c := size*.5; var ink := Color("9be4d5") if lit else Color("f3f1ed")
	match glyph:
		"play": draw_colored_polygon(PackedVector2Array([c+Vector2(-7,-11),c+Vector2(12,0),c+Vector2(-7,11)]),ink)
		"pause":
			for x in [-7,4]: draw_rect(Rect2(c+Vector2(x,-10),Vector2(4,20)),ink)
		"next","previous":
			var direction := -1 if glyph=="previous" else 1
			draw_colored_polygon(PackedVector2Array([c+Vector2(-7*direction,-8),c+Vector2(6*direction,0),c+Vector2(-7*direction,8)]),ink)
			draw_line(c+Vector2(9*direction,-8),c+Vector2(9*direction,8),ink,2,true)
		"repeat":
			draw_arc(c,8,-.4,PI*1.7,30,ink,1.5,true)
			draw_polyline(PackedVector2Array([c+Vector2(7,-9),c+Vector2(10,-3),c+Vector2(4,-3)]),ink,1.5,true)
		"heart":
			draw_polyline(PackedVector2Array([c+Vector2(0,9),c+Vector2(-10,-1),c+Vector2(-10,-6),c+Vector2(-5,-9),c+Vector2(0,-5),c+Vector2(5,-9),c+Vector2(10,-6),c+Vector2(10,-1),c+Vector2(0,9)]),ink,2,true)
		"shuffle":
			for side in [-1,1]:
				draw_polyline(PackedVector2Array([c+Vector2(-11,side*6),c+Vector2(-5,side*6),c+Vector2(5,-side*6),c+Vector2(11,-side*6)]),ink,1.5,true)
		"album":
			draw_rect(Rect2(c-Vector2.ONE*9,Vector2.ONE*18),ink,false,1.5)
			draw_circle(c,4,ink,false,1.5,true)
		_:
			for y in [-6,0,6]: draw_line(c+Vector2(-10,y),c+Vector2(10,y),ink,1.5,true)
