extends Node3D

const Pose = preload("res://game_story_pose.gd")
const Data = preload("res://game_story_data.gd")
const Settings = preload("res://game_settings.gd")
signal chosen(option:int)
var decision=""
var choosing=false
var archive=0
var handset_rest=Vector3(.014,-.074,.023)
var focus_actor:Node3D
var world: Node3D
var running = false
var lines: Array = []
var cast: Array = []
var line_index = 0
var elapsed = 0.0
var duration = 0.0
var finished: Callable
var camera: Camera3D
var overlay: CanvasLayer
var frame: Control
var speaker: Label
var dialogue: Label
var chapter: Label
var next_button: Button
var skip_button: Button
var paper: MeshInstance3D
var focus = Vector3.ZERO
var start_camera = Vector3.ZERO
var finish_camera = Vector3.ZERO
var previous_mouse = Input.MOUSE_MODE_CAPTURED
var previous_slot = -1
var previous_phone = false
var voice = preload("res://game_story_voice.gd").new()
var played = 0
var hud_was_visible = true
var touch_was_visible = false

func install(game: Node3D) -> void:
	world = game
	voice.name = "DialogueVoice"
	add_child(voice)
	camera = Camera3D.new()
	camera.name = "StoryCamera"
	camera.fov = 53
	camera.near = .10
	camera.far = world.camera.far
	add_child(camera)
	overlay = CanvasLayer.new()
	overlay.layer = 24
	add_child(overlay)
	frame = Control.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(frame)
	for bottom in [false,true]:
		var bar = ColorRect.new()
		bar.color = Color(0,0,0,.92)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
		bar.offset_top = -48 if bottom else 0
		bar.offset_bottom = 0 if bottom else 48
	chapter = Label.new()
	chapter.position = Vector2(24,12)
	chapter.add_theme_font_size_override("font_size",18)
	chapter.modulate = Color("f6cf8c")
	frame.add_child(chapter)
	var box = PanelContainer.new()
	frame.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_left = 38
	box.offset_right = -38
	box.offset_top = -222
	box.offset_bottom = -55
	box.add_theme_stylebox_override("panel",Settings.panel())
	var stack = VBoxContainer.new()
	box.add_child(stack)
	speaker = Settings.title(stack,"",17,Color("ffce82"))
	dialogue = Settings.title(stack,"",20,Color("eef3f0"))
	dialogue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row = HBoxContainer.new()
	stack.add_child(row)
	next_button = Settings.button(row,"Далее  ·  F / Пробел")
	next_button.name = "StoryNext"
	next_button.pressed.connect(func():
		if choosing:choose(0)
		else:next_line())
	skip_button = Settings.button(row,"Пропустить сцену  ·  Esc")
	skip_button.name = "StorySkip"
	skip_button.pressed.connect(func():
		if choosing:choose(1)
		else:finish())
	paper = MeshInstance3D.new()
	var mesh = BoxMesh.new()
	mesh.size = Vector3(.235,.012,.16)
	paper.mesh = mesh
	var material = StandardMaterial3D.new()
	material.albedo_color = Color("e7d5aa")
	material.roughness = .9
	paper.material_override = material
	add_child(paper)
	paper.hide()
	frame.hide()

func start(title: String,script: Array,actors: Array,on_finished: Callable) -> void:
	if running: return
	lines = script
	cast = actors
	finished = on_finished
	line_index = 0
	running = true
	played += 1
	previous_mouse = Input.mouse_mode
	previous_slot = world.weapons.selected
	previous_phone = world.player.phone_in_use
	if world.player.handset!=null:handset_rest=world.player.handset.position
	hud_was_visible = world.hud.visible
	world.hud.hide()
	world.family.label.get_parent().hide()
	var touch: Control = world.get("touch_controls")
	if touch!=null:
		touch_was_visible = touch.visible
		touch.cancel_gestures()
		touch.hide()
	world.player.avatar.show()
	world.weapons.release_trigger()
	world.weapons.select_slot(-1)
	world.player.velocity = Vector3.ZERO
	chapter.text = tr(Data.TITLE).to_upper()+"   /   "+tr(title).to_upper()
	reset_buttons()
	frame.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	camera.make_current()
	begin_line()

func begin_line() -> void:
	elapsed=0
	var line:Array=lines[line_index]
	var mode:String=line[2]
	var name_raw=display_name(line[0])
	speaker.text=tr(line[3])+"  ·  "+world.family.other_name() if line.size()>3 else tr(name_raw)
	dialogue.text=tr(line[1])
	duration=clampf(1.75+dialogue.text.length()*.047,3.4,8.6)
	if mode=="epilogue":duration=10.0
	duration=maxf(duration,voice.say(line,world.family)+.38)
	focus_actor=world.player
	if mode!="call":
		for actor in cast:
			if name_raw==actor.role:
				focus_actor=actor
				break
	var other=world.player
	if focus_actor==world.player and not cast.is_empty():other=cast[0]
	var at:Vector3=focus_actor.global_position
	var facing:Vector3=(other.global_position-at)*Vector3(1,0,1)
	if facing.length_squared()<.05:facing=focus_actor.avatar.global_basis.z
	facing=facing.normalized()
	# Keep the two reverse angles on the same side of the conversation.
	var side=facing.cross(Vector3.UP)*(1 if focus_actor==world.player else -1)
	var wide=mode in ["give","receive","help"] or (line_index==0 and not cast.is_empty())
	var height=1.20 if mode in ["help","injured"] else (1.43 if wide else 1.58)
	focus=at+Vector3.UP*height
	if wide and at.distance_to(other.global_position)<2.6:
		focus=focus.lerp(other.global_position+Vector3.UP*height,.43)
		start_camera=focus+side*2.85+facing*.65+Vector3.UP*.22
	else:
		start_camera=focus+facing*1.67+side*1.06+Vector3.UP*.05
	if mode=="epilogue":
		start_camera=focus+side*4.8+Vector3.UP*1.4
	# Move the eyes above the lower third occupied by the subtitles.
	focus.y-=.19 if wide else .13
	camera.fov=49 if wide else 41
	finish_camera=start_camera.lerp(focus,.115)+side*.13-Vector3.UP*.055
	next_button.disabled=true
	paper.hide()
	update_camera(0.)

func update_camera(t:float):
	var ideal=start_camera.lerp(finish_camera,smoothstep(0,1,t))
	var obstruction:Dictionary=world.ray(focus,ideal)
	if not obstruction.is_empty():
		var distance=focus.distance_to(obstruction.position)
		if distance<1.05:
			var alternative=focus-(ideal-focus)*.8+Vector3.UP*.4
			if world.ray(focus,alternative).is_empty():ideal=alternative
			else:ideal=focus.move_toward(ideal,maxf(.48,distance-.16))
		else:ideal=focus.move_toward(ideal,distance-.16)
	camera.global_position=ideal
	camera.look_at(focus)

func advance(delta:float)->void:
	if not running:return
	elapsed+=delta
	var line:Array=lines[line_index]
	var mode:String=line[2]
	if choosing:mode="call" if decision=="file" else "watch"
	var mode_player=mode if focus_actor==world.player else "watch"
	if mode=="give":mode_player="receive"
	if mode=="receive":mode_player="give"
	if mode=="call":mode_player="call"
	world.player.move_player(delta,Vector3.ZERO,false,false)
	world.player.phone_in_use=mode=="call"
	world.player.update_handset(delta)
	if world.player.handset!=null:
		# The imported wrist points toward the fingers along positive Y.
		world.player.handset.position=Vector3(.014,.09,.025) if mode=="call" else handset_rest
	var listener=cast[0] if not cast.is_empty() else null
	if focus_actor!=world.player:listener=focus_actor
	if listener!=null and mode!="call":
		turn(world.player,listener,delta)
	var pose_time=elapsed
	if mode=="call" and (choosing or line_index>0 and lines[line_index-1][2]=="call" or (line_index==0 and lines.size()==1)):pose_time+=.85
	Pose.apply(world.player.avatar,mode_player,pose_time)
	for actor in cast:
		if not is_instance_valid(actor):continue
		turn(actor,world.player if actor==focus_actor else focus_actor,delta)
		var act=mode if actor==focus_actor else "watch"
		if mode=="help":
			actor.act(delta,"watch",elapsed)
			Pose.apply(actor.avatar,"injured",elapsed,1.0-smoothstep(.45,2.75,elapsed))
		else:actor.act(delta,act,elapsed)
	var transfer=mode in ["give","receive"] and listener!=null
	paper.visible=transfer or (mode=="read" and line_index>0 and lines[line_index-1][2] in ["give","receive"])
	if paper.visible:
		var hand=focus_actor.avatar.right_hand
		if transfer:
			var other=listener.avatar.right_hand
			var player_hand=world.player.avatar.right_hand
			var from=other if mode=="give" else player_hand
			var to=player_hand if mode=="give" else other
			var t=smoothstep(.83,1.22,elapsed)
			paper.global_position=from.global_position.lerp(to.global_position,t)+Vector3.UP*(.04+.04*sin(t*PI))
			# Cut away instead of floating a document across a street.
			if from.global_position.distance_to(to.global_position)>.85:
				paper.global_position=(from if t<.5 else to).global_position+Vector3.UP*.03
				paper.visible=t==0 or t==1
		else:paper.global_position=hand.global_position+Vector3.UP*.04
		paper.rotation=Vector3(.22 if transfer else .77,world.player.avatar.rotation.y,.06)
	if choosing:return
	update_camera(elapsed/duration)
	next_button.disabled=elapsed<.65
	if elapsed>=duration and not voice.playing:next_line()

func turn(person,other,delta):
	var v=other.global_position-person.global_position
	if v.length_squared()>.12:
		var pivot=person.avatar
		pivot.rotation.y=lerp_angle(pivot.rotation.y,atan2(v.x,v.z),1-exp(-delta*7))

func next_line()->void:
	if not running or choosing or elapsed<.65:return
	if line_index+1>=lines.size():finish()
	else:
		line_index+=1
		begin_line()

func prompt():
	voice.silence()
	choosing=true
	elapsed=0.
	paper.hide()
	var evidence=decision=="file"
	speaker.text=tr("Дело № 17")
	dialogue.text=tr("В журнале — приказ запереть выход. В табеле — имена работниц. Что забрать?" if evidence else "Если печатаем сейчас, имя отца выйдет в газете до его показаний. Как поступим?")
	next_button.text="1   "+tr("Журнал охраны" if evidence else "Сегодня ночью")
	skip_button.text="2   "+tr("Табель смены" if evidence else "После показаний отца")
	next_button.disabled=false

func choose(option:int):
	if not choosing or elapsed<.25:return
	choosing=false
	var evidence=decision=="file"
	decision=""
	chosen.emit(option)
	lines=Data.lines(2,"log" if option==0 else "list") if evidence else Data.lines(3,"now" if option==0 else "wait").duplicate(true)
	if not evidence:
		lines[1].append("Наутро")
		lines.append(["Две недели спустя",Data.OUTCOMES[archive*2+option],"epilogue"])
	line_index=0
	reset_buttons()
	begin_line()

func reset_buttons():
	next_button.text=tr("Далее  ·  F / Пробел")
	skip_button.text=tr("Пропустить сцену  ·  Esc")

func handle_key(code:Key)->bool:
	if not running:return false
	if choosing:
		if code in [KEY_1,KEY_KP_1]:choose(0)
		elif code in [KEY_2,KEY_KP_2]:choose(1)
	elif code==KEY_ESCAPE:finish()
	elif code in [KEY_F,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:next_line()
	return true

func finish() -> void:
	if not running: return
	if choosing:return
	if decision!="":
		prompt()
		return
	voice.silence()
	running = false
	frame.hide()
	paper.hide()
	world.player.heading=world.player.avatar.rotation.y
	world.player.phone_in_use = previous_phone
	if world.player.handset!=null:
		world.player.handset.position=handset_rest
		world.player.handset.visible=previous_phone
	world.hud.visible = hud_was_visible
	world.family.label.get_parent().show()
	var touch: Control = world.get("touch_controls")
	if touch!=null:
		touch.cancel_gestures()
		touch.visible = touch_was_visible
	world.camera.make_current()
	world.weapons.select_slot(previous_slot)
	Input.mouse_mode = previous_mouse
	for actor in cast:
		if is_instance_valid(actor): actor.pose_mode = "talk"
	cast=[]
	focus_actor=null
	var callback = finished
	finished = Callable()
	if callback.is_valid(): callback.call()

func cancel() -> void:
	decision=""
	choosing=false
	finished = Callable()
	finish()

func display_name(value: String) -> String:
	return value.replace("Игрок",world.family.active_name()).replace("Семья",world.family.other_name())
