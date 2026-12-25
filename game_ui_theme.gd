extends RefCounted
static var shared: Theme
static func box(bg: String,border: String="2a3645") -> StyleBoxFlat:
	var result=StyleBoxFlat.new();result.bg_color=Color(bg);result.border_color=Color(border);result.set_border_width_all(1);result.set_corner_radius_all(7)
	result.content_margin_left=15;result.content_margin_right=15;result.content_margin_top=10;result.content_margin_bottom=10;return result
static func theme() -> Theme:
	if shared==null:
		shared=Theme.new();shared.default_font_size=16
		for type in ["Button","OptionButton"]:
			shared.set_stylebox("normal",type,box("192332"));shared.set_stylebox("hover",type,box("26364a","b79964"));shared.set_stylebox("pressed",type,box("344357","d9b777"));shared.set_stylebox("disabled",type,box("121b27"));shared.set_stylebox("focus",type,box("26364a","b79964"))
			shared.set_color("font_color",type,Color("e5eaf0"));shared.set_color("font_hover_color",type,Color("fff0ce"));shared.set_color("font_disabled_color",type,Color("637185"))
		for type in ["LineEdit","ItemList","TextEdit"]:
			shared.set_stylebox("panel",type,box("101823"));shared.set_stylebox("normal",type,box("101823"));shared.set_stylebox("focus",type,box("101823","b79964"));shared.set_stylebox("selected",type,box("344357","8f794f"));shared.set_stylebox("selected_focus",type,box("344357","b79964"));shared.set_color("font_color",type,Color("e5eaf0"))
		shared.set_stylebox("panel","PanelContainer",box("131d2b"));shared.set_color("font_color","Label",Color("e5eaf0"))
	return shared
