extends Button
var role := "shutter"
var recording := false
var video_mode := false
func _ready() -> void:
	text = ""; focus_mode = Control.FOCUS_NONE
	for state in ["normal","hover","pressed","focus"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
func _draw() -> void:
	var center := size*.5
	if role=="shutter":
		draw_arc(center,30,0,TAU,64,Color.WHITE,2.5,true)
		if recording: draw_style_box(square(),Rect2(center-Vector2.ONE*12,Vector2.ONE*24))
		else: draw_circle(center,25,Color("f05c5c") if video_mode else Color.WHITE)
	elif role=="flip":
		draw_style_box(frame(),Rect2(center-Vector2(17,12),Vector2(34,24)))
		draw_arc(center,7,-.5,PI*1.5,24,Color.WHITE,1.5,true)
		draw_line(center+Vector2(0,-7),center+Vector2(5,-8),Color.WHITE,1.5,true)
		draw_line(center+Vector2(5,-8),center+Vector2(4,-3),Color.WHITE,1.5,true)
	else:
		draw_style_box(frame(),Rect2(center-Vector2.ONE*17,Vector2.ONE*34))
		draw_polyline(PackedVector2Array([center+Vector2(-12,9),center+Vector2(-3,-2),center+Vector2(3,4),center+Vector2(8,-3),center+Vector2(13,9)]),Color.WHITE,1.5,true)
func frame() -> StyleBoxFlat:
	var style := StyleBoxFlat.new(); style.bg_color = Color("1c1c1c"); style.border_color = Color("e4e4e4"); style.set_border_width_all(1); style.set_corner_radius_all(5); return style
func square() -> StyleBoxFlat:
	var style := StyleBoxFlat.new(); style.bg_color = Color("f05c5c"); style.set_corner_radius_all(5); return style
