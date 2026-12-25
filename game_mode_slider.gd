extends HSlider
## Native HSlider mouse input plus explicit, independent touch dragging.
var finger=-1
func set_at(at: Vector2) -> void:
	value=lerpf(min_value,max_value,clampf(at.x/maxf(1,size.x),0,1))
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled and finger<0:finger=event.index;set_at(event.position)
		elif not event.pressed and event.index==finger:finger=-1
		accept_event()
	elif event is InputEventScreenDrag and event.index==finger:set_at(event.position);accept_event()
func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] or (what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):finger=-1
