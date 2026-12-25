extends Button
var role="home"
func _ready() -> void:
	custom_minimum_size=Vector2(88,32)
	focus_mode=Control.FOCUS_NONE
	for state in ["normal","hover","pressed","focus","disabled"]: add_theme_stylebox_override(state,StyleBoxEmpty.new())
func _draw() -> void:
	var at=size*.5
	var ink=Color("e6e8f0")
	if role=="recent":
		for x in [-3,0,3]: draw_line(at+Vector2(x,-5),at+Vector2(x,5),ink,1.2,true)
	elif role=="home": draw_circle(at,4.5,ink,false,1.2,true)
	else: draw_polyline(PackedVector2Array([at+Vector2(2.5,-5),at+Vector2(-2.5,0),at+Vector2(2.5,5)]),ink,1.2,true)
