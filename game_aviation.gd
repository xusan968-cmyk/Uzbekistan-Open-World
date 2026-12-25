extends Node3D

const Session = preload("res://game_session.gd")
const Resume = preload("res://game_resume.gd")
const Pilot = preload("res://game_pilot_aircraft.gd")
const Interceptor = preload("res://game_air_interceptor.gd")
const PRICE := 12000
var world: Node3D
var city := ""
var aircraft: Array[CharacterBody3D] = []
var piloted: CharacterBody3D
var owned: Array = []
var autopilot := false
var stolen := false
var hull := 100
var parachuting := false
var eject_elapsed := 0.0
var abandoned: CharacterBody3D
var interceptor: Node3D
var pursuit_delay := 0.0
var kiosk := Vector3.ZERO
var orbit := Vector3.ZERO
var chosen := 0
var held: Dictionary = {}
var hold_buttons: Dictionary = {}
var finger_buttons: Dictionary = {}
var ignore_mouse_until := -1
var ui: CanvasLayer
var controls: Control
var menu: PanelContainer
var info: Label
var buy_button: Button
var board_button: Button
var steal_button: Button
var prompt: Button
var flight_ui: Control
var status: Label
var auto_button: Button
var canopy: Node3D
var orbit_yaw := 0.0
var orbit_pitch := .20
var view_finger := -1
var refresh_in := 0.0
var mobile := false

static func mount(host: Node3D) -> Node3D:
	var controller = load("res://game_aviation.gd").new()
	controller.name = "Aviation"; host.add_child(controller); controller.install(host)
	return controller

func install(host: Node3D) -> void:
	world = host
	city = "moscow" if "moscow" in world.scene_file_path else ("shanghai" if "shanghai" in world.scene_file_path else "fergana")
	mobile = world.get("touch_controls")!=null
	var positions := PackedVector3Array()
	var heading := PI*.5
	if city=="moscow":
		aircraft.assign(world.terminal.light_airfield.aircraft)
		kiosk = world.terminal.LIGHT_CHECKPOINT+Vector3(0,0,4)
		orbit = world.terminal.LIGHT_RUNWAY
	elif city=="fergana":
		var a: Dictionary = world.data.airport
		kiosk = Vector3(a.entry[0],.15,a.entry[1])+Vector3(7,0,0)
		var path: Array = a.runway
		var start = Vector3(path[-1][0],.15,path[-1][1])
		var end = Vector3(path[0][0],.15,path[0][1])
		var forward = (end-start).normalized(); var side = forward.cross(Vector3.UP)
		heading = Basis.looking_at(forward).get_euler().y
		positions = PackedVector3Array([start+forward*35+side*8,start+forward*60-side*8])
		orbit = start.lerp(end,.3)
	else:
		var site = preload("res://destinations/shanghai_geography.gd").AIRPORT
		kiosk = preload("res://destinations/shanghai_geography.gd").AIRPORT_ENTRANCE+Vector3(19,0,9)
		positions = PackedVector3Array([site+Vector3(-160,.23,-130),site+Vector3(-140,.23,-150)])
		heading = -PI*.5; orbit = site+Vector3(0,0,-138)
	for i in positions.size():
		var plane = Pilot.new(); plane.name = "PrivateAircraft%d"%i
		add_child(plane); plane.install(Color("278b93") if i==0 else Color("b45f48"),i==0)
		plane.park(positions[i],heading); aircraft.append(plane)
	for plane in aircraft:
		for mesh in plane.find_children("*","MeshInstance3D",true,false):
			mesh.visibility_range_end=600; mesh.visibility_range_end_margin=40
	var save = ConfigFile.new()
	if save.load(Session.progress_path())==OK:
		var list: Variant = save.get_value("aviation",city+"_owned",[])
		if list is Array:
			for index in list:
				if index is int and index>=0 and index<aircraft.size() and index not in owned: owned.append(index)
	build_ui()
	var label = Label3D.new(); label.text = "АВИАЦЕНТР\nПокупка самолётов"
	label.position = kiosk+Vector3.UP*2.6; label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48; label.pixel_size = .012; label.visibility_range_end = 90
	add_child(label)

func button(parent: Node,text: String,action: Callable) -> Button:
	var result = Button.new(); result.text = text; result.custom_minimum_size = Vector2(130,48)
	var style = StyleBoxFlat.new(); style.bg_color = Color("183e50"); style.set_corner_radius_all(10)
	style.border_color = Color("6eafa9"); style.set_border_width_all(1); style.set_content_margin_all(10)
	result.add_theme_stylebox_override("normal",style)
	var pressed = style.duplicate(); pressed.bg_color = Color("327767")
	result.add_theme_stylebox_override("pressed",pressed); result.add_theme_stylebox_override("hover",pressed)
	result.add_theme_font_size_override("font_size",16)
	result.focus_mode = Control.FOCUS_NONE; parent.add_child(result); result.pressed.connect(action)
	return result

func build_ui() -> void:
	ui = CanvasLayer.new(); ui.layer = 16; add_child(ui)
	controls = Control.new(); controls.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(controls)
	prompt = button(controls,"✈  Авиацентр · E",open_menu)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.offset_left=-120; prompt.offset_right=120; prompt.offset_top=-126; prompt.offset_bottom=-78; prompt.hide()
	var center = CenterContainer.new(); center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE; controls.add_child(center)
	menu = PanelContainer.new(); center.add_child(menu)
	var style = StyleBoxFlat.new(); style.bg_color = Color("102a3b"); style.set_corner_radius_all(14); style.set_content_margin_all(20)
	menu.add_theme_stylebox_override("panel",style)
	var column = VBoxContainer.new(); column.add_theme_constant_override("separation",12); menu.add_child(column)
	info = Label.new(); info.custom_minimum_size.x = 330; info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; column.add_child(info)
	button(column,"◀  Другой самолёт  ▶",func(): chosen = (chosen+1)%aircraft.size(); refresh_menu())
	buy_button = button(column,"",buy)
	board_button = button(column,"Сесть за штурвал",board_owned)
	steal_button = button(column,"Угнать чужой · риск истребителя",steal)
	button(column,"Закрыть",close_menu); menu.hide()
	flight_ui = Control.new(); flight_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flight_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); controls.add_child(flight_ui); flight_ui.hide()
	var bar_center = CenterContainer.new(); flight_ui.add_child(bar_center)
	bar_center.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); bar_center.offset_top=145; bar_center.offset_bottom=240
	bar_center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var column_top = VBoxContainer.new(); bar_center.add_child(column_top)
	status = Label.new(); status.add_theme_font_size_override("font_size",18)
	status.add_theme_color_override("font_outline_color",Color("10202b")); status.add_theme_constant_override("outline_size",5)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; column_top.add_child(status)
	var row = HBoxContainer.new(); column_top.add_child(row)
	auto_button = button(row,"P · Автопилот",toggle_autopilot)
	button(row,"J · Катапульта",eject)
	button(row,"E · Выйти",exit_plane)
	button(row,"Настройки",func():
		if world.get("mechanics")!=null: world.mechanics.settings.open()
		else: world.open_pause())
	if mobile:
		var left = HBoxContainer.new(); flight_ui.add_child(left)
		left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		left.offset_left=25; left.offset_right=300; left.offset_top=-125; left.offset_bottom=-55
		var right = GridContainer.new(); right.columns = 2; flight_ui.add_child(right)
		right.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		right.offset_left=-290; right.offset_right=-25; right.offset_top=-155; right.offset_bottom=-25
		for pair in [[left,"left","↶"],[left,"right","↷"],[right,"pitch_up","↑ Нос"],[right,"pitch_down","↓ Нос"],[right,"gas","＋ Тяга"],[right,"brake","− Тяга"]]:
			var b = button(pair[0],pair[2],func(): pass)
			var id: String = pair[1]
			hold_buttons[id] = b
			b.button_down.connect(func(): held[id] = true)
			b.button_up.connect(func(): held.erase(id))

func active() -> bool:
	return piloted!=null or parachuting

func available() -> bool:
	if not world.player.active or world.get("active_car")!=null or active(): return false
	if world.get("football")!=null and world.football.local_slot>=0: return false
	if world.get("overview")==true: return false
	if world.get("mechanics")!=null: return not world.mechanics.blocked() and not world.mechanics.access.active
	return not world.phone_open and not world.map_panel.visible

func nearby() -> bool:
	if world.player.global_position.distance_squared_to(kiosk)<8*8: return true
	for plane in aircraft:
		if world.player.global_position.distance_squared_to(plane.global_position)<6*6: return true
	return false

func open_menu() -> void:
	if not available() or not nearby(): return
	for i in aircraft.size():
		if world.player.global_position.distance_to(aircraft[i].global_position)<6: chosen = i
	menu.show(); prompt.hide(); held.clear(); world.weapons.release_trigger()
	if world.touch_controls!=null: world.touch_controls.hide(); world.touch_controls.cancel_gestures()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; refresh_menu()

func refresh_menu() -> void:
	var currency = "₽" if city=="moscow" else ("¥" if city=="shanghai" else "$")
	info.text = "АВИАЦЕНТР · Лёгкий самолёт %d\nБаланс: %d %s\n%s"%[chosen+1,Resume.money(world),currency,"Ваш самолёт" if chosen in owned else "Чужой самолёт. Можно купить или угнать."]
	buy_button.text = "Купить · %d %s"%[PRICE,currency]; buy_button.visible = chosen not in owned
	board_button.visible = chosen in owned; steal_button.visible = chosen not in owned
	buy_button.disabled = not Session.can_pay(Resume.money(world),PRICE)

func close_menu() -> void:
	menu.hide()
	if world.touch_controls!=null and not active(): world.touch_controls.show()
	sync_mouse()

func sync_mouse() -> void:
	if menu.visible or mobile: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif world.has_method("sync_mouse"): world.sync_mouse()
	else: world.update_mouse()

func write_to(save: ConfigFile) -> void:
	save.set_value("aviation",city+"_owned",owned)

func buy() -> void:
	if not menu.visible or not available() or not nearby() or chosen in owned: return
	var cash = Resume.money(world)
	if not Session.can_pay(cash,PRICE): return
	owned.append(chosen); Resume.set_money(world,Session.charge(cash,PRICE))
	if Resume.save(world)!=OK:
		owned.erase(chosen); Resume.set_money(world,cash)
		world.show_notice("Покупка отменена: не удалось сохранить игру"); return
	world.show_notice("Самолёт куплен · собственность семьи"); refresh_menu()

func board_owned() -> void:
	if menu.visible and available() and nearby() and chosen in owned: board(false)

func steal() -> void:
	if menu.visible and available() and nearby() and chosen not in owned: board(true)

func board(theft: bool) -> void:
	piloted = aircraft[chosen]; stolen = theft; hull = 100; autopilot = false
	refresh_in=0; auto_button.text="P · Автопилот"
	menu.hide(); flight_ui.show(); prompt.hide(); held.clear()
	world.player.set_seated(true); world.player.global_position = piloted.global_position+Vector3.UP*.85
	world.weapons.release_trigger(); world.weapons.mount.hide(); world.hud.scope.hide(); world.hud.sight.hide()
	if world.touch_controls!=null: world.touch_controls.cancel_gestures(); world.touch_controls.hide()
	if city=="moscow" and not theft: world.terminal.light_airfield.security.cleared = true
	if theft and Session.world_rules().police:
		world.law.report(false,true,true); world.law.level = maxi(world.law.level,3)
		world.law.hidden_for = 0; pursuit_delay = 4.0
		world.show_notice("Угон самолёта! Истребитель поднимается на перехват")
	else: world.show_notice("W/S · тяга, A/D · поворот, Пробел/Ctrl · тангаж, P · автопилот, J · катапульта")
	sync_mouse()

func toggle_autopilot() -> void:
	if piloted==null: return
	autopilot = not autopilot
	world.show_notice("Автопилот: взлёт и круг на высоте 150 м" if autopilot else "Ручное управление")

func axis(positive: Key,negative: Key,plus: String,minus: String) -> float:
	return clampf(float(Session.held(positive))-float(Session.held(negative))+float(held.get(plus,false))-float(held.get(minus,false)),-1,1)

func advance(delta: float) -> bool:
	refresh_in -= delta
	if refresh_in<=0:
		refresh_in = .2
		prompt.visible = not menu.visible and available() and nearby()
	if menu.visible: return true
	if not active(): return false
	if world.player.health<=0:
		finish_at(kiosk); return false
	if world.get("mechanics")!=null: world.mechanics.weather.advance(delta)
	else: world.weather.advance(delta)
	if parachuting:
		advance_parachute(delta)
		if not active(): return true
	else:
		var power = axis(KEY_W,KEY_S,"gas","brake")
		var turn = axis(KEY_D,KEY_A,"right","left")
		var pitch = axis(KEY_SPACE,KEY_CTRL,"pitch_up","pitch_down")
		if autopilot:
			if absf(power)+absf(turn)+absf(pitch)>.1: autopilot=false
			else:
				power = clampf((.82-piloted.throttle)*4,-1,1)
				pitch = clampf((orbit.y+150-piloted.global_position.y)*.045-piloted.climb*.12,-.6,1)
				if piloted.global_position.y>orbit.y+100:
					var offset = (piloted.global_position-orbit)*Vector3(1,0,1)
					var tangent = Vector3(-offset.z,0,offset.x).normalized()
					var desired = (tangent-offset.normalized()*clampf((offset.length()-350)/180,-1,1)).normalized()
					turn = clampf(piloted.forward().signed_angle_to(desired,Vector3.UP)*-1.6,-1,1)
		if not piloted.simulate(delta,power,turn,pitch):
			world.player.take_damage(25); finish_at(kiosk); world.show_notice("Самолёт повреждён · возвращение в авиацентр"); return true
		world.player.global_position = piloted.global_position+Vector3.UP*.85
		world.yaw = piloted.rotation.y
		pursuit_delay -= delta
		if not Session.world_rules().police: clear_interceptor()
		if stolen and Session.world_rules().police:
			if interceptor==null and pursuit_delay<=0 and piloted.global_position.y>10:
				interceptor = Interceptor.new(); add_child(interceptor); interceptor.assemble()
				interceptor.global_position = piloted.global_position-piloted.forward()*320+Vector3.UP*80
				interceptor.global_basis = Basis.looking_at(piloted.forward())
				world.show_notice("Перехватчик: посадите угнанный самолёт! Покиньте борт, чтобы прекратить воздушную погоню")
			if interceptor!=null:
				hull -= interceptor.chase(delta,piloted,world)
				world.law.hidden_for = 0; world.law.last_seen = piloted.global_position
				if hull<=0: eject(true)
		view(delta)
	if refresh_in==.2:
		if world.has_method("refresh_hud"): world.refresh_hud()
		else: world.update_hud()
		status.text = "ПАРАШЮТ · A/D или ↶ ↷ — направление" if parachuting else "%d км/ч · %d м · Корпус %d%%"%[roundi(piloted.speed*3.6),roundi(piloted.position.y),hull]
		if not parachuting and piloted.get("fighter")==true:
			status.text+=" · Тяга %d%% · %s"%[roundi(piloted.throttle*100),"Шасси" if piloted.gear_fraction>.5 else "Шасси убраны"]
			if piloted.grounded: status.text+=" · РУЛЕНИЕ" if piloted.speed<12 else " · РАЗБЕГ · Пробел ↑"
			elif piloted.speed<float(piloted.flight_tuning().minimum): status.text+=" · СВАЛИВАНИЕ · W тяга!"
		auto_button.text = "P · Автопилот ✓" if autopilot else "P · Автопилот"
	return true

func view(_delta: float) -> void:
	var at = world.player.global_position+Vector3.UP*(2.5 if parachuting else 1.0)
	var heading = piloted.rotation.y if piloted!=null else world.yaw
	var back = Basis.from_euler(Vector3(-orbit_pitch,heading+orbit_yaw,0))*Vector3.BACK
	world.camera.fov = 65
	var airliner=piloted!=null and piloted.get("job_airliner")==true
	var ideal = at+back*(55 if airliner else (15 if piloted!=null else 12))+Vector3.UP*(10 if airliner else 2)
	var obstruction = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,ideal,1))
	world.camera.global_position = at.lerp(obstruction.position,.88) if not obstruction.is_empty() else ideal
	world.camera.look_at(at)

func eject(emergency := false) -> void:
	if piloted==null: return
	if piloted.grounded and not emergency:
		world.show_notice("Катапульта доступна в воздухе · на земле нажми E"); return
	var at = piloted.global_position+Vector3.UP*3
	world.yaw = piloted.rotation.y
	abandoned = piloted; piloted = null; autopilot=false; parachuting=true; eject_elapsed=0
	world.player.stand_at(at); world.player.velocity = Vector3.UP*11
	clear_interceptor(); create_canopy(); canopy.hide()
	world.show_notice("Катапультирование · парашют раскрывается")

func create_canopy() -> void:
	if canopy!=null: canopy.queue_free()
	canopy = Node3D.new(); add_child(canopy)
	var visual = MeshInstance3D.new(); var mesh = SphereMesh.new()
	mesh.radius = 2.4; mesh.height = 2.1; mesh.radial_segments = 20; mesh.rings = 8; mesh.is_hemisphere = true
	visual.mesh = mesh; visual.position.y = 3.6
	var mat = StandardMaterial3D.new(); mat.albedo_color = Color("e8b561"); mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	visual.material_override=mat; visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; canopy.add_child(visual)
	var ropes = ImmediateMesh.new(); ropes.surface_begin(Mesh.PRIMITIVE_LINES)
	for x in [-1.0,1.0]:
		for z in [-1.0,1.0]:
			ropes.surface_add_vertex(Vector3(x*.3,1.5,z*.2)); ropes.surface_add_vertex(Vector3(x*1.5,3.6,z*1.5))
	ropes.surface_end()
	var lines = MeshInstance3D.new(); lines.mesh=ropes; lines.material_override=mat; canopy.add_child(lines)

func advance_parachute(delta: float) -> void:
	eject_elapsed += delta
	var player = world.player
	var turn = axis(KEY_D,KEY_A,"right","left")
	world.yaw -= turn*delta*1.3
	var drift = -Basis(Vector3.UP,world.yaw).z*5.0
	var vy = move_toward(player.velocity.y,-3.2,delta*18)
	player.velocity = drift+Vector3.UP*vy; player.move_and_slide()
	player.avatar.rotation.y = world.yaw
	player.avatar.animate(delta,0,true)
	for side in 2:
		player.avatar.limbs[side*2].rotation.x=lerpf(player.avatar.limbs[side*2].rotation.x,-2.4,minf(1,delta*10))
		player.avatar.elbows[side].rotation.x=-.65
	player.avatar.update_clothing_pose()
	canopy.position = player.position; canopy.visible = eject_elapsed>.35
	if abandoned!=null:
		if not abandoned.simulate(delta,-1,0,-.4) or eject_elapsed>8:
			abandoned.reset_at_stand(); abandoned=null
	view(delta)
	if player.is_on_floor():
		finish_at(player.global_position); world.show_notice("Приземление · парашют убран")
	elif player.global_position.y< -1:
		finish_at(kiosk)

func clear_interceptor() -> void:
	if interceptor!=null: interceptor.queue_free(); interceptor=null

func exit_plane() -> void:
	if piloted==null: return
	if not piloted.grounded or piloted.speed>1.6:
		world.show_notice("Для выхода остановись на земле · в воздухе J — катапульта"); return
	var at = piloted.to_global(Vector3(-maxf(2.5,piloted.footprint().x+.7),.15,0))
	var query = PhysicsRayQueryParameters3D.create(at+Vector3.UP*2,at-Vector3.UP*3,1)
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty(): world.show_notice("Рядом нет безопасной площадки"); return
	var check = PhysicsShapeQueryParameters3D.new(); check.shape = CapsuleShape3D.new()
	check.shape.radius=.35; check.shape.height=1.8; check.transform.origin=hit.position+Vector3.UP*.95; check.collision_mask=1|8
	if not get_world_3d().direct_space_state.intersect_shape(check,1).is_empty():
		world.show_notice("У двери нет места · подрули на открытую площадку"); return
	finish_at(hit.position+Vector3.UP*.04,false)

func finish_at(at: Vector3,reset := true) -> void:
	if piloted!=null:
		if reset: piloted.reset_at_stand()
		else: piloted.stop()
	if abandoned!=null: abandoned.reset_at_stand(); abandoned=null
	piloted=null; parachuting=false; autopilot=false; stolen=false; held.clear(); finger_buttons.clear()
	clear_interceptor()
	if canopy!=null: canopy.queue_free(); canopy=null
	flight_ui.hide(); world.player.stand_at(at); world.weapons.mount.show()
	if world.touch_controls!=null: world.touch_controls.show(); world.touch_controls.cancel_gestures()
	sync_mouse()

func consume_input(event: InputEvent) -> bool:
	if (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton) and prompt.visible and prompt.get_global_rect().has_point(event.position):
		# Moscow handles touch in _input, before the GUI. Leave this touch for
		# the native aviation button instead of the old camera/stick controller.
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		var key = Session.command(event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode)
		if menu.visible:
			if key in [KEY_ESCAPE,KEY_E,KEY_F]: close_menu()
			get_viewport().set_input_as_handled(); return true
		if active():
			# Flight captures keys before the city; keep the combat sortie's rocket key reachable.
			if key==KEY_R and world.get("professions")!=null and world.professions.consume_input(event):
				get_viewport().set_input_as_handled(); return true
			if key==KEY_P: toggle_autopilot()
			elif key==KEY_J: eject()
			elif key==KEY_E: exit_plane()
			elif key==KEY_ESCAPE: return false
			get_viewport().set_input_as_handled(); return true
		if key in [KEY_E,KEY_F] and available() and nearby():
			open_menu(); get_viewport().set_input_as_handled(); return true
	if not active(): return menu.visible
	if event is InputEventMouseMotion and not mobile:
		orbit_yaw -= event.relative.x*.003; orbit_pitch = clampf(orbit_pitch+event.relative.y*.003,-.7,.8)
	if event is InputEventScreenTouch:
		if event.pressed and event.position.y>260 and event.position.y<get_viewport().get_visible_rect().size.y-160: view_finger=event.index
		elif not event.pressed and event.index==view_finger: view_finger=-1
	elif event is InputEventScreenDrag and event.index==view_finger:
		orbit_yaw -= event.relative.x*.004; orbit_pitch = clampf(orbit_pitch+event.relative.y*.004,-.7,.8)
	# GUI aircraft buttons must still receive touch events on Moscow's _input path.
	return true

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.device<0 and Engine.get_process_frames()<=ignore_mouse_until:
		get_viewport().set_input_as_handled(); return
	# Native Buttons use one emulated mouse pointer. Capture touch IDs explicitly
	# so throttle, steering and pitch can be held simultaneously on Android.
	if event is InputEventScreenTouch:
		if event.pressed:
			for b in controls.find_children("*","Button",true,false):
				if not b.is_visible_in_tree() or b.disabled or not b.get_global_rect().has_point(event.position): continue
				finger_buttons[event.index]=b; ignore_mouse_until=Engine.get_process_frames()+3
				for id in hold_buttons:
					if hold_buttons[id]==b: held[id]=true
				get_viewport().set_input_as_handled(); return
		elif finger_buttons.has(event.index):
			var b: Button = finger_buttons[event.index]; finger_buttons.erase(event.index)
			var is_hold := false
			for id in hold_buttons:
				if hold_buttons[id]==b: held.erase(id); is_hold=true
			ignore_mouse_until=Engine.get_process_frames()+3
			get_viewport().set_input_as_handled()
			if not is_hold and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(event.position): b.pressed.emit()
			return
	elif event is InputEventScreenDrag and finger_buttons.has(event.index):
		get_viewport().set_input_as_handled(); return
	# Flight keys run before focused HUD controls can swallow keyboard events.
	if not active() or not event is InputEventKey: return
	var settings = world.mechanics.settings if world.get("mechanics")!=null else world.settings
	if settings.visible: return
	consume_input(event)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		held.clear(); finger_buttons.clear(); view_finger=-1

func capture() -> Dictionary:
	var state = {"owned":owned.duplicate(),"stolen":stolen,"autopilot":autopilot,"hull":hull,"parachuting":parachuting}
	if piloted!=null:
		state["index"]=aircraft.find(piloted); state["transform"]=piloted.global_transform
		for key in ["speed","throttle","nose_pitch","bank","climb","grounded","velocity"]: state[key]=piloted.get(key)
		if piloted.get("fighter")==true: state["gear_fraction"]=piloted.gear_fraction
	return state

func restore(state: Dictionary) -> void:
	if state.get("parachuting",false):
		parachuting=true; eject_elapsed=.5; create_canopy(); flight_ui.show()
		if world.touch_controls!=null: world.touch_controls.hide()
		return
	var index = int(state.get("index",-1)); var pose: Variant = state.get("transform")
	if index<0 or index>=aircraft.size() or not pose is Transform3D or not pose.is_finite() or not Resume.valid_position(pose.origin): return
	chosen=index; board(bool(state.get("stolen",false)))
	piloted.global_transform=pose
	for key in ["speed","throttle","nose_pitch","bank","climb","grounded","velocity"]:
		var value: Variant = state.get(key)
		if value!=null and ((value is float and is_finite(value)) or value is bool or (value is Vector3 and value.is_finite())): piloted.set(key,value)
	piloted.speed=clampf(piloted.speed,0,float(piloted.flight_tuning().max_speed)); piloted.throttle=clampf(piloted.throttle,0,1)
	hull=clampi(int(state.get("hull",100)),1,100); autopilot=bool(state.get("autopilot",false))
	if piloted.get("fighter")==true:
		piloted.gear_fraction=clampf(float(state.get("gear_fraction",1 if piloted.grounded else 0)),0,1)
		piloted.visual.landing_gear.visible=piloted.gear_fraction>.01
		piloted.visual.landing_gear.position.y=(1-piloted.gear_fraction)*.85
	world.player.global_position=piloted.global_position+Vector3.UP*.85
