extends Control
## Only visible while editing: dragging and resizing never reach the game.
var menu: CanvasLayer
var specs: Dictionary={}
var selected="stick"
var drag=-1
var mouse_drag=false
var offset=Vector2.ZERO
var scale_slider: HSlider
var selected_label: Label
var picker: OptionButton
var updating=false

func install(owner_menu: CanvasLayer) -> void:
	menu=owner_menu;set_anchors_and_offsets_preset(PRESET_FULL_RECT);mouse_filter=MOUSE_FILTER_STOP
	var top=PanelContainer.new();add_child(top);top.set_anchors_and_offsets_preset(PRESET_TOP_WIDE);top.offset_bottom=64
	top.add_theme_stylebox_override("panel",preload("res://game_settings.gd").panel())
	var row=HBoxContainer.new();top.add_child(row)
	var instruction=Label.new();instruction.text="Перетащите кнопку или стик. Касание пустого места переносит выбранную кнопку.";instruction.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;instruction.size_flags_horizontal=SIZE_EXPAND_FILL;row.add_child(instruction)
	var back=Button.new();back.text="К настройкам";back.custom_minimum_size=Vector2(165,40);row.add_child(back);back.pressed.connect(func():hide();menu.panel.show())
	var bottom=PanelContainer.new();add_child(bottom);bottom.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE);bottom.offset_top=-76
	bottom.add_theme_stylebox_override("panel",preload("res://game_settings.gd").panel())
	var tools=HBoxContainer.new();tools.add_theme_constant_override("separation",14);bottom.add_child(tools)
	picker=OptionButton.new();picker.custom_minimum_size.x=220;tools.add_child(picker)
	picker.item_selected.connect(func(index):choose(str(specs.keys()[index])))
	scale_slider=preload("res://game_mode_slider.gd").new();scale_slider.min_value=.65;scale_slider.max_value=1.65;scale_slider.step=.05;scale_slider.size_flags_horizontal=SIZE_EXPAND_FILL;tools.add_child(scale_slider)
	scale_slider.value_changed.connect(func(value):
		if updating or not specs.has(selected):return
		menu.rules.edit(selected,rect(selected).get_center(),size,value);menu.apply_layout();queue_redraw())
	resized.connect(queue_redraw);hide()

func rect(id: String) -> Rect2:return menu.rules.bounds(id,specs[id],size)
func activate() -> void:
	specs=menu.layout_specs();picker.clear()
	for id in specs:picker.add_item(menu.rules.label(id))
	drag=-1;mouse_drag=false;show();choose("stick" if specs.has("stick") else str(specs.keys()[0]));queue_redraw()
func choose(id: String) -> void:
	selected=id;picker.select(specs.keys().find(id))
	updating=true;scale_slider.value=menu.rules.layouts.get(id,Vector3(0,0,1)).z;updating=false;queue_redraw()
func start(at: Vector2) -> bool:
	var order=specs.keys();order.reverse()
	for id in order:
		if rect(id).has_point(at):choose(id);offset=rect(id).get_center()-at;return true
	offset=Vector2.ZERO;move(at);return true
func move(at: Vector2) -> void:
	menu.rules.edit(selected,at+offset,size,float(scale_slider.value));menu.apply_layout();queue_redraw()
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled and drag<0 and start(event.position):drag=event.index
		elif not event.pressed and drag==event.index:drag=-1
		accept_event()
	elif event is InputEventScreenDrag and event.index==drag:move(event.position);accept_event()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		mouse_drag=event.pressed and start(event.position);accept_event()
	elif event is InputEventMouseMotion and mouse_drag:move(event.position);accept_event()
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(.02,.04,.07,.65))
	for id in specs:
		var area=rect(id);var radius=area.size.x*.5
		draw_circle(area.get_center(),radius,Color(.10,.26,.33,.92))
		draw_arc(area.get_center(),radius,0,TAU,40,Color("f0ca89") if selected==id else Color("86cfc8"),3,true)
		draw_string(ThemeDB.fallback_font,area.get_center()+Vector2(-radius+4,5),tr(menu.rules.touch_label(id)),HORIZONTAL_ALIGNMENT_CENTER,area.size.x-8,14,Color.WHITE)
