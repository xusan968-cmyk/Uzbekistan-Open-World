extends Node
const PREFS="user://phone/device.cfg"
const PHOTO_DIR="user://phone/photos"
const MUSIC_DIR="user://phone/music"
const WORDS={
	"Карты":["Maps","Xaritalar"],"Работа":["Jobs","Ish"],"Погода":["Weather","Ob-havo"],"Телефон":["Phone","Telefon"],"Звонки":["Calls","Qo‘ng‘iroqlar"],"Камера":["Camera","Kamera"],"Фото":["Photos","Rasmlar"],"Музыка":["Music","Musiqa"],"Настройки":["Settings","Sozlamalar"],"Автобусы":["Buses","Avtobuslar"],"Метро":["Metro","Metro"],"Маглев":["Maglev","Maglev"],"Транспорт":["Transit","Transport"],"Речной транспорт":["River boats","Daryo transporti"],"Сюжет":["Story","Hikoya"],
	"Модель телефона":["Phone model","Telefon modeli"],"Обои":["Wallpaper","Fon rasmi"],"Язык интерфейса":["Interface language","Interfeys tili"],"Яркость":["Brightness","Yorqinlik"],"Энергосбережение":["Battery saver","Quvvatni tejash"],"Свои обои…":["Choose wallpaper…","Fon tanlash…"],"Снять фото":["Take photo","Suratga olish"],"Добавить музыку…":["Import music…","Musiqa qo‘shish…"],"Играть / пауза":["Play / pause","Ijro / pauza"],"Следующий":["Next","Keyingi"],"Громкость":["Volume","Ovoz balandligi"],"Нет своих треков. Добавь MP3, OGG или WAV.":["No tracks yet. Import MP3, OGG or WAV.","MP3, OGG yoki WAV faylini qo‘shing."],"Снимков пока нет":["No photos yet","Hozircha rasmlar yo‘q"],
	"Выбрать место":["Select destination","Manzilni tanlash"],"Проложить маршрут":["Plan route","Yo‘lni ko‘rsatish"],"Сбросить":["Clear","Tozalash"],"Пешком":["Walk","Piyoda"],"Общественный транспорт":["Public transport","Jamoat transporti"],"Такси":["Taxi","Taksi"],"Все места":["All places","Barcha joylar"],"Поиск":["Search","Qidiruv"],"Контакты города":["City contacts","Shahar xizmatlari"],"Домашний экран":["Home screen","Bosh ekran"],"Курьерская служба":["Courier service","Yetkazib berish"],"Работа в такси":["Taxi work","Taksi ishi"],"Закрыть":["Close","Yopish"],"Путь к остановке":["Route to stop","Bekatga yo‘l"],"Маршрут к доставке":["Delivery route","Buyurtmaga yo‘l"],"Взять заказ такси":["Start taxi work","Taksi buyurtmasi"],"Семья":["Family","Oila"]}
var phone: Control
var model="iphone"
var language="ru"
var wallpaper=0
var brightness=.95
var saver=false
var music_volume=.7
var battery=100.0
var playlist: Array=[]
var selected_track=-1
var timer: Timer
var changed_at=0
var open=false
var camera_mouse := false
var camera_cursor := false
var camera_dirty := false
var camera_refresh := 0.0
var camera_last_position := Vector3.INF
var wallpaper_view: TextureRect
var player: AudioStreamPlayer
var music_ui: Node
var photos_ui: Node
var tracks: ItemList
var track_title: Label
var photos: ItemList
var photo_view: TextureRect
var gallery_paths: Array[String]=[]
var camera_view: SubViewport
var camera: Camera3D
var camera_preview: TextureRect
var camera_offset=Vector2.ZERO
var message: Label
var picker: FileDialog
var import_kind=""
var photo_busy=false
const NOTICES={
	"Фото сохранено":["Photo saved","Surat saqlandi"],"Не удалось сохранить фото":["Could not save photo","Suratni saqlab bo‘lmadi"],"Музыка добавлена":["Music imported","Musiqa qo‘shildi"],"Обои изменены":["Wallpaper changed","Fon rasmi o‘zgardi"],"Не удалось прочитать аудиофайл":["Could not read audio file","Audiofaylni o‘qib bo‘lmadi"],"Нужен MP3, OGG или WAV":["Choose MP3, OGG or WAV","MP3, OGG yoki WAV tanlang"],"Файл недоступен или больше 32 МБ":["File unavailable or larger than 32 MB","Fayl mavjud emas yoki 32 MB dan katta"],"Не удалось открыть изображение":["Could not open image","Rasmni ochib bo‘lmadi"],"В плейлисте уже 30 треков":["Playlist limit: 30 tracks","Pleylistda 30 ta musiqa bor"],"Ясно":["Clear","Ochiq"],"Облачно":["Cloudy","Bulutli"],"Дождь":["Rain","Yomg‘ir"],"Снег":["Snow","Qor"],"После дождя":["After rain","Yomg‘irdan so‘ng"],"Дальше · ":["Next · ","Keyin · "],"Отменить заказ такси":["Cancel taxi work","Taksi ishini bekor qilish"],"Поиск":["Search","Qidiruv"]}
var camera_ui: Node
var video: Node
var camera_stick: Control
var camera_stick_layer: CanvasLayer
var android_nav: HBoxContainer
var recent: Array[String]=[]

func install(handset: Control) -> void:
	set_process(false)
	phone=handset
	DirAccess.make_dir_recursive_absolute(PHOTO_DIR); DirAccess.make_dir_recursive_absolute(MUSIC_DIR)
	var data=ConfigFile.new()
	if data.load(PREFS)==OK:
		model=str(data.get_value("phone","model","iphone"))
		wallpaper=clampi(int(data.get_value("phone","wallpaper",0)),0,3)
		brightness=clampf(float(data.get_value("phone","brightness",.95)),.4,1)
		saver=bool(data.get_value("phone","saver",false)); battery=clampf(float(data.get_value("phone","battery",100)),0,100)
		music_volume=clampf(float(data.get_value("phone","music_volume",.7)),0,1)
		var saved: Variant=data.get_value("phone","playlist",[])
		if saved is Array:
			for entry in saved.slice(0,30):
				if entry is Dictionary and str(entry.get("path","")).begins_with(MUSIC_DIR+"/") and FileAccess.file_exists(entry.path): playlist.append(entry)
	if model not in ["iphone","samsung"]: model="iphone"
	language = FfcLocale.language
	FfcLocale.language_changed.connect(update_language)
	wallpaper_view=TextureRect.new(); wallpaper_view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	wallpaper_view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; wallpaper_view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	phone.add_child(wallpaper_view); phone.move_child(wallpaper_view,0)
	player=AudioStreamPlayer.new(); add_child(player)
	if AudioServer.get_bus_index("Music")>=0: player.bus="Music"
	player.finished.connect(func(): next_track(true))
	for item in [["camera","Камера","576c83"],["photos","Фото","e6e5dd"],["music","Музыка","cd577a"],["settings","Настройки","747d8d"]]:
		phone.add_app(phone.app_grid,item[0],item[1],Color(item[2]))
	build_settings(phone.add_page(phone.pages.home.get_parent(),"settings"))
	build_music(phone.add_page(phone.pages.home.get_parent(),"music"))
	build_photos(phone.add_page(phone.pages.home.get_parent(),"photos"))
	build_camera(phone.add_page(phone.pages.home.get_parent(),"camera"))
	video=preload("res://game_phone_video.gd").new(); add_child(video); video.install(self,phone.pages.camera,photos_ui.viewer)
	camera_stick_layer=CanvasLayer.new(); camera_stick_layer.layer=21; add_child(camera_stick_layer)
	camera_stick=preload("res://game_phone_camera_stick.gd").new(); camera_stick_layer.add_child(camera_stick)
	camera_stick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	camera_stick.offset_left=24; camera_stick.offset_right=184; camera_stick.offset_top=-200; camera_stick.offset_bottom=-40
	camera_stick_layer.hide()
	message=phone.label(phone.pages.settings,"",13,Color("a1e5cd")); message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for id in ["contacts","camera","music","settings"]:
		var app=phone.make_app(phone.home_dock,id,"")
		app.name="Dock_"+id; app.custom_minimum_size=Vector2(62,60)
		app.find_child("Caption",true,false).hide()
		app.find_child("Icon",true,false).color=Color({"contacts":"38a878","camera":"576c83","music":"cd577a","settings":"747d8d"}[id])
	android_nav=HBoxContainer.new(); phone.home_bar.get_parent().add_child(android_nav)
	for entry in [["recent",show_recent],["home",func(): phone.show_page("home")],["back",phone.go_back]]:
		var b=preload("res://game_phone_nav_button.gd").new(); b.role=entry[0]; b.name="Nav_"+entry[0]
		android_nav.add_child(b); b.pressed.connect(entry[1])
	timer=Timer.new(); timer.wait_time=1; add_child(timer); timer.timeout.connect(tick)
	phone.visibility_changed.connect(func(): set_open(phone.is_visible_in_tree()))
	phone.resized.connect(func(): wallpaper_view.size=phone.size-Vector2(30,30); wallpaper_view.position=Vector2(15,15))
	apply_style(); update_tracks()
	var calls=preload("res://game_phone_calls.gd").new(); calls.name="PhoneCalls"; add_child(calls); calls.install(phone)

func text(ru: String) -> String:
	if language!="ru" and NOTICES.has(ru): return NOTICES[ru][0 if language=="en" else 1]
	return ru if language=="ru" or not WORDS.has(ru) else WORDS[ru][0 if language=="en" else 1]

func save() -> void:
	var data=ConfigFile.new()
	for key in ["model","wallpaper","brightness","saver","battery","playlist","music_volume"]: data.set_value("phone",key,get(key))
	if data.save(PREFS+".tmp")==OK: DirAccess.rename_absolute(PREFS+".tmp",PREFS)

func localize(node: Node) -> void:
	if node is LineEdit:
		var original: String=node.get_meta("phone_placeholder",node.placeholder_text)
		if WORDS.has(original) or NOTICES.has(original): node.set_meta("phone_placeholder",original); node.placeholder_text=text(original)
	if node is Label or node is Button:
		var original: String=node.get_meta("phone_ru",node.text)
		if WORDS.has(original): node.set_meta("phone_ru",original); node.text=text(original)
	if node is OptionButton:
		for i in node.item_count:
			var key="phone_item_"+str(i); var original: String=node.get_meta(key,node.get_item_text(i))
			if WORDS.has(original): node.set_meta(key,original); node.set_item_text(i,text(original))
	for child in node.get_children(): localize(child)

func apply_style() -> void:
	var shell=phone.panel_style(Color("0b111a"),Color("a8b3bf") if model=="iphone" else Color("596777"),30 if model=="iphone" else 14,15)
	shell.set_border_width_all(3); phone.add_theme_stylebox_override("panel",shell)
	phone.lens_dot.custom_minimum_size=Vector2(52,15) if model=="iphone" else Vector2(12,12)
	phone.lens_dot.add_theme_stylebox_override("panel",phone.panel_style(Color("03070c"),Color("263b4b"),9,0))
	phone.home_bar.text="" if model=="iphone" else "≡     ○     ‹"
	phone.home_bar.visible=model=="iphone"; android_nav.visible=model=="samsung"
	phone.home_bar.custom_minimum_size=Vector2(112,10) if model=="iphone" else Vector2(160,25)
	phone.home_bar.add_theme_stylebox_override("normal",phone.panel_style(Color("a7b3bf") if model=="iphone" else Color("172631"),Color("708799"),5,0))
	for icon in phone.find_children("Icon","Control",true,false):
		icon.samsung=model=="samsung"
		if icon.kind=="music": icon.color=Color("cd577a") if model=="iphone" else Color("8a56be")
		icon.queue_redraw()
	phone.home_time.add_theme_font_size_override("font_size",42 if model=="iphone" else 36)
	phone.home_time.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if model=="iphone" else HORIZONTAL_ALIGNMENT_LEFT
	phone.home_weather.horizontal_alignment=phone.home_time.horizontal_alignment
	phone.find_child("PhoneModel",true,false).select(0 if model=="iphone" else 1)
	phone.find_child("PhoneLanguage",true,false).select(["ru","en","uz"].find(language))
	phone.find_child("PhoneWallpaper",true,false).select(wallpaper)
	phone.main.modulate=Color(brightness,brightness,brightness)
	make_wallpaper(); localize(phone.main); phone.page_title.text=text(phone.PAGE_NAMES.get(phone.current_page,phone.current_page))
	phone.fit_to_viewport.call_deferred()
	var city=world()
	if city!=null and city.get("player")!=null and city.player.handset!=null:
		city.player.handset.mesh=preload("res://game_handset.gd").mesh(model)

func update_language(value: String) -> void:
	language = value
	localize(phone.main)
	phone.page_title.text = text(phone.PAGE_NAMES.get(phone.current_page,phone.current_page))
	phone.fit_to_viewport.call_deferred()

func make_wallpaper() -> void:
	if wallpaper==3 and FileAccess.file_exists("user://phone/wallpaper.png"):
		wallpaper_view.texture=ImageTexture.create_from_image(Image.load_from_file("user://phone/wallpaper.png")); return
	var palettes=[[Color("133955"),Color("247f8f"),Color("7ac9bb")],[Color("211a42"),Color("794b94"),Color("d88cab")],[Color("343c65"),Color("bf7566"),Color("e4bb89")]]
	var colors=palettes[mini(wallpaper,2)]; var img=Image.create(80,144,false,Image.FORMAT_RGB8)
	for y in 144:
		for x in 80:
			var wave=sin(x*.035+y*.016)*.16
			var t=clampf(y/143.0+wave,0,1)
			img.set_pixel(x,y,colors[0].lerp(colors[1],t).lerp(colors[2],pow(maxf(0,t-.55)*2.2,2)*.55))
	wallpaper_view.texture=ImageTexture.create_from_image(img)

func field(page: VBoxContainer,caption: String) -> void:
	phone.label(page,caption,15,Color("e0e9ef"))

func build_settings(page: VBoxContainer) -> void:
	field(page,"Модель телефона")
	var models=OptionButton.new(); models.name="PhoneModel"; page.add_child(models)
	models.add_item("iPhone"); models.add_item("Samsung"); models.select(0 if model=="iphone" else 1)
	models.item_selected.connect(func(i): model="iphone" if i==0 else "samsung"; apply_style(); save())
	field(page,"Обои")
	var wallpapers=OptionButton.new(); wallpapers.name="PhoneWallpaper"; page.add_child(wallpapers)
	for title in ["Ocean","Violet","Sunset","Custom"]: wallpapers.add_item(title)
	wallpapers.select(wallpaper); wallpapers.item_selected.connect(func(i): wallpaper=i; make_wallpaper(); save())
	phone.button(page,"Свои обои…").pressed.connect(func(): choose_file("wallpaper"))
	field(page,"Язык игры")
	var languages=OptionButton.new(); languages.name="PhoneLanguage"; page.add_child(languages)
	FfcLocale.bind_picker(languages)
	field(page,"Яркость")
	var light=HSlider.new(); light.min_value=.4; light.max_value=1; light.step=.05; light.value=brightness; page.add_child(light)
	light.value_changed.connect(func(value): brightness=value; phone.main.modulate=Color(value,value,value))
	light.drag_ended.connect(func(_changed): save())
	var saving=CheckButton.new(); saving.text="Энергосбережение"; saving.button_pressed=saver; page.add_child(saving)
	saving.toggled.connect(func(on): saver=on; save())

func build_music(page: VBoxContainer) -> void:
	music_ui=preload("res://game_phone_music_ui.gd").new(); add_child(music_ui); music_ui.install(self,page)

func update_tracks() -> void:
	tracks.clear()
	for entry in playlist: tracks.add_item(entry.title)
	if music_ui!=null: music_ui.refresh()

func stream_at(path: String) -> AudioStream:
	match path.get_extension().to_lower():
		"mp3": return AudioStreamMP3.load_from_file(path)
		"ogg": return AudioStreamOggVorbis.load_from_file(path)
		"wav": return AudioStreamWAV.load_from_file(path)
	return null

func play_track() -> void:
	if playlist.is_empty(): return
	selected_track=clampi(selected_track,0,playlist.size()-1)
	var entry: Dictionary=playlist[selected_track]; var stream=stream_at(entry.path)
	if stream==null: notify("Не удалось прочитать аудиофайл"); return
	player.stream=stream; player.stream_paused=false; player.play(); tracks.select(selected_track); track_title.text=entry.title
	music_ui.refresh()

func next_track(automatic: bool = false) -> void:
	if playlist.is_empty(): return
	if automatic and music_ui.repeated: play_track(); return
	selected_track=(selected_track+1+(randi_range(0,playlist.size()-2) if music_ui.shuffled and playlist.size()>1 else 0))%playlist.size()
	play_track()

func choose_file(kind: String) -> void:
	if picker!=null: picker.queue_free()
	import_kind=kind; picker=FileDialog.new(); picker.access=FileDialog.ACCESS_FILESYSTEM
	picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE; picker.use_native_dialog=true
	picker.filters=PackedStringArray(["*.mp3,*.ogg,*.wav;Audio"]) if kind=="music" else PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp;Images"])
	phone.add_child(picker); picker.file_selected.connect(import_file); picker.popup_centered(Vector2i(760,500))

func import_file(path: String) -> bool:
	var source=FileAccess.open(path,FileAccess.READ)
	if source==null or source.get_length()>32*1024*1024: notify("Файл недоступен или больше 32 МБ"); return false
	var bytes=source.get_buffer(source.get_length()); source.close()
	if import_kind=="wallpaper":
		var img=Image.new(); var error=img.load_png_from_buffer(bytes)
		if error!=OK: error=img.load_jpg_from_buffer(bytes)
		if error!=OK: error=img.load_webp_from_buffer(bytes)
		if error!=OK or img.is_empty(): notify("Не удалось открыть изображение"); return false
		if img.get_width()>720 or img.get_height()>1280: img.resize(720,1280,Image.INTERPOLATE_BILINEAR)
		if img.save_png("user://phone/wallpaper.png")!=OK: return false
		wallpaper=3; phone.find_child("PhoneWallpaper",true,false).select(3)
		make_wallpaper(); save(); notify("Обои изменены"); return true
	if playlist.size()>=30: notify("В плейлисте уже 30 треков"); return false
	var extension=path.get_extension().to_lower()
	if bytes.slice(0,4).get_string_from_ascii()=="RIFF": extension="wav"
	elif bytes.slice(0,4).get_string_from_ascii()=="OggS": extension="ogg"
	if extension not in ["mp3","ogg","wav"]: extension="mp3"
	var target=MUSIC_DIR+"/"+str(Time.get_ticks_usec())+"."+extension
	var file=FileAccess.open(target,FileAccess.WRITE)
	if file==null: return false
	file.store_buffer(bytes); file.close()
	if stream_at(target)==null: DirAccess.remove_absolute(target); notify("Нужен MP3, OGG или WAV"); return false
	playlist.append({"title":path.get_file().left(80),"path":target}); update_tracks(); save(); notify("Музыка добавлена"); return true

func build_photos(page: VBoxContainer) -> void:
	photos_ui=preload("res://game_phone_gallery.gd").new(); add_child(photos_ui); photos_ui.install(self,page)

func refresh_photos() -> void:
	photos_ui.refresh()

func build_camera(page: VBoxContainer) -> void:
	camera_view=SubViewport.new(); camera_view.size=Vector2i(240,320); camera_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(camera_view); camera=Camera3D.new(); camera_view.add_child(camera); camera.current=true; camera.fov=65
	camera_ui=preload("res://game_phone_camera_ui.gd").new(); add_child(camera_ui); camera_ui.install(self,page)
	camera_preview.gui_input.connect(func(event):
		if event is InputEventScreenDrag: camera_offset+=event.relative*.005; update_camera()
		elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): camera_offset+=event.relative*.005; update_camera())

func world() -> Node3D:
	return get_tree().current_scene as Node3D

func update_camera(render: bool = true) -> void:
	var city=world()
	if city==null or city.get("camera")==null: return
	camera_view.world_3d=city.get_world_3d()
	camera.global_transform=city.camera.global_transform
	camera.rotation.y-=camera_offset.x; camera.rotation.x=clampf(camera.rotation.x-camera_offset.y,-1.3,1.3)
	if city.get("player")!=null: camera.global_position=city.player.global_position+Vector3.UP*1.65-camera.global_basis.z*.65
	camera.fov=65.0/camera_ui.zoom
	if camera_ui.front and city.get("player")!=null:
		camera.global_position=city.player.global_position+Vector3.UP*1.65-city.camera.global_basis.z*1.1
		camera.look_at(city.player.global_position+Vector3.UP*1.55)
	camera.far=minf(city.camera.far,420)
	if render: camera_view.render_target_update_mode=SubViewport.UPDATE_ONCE

func take_photo() -> void:
	if photo_busy or phone.current_page!="camera" or DisplayServer.get_name()=="headless": return
	photo_busy=true; update_camera()
	await RenderingServer.frame_post_draw
	var image=camera_view.get_texture().get_image()
	if image!=null and not image.is_empty():
		camera_ui.set_thumbnail(image)
		var path=PHOTO_DIR+"/"+Time.get_datetime_string_from_system().replace(":","-").replace("T","_")+"_"+str(Time.get_ticks_msec())+".png"
		var saved=image.save_png(path)==OK
		if saved:get_node("/root/FfcAwards").photo(world(),camera_ui.front)
		notify("Фото сохранено" if saved else "Не удалось сохранить фото")
	photo_busy=false

func on_page(id: String) -> void:
	camera_cursor = false
	sync_camera_mouse.call_deferred()
	wallpaper_view.visible = id not in ["camera","photos","music"]
	if music_ui!=null: music_ui.refresh()
	if video!=null:
		if id!="camera": video.finish()
		if id!="photos": video.stop_playback()
	if camera_stick_layer!=null:
		camera_stick.axis=Vector2.ZERO
		camera_stick_layer.visible=walk_camera() and (OS.has_feature("android") or world().get("touch_controls")!=null)
	if id not in ["home","recent"]:
		recent.erase(id); recent.push_front(id)
		if recent.size()>6: recent.pop_back()
	localize(phone.pages[id]); phone.page_title.text=text(phone.PAGE_NAMES.get(id,id))
	if id=="contacts": get_node("PhoneCalls").refresh()
	if id=="photos": refresh_photos()
	if id=="camera" and open: update_camera(); camera_ui.update_controls()
	else: camera_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	timer.wait_time=(.5 if saver else .2) if id=="camera" else 1.0
	if open: timer.start()

func show_recent() -> void:
	var page: VBoxContainer=phone.pages.get("recent")
	if page==null: page=phone.add_page(phone.pages.home.get_parent(),"recent")
	for child in page.get_children(): page.remove_child(child); child.queue_free()
	for id in recent:
		var b=phone.button(page,text(phone.PAGE_NAMES.get(id,id)))
		b.pressed.connect(phone.show_page.bind(id))
	phone.show_page("recent"); phone.page_title.text="Недавние" if language=="ru" else ("Recents" if language=="en" else "Oxirgilar")

func set_open(value: bool) -> void:
	if open==value: return
	open=value
	if music_ui!=null: music_ui.refresh()
	camera_cursor = false
	sync_camera_mouse.call_deferred()
	if open: changed_at=Time.get_ticks_msec(); timer.start(); tick()
	else:
		video.finish(); video.stop_playback(); camera_stick_layer.hide(); camera_stick.axis=Vector2.ZERO
		timer.stop(); camera_view.render_target_update_mode=SubViewport.UPDATE_DISABLED; save()

func tick() -> void:
	if phone.current_page=="camera" and (video==null or video.file==null): update_camera()

func notify(value: String) -> void:
	value=text(value)
	message.text=value
	var city=world()
	if city!=null and city.has_method("show_notice"): city.show_notice(value)

func advance_battery(seconds: float,charging: bool) -> void:
	battery=clampf(battery+seconds*(.4 if charging else (-.006 if saver else -.012)),0,100)
	if phone.battery_status.level!=roundi(battery) or phone.battery_status.charging!=charging:
		phone.battery_status.level=roundi(battery); phone.battery_status.charging=charging; phone.battery_status.queue_redraw()

func camera_active() -> bool:
	return open and phone.is_visible_in_tree() and phone.current_page=="camera"

func walk_camera() -> bool:
	var city=world()
	return camera_active() and city!=null and city.get("player")!=null and city.player.active and city.get("active_car")==null

func sync_camera_mouse() -> void:
	var city = world()
	var desktop: bool = city!=null and not OS.has_feature("android") and "--touch-preview" not in OS.get_cmdline_user_args()
	var previous := camera_mouse
	camera_mouse = camera_active() and desktop and not camera_cursor
	set_process(camera_mouse)
	if camera_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		if not previous: camera_offset = Vector2.ZERO; camera_dirty = true
	elif previous and open: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	if not camera_active(): return
	if event is InputEventKey and event.physical_keycode==KEY_ALT:
		camera_cursor = event.pressed; sync_camera_mouse(); get_viewport().set_input_as_handled(); return
	if not camera_mouse: return
	if event is InputEventMouseMotion:
		var city = world()
		var sensitivity: float = .0033*preload("res://game_session.gd").camera_sensitivity/100.0
		if city.get("yaw")!=null and city.get("pitch")!=null:
			city.yaw -= event.relative.x*sensitivity
			if city.scene_file_path.contains("fergana_osm"):
				city.pitch = clampf(city.pitch+event.relative.y*sensitivity,-.22,.91)
			else: city.pitch = clampf(city.pitch-event.relative.y*sensitivity,-1.2,1.2)
		else: camera_offset += event.relative*sensitivity
		camera_dirty = true; get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT and event.pressed: camera_ui.shoot()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_ESCAPE:
			phone.close_requested.emit(); get_viewport().set_input_as_handled()
		elif event.physical_keycode==KEY_V:
			if camera_ui.video_mode: camera_ui.photo_mode.pressed.emit()
			else: camera_ui.clip_mode.pressed.emit()
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not camera_active(): sync_camera_mouse(); return
	camera_refresh += delta
	var city = world()
	var moved: bool = city!=null and city.get("player")!=null and city.player.global_position.distance_squared_to(camera_last_position)>.0001
	if camera_refresh>=1.0/30.0 and (camera_dirty or moved):
		camera_refresh = 0; camera_dirty = false
		if city.get("player")!=null: camera_last_position = city.player.global_position
		update_camera(not (video!=null and video.file!=null))

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		camera_mouse = false; camera_cursor = true; set_process(false)
	elif what==NOTIFICATION_APPLICATION_FOCUS_IN and camera_active():
		camera_cursor = false; sync_camera_mouse.call_deferred()
