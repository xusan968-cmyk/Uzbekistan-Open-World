extends Node3D

const Rules = preload("res://game_football_rules.gd")
const Actors = preload("res://game_football_actors.gd")
const Session = preload("res://game_session.gd")
const Motion = preload("res://game_motion.gd")
var world: Node3D
var site: Dictionary
var match_state = Rules.new()
var actors: Node3D
var ui: CanvasLayer
var lan: Node
var mobile = false
var local_slot = -1
var return_state: Dictionary = {}
var look_yaw = 0.0
var look_pitch = .22
var sent_in = 0.0
var display_in = 0.0
var sequence = -1
var waiting = false
var left_match = false
var last_action = ""
var server_sequence = -1
var reset_grace: Dictionary = {}
var kick_sound: AudioStreamPlayer3D
var whistle: AudioStreamPlayer
var sound_phase = "idle"
var hidden_layers: Array[CanvasLayer] = []
var layer_visibility: Array[bool] = []
var background = preload("res://game_football_background.gd").new()
var roster_revision = 0
var selected_role = "forward"
var controls=preload("res://game_mode_controls.gd").new()
var controls_menu: CanvasLayer

func install(game: Node3D,arena: Dictionary) -> void:
	world = game; site = arena
	if world.get("mode_controls")!=null and world.mode_controls.mode=="football":controls=world.mode_controls
	else:controls.install("football")
	background.install(world)
	position = site.at; rotation.y = site.yaw
	match_state.half_length = site.length*.5; match_state.half_width = site.width*.5
	match_state.reset_positions()
	lan = get_node_or_null("/root/FfcLan")
	mobile = OS.has_feature("android") or "--touch-preview" in OS.get_cmdline_user_args()
	actors = Actors.new(); add_child(actors)
	actors.hide()
	kick_sound = AudioStreamPlayer3D.new(); kick_sound.stream = preload("res://game_football_sound.gd").sample(false)
	kick_sound.volume_db = -10; kick_sound.max_distance = 48; add_child(kick_sound)
	whistle = AudioStreamPlayer.new(); whistle.stream = preload("res://game_football_sound.gd").sample(true)
	whistle.volume_db = -15; add_child(whistle)
	if "moscow" not in world.scene_file_path:
		var pitch = preload("res://game_football_pitch.gd").new()
		add_child(pitch)
		pitch.install(site.length,site.width,"shanghai" in world.scene_file_path)
	ui = preload("res://game_football_ui.gd").new(); add_child(ui); ui.install(self)
	controls_menu=preload("res://game_mode_controls_menu.gd").new();add_child(controls_menu);controls_menu.install(self,controls,true)
	install_phone()
	ui.refresh()

func my_id() -> int:
	return multiplayer.get_unique_id() if room() else 1

func room() -> bool:
	return lan!=null and lan.is_room()

func authority() -> bool:
	return not room() or multiplayer.is_server()

func near_gate() -> bool:
	return world.player.active and world.player.global_position.distance_squared_to(site.gate)<11*11

func can_join(peer: int) -> bool:
	if peer==my_id():
		if local_slot<0 and not near_gate(): return false
		return world.player.active and world.player.health>0 and world.get("active_car")==null and world.law.level==0 and not world.story.is_busy()
	if not room() or not lan.guests.has(peer) or not is_instance_valid(lan.remote.get(peer)): return false
	var guest = lan.remote[peer]
	return match_state.players.has(peer) or (guest.mode=="foot" and guest.global_position.distance_to(site.gate)<18)

func request_team(team: int) -> void:
	if team not in [0,1]: return
	if local_slot<0 and not can_join(my_id()): world.show_notice("Подойди к входу стадиона пешком, без погони и активной миссии"); return
	waiting = true
	if room() and not authority(): lan.football_join.rpc_id(1,team,selected_role)
	else: host_join(my_id(),team,selected_role)

func host_join(peer: int,team: int,position_role: String="forward") -> bool:
	if not authority() or not can_join(peer) or not match_state.add_player(peer,team,position_role):
		if peer==my_id(): world.show_notice("Эта позиция занята или вход в матч сейчас недоступен")
		elif room(): lan.football_reply.rpc_id(peer,false,"Эта позиция занята или игрок далеко от входа")
		return false
	roster_revision += 1
	if peer==my_id(): sync_local()
	else: reset_grace[peer] = Time.get_ticks_msec()+500
	if room():
		if peer!=my_id(): lan.football_reply.rpc_id(peer,true,"")
		publish(true)
	return true

func request_leave() -> void:
	waiting = false
	if room() and not authority(): lan.football_leave.rpc_id(1)
	else: host_leave(my_id())
	exit_local()
	close_lobby()

func save_to_menu() -> void:
	preload("res://game_resume.gd").leave(world)

func host_leave(peer: int) -> void:
	if not authority(): return
	match_state.remove_player(peer)
	roster_revision += 1
	background.set_active(not match_state.players.is_empty() and match_state.phase!="idle")
	if room(): publish(true)

func close_session() -> void:
	exit_local()
	match_state.players.clear(); match_state.phase = "idle"
	background.set_active(false); actors.hide(); ui.panel.hide(); ui.refresh()

func restart_match() -> void:
	if not authority() or local_slot<0: world.show_notice("Новый матч запускает хост, который выбрал команду"); return
	match_state.start(); match_state.sequence += 1
	roster_revision += 1
	sync_local(); publish(true); close_lobby()

func reply(accepted: bool,message: String) -> void:
	waiting = false
	if not accepted: world.show_notice(message)

func open_lobby() -> void:
	if local_slot<0 and not near_gate(): world.show_notice("Футбол — у входа на поле: "+site.name); return
	world.family.close_phone()
	world.weapons.release_trigger(); world.weapons.aimed = false
	ui.touch.clear()
	ui.panel.show(); ui.refresh()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_lobby() -> void:
	ui.panel.hide()
	ui.touch.move_finger = -1; ui.touch.look_finger = -1; ui.touch.axis = Vector2.ZERO
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if mobile else Input.MOUSE_MODE_CAPTURED
	ui.refresh()

func sync_local() -> void:
	var slot = int(match_state.players.get(my_id(),-1))
	if slot<0:
		if local_slot>=0: exit_local()
		return
	var changed = local_slot!=slot or sequence!=match_state.sequence
	if local_slot<0:
		background.set_active(true)
		return_state = {"at":world.player.global_position,"yaw":world.yaw,"pitch":world.pitch,"fov":world.camera.fov,
			"outfit":world.family.outfit.duplicate(),"hud":world.hud.visible,"health":world.player.health}
		world.weapons.release_trigger(); world.weapons.aimed = false; world.weapons.mount.hide()
		world.hud.scope.hide(); world.player.avatar.show(); world.hud.hide()
		for layer in world.find_children("*","CanvasLayer",true,false):
			if layer==ui or layer==controls_menu: continue
			hidden_layers.append(layer); layer_visibility.append(layer.visible); layer.hide()
	if changed:
		world.player.stand_at(to_global(match_state.positions[slot]+Vector3.UP*.02))
		look_yaw = rotation.y-PI*.5*match_state.attack(slot/11)
		world.player.heading = look_yaw+PI
		world.player.avatar.rotation.y = world.player.heading
		Actors.kit(world.player.avatar,slot/11,slot)
	local_slot = slot; sequence = match_state.sequence
	# Rebuilding the layout releases held fingers. Ordinary LAN snapshots must preserve input.
	if changed: ui.touch.rebuild()
	waiting = false
	if changed: close_lobby()

func exit_local() -> void:
	if return_state.is_empty(): local_slot = -1; return
	Actors.clear_kit(world.player.avatar)
	world.player.avatar.dress(return_state.outfit)
	world.player.avatar.set_character_identity(world.family.active)
	world.player.health = return_state.health
	world.player.stand_at(return_state.at)
	world.yaw = return_state.yaw; world.pitch = return_state.pitch; world.camera.fov = return_state.fov
	world.hud.visible = return_state.hud
	for i in hidden_layers.size():
		if is_instance_valid(hidden_layers[i]): hidden_layers[i].visible = layer_visibility[i]
	world.hud.visible = return_state.hud
	hidden_layers.clear(); layer_visibility.clear()
	world.weapons.mount.visible = world.weapons.selected>=0
	local_slot = -1; sequence = -1; return_state = {}
	ui.refresh()

func action(kind: String) -> void:
	if local_slot<0 or ui.panel.visible: return
	var direction = global_basis.inverse()*(-world.camera.global_basis.z)
	direction.y = 0
	last_action = kind
	if room() and not authority(): lan.football_kick.rpc_id(1,kind,direction)
	else: host_kick(my_id(),kind,direction)

func host_kick(peer: int,kind: String,direction: Vector3) -> bool:
	if not authority() or not direction.is_finite(): return false
	var success = match_state.kick(peer,kind,direction)
	last_action = kind+("_accepted" if success else "_rejected")
	if success: publish()
	if success and kind!="request": kick_sound.position = match_state.ball; kick_sound.play()
	return success

func look(relative: Vector2) -> void:
	relative=controls.look(relative,mobile)
	look_yaw -= relative.x*.003
	look_pitch = clampf(look_pitch+relative.y*.0025,-.24,.70)

func consume_input(event: InputEvent) -> bool:
	if controls_menu!=null and controls_menu.is_open():return true
	if local_slot<0 and not ui.panel.visible:
		if event is InputEventKey and event.pressed and not event.echo and Session.command(event.physical_keycode)==KEY_F and near_gate():
			open_lobby(); get_viewport().set_input_as_handled(); return true
		return false
	if ui.panel.visible:
		if event is InputEventKey:
			if event.pressed and Session.command(event.physical_keycode)==KEY_ESCAPE: close_lobby()
			get_viewport().set_input_as_handled()
		return true
	if event is InputEventMouseMotion and not mobile: look(event.relative)
	elif (event is InputEventKey and not event.echo or event is InputEventMouseButton and not mobile and event.device>=0) and event.pressed:
		if event is InputEventKey and event.physical_keycode==KEY_ESCAPE:open_lobby()
		else:
			for kind in ["shot","pass","request","tackle","catch"]:
				if controls.matches(event,kind):action(kind);break
	elif event is InputEventScreenTouch or event is InputEventScreenDrag: ui.touch.input(event)
	get_viewport().set_input_as_handled()
	return true

func advance(delta: float) -> bool:
	if local_slot<0: return ui.panel.visible
	if world.get("mechanics")!=null:
		world.mechanics.clock = fposmod(world.mechanics.clock+delta,1800.0)
		world.mechanics.weather.advance(delta)
	else:
		world.clock = fposmod(world.clock+delta,1800.0)
		world.weather.advance(delta)
		if world.has_method("update_lighting"): world.update_lighting()
	var axis = Vector2.ZERO
	if not ui.panel.visible and match_state.phase=="play":
		axis = ui.touch.axis if mobile else controls.movement()
	var movement = Basis(Vector3.UP,look_yaw)*Vector3(axis.x,0,axis.y).limit_length()
	if match_state.slides[local_slot]>.25:
		movement = global_basis*match_state.slide_directions[local_slot]*7.3*match_state.slides[local_slot]/3.15
		world.player.velocity.x = movement.x*3.15; world.player.velocity.z = movement.z*3.15
	elif match_state.slides[local_slot]>0: movement = Vector3.ZERO
	Actors.Slide.prepare(world.player.avatar,match_state.slides[local_slot])
	world.player.move_player(delta,movement,(controls.held("sprint") or (mobile and (ui.touch.run or controls.values.auto_sprint and axis.length()>.85))) and match_state.slides[local_slot]<=0,false)
	var local = to_local(world.player.global_position)
	for i in 22:
		if i==local_slot: continue
		var offset = Vector2(local.x-match_state.positions[i].x,local.z-match_state.positions[i].z)
		if offset.length_squared()<.60*.60 and offset.length_squared()>.0001:
			var push = offset.normalized()*(.60-offset.length())
			local.x += push.x; local.z += push.y
			world.player.global_position = to_global(local)
	if absf(local.x)>match_state.half_length+2 or absf(local.z)>match_state.half_width+2 or local.y<-.8:
		local.x = clampf(local.x,-match_state.half_length-1,match_state.half_length+1)
		local.z = clampf(local.z,-match_state.half_width-1,match_state.half_width+1)
		local.y = .02
		world.player.stand_at(to_global(local))
	Actors.athletic_pose(world.player.avatar,world.player.velocity.length(),match_state.role(local_slot)=="keeper")
	if match_state.hands_owner==local_slot: Actors.hold_pose(world.player.avatar)
	elif match_state.slides[local_slot]>0: Actors.slide_pose(world.player.avatar,match_state.slides[local_slot])
	elif match_state.kick_poses[local_slot]>0: Actors.kick_pose(world.player.avatar,match_state.kick_poses[local_slot])
	elif match_state.pass_request_slot==local_slot and match_state.request_left>0: Actors.request_pose(world.player.avatar)
	var focus = world.player.global_position+Vector3.UP*1.35
	var orbit = Basis.from_euler(Vector3(-look_pitch,look_yaw,0))*Vector3.BACK
	var ideal = focus+orbit*5.0
	var ray = PhysicsRayQueryParameters3D.create(focus,ideal,Motion.WORLD)
	var hit = world.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty(): ideal = hit.position-orbit*.35
	world.camera.fov = 68
	world.camera.global_position = world.camera.global_position.lerp(ideal,1-exp(-delta*15))
	if world.camera.global_position.distance_to(focus)>.02: world.camera.look_at(focus)
	return true

func _physics_process(delta: float) -> void:
	if world==null: return
	background.set_active(not match_state.players.is_empty() and match_state.phase!="idle")
	if authority() and match_state.phase!="idle":
		if server_sequence!=match_state.sequence:
			server_sequence = match_state.sequence
			for peer in match_state.players:
				if peer!=my_id(): reset_grace[peer] = Time.get_ticks_msec()+500
		for peer in match_state.players:
			if peer!=my_id() and Time.get_ticks_msec()<int(reset_grace.get(peer,0)): continue
			var at = world.player.global_position if peer==my_id() else (lan.remote[peer].destination if room() and is_instance_valid(lan.remote.get(peer)) else to_global(match_state.positions[match_state.players[peer]]))
			var heading = world.player.avatar.global_rotation.y if peer==my_id() else (lan.remote[peer].heading if room() and is_instance_valid(lan.remote.get(peer)) else 0.0)
			match_state.human_position(peer,to_local(at),heading-global_rotation.y,delta)
		match_state.step(delta)
		if local_slot>=0 and sequence!=match_state.sequence: sync_local()
		sent_in -= delta
		if sent_in<=0: sent_in = .10; publish()
	if match_state.phase!="idle": actors.update_state(delta,match_state,local_slot)
	else: actors.hide()
	if local_slot>=0 and match_state.hands_owner==local_slot: Actors.hold_pose(world.player.avatar)
	if not authority() and local_slot>=0 and match_state.ball_owner==local_slot:
		var at = to_local(world.player.global_position)
		var heading = world.player.avatar.global_rotation.y-global_rotation.y
		var holding = match_state.hands_owner==local_slot
		var reach = .45 if holding else .66
		actors.ball.position = at+Vector3(sin(heading)*reach,1.05 if holding else .12,cos(heading)*reach)
	if sound_phase!=match_state.phase:
		if local_slot>=0 and match_state.phase in ["kickoff","goal","half_time","full_time"]: whistle.play()
		sound_phase = match_state.phase
		ui.refresh()
	if room():
		for peer in lan.remote:
			if is_instance_valid(lan.remote[peer]): lan.remote[peer].visible = not match_state.players.has(peer)
	var names: Dictionary = {}
	if room():
		for peer in match_state.players:
			if peer!=my_id() and is_instance_valid(lan.remote.get(peer)): names[match_state.players[peer]] = lan.remote[peer].label.text
	actors.show_humans(names)
	display_in -= delta
	if display_in<=0: display_in = .15; ui.refresh()
	if local_slot>=0 and display_in==.15 and world.get("mechanics")!=null: world.mechanics.refresh()

func publish(reliable: bool=false) -> void:
	if room() and authority() and lan.guests.size()>1:
		var state = match_state.network_snapshot()
		state["roster_revision"] = roster_revision
		if reliable: lan.football_roster.rpc(state)
		else: lan.football_state.rpc(state)

func receive(state: Dictionary) -> void:
	if authority(): return
	if int(state.get("roster_revision",0))<roster_revision: return
	var old_kicks = match_state.kick_poses.duplicate()
	if match_state.receive(state):
		roster_revision = int(state.get("roster_revision",0))
		background.set_active(not match_state.players.is_empty() and match_state.phase!="idle")
		sync_local()
		for i in 22:
			if match_state.kick_poses[i]>old_kicks[i]+.1:
				kick_sound.position = match_state.ball; kick_sound.play(); break

func install_phone() -> void:
	var phone: Control = world.hud.phone
	var apps = phone.find_child("App_map",true,false).get_parent()
	phone.add_app(apps,"football","●\nФутбол",Color("3c7c54"))
	var page = phone.add_page(phone.pages.home.get_parent(),"football")
	phone.label(page,site.name,21,Color("d5eadb"))
	var info = phone.label(page,"Матч 11 на 11. Выберите команду у входа на поле. Друзья по Wi-Fi могут играть с вами или против вас, остальные места займут NPC.",16,Color("d5eadb"))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phone.button(page,"Выбрать команду у стадиона",true).pressed.connect(open_lobby)
	phone.button(page,"Показать стадион на карте",true).pressed.connect(route_to_stadium)

func route_to_stadium() -> void:
	world.family.close_phone()
	if world.has_method("set_destination"): world.set_destination(site.gate)
	else:
		for i in world.map_points.size():
			if "Лужники" in str(world.map_points[i]) or "Футбольный парк" in str(world.map_points[i]):
				if world.has_method("select_landmark"): world.select_landmark(i)
				else: world.select_destination(i)
				break
		world.show_notice(site.name+" · отмечен на карте")

func capture() -> Dictionary:
	if room() or local_slot<0: return {}
	return {"state":match_state.snapshot(),"return_state":return_state.duplicate(true),"yaw":look_yaw,"pitch":look_pitch}

func restore(saved: Dictionary) -> void:
	if room() or not saved.get("state") is Dictionary or not saved.get("return_state") is Dictionary: return
	if not match_state.receive(saved.state) or not match_state.players.has(1): return
	var at = world.player.global_position
	sync_local()
	return_state = saved.return_state.duplicate(true)
	world.player.stand_at(at)
	look_yaw = float(saved.get("yaw",look_yaw)); look_pitch = float(saved.get("pitch",.22))

func _exit_tree() -> void:
	background.set_active(false)
