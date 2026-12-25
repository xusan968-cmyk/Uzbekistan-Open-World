extends CanvasLayer
const S=preload("res://game_settings.gd")
var context: Node3D
var world: Node3D
var rules: RefCounted
var football=false
var root: Control
var panel: PanelContainer
var tabs: TabContainer
var keyboard_rows: Dictionary={}
var waiting=""
var message: Label
var editor: Control
var original: Dictionary={}
var previous_pause=false
var sliders: Dictionary={}
var checks: Dictionary={}

func install(owner_context: Node3D,preferences: RefCounted,is_football=false) -> void:
	context=owner_context;football=is_football;world=context.world if football else context;rules=preferences
	layer=110;process_mode=Node.PROCESS_MODE_ALWAYS
	root=Control.new();root.theme=preload("res://game_ui_theme.gd").theme();add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.mouse_filter=Control.MOUSE_FILTER_STOP
	var shade=ColorRect.new();shade.color=Color(.01,.025,.04,.78);shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;root.add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel=PanelContainer.new();panel.name="ModeControlsPanel";root.add_child(panel);panel.add_theme_stylebox_override("panel",S.panel())
	var stack=VBoxContainer.new();stack.add_theme_constant_override("separation",12);panel.add_child(stack)
	S.title(stack,"Управление · "+rules.TITLES[rules.mode],25,S.ACCENT)
	var info=S.title(stack,"Отдельно для этого режима и устройства. Esc — назад, F1 — управление.",14,S.SOFT);info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	tabs=TabContainer.new();tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL;stack.add_child(tabs)
	var keyboard=page("Клавиши и мышь")
	for action in rules.bindings:
		var row=HBoxContainer.new();keyboard.add_child(row)
		var label=S.title(row,rules.label(action),16,S.INK);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var b=S.button(row,"");b.name="Bind_"+action;b.custom_minimum_size=Vector2(180,38);keyboard_rows[action]=b
		b.pressed.connect(func():waiting=action;message.text="Нажмите клавишу или кнопку мыши. Esc — отмена назначения.";refresh_keys())
	if rules.mode!="race":slider(keyboard,"mouse_sensitivity","Чувствительность мыши",.25,3,.05)
	if rules.mode!="race":checkbox(keyboard,"invert_y","Инвертировать вертикальный обзор")
	var mobile=page("Сенсорное управление")
	S.title(mobile,"Переместите любую кнопку, измените её размер и настройте стик.",16,S.INK).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var layout_button=S.button(mobile,"Расположение и размер кнопок");layout_button.name="EditModeTouchLayout";layout_button.pressed.connect(func():waiting="";panel.hide();editor.activate())
	if rules.mode!="race":slider(mobile,"touch_sensitivity","Чувствительность обзора пальцем",.25,3,.05)
	if rules.mode!="race":checkbox(mobile,"invert_y","Инвертировать вертикальный обзор")
	slider(mobile,"deadzone","Мёртвая зона стика",0,.4,.01)
	checkbox(mobile,"floating_stick","Плавающий стик: появляется под пальцем")
	if rules.mode in ["football","shooter"]:checkbox(mobile,"auto_sprint","Автоматический бег при полном отклонении стика")
	message=S.title(stack,"",14,S.SOFT);message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var buttons=HBoxContainer.new();buttons.add_theme_constant_override("separation",10);stack.add_child(buttons)
	S.button(buttons,"Сбросить этот режим").pressed.connect(func():rules.reset();populate();apply_layout();message.text="Возвращены стандартные настройки этого режима. Нажмите «Сохранить».")
	S.button(buttons,"Отмена").pressed.connect(func():close(false))
	S.button(buttons,"Сохранить").pressed.connect(func():close(true))
	editor=preload("res://game_mode_touch_editor.gd").new();root.add_child(editor);editor.install(self)
	root.resized.connect(fit);panel.minimum_size_changed.connect(func():fit.call_deferred())
	tabs.tab_changed.connect(func(_index):fit.call_deferred())
	fit();populate();root.hide()

func page(title: String) -> VBoxContainer:
	var scroll=ScrollContainer.new();scroll.name=title;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;tabs.add_child(scroll)
	var box=VBoxContainer.new();box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;box.add_theme_constant_override("separation",10);scroll.add_child(box);return box
func slider(parent: Node,id: String,title: String,minimum: float,maximum: float,step: float) -> void:
	S.title(parent,title,16,S.INK)
	var row=HBoxContainer.new();parent.add_child(row)
	var control=preload("res://game_mode_slider.gd").new();control.min_value=minimum;control.max_value=maximum;control.step=step;control.custom_minimum_size.y=34;control.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(control)
	var value_label=S.title(row,"",15,S.ACCENT);value_label.custom_minimum_size.x=55
	sliders[id]=control
	control.value_changed.connect(func(value):rules.values[id]=value;value_label.text="%d%%"%roundi(value*100))
func checkbox(parent: Node,id: String,title: String) -> void:
	var control=CheckButton.new();control.text=title;control.custom_minimum_size.y=42;parent.add_child(control)
	if not checks.has(id):checks[id]=[]
	checks[id].append(control)
	control.toggled.connect(func(value):
		rules.values[id]=value
		for other in checks[id]:other.set_pressed_no_signal(value))
func fit() -> void:
	var screen=root.size;var extent=Vector2(minf(780,screen.x-32),minf(650,screen.y-24))
	panel.position=(screen-extent)*.5;panel.size=extent
func populate() -> void:
	waiting="";refresh_keys()
	for id in sliders:sliders[id].value=rules.values[id]
	for id in checks:
		for control in checks[id]:control.button_pressed=rules.values[id]
func refresh_keys() -> void:
	for action in keyboard_rows:keyboard_rows[action].text="Нажмите…" if action==waiting else rules.key_label(action)
func is_open() -> bool:return is_instance_valid(root) and root.visible
func open() -> void:
	if is_open():return
	original=rules.snapshot();previous_pause=get_tree().paused;release_inputs();populate();message.text=""
	tabs.current_tab=1 if OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args() else 0
	show();panel.show();editor.hide();root.show();fit.call_deferred();get_tree().paused=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func close(save_changes: bool) -> void:
	if save_changes:
		if rules.save()!=OK:message.text="Не удалось сохранить. Настройки остаются открытыми.";return
	else:rules.restore(original)
	waiting="";apply_layout();release_inputs();root.hide();get_tree().paused=previous_pause
	if world.has_method("sync_mouse"):world.sync_mouse()
	elif football:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if context.mobile or context.ui.panel.visible else Input.MOUSE_MODE_CAPTURED
func release_inputs() -> void:
	if rules.mode=="race":
		world.touch_controls.clear();return
	world.weapons.release_trigger()
	if football:context.ui.touch.clear()
	else:
		world.touch_controls.clear();world.fire_held=false;world.set_shooter_aim(false);world.rocket_held=false
		if world.tank_controls!=null:
			world.tank_controls.clear_aux();world.tank_controls.held_fire=false;world.tank_controls.held_zoom=false;world.tank_controls.touch_zoom=false;world.tank_controls.fingers.clear()
func layout_specs() -> Dictionary:return context.ui.touch.layout_specs() if football else world.touch_controls.layout_specs()
func apply_layout() -> void:
	if football:context.ui.touch.rebuild()
	else:world.touch_controls.layout()
	if world.has_method("refresh_control_hints"):world.refresh_control_hints()
func _input(event: InputEvent) -> void:
	if not is_open():
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F1 and (not football or context.local_slot>=0 or context.ui.panel.visible):
			open();get_viewport().set_input_as_handled()
		return
	if not waiting.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode==KEY_ESCAPE:waiting="";message.text="Назначение отменено."
			elif rules.bind(waiting,int(event.physical_keycode if event.physical_keycode else event.keycode)):waiting="";message.text=binding_notice("Клавиша изменена. Совпадающие назначения меняются местами.")
			refresh_keys();get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed:
			if rules.bind(waiting,-int(event.button_index)):waiting="";refresh_keys();message.text=binding_notice("Кнопка мыши изменена.")
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE,KEY_F1]:
		if editor.visible:editor.hide();panel.show()
		else:close(false)
		get_viewport().set_input_as_handled()

func binding_notice(fallback:String)->String:
	if rules.mode=="tank":return str(tr("Одна кнопка может выполнять несколько действий."))
	return fallback
