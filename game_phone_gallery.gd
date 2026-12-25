extends Node
var device: Node
var grid_view: VBoxContainer
var viewer: VBoxContainer
var groups: VBoxContainer
var search: LineEdit
var cache: Dictionary = {}
var tiles: Array[Dictionary] = []
var filter := "all"
var albums := false
var heading: Label
var navbar: HBoxContainer

func install(owner_device: Node,page: VBoxContainer) -> void:
	device = owner_device
	var panel := PanelContainer.new(); var style := StyleBoxFlat.new(); style.bg_color = Color("090a0c"); style.content_margin_left = 8; style.content_margin_right = 8
	panel.add_theme_stylebox_override("panel",style); page.add_child(panel)
	var body := VBoxContainer.new(); body.add_theme_constant_override("separation",10); panel.add_child(body)
	grid_view = VBoxContainer.new(); grid_view.add_theme_constant_override("separation",12); body.add_child(grid_view)
	heading = device.phone.label(grid_view,"Фото",30,Color("eeedf1"))
	search = LineEdit.new(); search.placeholder_text = "Поиск по дате"; grid_view.add_child(search); search.hide(); search.text_changed.connect(func(_value): rebuild())
	var scroll := ScrollContainer.new(); scroll.custom_minimum_size.y = 345; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; grid_view.add_child(scroll)
	groups = VBoxContainer.new(); groups.add_theme_constant_override("separation",14); groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(groups)
	var nav := HBoxContainer.new(); nav.alignment = BoxContainer.ALIGNMENT_CENTER; grid_view.add_child(nav); navbar = nav
	for entry in [["▧\nФото","all"],["▣\nАльбомы","albums"],["▷\nВидео","video"],["⌕\nПоиск","search"]]:
		var b = device.phone.button(nav,entry[0]); b.custom_minimum_size = Vector2(68,46); b.add_theme_font_size_override("font_size",11); b.set_meta("gallery_tab",entry[1])
		for state in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		b.pressed.connect(func():
			if entry[1]=="search": search.visible = not search.visible; search.grab_focus(); return
			albums = entry[1]=="albums"; filter = "video" if entry[1]=="video" else "all"; rebuild())
	viewer = VBoxContainer.new(); body.add_child(viewer); viewer.hide()
	device.phone.button(viewer,"‹  Все фото").pressed.connect(show_grid)
	device.photo_view = TextureRect.new(); device.photo_view.custom_minimum_size = Vector2(0,350)
	device.photo_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; device.photo_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; viewer.add_child(device.photo_view)
	device.photos = ItemList.new(); device.photos.hide(); page.add_child(device.photos)
	device.photos.item_selected.connect(open_item)

func show_grid() -> void:
	device.video.stop_playback(); viewer.hide(); grid_view.show()

func refresh() -> void:
	device.gallery_paths.clear(); device.photos.clear()
	var names: Array[String] = []
	for dir in [device.PHOTO_DIR,preload("res://game_phone_video.gd").DIRECTORY]:
		for file in DirAccess.get_files_at(dir):
			if file.get_extension() in ["png","avi"]: names.append(dir+"/"+file)
	names.sort_custom(func(a,b): return a.get_file()>b.get_file())
	for path in names.slice(0,60): device.gallery_paths.append(path); device.photos.add_item(path.get_file())
	for path in cache.keys():
		if path not in device.gallery_paths: cache.erase(path)
	show_grid(); rebuild()

func date_label(date: String) -> String:
	var today := Time.get_date_string_from_system()
	var previous := Time.get_date_dict_from_unix_time(int(Time.get_unix_time_from_datetime_string(today+"T00:00:00"))-86400)
	if date==today: return "Сегодня"
	if date=="%04d-%02d-%02d" % [previous.year,previous.month,previous.day]: return "Вчера"
	var parts := date.split("-")
	return "%s.%s.%s" % [parts[2],parts[1],parts[0]] if parts.size()==3 else date

func rebuild() -> void:
	var active := "albums" if albums else ("video" if filter=="video" else "all")
	for tab in navbar.get_children(): tab.modulate = Color("75a7ff") if tab.get_meta("gallery_tab","")==active else Color("a5a7ae")
	for child in groups.get_children(): groups.remove_child(child); child.queue_free()
	tiles.clear(); var sections := {}; var count := 0
	for i in device.gallery_paths.size():
		var path: String = device.gallery_paths[i]; var video := path.get_extension()=="avi"
		if filter=="video" and not video: continue
		if not search.text.is_empty() and not path.get_file().contains(search.text): continue
		var date := path.get_file().left(10); var group := ("Видео" if video else "Фотографии") if albums else date_label(date)
		if not sections.has(group):
			device.phone.label(groups,group,15,Color("c3c5ca"))
			var grid := GridContainer.new(); grid.columns = 3; grid.add_theme_constant_override("h_separation",3); grid.add_theme_constant_override("v_separation",3); groups.add_child(grid); sections[group] = grid
		var button := Button.new(); button.custom_minimum_size = Vector2(92,92); button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sections[group].add_child(button); button.tooltip_text = path.get_file(); button.pressed.connect(open_item.bind(i))
		var thumb := TextureRect.new(); thumb.texture = thumbnail(path); thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE; button.add_child(thumb); thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if video:
			var badge := Label.new(); badge.text = "▶  "+clip_length(path); badge.add_theme_font_size_override("font_size",11); badge.add_theme_color_override("font_shadow_color",Color.BLACK); badge.add_theme_constant_override("shadow_offset_x",1); badge.add_theme_constant_override("shadow_offset_y",1)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE; button.add_child(badge); badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); badge.offset_top = -20
		tiles.append({"button":button,"path":path}); count += 1
	heading.text = "Видео" if filter=="video" else ("Альбомы" if albums else "Фото")
	if count==0: device.phone.label(groups,"Здесь будут твои снимки и видео.\nСними первый кадр в Камере.",15,Color("9da8b6"))

func open_item(index: int) -> void:
	if index<0 or index>=device.gallery_paths.size(): return
	device.video.stop_playback(); device.video.play_button.hide()
	var path: String = device.gallery_paths[index]
	if path.get_extension()=="avi": device.video.open_clip(path)
	else: device.photo_view.texture = ImageTexture.create_from_image(Image.load_from_file(path))
	grid_view.hide(); viewer.show()

func clip_length(path: String) -> String:
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()<56: return "видео"
	file.seek(32); var interval := file.get_32(); file.seek(48); var frames := file.get_32(); file.close()
	var seconds := roundi(frames*float(interval)/1000000); return "%02d:%02d" % [seconds/60,seconds%60]

func thumbnail(path: String) -> Texture2D:
	if cache.has(path): return cache[path]
	var image: Image
	if path.get_extension()=="png": image = Image.load_from_file(path)
	else:
		var file := FileAccess.open(path,FileAccess.READ)
		if file!=null:
			file.seek(12)
			while file.get_position()+12<file.get_length():
				var id := file.get_buffer(4).get_string_from_ascii(); var size := file.get_32(); var end := file.get_position()+size
				if id=="LIST" and file.get_buffer(4).get_string_from_ascii()=="movi":
					if file.get_buffer(4).get_string_from_ascii()=="00dc":
						var bytes := file.get_32()
						if bytes>0 and bytes<1024*1024:
							image = Image.new(); image.load_jpg_from_buffer(file.get_buffer(bytes))
					break
				if end<=file.get_position() or end>file.get_length(): break
				file.seek(end+size%2)
			file.close()
	if image==null or image.is_empty(): image = Image.create(92,92,false,Image.FORMAT_RGB8); image.fill(Color("28333e"))
	var side := mini(image.get_width(),image.get_height())
	image = image.get_region(Rect2i((image.get_width()-side)/2,(image.get_height()-side)/2,side,side))
	image.resize(96,96,Image.INTERPOLATE_BILINEAR); var texture := ImageTexture.create_from_image(image); cache[path] = texture; return texture
