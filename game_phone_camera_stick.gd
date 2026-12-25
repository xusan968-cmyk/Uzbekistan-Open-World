extends Control

var axis := Vector2.ZERO
var finger := -1

func _ready() -> void:
	custom_minimum_size = Vector2(160,160); mouse_filter = Control.MOUSE_FILTER_STOP
	visibility_changed.connect(func(): axis = Vector2.ZERO; finger = -1; queue_redraw())

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and finger<0: finger = event.index; axis = ((event.position-size*.5)/60).limit_length()
		elif not event.pressed and finger==event.index: finger = -1; axis = Vector2.ZERO
		accept_event(); queue_redraw()
	elif event is InputEventScreenDrag and event.index==finger:
		axis = ((event.position-size*.5)/60).limit_length(); accept_event(); queue_redraw()

func _draw() -> void:
	draw_circle(size*.5,73,Color(.035,.065,.095,.7))
	draw_arc(size*.5,73,0,TAU,48,Color("9cc4d5"),2,true)
	draw_circle(size*.5+axis*48,24,Color("589eaa"))

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		axis = Vector2.ZERO; finger = -1; queue_redraw()
