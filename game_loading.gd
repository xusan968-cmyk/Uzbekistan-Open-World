extends CanvasLayer

var busy := false
var target := ""
var progress_value := 0
var phase := ""
var requested := false
var installing := false
var wait_frames := 0
var generation := 0
var old_scene: Node
var old_mode := Node.PROCESS_MODE_INHERIT
var screen: Control
var bar: ProgressBar
var caption: Label
var detail: Label
var back: Button
var fade: Tween
var artwork: Control
var background: ColorRect
var tip: Label
var arcade_mode=""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; layer = 100
	screen = Control.new(); screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(screen)
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	background = ColorRect.new(); background.color = Color("0b1926")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen.add_child(background)
	background.draw.connect(func():
		var width = background.size.x/18.0
		for i in 18:
			var height = 50+posmod(i*73,170)
			background.draw_rect(Rect2(i*width,background.size.y-height,width-3,height),Color("122b3b"))
		background.draw_line(Vector2(0,background.size.y-1),Vector2(background.size.x,background.size.y-1),Color("31515d"),2))
	background.resized.connect(background.queue_redraw)
	var center = CenterContainer.new(); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); screen.add_child(center)
	var stack = VBoxContainer.new(); stack.custom_minimum_size.x = clampf(get_viewport().get_visible_rect().size.x-48,280,560); stack.add_theme_constant_override("separation",18); center.add_child(stack)
	get_viewport().size_changed.connect(func(): stack.custom_minimum_size.x = clampf(get_viewport().get_visible_rect().size.x-48,280,560))
	var logo = TextureRect.new(); logo.texture = preload("res://assets/ffc_icon.png"); logo.custom_minimum_size = Vector2(80,80)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; stack.add_child(logo)
	label(stack,"FFC",48,Color("8ce6d7"))
	label(stack,"FERGANA FREE CITY",18,Color("b4cbd6"))
	artwork=preload("res://game_arcade_art.gd").new(); artwork.custom_minimum_size.y=145; stack.add_child(artwork); artwork.hide()
	caption = label(stack,"",24,Color("f0f6f8"))
	bar = ProgressBar.new(); bar.custom_minimum_size.y = 30; bar.show_percentage = true
	bar.add_theme_color_override("font_outline_color",Color("0b1926")); bar.add_theme_constant_override("outline_size",3)
	var fill = StyleBoxFlat.new(); fill.bg_color = Color("83ddca"); fill.set_corner_radius_all(7); bar.add_theme_stylebox_override("fill",fill)
	var track = StyleBoxFlat.new(); track.bg_color = Color("243c4b"); track.set_corner_radius_all(7); bar.add_theme_stylebox_override("background",track)
	stack.add_child(bar)
	detail = label(stack,"",17,Color("b4cbd6"))
	back = Button.new(); back.text = "Назад"; back.custom_minimum_size.y = 46; stack.add_child(back)
	back.pressed.connect(func(): screen.hide(); restore_input())
	tip=label(stack,"Подсказка: настройки мира сохраняются отдельно для каждой карьеры.",14,Color("819eaf"))
	screen.hide(); set_process(false)

func label(parent: Control,text: String,size: int,color: Color) -> Label:
	var widget = Label.new(); widget.text = text; widget.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	widget.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	widget.add_theme_font_size_override("font_size",size); widget.add_theme_color_override("font_color",color)
	parent.add_child(widget); return widget

func open(path: String) -> Error:
	if busy: return ERR_BUSY
	if not ResourceLoader.exists(path,"PackedScene"): return ERR_FILE_NOT_FOUND
	if fade!=null: fade.kill()
	generation+=1
	target = path; busy = true; requested = false; installing = false; wait_frames = 2
	progress_value = 0; phase = "resources"; bar.value = 0; back.hide()
	caption.text = "Загрузка · "+preload("res://game_session.gd").city_name(path) if path.contains("destinations/") else "Главное меню"
	arcade_mode=preload("res://game_arcade_catalog.gd").from_path(path)
	artwork.visible=not arcade_mode.is_empty()
	background.color=Color("0b1926")
	tip.text="Подсказка: настройки мира сохраняются отдельно для каждой карьеры."
	var color=Color("83ddca")
	if not arcade_mode.is_empty():
		var theme=preload("res://game_arcade_catalog.gd").MODES[arcade_mode]
		color=Color(theme.accent); background.color=Color(theme.background)
		artwork.mode=arcade_mode; artwork.ink=color; artwork.queue_redraw()
		caption.text="Мини-игры · "+theme.title; tip.text=theme.hint+"\nКарьера и её сохранение не меняются."
		if OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args(): tip.text=preload("res://game_arcade_catalog.gd").MOBILE_HINTS[arcade_mode]+"\nКарьера и её сохранение не меняются."
	bar.get_theme_stylebox("fill").bg_color=color
	detail.text = "Загрузка ресурсов…"; screen.modulate.a = 1; screen.show()
	old_scene = get_tree().current_scene
	if is_instance_valid(old_scene): old_mode = old_scene.process_mode; old_scene.process_mode = Node.PROCESS_MODE_DISABLED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_process(true); return OK

func _process(_delta: float) -> void:
	if installing: return
	if wait_frames>0: wait_frames-=1; return
	if not requested:
		requested = true
		if ResourceLoader.load_threaded_request(target,"PackedScene",false)!=OK: fail(); return
	var progress = []
	var status = ResourceLoader.load_threaded_get_status(target,progress)
	if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		if not progress.is_empty(): progress_value = maxi(progress_value,mini(89,int(progress[0]*90)))
		bar.value = progress_value
	elif status==ResourceLoader.THREAD_LOAD_LOADED:
		installing = true; progress_value = 90; bar.value = 90; phase = "prepare"; detail.text = "Подготовка арены…" if not arcade_mode.is_empty() else "Подготовка города…"
		install.call_deferred()
	else: fail()

func install() -> void:
	var ticket = generation
	await get_tree().process_frame
	if DisplayServer.get_name()!="headless": await RenderingServer.frame_post_draw
	if ticket!=generation or not busy: return
	var packed = ResourceLoader.load_threaded_get(target) as PackedScene
	if packed==null or get_tree().change_scene_to_packed(packed)!=OK: fail(); return
	await get_tree().scene_changed
	# Allow deferred family/resume restoration and HUD layout to finish.
	for i in 3: await get_tree().process_frame
	if ticket!=generation or not busy: return
	progress_value = 100; bar.value = 100; phase = "ready"; detail.text = "Готово"
	await get_tree().process_frame
	fade = create_tween(); fade.tween_property(screen,"modulate:a",0.0,.25)
	await get_tree().create_timer(.25).timeout
	if ticket!=generation or not busy: return
	screen.hide(); busy = false; set_process(false)
	restore_input()
	old_scene = null

func restore_input() -> void:
	var world = get_tree().current_scene
	if world!=null:
		if world.has_method("sync_mouse"): world.sync_mouse()
		elif world.has_method("update_mouse"): world.update_mouse()

func _input(_event: InputEvent) -> void:
	if busy: get_viewport().set_input_as_handled()

func back_to_menu() -> void:
	if fade!=null: fade.kill()
	generation+=1; busy = false; installing = false
	if is_instance_valid(old_scene): old_scene.process_mode = old_mode
	open(preload("res://game_session.gd").MENU)

func fail() -> void:
	busy = false; phase = "error"; installing = false; set_process(false)
	detail.text = "Не удалось загрузить город. Можно вернуться и попробовать снова."; back.show()
	if is_instance_valid(old_scene): old_scene.process_mode = old_mode
	if get_tree().has_meta(&"ffc_flight_arrival"): get_tree().remove_meta(&"ffc_flight_arrival")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
