extends CanvasLayer
const FILE="user://special_controls.cfg"
var controls: Node
var panel: PanelContainer
var gear: Button
var values: Dictionary={}
var previous_pause=false
var sensitivity=1.0
var fire_binding=0
var zoom_binding=0
var rows: Array[HSlider]=[]
var refresh_needed=true
var selection=0
var picker: OptionButton
var config=ConfigFile.new()
var gear_finger=-1
const DEFAULTS=[Vector2(.953125,.53125),Vector2(.87890625,.53125),Vector2(.80,.53),Vector2(.725,.53),Vector2(.87,.405),Vector2(.80,.405)]

func install(owner_controls: Node) -> void:
	controls=owner_controls; layer=84; process_mode=Node.PROCESS_MODE_ALWAYS
	config.load(FILE); values=config.get_value("tank","buttons",{}).duplicate(true)
	sensitivity=clampf(float(config.get_value("tank","sensitivity",1.0)),.4,2)
	fire_binding=clampi(int(config.get_value("tank","fire_binding",0)),0,2); zoom_binding=clampi(int(config.get_value("tank","zoom_binding",0)),0,1)
	var root=Control.new(); add_child(root); root.mouse_filter=Control.MOUSE_FILTER_IGNORE; root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.resized.connect(apply)
	gear=Button.new(); gear.text="⚙"; gear.tooltip_text="Управление танком"; gear.custom_minimum_size=Vector2(55,48); root.add_child(gear)
	gear.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); gear.offset_left=-144; gear.offset_right=-89; gear.offset_top=20; gear.offset_bottom=68; gear.pressed.connect(open)
	panel=PanelContainer.new(); root.add_child(panel); panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left=-255; panel.offset_right=255; panel.offset_top=-295; panel.offset_bottom=295
	panel.add_theme_stylebox_override("panel",preload("res://game_settings.gd").panel())
	var column=VBoxContainer.new(); column.add_theme_constant_override("separation",8); panel.add_child(column)
	preload("res://game_settings.gd").title(column,"Управление танком",24,Color("8adacc"))
	picker=OptionButton.new(); picker.add_item("Кнопка огня"); picker.add_item("Кнопка оптики")
	for id in ["Доп. оружие","Навык","Приблизить","Отдалить"]:picker.add_item(id)
	column.add_child(picker)
	picker.item_selected.connect(func(index):selection=index; populate())
	for label in ["Положение по горизонтали","Положение по вертикали","Размер кнопки"]:
		preload("res://game_settings.gd").title(column,label,15,Color.WHITE)
		var slider=HSlider.new(); slider.min_value=.65 if rows.size()==2 else .05; slider.max_value=1.6 if rows.size()==2 else .95
		slider.step=.01; slider.custom_minimum_size.y=26; column.add_child(slider); rows.append(slider); slider.value_changed.connect(update_button)
	var speed=HSlider.new(); speed.min_value=.4; speed.max_value=2; speed.step=.05; speed.value=sensitivity
	preload("res://game_settings.gd").title(column,"Чувствительность башни",15,Color.WHITE); column.add_child(speed)
	speed.value_changed.connect(func(v):sensitivity=v)
	var fire_keys=OptionButton.new()
	for text in ["Огонь: левая кнопка мыши","Огонь: Q","Огонь: Ctrl"]: fire_keys.add_item(text)
	fire_keys.select(fire_binding); column.add_child(fire_keys); fire_keys.item_selected.connect(func(index):fire_binding=index)
	var zoom_keys=OptionButton.new(); zoom_keys.add_item("Оптика: правая кнопка мыши"); zoom_keys.add_item("Оптика: Alt"); zoom_keys.select(zoom_binding)
	column.add_child(zoom_keys); zoom_keys.item_selected.connect(func(index):zoom_binding=index)
	preload("res://game_settings.gd").button(column,"Сбросить расположение").pressed.connect(func():values.clear(); populate(); apply())
	preload("res://game_settings.gd").button(column,"Сохранить и вернуться").pressed.connect(close)
	panel.hide(); populate(); apply()

func button_value(index: int) -> Vector3:
	return values.get(str(index),Vector3(DEFAULTS[index].x,DEFAULTS[index].y,1))

func populate() -> void:
	var value=button_value(selection); refresh_needed=true
	rows[0].value=value.x; rows[1].value=value.y; rows[2].value=value.z; refresh_needed=false

func update_button(_value: float) -> void:
	if refresh_needed: return
	values[str(selection)]=Vector3(rows[0].value,rows[1].value,rows[2].value); apply()

func apply() -> void:
	if not is_instance_valid(controls.fire_button): return
	var size=get_viewport().get_visible_rect().size
	var ids=["fire","aim"]+controls.EXTRA
	for index in ids.size():
		var b=controls.button_for(ids[index])
		var value=button_value(index); var extent=(Vector2(80,75) if index<2 else Vector2(66,66))*value.z
		var centre=Vector2(value.x,value.y)*size
		centre=centre.clamp(extent*.5+Vector2.ONE*8,size-extent*.5-Vector2.ONE*8)
		b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT); b.position=centre-extent*.5; b.size=extent

func open() -> void:
	controls.clear_aux(); controls.held_fire=false; controls.held_zoom=false; controls.fingers.clear(); controls.touch_zoom=false
	if controls.world.touch_controls!=null: controls.world.touch_controls.cancel_gestures() if controls.world.touch_controls.has_method("cancel_gestures") else controls.world.touch_controls.clear()
	previous_pause=get_tree().paused; panel.show(); get_tree().paused=true; Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func close() -> void:
	config.set_value("tank","buttons",values); config.set_value("tank","sensitivity",sensitivity)
	config.set_value("tank","fire_binding",fire_binding); config.set_value("tank","zoom_binding",zoom_binding)
	if config.save(FILE)!=OK: controls.world.show_notice("Не удалось сохранить управление танком"); return
	panel.hide(); get_tree().paused=previous_pause
	if controls.world.has_method("sync_mouse"): controls.world.sync_mouse()
	elif not OS.has_feature("android") and "--touch-preview" not in OS.get_cmdline_user_args(): Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _process(_delta: float) -> void:
	gear.visible=controls.active() and not panel.visible

func _input(event: InputEvent) -> void:
	if not panel.visible and gear.visible:
		if event is InputEventScreenTouch:
			if event.pressed and not event.canceled and gear.get_global_rect().has_point(event.position):
				gear_finger=event.index; get_viewport().set_input_as_handled(); return
			if not event.pressed and event.index==gear_finger:
				gear_finger=-1
				if not event.canceled and gear.get_global_rect().has_point(event.position): open()
				get_viewport().set_input_as_handled(); return
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and gear.get_global_rect().has_point(event.position):
			if not event.pressed: open()
			get_viewport().set_input_as_handled(); return
	if panel.visible and event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE: close(); get_viewport().set_input_as_handled()
