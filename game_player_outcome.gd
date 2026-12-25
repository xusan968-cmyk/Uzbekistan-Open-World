extends CanvasLayer

const DURATION := 2.25
const FADE_TIME := .32

var remaining := 0.0
var veil: ColorRect
var title: Label

func _ready() -> void:
	layer = 40
	veil = ColorRect.new()
	veil.color = Color(.025,.035,.05,.88)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.add_child(center)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",66)
	title.add_theme_color_override("font_outline_color",Color("101722"))
	title.add_theme_constant_override("outline_size",9)
	center.add_child(title)
	hide()

func play(caught: bool, touch_controls: Control = null) -> void:
	if touch_controls!=null: touch_controls.cancel_gestures()
	title.text = "Задержан" if caught else "Мёртв"
	title.add_theme_color_override("font_color",Color("ffdb9d") if caught else Color("ff8789"))
	veil.modulate.a = 1.0
	remaining = DURATION
	show()

func advance(delta: float) -> bool:
	if not visible: return false
	remaining = maxf(0.0,remaining-delta)
	veil.modulate.a = minf(1.0,remaining/FADE_TIME)
	if remaining==0.0: hide()
	return true
