extends Node
var device: Node
var front := false
var zoom := 1.0
var flash := false
var delay := false
var video_mode := false
var shutter: Button
var photo_mode: Button
var clip_mode: Button
var indicator: Label
var light: SpotLight3D
var pending := false
var thumbnail: TextureRect

func install(owner_device: Node,page: VBoxContainer) -> void:
	device = owner_device
	var panel := PanelContainer.new(); var black := StyleBoxFlat.new(); black.bg_color = Color("050505")
	panel.add_theme_stylebox_override("panel",black); page.add_child(panel)
	var column := VBoxContainer.new(); column.add_theme_constant_override("separation",3); panel.add_child(column)
	var tools := HBoxContainer.new(); tools.alignment = BoxContainer.ALIGNMENT_CENTER; column.add_child(tools)
	var flash_button = tool(tools,"ϟ",44); flash_button.tooltip_text = "Вспышка"
	flash_button.pressed.connect(func(): flash = not flash; flash_button.modulate = Color("ffdc7d") if flash else Color.WHITE)
	var ratio = tool(tools,"3:4",70); ratio.disabled = true
	var timer_button = tool(tools,"◷",44); timer_button.tooltip_text = "Таймер: 3 секунды"
	timer_button.pressed.connect(func(): delay = not delay; timer_button.modulate = Color("ffdc7d") if delay else Color.WHITE)
	var holder := Control.new(); holder.custom_minimum_size = Vector2(0,340); column.add_child(holder)
	device.camera_preview = TextureRect.new(); device.camera_preview.texture = device.camera_view.get_texture()
	device.camera_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; device.camera_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	holder.add_child(device.camera_preview); device.camera_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	indicator = Label.new(); indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; indicator.add_theme_color_override("font_color",Color("ffce71"))
	holder.add_child(indicator); indicator.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var zoom_button = tool(holder,"1×",40)
	zoom_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM); zoom_button.offset_left = -22; zoom_button.offset_right = 22; zoom_button.offset_top = -37; zoom_button.offset_bottom = -5
	zoom_button.pressed.connect(func(): zoom = 2.0 if zoom==1 else 1.0; zoom_button.text = "2×" if zoom==2 else "1×"; device.update_camera())
	var modes := HBoxContainer.new(); modes.alignment = BoxContainer.ALIGNMENT_CENTER; column.add_child(modes)
	photo_mode = tool(modes,"ФОТО",80); clip_mode = tool(modes,"ВИДЕО",80)
	photo_mode.pressed.connect(func(): device.video.finish(); video_mode = false; update_controls())
	clip_mode.pressed.connect(func(): video_mode = true; update_controls())
	var buttons := HBoxContainer.new(); buttons.alignment = BoxContainer.ALIGNMENT_CENTER; buttons.add_theme_constant_override("separation",25); column.add_child(buttons)
	var gallery = preload("res://game_phone_camera_button.gd").new(); gallery.role = "gallery"; gallery.custom_minimum_size = Vector2(42,68); buttons.add_child(gallery)
	thumbnail = TextureRect.new(); thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	gallery.add_child(thumbnail); thumbnail.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	thumbnail.offset_left = -15; thumbnail.offset_right = 15; thumbnail.offset_top = -15; thumbnail.offset_bottom = 15
	var pictures = DirAccess.get_files_at(device.PHOTO_DIR); pictures.sort()
	if not pictures.is_empty(): set_thumbnail(Image.load_from_file(device.PHOTO_DIR+"/"+pictures[-1]))
	gallery.pressed.connect(func(): device.phone.show_page("photos"))
	shutter = preload("res://game_phone_camera_button.gd").new(); shutter.name = "PhoneCameraShutter"; shutter.custom_minimum_size = Vector2(72,68); buttons.add_child(shutter); shutter.pressed.connect(shoot)
	var flip = preload("res://game_phone_camera_button.gd").new(); flip.role = "flip"; flip.custom_minimum_size = Vector2(42,68); buttons.add_child(flip)
	flip.pressed.connect(func(): front = not front; device.camera_offset = Vector2.ZERO; device.update_camera())
	light = SpotLight3D.new(); light.spot_range = 9; light.spot_angle = 55; light.light_energy = 2; light.shadow_enabled = false
	device.camera.add_child(light); light.hide(); update_controls()
	if not OS.has_feature("android") and "--touch-preview" not in OS.get_cmdline_user_args():
		var hint = device.phone.label(column,"ЛКМ — снять · V — фото/видео\nAlt — кнопки · Esc — закрыть",11,Color("b4b9bf"))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func tool(parent: Node,caption: String,width: float) -> Button:
	var button := Button.new(); button.text = caption; button.custom_minimum_size = Vector2(width,28)
	button.focus_mode = Control.FOCUS_NONE; button.add_theme_font_size_override("font_size",13)
	for state in ["normal","hover","pressed","focus"]: button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	parent.add_child(button); return button

func update_controls() -> void:
	if shutter==null: return
	var recording: bool = device.video!=null and device.video.file!=null
	shutter.recording = recording; shutter.video_mode = video_mode; shutter.queue_redraw()
	photo_mode.modulate = Color("ffdc7d") if not video_mode else Color.WHITE
	clip_mode.modulate = Color("ffdc7d") if video_mode else Color.WHITE
	indicator.text = ("● 00:%02d" % int(device.video.frames.size()/device.video.FPS)) if recording else ""
	light.visible = recording and flash and device.camera_active()

func shoot() -> void:
	if pending or device.photo_busy: return
	if video_mode:
		device.video.toggle_record(); update_controls(); return
	pending = true
	if delay:
		for i in [3,2,1]:
			indicator.text = str(i)
			await get_tree().create_timer(1,false).timeout
			if not device.camera_active(): pending = false; indicator.text = ""; return
	light.visible = flash
	await device.take_photo()
	light.hide(); pending = false; indicator.text = ""

func set_thumbnail(image: Image) -> void:
	if image!=null and not image.is_empty(): thumbnail.texture = ImageTexture.create_from_image(image)
