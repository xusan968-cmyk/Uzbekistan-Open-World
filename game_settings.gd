extends Control

const Session = preload("res://game_session.gd")
const INK = Color("eaf4f5")
const ACCENT = Color("d9b777")
const SOFT = Color("9daabc")

var game: Node
var context_world: Node
var menu_exit: Callable
var previous_mouse = Input.MOUSE_MODE_VISIBLE
var key_buttons: Dictionary = {}
var waiting_for: Key = KEY_NONE
var fps_label: Label
var graphics_camera: Camera3D
var graphics_sun: DirectionalLight3D
var graphics_weather: Node3D
var graphics_airfield: Node3D
var atmosphere: Node3D
var default_distance = 0.0
var default_shadows = 0.0
var graphics_poll = 0.0
var message: Label

static func mount(world: Node) -> Control:
	var layer = CanvasLayer.new()
	layer.layer = 18
	world.add_child(layer)
	var overlay = load("res://game_settings.gd").new()
	overlay.game = world
	layer.add_child(overlay)
	return overlay

func _ready() -> void:
	theme=preload("res://game_ui_theme.gd").theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	Session.load_preferences()
	FfcLocale.language_changed.connect(func(_language: String): refresh_keys())
	if game!=null:
		var terminal = game.get("terminal")
		atmosphere = game.get("city") if terminal==null else game
		graphics_airfield = game.airport.light_airfield if terminal==null else terminal.light_airfield
		graphics_camera = atmosphere.camera
		graphics_sun = atmosphere.sun
		graphics_weather = atmosphere.weather
		default_distance = graphics_camera.far
		default_shadows = graphics_sun.directional_shadow_max_distance
		fps_label = title(game.hud.cash.get_parent(),"",14,SOFT)
		fps_label.name = "FpsCounter"
		fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	apply_performance()
	set_process(game!=null)

func _process(delta: float) -> void:
	graphics_poll -= delta
	if graphics_poll>0.0: return
	graphics_poll = .24
	apply_camera_distance()
	if fps_label.visible: update_fps()

func apply_camera_distance() -> void:
	if graphics_camera==null: return
	var distance = default_distance
	if Session.performance==Session.HIGH_FPS:
		var airport = game.get("airport")
		var airborne: bool = graphics_airfield.piloted!=null
		airborne = airborne or (airport!=null and airport.flight_active)
		airborne = airborne or (game.get("flight_time")!=null and float(game.get("flight_time"))>=0.0)
		var overhead = game.get("overview")==true or atmosphere.get("spectator_enabled")==true
		distance = minf(default_distance,1500.0 if airborne or overhead else 760.0)
	if not is_equal_approx(graphics_camera.far,distance): graphics_camera.far = distance

func apply_performance() -> void:
	var profile = Session.performance
	var original_scale = float(ProjectSettings.get_setting("rendering/scaling_3d/scale",1.0))
	get_viewport().scaling_3d_scale = preload("res://game_render_budget.gd").scale_for_profile()
	if graphics_sun!=null:
		graphics_sun.directional_shadow_max_distance = [40.0,70.0,140.0][profile]
		graphics_weather.set_particle_budget(profile==Session.HIGH_FPS)
		apply_camera_distance()
	if fps_label!=null:
		fps_label.visible = Session.show_fps
		if fps_label.visible: update_fps()

func update_fps() -> void:
	fps_label.text = "%d FPS" % Engine.get_frames_per_second()

func open() -> void:
	if visible: return
	if get_child_count()==0: build()
	waiting_for = KEY_NONE
	message.text = ""
	refresh_keys()
	previous_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var owner=game if game!=null else context_world
	if owner!=null:
		var touch = owner.get("touch_controls")
		if touch!=null: touch.cancel_gestures()
		var weapons = owner.get("weapons")
		if weapons!=null: weapons.release_trigger()
	show()
	get_tree().paused = true

func close(restore_mouse: bool = true) -> void:
	Session.save_preferences()
	hide()
	get_tree().paused = false
	if restore_mouse: Input.mouse_mode = previous_mouse

func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo: return
	var key: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	if waiting_for!=KEY_NONE:
		if key==KEY_ESCAPE:
			waiting_for = KEY_NONE
			message.text = ""
		elif Session.bind(waiting_for,key):
			waiting_for = KEY_NONE
			message.text = ""
			refresh_keys()
		else:
			message.text = "Эта клавиша занята. Нажми другую."
		get_viewport().set_input_as_handled()
	elif key in [KEY_ESCAPE,KEY_F10]:
		close()
		get_viewport().set_input_as_handled()

func build() -> void:
	var dim = ColorRect.new()
	dim.color = Color(.014,.034,.061,.84)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame = PanelContainer.new()
	frame.add_theme_stylebox_override("panel",panel())
	frame.custom_minimum_size.x = 580
	center.add_child(frame)
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation",11)
	frame.add_child(stack)
	title(stack,"Настройки",32,ACCENT)
	var language_row := HBoxContainer.new()
	language_row.add_theme_constant_override("separation",12)
	stack.add_child(language_row)
	var language_label := title(language_row,"Язык игры",16,INK)
	language_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	language_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var language_picker := OptionButton.new()
	language_picker.name = "GameLanguage"
	language_picker.custom_minimum_size = Vector2(184,38)
	FfcLocale.bind_picker(language_picker)
	language_row.add_child(language_picker)
	slider(stack,"Общая громкость",0,100,Session.sound,func(value): Session.sound = value; Session.apply_audio())
	var audio_row := HBoxContainer.new()
	audio_row.add_theme_constant_override("separation",20)
	stack.add_child(audio_row)
	var voice_column := VBoxContainer.new()
	var music_column := VBoxContainer.new()
	for column in [voice_column,music_column]:
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		audio_row.add_child(column)
	slider(voice_column,"Озвучка сюжета (RU)",0,100,Session.story_volume,func(value): Session.story_volume = value)
	slider(music_column,"Музыка и радио",0,100,Session.music,func(value): Session.music = value; Session.apply_audio())
	slider(stack,"Чувствительность камеры",30,220,Session.camera_sensitivity,func(value): Session.camera_sensitivity = value)
	var performance_row = HBoxContainer.new()
	performance_row.add_theme_constant_override("separation",12)
	stack.add_child(performance_row)
	var video_title = title(performance_row,"Графика",16,INK)
	video_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	video_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var profile = OptionButton.new()
	profile.name = "PerformanceProfile"
	profile.custom_minimum_size = Vector2(184,38)
	profile.add_item("Высокий FPS",Session.HIGH_FPS)
	profile.add_item("Сбалансированный",Session.BALANCED)
	profile.add_item("Детализация",Session.HIGH_DETAIL)
	profile.select(Session.performance)
	performance_row.add_child(profile)
	profile.item_selected.connect(func(index: int):
		Session.performance = profile.get_item_id(index)
		apply_performance()
		Session.save_preferences())
	var counter = CheckButton.new()
	counter.name = "ShowFPS"
	counter.text = "Показывать FPS"
	counter.button_pressed = Session.show_fps
	performance_row.add_child(counter)
	counter.toggled.connect(func(enabled: bool):
		Session.show_fps = enabled
		apply_performance()
		Session.save_preferences())
	var owner=game if game!=null else context_world
	var touch = owner.get("touch_controls") if owner!=null else null
	if touch!=null:
		button(stack,"Положение и размер сенсорных кнопок").pressed.connect(func():
			close()
			touch.open_layout_editor())
	var controls = GridContainer.new()
	controls.columns = 3
	controls.add_theme_constant_override("h_separation",8)
	controls.add_theme_constant_override("v_separation",6)
	stack.add_child(controls)
	for action in Session.ACTIONS:
		var remap = button(controls,"")
		var key: Key = action
		key_buttons[action] = remap
		remap.pressed.connect(func():
			waiting_for = key
			message.text = "Нажми новую клавишу. Esc — отмена.")
	message = title(stack,"",16,SOFT)
	message.custom_minimum_size.y = 22
	var footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation",10)
	stack.add_child(footer)
	button(footer,"Сбросить клавиши").pressed.connect(func():
		Session.bindings.clear()
		waiting_for = KEY_NONE
		message.text = ""
		refresh_keys())
	if game!=null or menu_exit.is_valid():
		button(footer,"Restart — выбраться").pressed.connect(func():
			var world = game if game!=null else get_tree().current_scene
			if preload("res://game_unstuck.gd").rescue(world): close()
			else: message.text = "Рядом нет свободного места. Попробуй в другом месте.")
		button(footer,"В главное меню").pressed.connect(return_to_menu)
	button(footer,"Продолжить" if game!=null or menu_exit.is_valid() else "Назад").pressed.connect(func(): close())

func return_to_menu() -> void:
	var world = game if game!=null else get_tree().current_scene
	Session.save_preferences()
	if not preload("res://game_resume.gd").leave(world):
		message.text = "Не удалось сохранить игру. Проверьте свободное место."

func refresh_keys() -> void:
	for action in key_buttons:
		key_buttons[action].text = "%s · %s" % [tr(Session.ACTIONS[action]),tr(Session.key_name(action))]

static func slider(parent: Node,caption: String,low: float,high: float,value: float,callback: Callable) -> void:
	title(parent,caption,16,INK)
	var row = HBoxContainer.new()
	parent.add_child(row)
	var control = HSlider.new()
	control.min_value = low
	control.max_value = high
	control.step = 1
	control.value = value
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.custom_minimum_size.y = 24
	row.add_child(control)
	var number = title(row,"%d%%" % roundi(value),16,SOFT)
	number.custom_minimum_size.x = 52
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	control.value_changed.connect(func(changed: float):
		number.text = "%d%%" % roundi(changed)
		callback.call(changed))

static func title(parent: Node,value: String,font_size: int,color: Color) -> Label:
	var label = Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	parent.add_child(label)
	return label

static func button(parent: Node,value: String) -> Button:
	var control = Button.new()
	control.text = value
	control.theme=preload("res://game_ui_theme.gd").theme()
	control.add_theme_font_size_override("font_size",16)
	control.custom_minimum_size.y = 40
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(control)
	return control

static func panel() -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = Color("131e2d")
	style.set_corner_radius_all(10)
	style.set_border_width_all(1)
	style.border_color = Color("334155")
	style.content_margin_left = 23
	style.content_margin_right = 23
	style.content_margin_top = 17
	style.content_margin_bottom = 17
	return style
