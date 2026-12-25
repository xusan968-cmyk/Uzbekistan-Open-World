extends RefCounted
const PATHS={
	"race":"M4 29V6 M5 7Q10 3 16 6T28 6V21Q22 24 16 21T5 22Z M5 14Q10 10 16 13T28 13 M11 6V20 M17 7V21 M23 8V22",
	"football":"M16 3A13 13 0 1 0 16.01 3 M16 10L22 14L20 21H12L10 14Z M16 10V4 M22 14L28 12 M20 21L24 26 M12 21L8 26 M10 14L4 12",
	"tank":"M6 17H26A5 5 0 0 1 26 27H6A5 5 0 0 1 6 17Z M7 17L10 9H20L23 17 M21 11L30 7 M8 22H9 M15 22H16 M22 22H23 M11 9V5",
	"air":"M16 2Q18 2 18 12L30 20V22L18 19V25L22 29H10L14 25V19L2 22V20L14 12Q14 2 16 2Z",
	"shooter":"M16 5A11 11 0 1 0 16.01 5 M16 1V10 M16 22V31 M1 16H10 M22 16H31 M15 16H17",
	"wifi":"M2 11Q16 -1 30 11 M6 16Q16 7 26 16 M10 21Q16 15 22 21 M15 26H17"
}
static func decorate(button:Button,mode:String,accent:String):
	var tint=Color(accent)
	var img=Image.new()
	var svg='<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32"><path fill="none" stroke="#%s" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" d="%s"/></svg>'%[accent,PATHS[mode]]
	if img.load_svg_from_string(svg,1.)==OK:button.icon=ImageTexture.create_from_image(img)
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("h_separation",16)
	button.add_theme_font_size_override("font_size",17)
	for state in ["normal","hover","pressed","focus"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color("122032").lerp(tint,.10 if state=="normal" else .23)
		style.border_color=tint
		style.border_width_left=4
		style.set_corner_radius_all(9)
		style.content_margin_left=19
		style.content_margin_right=14
		button.add_theme_stylebox_override(state,style)
