extends Node
var device: Node
var art: Control
var play_button: Button
var favorite: Button
var progress: HSlider
var current_time: Label
var duration: Label
var timer: Timer
var library: VBoxContainer
var playing_view: VBoxContainer
var shuffled := false
var repeated := false
var seeking := false

func install(owner_device: Node,page: VBoxContainer) -> void:
	device = owner_device
	var panel := PanelContainer.new(); var style := StyleBoxFlat.new(); style.bg_color = Color("171b22"); style.content_margin_left = 12; style.content_margin_right = 12; style.content_margin_top = 12; style.content_margin_bottom = 12; style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel",style); page.add_child(panel)
	var body := VBoxContainer.new(); body.add_theme_constant_override("separation",8); panel.add_child(body)
	var header := HBoxContainer.new(); body.add_child(header)
	var caption = device.phone.label(header,"СЕЙЧАС ИГРАЕТ",12,Color("b5bdc7")); caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var add = device.phone.button(header,"＋"); add.custom_minimum_size = Vector2(32,28); add.tooltip_text = "Добавить музыку"; add.pressed.connect(func(): device.choose_file("music"))
	var list_button = device.phone.button(header,"☰"); list_button.custom_minimum_size = Vector2(32,28); list_button.tooltip_text = "Медиатека"
	playing_view = VBoxContainer.new(); playing_view.add_theme_constant_override("separation",8); body.add_child(playing_view)
	var center := CenterContainer.new(); playing_view.add_child(center)
	art = preload("res://game_phone_music_art.gd").new(); art.custom_minimum_size = Vector2(220,220); center.add_child(art)
	var row := HBoxContainer.new(); playing_view.add_child(row)
	device.track_title = device.phone.label(row,"Твоя музыка",18,Color.WHITE); device.track_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	device.track_title.custom_minimum_size.x = 0; device.track_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	favorite = icon(row,"heart",36); favorite.tooltip_text = "В избранное"
	favorite.pressed.connect(func():
		if device.selected_track<0 or device.playlist.is_empty(): return
		var entry: Dictionary = device.playlist[device.selected_track]; entry["favorite"] = not entry.get("favorite",false); device.save(); refresh())
	device.phone.label(playing_view,"Локальная музыка · MP3 / OGG / WAV",12,Color("a0aab6"))
	progress = HSlider.new(); progress.custom_minimum_size.y = 20; progress.step = .1; playing_view.add_child(progress)
	progress.drag_started.connect(func(): seeking = true)
	progress.drag_ended.connect(func(_changed):
		if device.player.stream!=null: device.player.seek(progress.value)
		seeking = false; refresh())
	var times := HBoxContainer.new(); playing_view.add_child(times)
	current_time = device.phone.label(times,"0:00",11,Color("b5bdc7")); current_time.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	duration = device.phone.label(times,"0:00",11,Color("b5bdc7"))
	current_time.autowrap_mode = TextServer.AUTOWRAP_OFF; duration.autowrap_mode = TextServer.AUTOWRAP_OFF
	current_time.custom_minimum_size.x = 44; duration.custom_minimum_size.x = 44; duration.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var controls := HBoxContainer.new(); controls.alignment = BoxContainer.ALIGNMENT_CENTER; controls.add_theme_constant_override("separation",6); playing_view.add_child(controls)
	var shuffle = icon(controls,"shuffle",38); shuffle.pressed.connect(func(): shuffled = not shuffled; shuffle.lit = shuffled; shuffle.queue_redraw())
	icon(controls,"previous",40).pressed.connect(func():
		if device.player.get_playback_position()>3: device.player.seek(0)
		elif not device.playlist.is_empty(): device.selected_track = posmod(device.selected_track-1,device.playlist.size()); device.play_track())
	play_button = icon(controls,"play",60); play_button.custom_minimum_size.y = 50; play_button.name = "MusicPlayPause"; play_button.pressed.connect(toggle_play)
	icon(controls,"next",40).pressed.connect(func(): device.next_track())
	var repeat = icon(controls,"repeat",38); repeat.pressed.connect(func(): repeated = not repeated; repeat.lit = repeated; repeat.queue_redraw())
	var volume := HSlider.new(); volume.min_value = 0; volume.max_value = 1; volume.step = .02; volume.value = device.music_volume
	volume.tooltip_text = "Громкость"; playing_view.add_child(volume)
	device.player.volume_db = linear_to_db(maxf(.001,device.music_volume))
	volume.value_changed.connect(func(value): device.music_volume = value; device.player.volume_db = linear_to_db(maxf(.001,value)))
	volume.drag_ended.connect(func(_changed): device.save())
	library = VBoxContainer.new(); body.add_child(library); library.hide()
	device.phone.label(library,"Медиатека",21,Color.WHITE)
	device.tracks = ItemList.new(); device.tracks.custom_minimum_size.y = 300; library.add_child(device.tracks)
	device.tracks.item_selected.connect(func(i): device.selected_track = i; device.play_track(); library.hide(); playing_view.show())
	device.phone.button(library,"Добавить музыку…").pressed.connect(func(): device.choose_file("music"))
	list_button.pressed.connect(func(): library.visible = not library.visible; playing_view.visible = not library.visible)
	timer = Timer.new(); timer.wait_time = .5; add_child(timer); timer.timeout.connect(refresh)
	page.visibility_changed.connect(refresh); refresh()

func icon(parent: Node,role: String,width: float) -> Button:
	var button = preload("res://game_phone_media_button.gd").new(); button.glyph = role; button.custom_minimum_size = Vector2(width,36); parent.add_child(button); return button

func toggle_play() -> void:
	if device.player.playing: device.player.stream_paused = not device.player.stream_paused
	else: device.play_track()
	refresh()

func stamp(seconds: float) -> String:
	var t := maxi(0,int(seconds)); return "%d:%02d" % [t/60,t%60]

func refresh() -> void:
	if timer==null: return
	var active: bool = device.player.playing and not device.player.stream_paused
	if device.phone.current_page=="music" and device.phone.is_visible_in_tree() and active: timer.start()
	else: timer.stop()
	play_button.glyph = "pause" if active else "play"; play_button.queue_redraw()
	var length: float = device.player.stream.get_length() if device.player.stream!=null else 0
	progress.max_value = maxf(1,length); progress.editable = length>0
	if not seeking: progress.value = device.player.get_playback_position()
	current_time.text = stamp(progress.value); duration.text = stamp(length)
	if device.selected_track>=0 and device.selected_track<device.playlist.size():
		device.track_title.text = device.playlist[device.selected_track].title
		favorite.lit = device.playlist[device.selected_track].get("favorite",false)
	else: device.track_title.text = "Добавь любимые треки"; favorite.lit = false
	favorite.queue_redraw()
	if art.track!=device.selected_track: art.track = device.selected_track; art.queue_redraw()
