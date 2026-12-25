extends Node

# Small MJPEG AVI clips: portable runtime writer, no external encoder/plugin.
const FPS = 6
const WIDTH = 240
const HEIGHT = 320
const MAX_FRAMES = FPS*20
const DIRECTORY = "user://phone/videos"
var device: Node
var file: FileAccess
var frames: Array[Vector2i] = []
var path := ""
var movie_start := 0
var movie_size_at := 0
var total_at := 0
var length_at := 0
var busy := false
var record_button: Button
var play_button: Button
var playback: FileAccess
var playback_frames: Array[Vector2i] = []
var playback_index := 0
var image_texture: ImageTexture
var timer: Timer

func install(owner_device: Node,page: VBoxContainer,gallery: VBoxContainer) -> void:
	device = owner_device; DirAccess.make_dir_recursive_absolute(DIRECTORY)
	record_button = device.phone.button(page,"● Записать видео")
	record_button.name = "RecordPhoneVideo"; record_button.pressed.connect(toggle_record); record_button.hide()
	device.phone.label(page,"Видео: до 20 с · без звука",12,Color("a9c4c9")).hide()
	play_button = device.phone.button(gallery,"▶ Смотреть видео"); play_button.name = "PlayPhoneVideo"
	play_button.pressed.connect(func():
		if playback!=null and not timer.is_stopped(): stop_playback()
		elif not path.is_empty(): play(path))
	play_button.hide()
	timer = Timer.new(); timer.wait_time = 1.0/FPS; add_child(timer); timer.timeout.connect(step)

func four(value: String) -> void: file.store_buffer(value.to_ascii_buffer())

func patch(at: int,value: int) -> void:
	var previous := file.get_position(); file.seek(at); file.store_32(value); file.seek(previous)

func toggle_record() -> void:
	if file!=null: finish(); return
	if DisplayServer.get_name()=="headless" or not device.walk_camera(): return
	stop_playback(); frames.clear()
	path = DIRECTORY+"/"+Time.get_datetime_string_from_system().replace(":","-").replace("T","_")+"_"+str(Time.get_ticks_msec())+".avi"
	file = FileAccess.open(path,FileAccess.WRITE)
	if file==null: device.notify("Не удалось начать запись"); return
	write_header(); record_button.text = "■ Остановить · 0 / 20 с"; timer.start(); device.camera_ui.update_controls()

func write_header() -> void:
	four("RIFF"); file.store_32(0); four("AVI "); four("LIST"); var header_at := file.get_position(); file.store_32(0); four("hdrl")
	four("avih"); file.store_32(56)
	for value in [1000000/FPS,500000,0,16]: file.store_32(int(value))
	total_at = file.get_position(); file.store_32(0)
	for value in [0,1,WIDTH*HEIGHT*3,WIDTH,HEIGHT,0,0,0,0]: file.store_32(value)
	four("LIST"); var stream_at := file.get_position(); file.store_32(0); four("strl")
	four("strh"); file.store_32(56); four("vids"); four("MJPG"); file.store_32(0); file.store_16(0); file.store_16(0)
	for value in [0,1,FPS,0]: file.store_32(value)
	length_at = file.get_position(); file.store_32(0)
	for value in [WIDTH*HEIGHT*3,0xffffffff,0]: file.store_32(value)
	for value in [0,0,WIDTH,HEIGHT]: file.store_16(value)
	four("strf"); file.store_32(40); file.store_32(40); file.store_32(WIDTH); file.store_32(HEIGHT); file.store_16(1); file.store_16(24); four("MJPG")
	for value in [WIDTH*HEIGHT*3,0,0,0,0]: file.store_32(value)
	patch(stream_at,file.get_position()-stream_at-4); patch(header_at,file.get_position()-header_at-4)
	four("LIST"); movie_size_at = file.get_position(); file.store_32(0); four("movi"); movie_start = file.get_position()-4

func append_frame(image: Image) -> void:
	if file==null or image==null or image.is_empty(): return
	if image.get_size()!=Vector2i(WIDTH,HEIGHT): image.resize(WIDTH,HEIGHT)
	var bytes := image.save_jpg_to_buffer(.68)
	frames.append(Vector2i(file.get_position()-movie_start,bytes.size()))
	if frames.size()==1: device.camera_ui.set_thumbnail(image)
	four("00dc"); file.store_32(bytes.size()); file.store_buffer(bytes)
	if bytes.size()%2: file.store_8(0)

func finish() -> void:
	if file==null: return
	patch(movie_size_at,file.get_position()-movie_size_at-4)
	four("idx1"); file.store_32(frames.size()*16)
	for frame in frames:
		four("00dc"); file.store_32(16); file.store_32(frame.x); file.store_32(frame.y)
	patch(total_at,frames.size()); patch(length_at,frames.size()); patch(4,file.get_position()-8)
	var error := file.get_error(); file.close(); file = null; timer.stop()
	record_button.text = "● Записать видео"
	device.camera_ui.update_controls()
	device.notify("Видео сохранено" if error==OK else "Не удалось сохранить видео")

func step() -> void:
	if playback!=null:
		if not device.open or device.phone.current_page!="photos": stop_playback(); return
		show_frame(playback_index); playback_index = (playback_index+1)%playback_frames.size(); return
	if file==null or busy: return
	if not device.walk_camera() or frames.size()>=MAX_FRAMES or file.get_position()>12*1024*1024: finish(); return
	busy = true; device.update_camera()
	await RenderingServer.frame_post_draw
	if file!=null and device.open: append_frame(device.camera_view.get_texture().get_image())
	busy = false
	if file!=null:
		record_button.text = "■ Остановить · %d / 20 с" % ceili(float(frames.size())/FPS)
		device.camera_ui.update_controls()

func open_clip(target: String) -> bool:
	stop_playback(); path = target; playback = FileAccess.open(path,FileAccess.READ); playback_frames.clear()
	if playback==null: return false
	# Skip RIFF lists structurally, then stream JPEG chunks from the movi list.
	if playback.get_buffer(4).get_string_from_ascii()!="RIFF": stop_playback(); return false
	playback.seek(12)
	while playback.get_position()+12<playback.get_length():
		var id := playback.get_buffer(4).get_string_from_ascii(); var size := playback.get_32(); var end := playback.get_position()+size
		if id=="LIST" and playback.get_buffer(4).get_string_from_ascii()=="movi":
			while playback.get_position()+8<=end:
				var chunk := playback.get_buffer(4).get_string_from_ascii(); var count := playback.get_32()
				if count>1024*1024 or playback.get_position()+count>end: break
				if chunk=="00dc": playback_frames.append(Vector2i(playback.get_position(),count))
				playback.seek(playback.get_position()+count+count%2)
			break
		playback.seek(end+size%2)
	if playback_frames.is_empty(): stop_playback(); return false
	show_frame(0); play_button.show(); play_button.text = "▶ Смотреть видео"; return true

func play(target: String) -> void:
	if not open_clip(target): return
	playback_index = 0; play_button.text = "■ Остановить видео"; timer.start()

func show_frame(index: int) -> void:
	var frame := playback_frames[index]; playback.seek(frame.x)
	var image := Image.new()
	if image.load_jpg_from_buffer(playback.get_buffer(frame.y))!=OK: return
	if image_texture==null or image_texture.get_size()!=Vector2(image.get_size()): image_texture = ImageTexture.create_from_image(image)
	else: image_texture.update(image)
	device.photo_view.texture = image_texture

func stop_playback() -> void:
	if playback!=null: playback.close(); playback = null
	if timer!=null and file==null: timer.stop()
	if play_button!=null: play_button.text = "▶ Смотреть видео"

func _exit_tree() -> void:
	if file!=null: finish()
	stop_playback()
