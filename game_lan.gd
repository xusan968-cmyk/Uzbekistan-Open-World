extends Node

signal status_changed(message: String)

const Travel = preload("res://game_intercity.gd")
const Session = preload("res://game_session.gd")
const Ghost = preload("res://game_lan_avatar.gd")
const Discovery = preload("res://game_lan_discovery.gd")
const PORT = 29581
const MAX_CLIENTS = Discovery.CAPACITY - 1
const MODELS = ["sedan","muscle","pickup","sports","police","bike","tahoe"]

var transport: ENetMultiplayerPeer
var city_id = ""
var city_loaded = false
var world: Node3D
var avatars: Node3D
var guests: Dictionary = {}
var remote: Dictionary = {}
var status = ""
var waiting_since = 0
var send_in = 0.0
var weather_in = 0.0
var room_count = 1
var roster_label: Label
var loading_scene: String
var discovery := Discovery.new()
var listed := false
var tank_choices={}
var room_capacity := Discovery.CAPACITY

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.connected_to_server.connect(ask_host)
	multiplayer.connection_failed.connect(func(): handle_connection_loss("Комната не отвечает. Проверь адрес и сеть Wi‑Fi."))
	multiplayer.server_disconnected.connect(func(): handle_connection_loss("Хост вышел. Комната закрыта."))
	multiplayer.peer_disconnected.connect(on_peer_left)

func is_room() -> bool:
	return transport!=null and not city_id.is_empty()

func is_arcade() -> bool:
	return is_room() and city_id.begins_with("arena_")

func announce(message: String) -> void:
	status = message
	status_changed.emit(message)

func room_address() -> String:
	var matching: Array[String] = []
	for address in IP.get_local_addresses():
		if Discovery.private_ipv4(address) and not address.begins_with("127."):
			matching.append(address)
	matching.sort_custom(func(a,b): return a.begins_with("192.168.") and not b.begins_with("192.168."))
	return ", ".join(matching) if not matching.is_empty() else "127.0.0.1"

func host_room(city: String) -> Error:
	if not Discovery.CITIES.has(city): return ERR_INVALID_PARAMETER
	close()
	var rules = Session.WORLD_DEFAULTS.duplicate() if city.begins_with("arena_") else Session.world_rules()
	if not rules.lan_enabled:
		announce("Локальная игра отключена в настройках этой карьеры."); return ERR_UNAUTHORIZED
	room_capacity = 2 if city=="arena_tank" and get_tree().get_meta("ffc_tank_team_size",3)==1 else rules.max_players
	var peer = ENetMultiplayerPeer.new()
	var result = peer.create_server(PORT,room_capacity-1)
	if result!=OK:
		announce("Не удалось открыть комнату. Возможно, FFC уже запущена.")
		return result
	transport = peer
	multiplayer.multiplayer_peer = peer
	city_id = city
	guests[1] = 1
	listed = rules.public_room and discovery.host() == OK
	announce("Комната открыта · "+("в списке локальных игр" if listed else room_address()))
	open_city(city)
	return OK

func join_room(address: String) -> Error:
	var host = address.strip_edges()
	if not Discovery.private_ipv4(host):
		announce("Введи локальный IPv4-адрес, который показывает хост.")
		return ERR_INVALID_PARAMETER
	close(true)
	var peer = ENetMultiplayerPeer.new()
	var result = peer.create_client(host,PORT)
	if result!=OK:
		announce("Не удалось подключиться к комнате.")
		return result
	transport = peer
	multiplayer.multiplayer_peer = peer
	waiting_since = Time.get_ticks_msec()
	announce("Подключение к "+host+"…")
	return OK

func join_discovered(id: String) -> Error:
	var entry := discovery.room(id)
	if entry.is_empty():
		announce("Комната исчезла. Выбери другую из списка.")
		return ERR_DOES_NOT_EXIST
	if entry["players"] >= entry.get("capacity",Discovery.CAPACITY):
		announce("В комнате пока нет свободных мест.")
		return ERR_BUSY
	var result := join_room(entry["address"])
	if result == OK:
		announce("Подключение · %s" % entry["name"])
	return result

func ask_host() -> void:
	if transport!=null:
		allow_city_loading(1)
		request_room.rpc_id(1,int(get_tree().get_meta("tank_side",-1)))

func allow_city_loading(id: int) -> void:
	# Loading the map blocks polling on slower devices; keep ENet alive until it finishes.
	var peer := transport.get_peer(id)
	if peer!=null: peer.set_timeout(32,30000,90000)

func restore_peer_timeout(id: int) -> void:
	var peer := transport.get_peer(id)
	if peer!=null: peer.set_timeout(32,5000,30000)

@rpc("any_peer","call_remote","reliable")
func request_room(side:int=-1) -> void:
	if not is_room() or not multiplayer.is_server(): return
	var peer_id = multiplayer.get_remote_sender_id()
	var used = guests.values()
	var number = 2
	while number in used: number += 1
	if number>room_capacity and not guests.has(peer_id):
		transport.disconnect_peer(peer_id); return
	if not guests.has(peer_id): guests[peer_id] = number
	tank_choices[peer_id]=clampi(side,-1,1)
	allow_city_loading(peer_id)
	var rules=Session.WORLD_DEFAULTS.duplicate() if is_arcade() else Session.world_rules().duplicate()
	if is_arcade(): rules["arcade_map"]=preload("res://game_arcade_maps.gd").selected(get_tree(),city_id.trim_prefix("arena_"))
	if city_id=="arena_tank":
		rules["size"]=world.tank_match.team_size if is_instance_valid(world) and world.get("tank_match")!=null else get_tree().get_meta("ffc_tank_team_size",3)
		rules["max_players"]=room_capacity
	enter_remote_city.rpc_id(peer_id,city_id,guests[peer_id],rules)
	broadcast_count()

@rpc("authority","call_remote","reliable")
func enter_remote_city(city: String,number: int,rules: Dictionary = {}) -> void:
	if transport==null or not Discovery.CITIES.has(city): return
	if city.begins_with("arena_"): get_tree().set_meta("ffc_arcade_map_"+city.trim_prefix("arena_"),str(rules.get("arcade_map","")))
	if city=="arena_tank":get_tree().set_meta("ffc_tank_team_size",int(rules.get("size",3)))
	Session.remote_world_options = Session.normalize_world_options(rules)
	room_capacity = Session.remote_world_options.max_players
	waiting_since = 0
	discovery.stop_browsing()
	city_id = city
	guests[multiplayer.get_unique_id()] = clampi(number,2,4)
	open_city(city)

func open_city(city: String) -> void:
	if city.begins_with("arena_"):
		loading_scene=preload("res://game_arcade_catalog.gd").MODES.get(city.trim_prefix("arena_"),{}).get("path","")
		city_loaded=false; launch_scene.call_deferred(); return
	loading_scene = Travel.MOSCOW if city=="moscow" else (Travel.SHANGHAI if city=="shanghai" else Travel.FERGANA)
	launch_scene.call_deferred()

func launch_scene() -> void:
	if not is_room() or loading_scene.is_empty(): return
	if get_node("/root/FfcLoading").open(loading_scene)!=OK:
		handle_connection_loss("Город комнаты не удалось открыть.")
	loading_scene = ""

func register_city(active_world: Node3D) -> void:
	if not is_room(): return
	world = active_world
	avatars = Node3D.new()
	avatars.name = "WifiPlayers"
	world.add_child(avatars)
	city_loaded = true
	var number = int(guests.get(multiplayer.get_unique_id(),1))
	var at = Vector3(-384,.14,-105) if city_id=="moscow" else Vector3(-190,.22,-36.8)
	if city_id=="shanghai": at = Vector3(214,.2,85)
	if world.has_method("network_pose"): at = world.spawn
	var gap = Vector3((number-1)*1.8,0,1.5*float(number%2))
	world.player.stand_at(at+gap)
	roster_label = Label.new()
	roster_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roster_label.add_theme_font_size_override("font_size",15)
	roster_label.add_theme_color_override("font_color",Color("c5f0fb"))
	roster_label.add_theme_color_override("font_outline_color",Color("122436"))
	roster_label.add_theme_constant_override("outline_size",5)
	roster_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	world.hud.add_child(roster_label)
	roster_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	roster_label.offset_left = -260
	roster_label.offset_right = 260
	roster_label.offset_top = 18
	roster_label.offset_bottom = 48
	refresh_roster()

func refresh_roster() -> void:
	if not is_instance_valid(roster_label): return
	roster_label.text = "Wi‑Fi · %d/%d" % [room_count,room_capacity]
	if multiplayer.is_server():
		roster_label.text += "   ·   "+("В списке · " if listed else "")+room_address()

@rpc("authority","call_remote","reliable")
func set_count(count: int) -> void:
	room_count = clampi(count,1,MAX_CLIENTS+1)
	refresh_roster()

func broadcast_count() -> void:
	room_count = guests.size()
	refresh_roster()
	set_count.rpc(room_count)

func on_peer_left(peer: int) -> void:
	if is_arcade() and is_instance_valid(world) and world.get("arcade_network")!=null:
		world.arcade_network.remove_peer(peer)
		if multiplayer.is_server(): guests.erase(peer)
		tank_choices.erase(peer); broadcast_count()
		return
	if is_instance_valid(world) and world.get("football")!=null and multiplayer.is_server(): world.football.host_leave(peer)
	if is_instance_valid(remote.get(peer)):
		remote[peer].queue_free()
	remote.erase(peer)
	if multiplayer.is_server() and is_room():
		guests.erase(peer)
		drop_remote.rpc(peer)
		broadcast_count()

@rpc("authority","call_remote","reliable")
func drop_remote(peer: int) -> void:
	if is_instance_valid(remote.get(peer)): remote[peer].queue_free()
	remote.erase(peer)

func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	discovery.poll(now, city_id, Session.nickname, room_count,room_capacity)
	if waiting_since>0 and now-waiting_since>10500:
		handle_connection_loss("Не удалось подключиться. Проверь адрес и сеть Wi‑Fi.")
		return
	if not is_room() or not is_instance_valid(world): return
	if is_arcade():
		if world.get("arcade_network")!=null: world.arcade_network.advance(delta)
		return
	send_in -= delta
	if send_in<=0.0:
		send_in = .065
		var pose = sample_pose()
		if multiplayer.is_server():
			if guests.size()>1: receive_pose.rpc(1,1,pose)
		else:
			submit_pose.rpc_id(1,pose)
	if multiplayer.is_server() and guests.size()>1:
		weather_in -= delta
		if weather_in<=0:
			weather_in = 2.0
			var time: float = 0.0
			var weather_at: float = 0.0
			if world.has_method("network_clock"):
				var clock: Vector2 = world.network_clock()
				time = clock.x
				weather_at = clock.y
			elif city_id=="shanghai":
				time = world.clock; weather_at = world.weather.elapsed
			else:
				time = world.clock if city_id=="moscow" else world.city.phase_seconds
				weather_at = world.weather.elapsed if city_id=="moscow" else world.city.weather.elapsed
			receive_time.rpc(time,weather_at)

func sample_pose() -> Dictionary:
	if world.get("aviation")!=null and world.aviation.piloted!=null:
		return {"at":world.player.global_position,"heading":float(world.aviation.piloted.rotation.y),"bank":world.aviation.piloted.visual.rotation,"model":"","mode":"plane","nickname":Session.nickname,"character":world.family.active,"speed":0.0,"air":true}
	if world.has_method("network_pose"): return world.network_pose()
	if city_id=="shanghai":
		var car: CharacterBody3D = world.active_car
		return {"at":world.controlled_position(),"heading":car.rotation.y if car!=null else world.player.avatar.rotation.y,
			"bank":Vector3.ZERO,"model":str(car.get_meta("model_id","sedan")) if car!=null else "","mode":"car" if car!=null else "foot",
			"nickname":Session.nickname,"character":world.family.active,"speed":clampf(world.player.get_real_velocity().length(),0,9),"air":world.player.velocity.y>.7}
	var field = world.aviation if world.get("aviation")!=null and world.aviation.piloted!=null else (world.terminal.light_airfield if city_id=="moscow" else world.airport.light_airfield)
	var plane: CharacterBody3D = field.piloted
	var car: CharacterBody3D = world.active_car
	var player: CharacterBody3D = world.player
	var mode = "plane" if plane!=null else ("car" if car!=null else "foot")
	var model = ""
	if car!=null:
		model = str(car.get_meta("model_id","sedan")) if city_id=="moscow" else str(world.occupied.get("model","sedan"))
	return {"at":world.controlled_position(),"heading":plane.rotation.y if plane!=null else (car.rotation.y if car!=null else player.avatar.rotation.y),
		"bank":plane.visual.rotation if plane!=null else Vector3.ZERO,"model":model,"mode":mode,"nickname":Session.nickname,"character":world.family.active if world.get("family")!=null else "bakhtiyor",
		"speed":clampf(player.get_real_velocity().length(),0,9),"air":player.velocity.y>.7}

func valid_pose(pose: Dictionary) -> bool:
	var at = pose.get("at")
	var heading = pose.get("heading")
	var bank = pose.get("bank")
	var speed = pose.get("speed")
	var mode = pose.get("mode")
	var limit := 8000.0 if city_id=="fergana" else 2300.0
	return at is Vector3 and at.is_finite() and absf(at.x)<limit and absf(at.z)<limit and absf(at.y)<440 and heading is float and is_finite(heading) and bank is Vector3 and bank.is_finite() and speed is float and speed>=0 and speed<=9.0 and mode in ["foot","car","plane"] and pose.get("air") is bool and (mode!="car" or pose.get("model") in MODELS)

@rpc("any_peer","call_remote","unreliable_ordered")
func submit_pose(pose: Dictionary) -> void:
	var peer = multiplayer.get_remote_sender_id()
	if not is_room() or not multiplayer.is_server() or not guests.has(peer) or peer==1 or not valid_pose(pose): return
	if not remote.has(peer): restore_peer_timeout(peer)
	var nickname = pose.get("nickname","")
	pose["nickname"] = Session.clean_nickname(nickname.left(72)) if nickname is String else ""
	show_pose(peer,guests[peer],pose)
	receive_pose.rpc(peer,guests[peer],pose)

@rpc("authority","call_remote","unreliable_ordered")
func receive_pose(peer: int,number: int,pose: Dictionary) -> void:
	if peer==multiplayer.get_unique_id() or not valid_pose(pose): return
	if peer==1 and transport!=null and not remote.has(peer): restore_peer_timeout(1)
	show_pose(peer,number,pose)

func show_pose(peer: int,number: int,pose: Dictionary) -> void:
	if not is_instance_valid(world) or not is_instance_valid(avatars): return
	var actor = remote.get(peer)
	if not is_instance_valid(actor):
		actor = Ghost.new()
		actor.name = "WifiPlayer_%d" % peer
		avatars.add_child(actor)
		actor.install(world,number)
		remote[peer] = actor
	actor.update_pose(pose)

@rpc("authority","call_remote","unreliable_ordered")
func receive_time(time: float,weather_at: float) -> void:
	if not is_instance_valid(world) or not is_finite(time) or not is_finite(weather_at): return
	if world.has_method("apply_network_clock"):
		world.apply_network_clock(time,weather_at)
	elif city_id in ["moscow","shanghai"]:
		world.clock = time
		world.weather.set_elapsed(weather_at)
	else:
		if absf(world.city.phase_seconds-time)>1.6: world.city.restore_clock(time)
		world.city.weather.set_elapsed(weather_at)

func handle_connection_loss(message: String) -> void:
	var back = city_loaded
	if is_arcade(): get_tree().set_meta(&"ffc_return_arcade",true)
	close(not back)
	announce(message)
	if back:
		get_tree().paused = false
		get_node("/root/FfcLoading").back_to_menu.call_deferred()

func close(keep_search: bool = false) -> void:
	Session.remote_world_options.clear()
	room_capacity = Discovery.CAPACITY
	if is_instance_valid(world) and world.get("football")!=null and world.football.has_method("close_session"): world.football.close_session()
	status = ""
	waiting_since = 0
	city_loaded = false
	city_id = ""
	loading_scene = ""
	world = null
	if is_instance_valid(avatars): avatars.queue_free()
	avatars = null
	guests.clear()
	tank_choices.clear()
	remote.clear()
	room_count = 1
	listed = false
	discovery.stop_hosting()
	if not keep_search:
		discovery.stop_browsing()
	roster_label = null
	if transport!=null: transport.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	transport = null

@rpc("any_peer","call_remote","reliable")
func arcade_ready(nickname: String) -> void:
	var peer=multiplayer.get_remote_sender_id()
	if is_arcade() and multiplayer.is_server() and guests.has(peer) and is_instance_valid(world) and world.get("arcade_network")!=null: world.arcade_network.add_peer(peer,nickname)

@rpc("any_peer","call_remote","unreliable_ordered",2)
func arcade_input(packet: PackedByteArray) -> void:
	var peer=multiplayer.get_remote_sender_id()
	if is_arcade() and multiplayer.is_server() and guests.has(peer) and is_instance_valid(world) and world.get("arcade_network")!=null: world.arcade_network.receive_input(peer,packet)

@rpc("authority","call_remote","unreliable_ordered",2)
func arcade_state(packet: PackedByteArray) -> void:
	if is_arcade() and is_instance_valid(world) and world.get("arcade_network")!=null: world.arcade_network.receive_state(packet)

@rpc("any_peer","call_remote","reliable")
func arcade_action(action: String,value: int=0) -> void:
	var peer=multiplayer.get_remote_sender_id()
	if is_arcade() and multiplayer.is_server() and guests.has(peer) and is_instance_valid(world) and world.get("arcade_network")!=null: world.arcade_network.action(peer,action,value)

@rpc("authority","call_remote","reliable")
func arcade_names(names: Dictionary) -> void:
	if is_arcade() and is_instance_valid(world) and world.get("arcade_network")!=null: world.arcade_network.names=names

@rpc("authority","call_remote","unreliable",2)
func arcade_effect(from: Vector3,to: Vector3) -> void:
	if is_arcade() and is_instance_valid(world) and from.is_finite() and to.is_finite(): world.weapons.trail(from,to)

@rpc("authority","call_remote","reliable")
func arcade_restart() -> void:
	if is_arcade(): get_tree().paused=false; world=null; open_city(city_id)

@rpc("any_peer","call_remote","reliable")
func football_join(team: int,position_role: String="forward") -> void:
	var peer = multiplayer.get_remote_sender_id()
	if not is_room() or not multiplayer.is_server() or not guests.has(peer) or not is_instance_valid(world) or world.get("football")==null: return
	world.football.host_join(peer,team,position_role)

@rpc("any_peer","call_remote","reliable")
func football_leave() -> void:
	var peer = multiplayer.get_remote_sender_id()
	if is_room() and multiplayer.is_server() and guests.has(peer) and is_instance_valid(world) and world.get("football")!=null: world.football.host_leave(peer)

@rpc("any_peer","call_remote","reliable")
func football_kick(kind: String,direction: Vector3) -> void:
	var peer = multiplayer.get_remote_sender_id()
	if is_room() and multiplayer.is_server() and guests.has(peer) and is_instance_valid(world) and world.get("football")!=null: world.football.host_kick(peer,kind,direction)

@rpc("authority","call_remote","unreliable_ordered",1)
func football_state(state: Dictionary) -> void:
	if is_room() and is_instance_valid(world) and world.get("football")!=null: world.football.receive(state)

@rpc("authority","call_remote","reliable")
func football_roster(state: Dictionary) -> void:
	if is_room() and is_instance_valid(world) and world.get("football")!=null: world.football.receive(state)

@rpc("authority","call_remote","reliable")
func football_reply(accepted: bool,message: String) -> void:
	if is_room() and is_instance_valid(world) and world.get("football")!=null: world.football.reply(accepted,message)
