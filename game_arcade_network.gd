extends Node
const Session=preload("res://game_session.gd")
const PeerActor=preload("res://game_arcade_peer.gd")
class TankContext extends Node3D:
	var tank_match: Node
	var arcade_mode="tank"
	var active_car: CharacterBody3D
	var player: CharacterBody3D
	var vehicle_access: Node
	var football: Node
	var weapons: Node3D
	var professions: Node
	var hud: CanvasLayer
	var camera: Camera3D
	var touch_controls: Control
	var yaw=0.0
	var pitch=0.0
var world: Node3D
var lan: Node
var names: Dictionary={}
var send_in=0.0
var ready_in=0.0
var last_round=0
var last_packet_size=0
var server_paused=false
var interpolation: Dictionary={}
var tank_snapshot_received=false
var missile_models: Dictionary={}
var roster: Label
func authority() -> bool: return multiplayer.is_server()
func install(game: Node3D,link: Node) -> void:
	world=game; lan=link; name="ArcadeNetwork"; process_mode=Node.PROCESS_MODE_ALWAYS
	lan.world=world; lan.city_loaded=true; lan.remote.clear(); names[1]=Session.nickname
	if authority() and world.arcade_mode=="shooter": world.buy_left=25
	roster=Label.new(); roster.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; roster.mouse_filter=Control.MOUSE_FILTER_IGNORE
	roster.add_theme_font_size_override("font_size",13); roster.add_theme_constant_override("outline_size",4)
	world.overlay.add_child(roster); roster.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); roster.offset_top=-21; roster.offset_bottom=-2
	if not authority():
		if world.tank_controls!=null: world.tank_controls.set_physics_process(false)
		if world.arcade_mode in ["air","tank"]:
			controlled_body().position.x=(lan.guests.get(multiplayer.get_unique_id(),2)-1)*(25 if world.arcade_mode=="air" else 10)
		lan.arcade_ready.rpc_id(1,Session.nickname)
	world.weapons.trail_created.connect(func(a,b):
		if authority() and lan.guests.size()>1: lan.arcade_effect.rpc(a,b))
	last_round=world.round_number
func add_peer(id: int,title: String) -> void:
	if lan.remote.has(id): return
	names[id]=Session.clean_nickname(title); lan.arcade_names.rpc(names)
	var p=make_peer(id); p.label.text=names[id]
	if world.arcade_mode=="shooter":
		var counts=[1,0]
		for peer in lan.remote:
			if peer!=id: counts[lan.remote[peer].team]+=1
		p.team=0 if counts[0]<counts[1] else 1
		for bot in world.bots.duplicate():
			if bot.team==p.team:
				p.stand_at(bot.position); world.bots.erase(bot); bot.queue_free(); break
		colour_peer(p)
		p.set_meta("previous_score",world.score.duplicate())
	if world.arcade_mode=="football":
		p.stand_at(Vector3(0,.05,28)); p.destination=p.position
	lan.restore_peer_timeout(id)
func make_peer(id: int) -> CharacterBody3D:
	var p=PeerActor.new(); world.add_child(p); p.name="ArenaPeer_%d"%id; p.setup(names.get(id,"Игрок")); lan.remote[id]=p
	p.seen=Time.get_ticks_msec()
	p.view=Camera3D.new(); world.add_child(p.view); p.view.current=false
	if world.arcade_mode=="tank":
		p.vehicle=preload("res://game_arcade_tank_enemy.gd").new(); world.add_child(p.vehicle); p.vehicle.assemble_tank(); p.vehicle.fire_delay=0
		p.vehicle.position=Vector3((lan.guests.get(id,2)-1)*10,.05,50); p.set_seated(true)
		p.context=TankContext.new(); world.add_child(p.context)
		p.context.active_car=p.vehicle; p.context.player=p; p.context.vehicle_access=world.vehicle_access; p.context.football=world.football
		p.context.weapons=world.weapons; p.context.hud=world.hud; p.context.camera=p.view
		p.context.tank_match=world.tank_match
		p.cannon=preload("res://game_player_tank.gd").mount(p.context); p.cannon.set_process(false); p.cannon.set_physics_process(false); p.cannon.layer.hide()
		if authority():world.tank_match.replace_bot(p,lan.tank_choices.get(id,-1))
	elif world.arcade_mode=="air":
		p.vehicle=preload("res://game_arcade_aircraft.gd").new(); world.add_child(p.vehicle); p.vehicle.install_job(true)
		p.vehicle.park(Vector3.ZERO,0); p.vehicle.position=Vector3((lan.guests.get(id,2)-1)*25,170,220); p.vehicle.grounded=false; p.vehicle.speed=85; p.vehicle.throttle=.72
		p.vehicle.gear_fraction=0; p.vehicle.visual.landing_gear.hide(); p.set_seated(true)
	elif world.arcade_mode=="shooter":
		p.gear=preload("res://game_weapons.gd").new(); world.add_child(p.gear); p.gear.assemble(p); p.gear.select_slot(1); p.gear.rounds[1]=12; p.gear.reserves[1]=60
		p.gear.trail_created.connect(func(a,b):
			if authority() and lan.guests.size()>1: lan.arcade_effect.rpc(a,b))
		p.gear.used_weapon.connect(func(_bat,_hit):
			if not authority(): return
			for actor in p.gear.affected_victims:
				if (actor in world.bots or actor in humans()) and world.actor_team(actor)!=p.team and actor.get("health")==0 and not actor.get_meta("arena_reward",false):
					actor.set_meta("arena_reward",true); p.cash+=200)
	return p
func colour_peer(p: CharacterBody3D) -> void:
	for top in p.avatar.tops: top.material_override=p.avatar.finish_for(Color("387aaf") if p.team==0 else Color("a75042"),true)
	if p.avatar.has_method("set_team_colour"): p.avatar.set_team_colour(Color("387aaf") if p.team==0 else Color("a75042"))
func remove_peer(id: int) -> void:
	var p=lan.remote.get(id)
	if is_instance_valid(p):
		if authority() and world.arcade_mode=="football": world.football.host_leave(id)
		if authority() and world.arcade_mode=="tank":world.tank_match.restore_bot(p)
		if authority() and world.arcade_mode=="shooter":
			var bot=preload("res://game_arcade_bot.gd").new(); world.add_child(bot); bot.setup(world,world.bots.size(),p.team); bot.position=p.position; world.bots.append(bot)
		for key in ["vehicle","gear","view","context"]:
			var item=p.get(key)
			if is_instance_valid(item): item.queue_free()
		p.queue_free()
	lan.remote.erase(id); names.erase(id)
func humans() -> Array:
	var result: Array=[world.player]
	for p in lan.remote.values():
		if is_instance_valid(p): result.append(p)
	return result
func planes() -> Array:
	var result: Array=[world.plane]
	for p in lan.remote.values():
		if is_instance_valid(p.vehicle): result.append(p.vehicle)
	return result
func air_target(from: Node3D) -> CharacterBody3D:
	var best=world.plane; var distance=INF
	for p in planes():
		if p.hull<=0: continue
		var gap=p.position.distance_squared_to(from.position)
		if gap<distance: distance=gap; best=p
	return best
func advance(delta: float) -> void:
	var role="Хост" if authority() else "Гость"
	if world.arcade_mode=="shooter": role="Красные" if world.local_team==1 else "Синие"
	roster.text="Wi-Fi · %d / %d · %s"%[lan.room_count,lan.room_capacity,role]
	ready_in-=delta
	if not authority() and ready_in<=0 and lan.remote.is_empty(): ready_in=1; lan.arcade_ready.rpc_id(1,Session.nickname)
	if authority():
		if world.arcade_mode=="shooter" and last_round!=world.round_number:
			last_round=world.round_number
			for p in lan.remote.values(): reset_round(p)
		if not get_tree().paused and not world.finished:
			for p in lan.remote.values(): simulate_peer(p,delta)
	else:
		for item in interpolation.values():
			var node=item.node
			if is_instance_valid(node): node.global_transform=node.global_transform.interpolate_with(item.target,1-exp(-delta*16))
		for p in lan.remote.values():
			p.avatar.rotation.y=p.heading; p.avatar.animate(delta,Vector2(p.velocity.x,p.velocity.z).length(),false)
			if p.gear!=null:
				p.view.global_transform=Transform3D(Basis(Vector3.UP,p.heading-PI),p.position+Vector3.UP*1.55)
				p.gear.release_trigger(); p.gear.tick(delta,p.view,p.health>0,true)
		if world.arcade_mode=="air" and is_instance_valid(world.enemy): world.enemy.visual.global_transform=world.enemy.global_transform
		for model in missile_models.values():
			model.set_meta("smoke",float(model.get_meta("smoke",0))-delta)
			if float(model.get_meta("smoke",0))<=0:
				model.set_meta("smoke",.12); world.weapons.make_pulse(model.position,Color("eea458"),.2,.65,.3)
	send_in-=delta
	if send_in>0: return
	send_in=.065
	if authority():
		if lan.guests.size()>1: lan.arcade_state.rpc(pack_state())
	else: lan.arcade_input.rpc_id(1,pack_input())
func reset_round(p: CharacterBody3D) -> void:
	if p.health<=0:p.owned.assign([1]);p.equipped=1;p.body_armor=0;p.set_meta("arena_grenades",[0,0,0])
	p.heal(); p.set_meta("arena_reward",false); p.stand_at(Vector3(-24 if p.team==0 else 25,.05,12))
	var previous: Array=p.get_meta("previous_score",[0,0]); p.cash+=1200 if world.score[p.team]>previous[p.team] else 800; p.set_meta("previous_score",world.score.duplicate())
	for slot in p.owned: p.gear.rounds[slot]=p.gear.ITEMS[slot].clip; p.gear.reserves[slot]=30 if slot==6 else 240
	p.gear.select_slot(p.equipped)
func simulate_peer(p: CharacterBody3D,delta: float) -> void:
	if Time.get_ticks_msec()-p.seen>1200: p.firing=false; p.rocket=false; p.aiming=false
	if world.arcade_mode=="tank":
		if Time.get_ticks_msec()-p.seen>500:p.cannon.clear_aux()
		p.context.yaw=p.yaw; p.context.pitch=p.pitch; p.cannon.held_fire=p.firing; p.cannon.held_zoom=p.aiming; p.cannon.advance(delta)
	elif world.arcade_mode=="air":
		p.set_meta("cooldown",maxf(0,float(p.get_meta("cooldown",0))-delta)); p.set_meta("rocket_in",maxf(0,float(p.get_meta("rocket_in",0))-delta))
		var offset=world.enemy.position-p.vehicle.position if is_instance_valid(world.enemy) else Vector3.ZERO
		var aligned=offset.length()>0 and (-p.vehicle.global_basis.z).dot(offset.normalized())>.94 and offset.length()<1100 and world.ray(p.vehicle.position,world.enemy.position).is_empty()
		var lock=clampf(float(p.get_meta("lock",0))+delta*(.8 if aligned else -1.4),0,1); p.set_meta("lock",lock)
		if p.firing: fire_air(p,false)
		if p.rocket and lock>=.99: fire_air(p,true)
	elif world.arcade_mode=="shooter":
		p.view.global_transform=Transform3D(Basis.from_euler(Vector3(p.pitch,p.yaw,0)),p.position+Vector3.UP*1.55)
		p.avatar.rotation.y=p.heading; p.avatar.animate(delta,Vector2(p.velocity.x,p.velocity.z).length(),false)
		p.gear.set_trigger(p.firing and world.buy_left<=0 and world.round_wait<=0 and not world.finished); p.gear.tick(delta,p.view,p.health>0,p.aiming)
func fire_air(p: CharacterBody3D,rocket: bool) -> void:
	if not is_instance_valid(world.enemy) or p.vehicle.hull<=0: return
	var direction=p.vehicle.forward(); var at=p.vehicle.position+Vector3.UP*1.52+direction*8
	if rocket:
		if float(p.get_meta("rocket_in",0))>0 or float(p.get_meta("lock",0))<.99 or world.missiles.size()>=4: return
		var missile=preload("res://game_air_missile.gd").new(); world.add_child(missile); missile.flight_speed=245; missile.guiding=4.5; missile.remaining=7; missile.turn_rate=1.05
		missile.launch(at,direction,p.vehicle.get_rid()); world.missiles.append(missile); p.set_meta("rocket_in",2.5); p.set_meta("lock",.4)
	else:
		if float(p.get_meta("cooldown",0))>0: return
		var to=at+direction*800; var hit=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at,to,1|8,[p.vehicle.get_rid()]))
		world.weapons.trail(at,hit.get("position",to)); world.weapons.affect(hit,18,direction,&"bullet"); p.set_meta("cooldown",.13); p.shots_fired+=1
func action(peer: int,command: String,value: int) -> void:
	var p=lan.remote.get(peer)
	if not is_instance_valid(p): return
	if command=="utility_buy" and world.utilities!=null:world.utilities.buy(p,value);return
	if command=="utility_throw" and world.utilities!=null:world.utilities.throw_from(p,value,-p.view.global_basis.z);return
	if command=="unarmed" and world.arcade_mode=="shooter":p.equipped=-1;p.gear.select_slot(-1);return
	if command=="rocket" and world.arcade_mode=="air": fire_air(p,true)
	elif command=="reload" and p.gear!=null: p.gear.begin_reload()
	elif command=="buy" and world.arcade_mode=="shooter" and p.health>0 and value in preload("res://game_arcade_armory.gd").STOCK:
		if value not in p.owned:
			var price=preload("res://game_arcade_armory.gd").STOCK[value]
			if world.buy_left<=0 or p.cash<price: return
			p.cash-=price; p.owned.append(value); p.gear.rounds[value]=p.gear.ITEMS[value].clip; p.gear.reserves[value]=30 if value==6 else 180
		p.equipped=value; p.gear.select_slot(value)
func request(command: String,value=0) -> void: lan.arcade_action.rpc_id(1,command,value)

func write_vector(s: StreamPeerBuffer,v: Vector3) -> void:
	s.put_float(v.x); s.put_float(v.y); s.put_float(v.z)
func read_vector(s: StreamPeerBuffer) -> Vector3: return Vector3(s.get_float(),s.get_float(),s.get_float())
func write_pose(s: StreamPeerBuffer,t: Transform3D) -> void:
	write_vector(s,t.origin); var q=t.basis.get_rotation_quaternion().normalized()
	s.put_float(q.x); s.put_float(q.y); s.put_float(q.z); s.put_float(q.w)
func read_pose(s: StreamPeerBuffer) -> Transform3D:
	var p=read_vector(s); var q=Quaternion(s.get_float(),s.get_float(),s.get_float(),s.get_float())
	return Transform3D(Basis(q.normalized()) if q.length_squared()>.1 else Basis.IDENTITY,p)
func controlled_body() -> CharacterBody3D:
	return world.plane if world.arcade_mode=="air" else (world.active_car if world.arcade_mode=="tank" else world.player)
func pack_input() -> PackedByteArray:
	var s=StreamPeerBuffer.new(); var body=controlled_body(); s.put_u8(1); write_pose(s,body.global_transform); write_vector(s,body.velocity)
	s.put_float(world.yaw); s.put_float(world.pitch)
	var q=world.air_aim.get_rotation_quaternion().normalized(); s.put_float(q.x); s.put_float(q.y); s.put_float(q.z); s.put_float(q.w)
	var fire=world.tank_controls.held_fire if world.arcade_mode=="tank" else (world.fire_held or world.touch_controls.held("fire"))
	var menu=world.panel.visible or (world.mode_controls_menu!=null and world.mode_controls_menu.is_open()) or (world.armory!=null and world.armory.panel.visible) or (world.arcade_mode=="football" and world.football.ui.panel.visible)
	var aiming=world.shooter_aim if world.arcade_mode=="shooter" else world.touch_controls.held("aim")
	if world.arcade_mode=="tank":aiming=world.tank_controls.zoomed()
	var flags=(1 if fire else 0)|(2 if aiming else 0)|(4 if world.rocket_held or world.touch_controls.held("rocket") else 0)
	if world.crashed: flags|=8
	var sequence=0
	if world.arcade_mode=="tank":
		var input=world.tank_controls
		if input.aux_held:flags|=64
		sequence=(input.aux_seq<<8)|(input.skill_seq<<12)
	s.put_u16(((preload("res://game_armor.gd").selected(world.get_tree())<<4) if world.arcade_mode=="tank" else 0) | sequence | (0 if menu else flags)); s.put_float(world.player.heading)
	s.put_float(float(body.get("speed")) if body.get("speed")!=null else 0.0); s.put_float(float(body.get("throttle")) if body.get("throttle")!=null else 0.0); s.put_float(float(body.get("bank")) if body.get("bank")!=null else 0.0)
	s.put_u16(world.air_hull if world.arcade_mode=="air" else (world.active_car.durability if world.arcade_mode=="tank" else world.player.health))
	return s.data_array
func receive_input(id: int,packet: PackedByteArray) -> void:
	if packet.size()!=85 or not lan.remote.has(id): return
	var s=StreamPeerBuffer.new(); s.data_array=packet
	if s.get_u8()!=1: return
	var t=read_pose(s); var velocity=read_vector(s); var yaw=s.get_float(); var pitch=s.get_float()
	var aim=Quaternion(s.get_float(),s.get_float(),s.get_float(),s.get_float()); var flags=s.get_u16(); var heading=s.get_float()
	var speed=s.get_float(); var throttle=s.get_float(); var bank=s.get_float()
	var health=s.get_u16()
	if not t.origin.is_finite() or not t.basis.is_finite() or not velocity.is_finite() or not is_finite(yaw) or not is_finite(pitch) or not is_finite(heading) or not is_finite(speed) or not is_finite(throttle) or not is_finite(bank): return
	if absf(t.origin.x)>1600 or absf(t.origin.z)>1600 or t.origin.y< (-5 if world.arcade_mode=="tank" else -1) or t.origin.y>1110: return
	var p=lan.remote[id]; var body=p.vehicle if p.vehicle!=null else p
	if world.arcade_mode in ["air","tank"] and not p.get_meta("spawn_confirmed",false):
		if world.arcade_mode=="tank" and not p.has_meta("chosen_armor"):
			body.configure((flags>>4)&3)
			p.set_meta("chosen_armor",true)
		if body.position.distance_to(t.origin)>3: return
		p.set_meta("spawn_confirmed",true)
	if world.arcade_mode=="air": body.hull=mini(body.hull,0 if flags&8 else health)
	elif world.arcade_mode=="tank": pass # Host owns armour and damage.
	else: p.health=mini(p.health,health)
	var dt=clampf((Time.get_ticks_msec()-p.seen)/1000.0,.03,.5); var limit=160 if world.arcade_mode=="air" else (45 if world.arcade_mode=="tank" else 10)
	if world.arcade_mode=="tank" and body.disabled:
		p.seen=Time.get_ticks_msec()
		p.firing=false
		return
	var pinned=false
	if world.arcade_mode=="tank":
		pinned=body.kit.immobile()
		var input=p.cannon
		var alt=(flags>>8)&15
		var skill=(flags>>12)&15
		input.aux_pending=input.aux_pending or alt!=input.aux_seq
		input.skill_pending=input.skill_pending or skill!=input.skill_seq
		input.aux_seq=alt
		input.skill_seq=skill
		input.aux_held=bool(flags&64)
	if not pinned and body.position.distance_to(t.origin)<=limit*dt+3:
		body.global_transform=t; body.velocity=velocity.limit_length(limit)
		if body.get("speed")!=null: body.speed=clampf(speed,0,limit)
		if world.arcade_mode=="air": body.throttle=clampf(throttle,0,1); body.bank=clampf(bank,-1.2,1.2); body.visual.rotation.z=body.bank
	p.destination=p.position; p.yaw=yaw; p.pitch=clampf(pitch,-1.5,1.5); p.heading=heading
	p.firing=bool(flags&1); p.aiming=bool(flags&2); p.rocket=bool(flags&4); p.seen=Time.get_ticks_msec()

func pack_state() -> PackedByteArray:
	var s=StreamPeerBuffer.new(); s.put_u8(3); s.put_float(world.time_left); s.put_u16(world.round_number); s.put_u8(world.score[0]); s.put_u8(world.score[1]); s.put_float(world.buy_left); s.put_u8(world.kills)
	s.put_u8(1 if world.finished else 0); s.put_u8(1 if get_tree().paused else 0)
	var ids=[1]; ids.append_array(lan.remote.keys()); s.put_u8(ids.size())
	var fleet=[]
	for id in ids:
		var own=id==1; var p=world.player if own else lan.remote[id]; var body=controlled_body() if own else (p.vehicle if p.vehicle!=null else p)
		if world.arcade_mode=="tank":fleet.append(body)
		s.put_u32(id); s.put_u8((world.local_team if own else p.team) | (((body.model_index<<1) | (8 if body.get_meta("spotted",false) else 0)) if world.arcade_mode=="tank" else 0)); write_pose(s,body.global_transform); write_vector(s,body.velocity)
		s.put_float(p.heading); s.put_u16(world.air_hull if own and world.arcade_mode=="air" else (body.hull if world.arcade_mode=="air" else (body.durability if world.arcade_mode=="tank" else p.health)))
		s.put_u32(body.impact_report if world.arcade_mode=="tank" else (world.match_cash if own else p.cash))
		var owned=world.match_owned if own else p.owned; var mask=0
		for slot in owned: mask|=1<<slot
		s.put_u16(mask); s.put_u8(world.weapons.selected if own else p.equipped)
		var weapon=world.weapons if own else p.gear
		for slot in 9: s.put_u16(weapon.rounds[slot] if weapon!=null else 0); s.put_u16(weapon.reserves[slot] if weapon!=null else 0)
		s.put_float(weapon.reload_left if weapon!=null else 0)
		s.put_u8(p.body_armor);var grenades=p.get_meta("arena_grenades",[0,0,0])
		for count in grenades:s.put_u8(count)
		s.put_float(float(p.get_meta("blind_left",0)))
		if world.arcade_mode=="tank": s.put_float(body.turret.global_rotation.y); s.put_float(body.gun.rotation.x); s.put_float(body.fire_delay)
		else: s.put_float(float(body.get("speed")) if body.get("speed")!=null else 0); s.put_float(float(body.get("throttle")) if body.get("throttle")!=null else 0); s.put_float(world.lock if own else float(p.get_meta("lock",0)))
	var actors: Array=world.tanks if world.arcade_mode=="tank" else (world.bots if world.arcade_mode=="shooter" else ([world.enemy] if is_instance_valid(world.enemy) else []))
	s.put_u8(actors.size())
	for actor in actors:
		write_pose(s,actor.global_transform); s.put_u16(actor.health if actor.get("health")!=null else actor.durability)
		s.put_u8((actor.team if actor.get("team")!=null else 1) | (((actor.model_index<<1) | (8 if actor.get_meta("spotted",false) else 0)) if world.arcade_mode=="tank" else 0))
		s.put_float(actor.avatar.rotation.y if actor.get("avatar")!=null else (actor.turret.global_rotation.y if actor.get("turret")!=null else 0))
		s.put_float(actor.velocity.length())
		s.put_u8(actor.weapon_slot if actor.get("weapon_slot")!=null else 255);s.put_u8(int(actor.get("body_armor")) if actor.get("body_armor")!=null else 0)
	var rockets: Array=world.missiles.duplicate()
	if is_instance_valid(world.enemy) and world.arcade_mode=="air" and is_instance_valid(world.enemy.visual.missile): rockets.append(world.enemy.visual.missile)
	s.put_u8(mini(5,rockets.size()))
	for i in mini(5,rockets.size()): write_pose(s,rockets[i].global_transform)
	if world.arcade_mode=="shooter":world.utilities.write(s)
	if world.arcade_mode=="tank":
		s.put_u32(world.destroyed_cover)
		fleet.append_array(actors)
		for unit in fleet:unit.kit.write_state(s,fleet)
		s.put_u8(world.tank_match.winner+1)
		for i in 2:s.put_u8(roundi(world.tank_match.progress[i]*100.)+(128 if world.tank_match.contested[i] else 0))
	last_packet_size=s.data_array.size(); return s.data_array
func receive_state(packet: PackedByteArray) -> void:
	if authority() or packet.size()<16 or packet.size()>1200: return
	var s=StreamPeerBuffer.new(); s.data_array=packet
	if s.get_u8()!=3: return
	world.time_left=s.get_float(); var round=s.get_u16(); world.score=[s.get_u8(),s.get_u8()]; var buy=s.get_float(); world.kills=s.get_u8(); var done=s.get_u8()!=0; server_paused=s.get_u8()!=0
	if world.arcade_mode=="shooter" and round!=last_round: world.round_number=round-1; world.start_round(); last_round=round
	world.round_number=round; world.buy_left=buy
	if world.arcade_mode=="tank":world.tank_match.team_size=round
	var peers=s.get_u8()
	if peers<1 or peers>4: return
	var seen=[]
	var fleet=[]
	for i in peers:
		if s.get_available_bytes()<118: return
		var id=s.get_u32(); var team=s.get_u8(); var t=read_pose(s); var velocity=read_vector(s); var heading=s.get_float(); var hp=s.get_u16(); var cash=s.get_u32(); var mask=s.get_u16(); var equipped=s.get_u8()
		var armor_model=(team>>1)&3
		var spotted=(team&8)!=0
		if world.arcade_mode=="tank":team=team&1
		if equipped==255:equipped=-1
		var loaded: Array[int]=[]; var reserve: Array[int]=[]
		for slot in 9: loaded.append(s.get_u16()); reserve.append(s.get_u16())
		var reload=s.get_float();var armor=s.get_u8();var grenades=[s.get_u8(),s.get_u8(),s.get_u8()];var blind=s.get_float(); var a=s.get_float(); var b=s.get_float(); var c=s.get_float()
		var own=id==multiplayer.get_unique_id(); var p=world.player if own else lan.remote.get(id)
		if not own and not is_instance_valid(p): p=make_peer(id)
		var body=controlled_body() if own else (p.vehicle if p.vehicle!=null else p)
		p.body_armor=armor;p.set_meta("arena_grenades",grenades);p.set_meta("blind_left",blind)
		if world.arcade_mode=="tank":
			fleet.append(body)
			body.set_meta("spotted",spotted)
			body.impact_report=cash
		seen.append(id)
		if own:
			if world.arcade_mode=="tank":
				body.set_meta("kit_pose",t)
				if not tank_snapshot_received:world.yaw=PI if team==1 else 0.
			if body.position.distance_to(t.origin)>2.5 or hp<=0: body.global_transform=t
			if world.arcade_mode!="tank":world.match_cash=cash
			world.match_owned.clear()
			for slot in 9:
				if mask&(1<<slot): world.match_owned.append(slot)
			if equipped>=-1 and equipped<9 and world.weapons.selected!=equipped: world.weapons.select_slot(equipped)
			world.equipped_slot=equipped
			world.weapons.rounds.assign(loaded); world.weapons.reserves.assign(reserve); world.weapons.reload_left=reload
		else:
			p.team=team; p.destination=t.origin; p.heading=heading; p.label.text=names.get(id,"Игрок")
			if p.get_meta("coloured_team",-1)!=team: colour_peer(p); p.set_meta("coloured_team",team)
			interpolation[id]={"node":body,"target":t}; body.velocity=velocity
			if p.gear!=null:
				if p.gear.selected!=equipped: p.gear.select_slot(equipped)
				p.gear.rounds.assign(loaded); p.gear.reserves.assign(reserve); p.gear.reload_left=reload
		if world.arcade_mode=="tank":
			body.configure(armor_model);body.durability=hp; body.disabled=hp<=0; body.turret.global_rotation.y=a; body.gun.rotation.x=b; body.fire_delay=c
			body.team=team
			body.sync_wreck(tank_snapshot_received)
		elif world.arcade_mode=="air":
			body.hull=hp; body.speed=a; body.throttle=b
			if own: world.lock=c
		else: p.health=hp
		if own:
			if world.local_team!=team:
				p.team=team; colour_peer(p)
			world.local_team=team
	for id in lan.remote.keys():
		if id not in seen: remove_peer(id)
	if s.get_available_bytes()<1: return
	var count=s.get_u8()
	if count>(9 if world.arcade_mode=="tank" else 6) or s.get_available_bytes()<count*41: return
	var actors: Array=world.tanks if world.arcade_mode=="tank" else (world.bots if world.arcade_mode=="shooter" else ([world.enemy] if is_instance_valid(world.enemy) else []))
	while actors.size()>count:
		var actor=actors.pop_back(); actor.queue_free()
		if world.arcade_mode=="air": world.enemy=null
	while actors.size()<count:
		if world.arcade_mode=="tank": world.spawn_tank(); actors=world.tanks
		elif world.arcade_mode=="air": world.spawn_air_enemy(); actors=[world.enemy]
		else:
			var actor=preload("res://game_arcade_bot.gd").new(); world.add_child(actor); actor.setup(world,actors.size(),1); world.bots.append(actor); actors=world.bots
	for i in count:
		var t=read_pose(s); var hp=s.get_u16(); var team=s.get_u8(); var heading=s.get_float(); var speed=s.get_float(); var actor=actors[i]
		var weapon_slot=s.get_u8();var armor=s.get_u8()
		interpolation[-i-1]={"node":actor,"target":t}
		if world.arcade_mode=="tank":
			actor.set_meta("spotted",bool(team&8))
			actor.configure((team>>1)&3)
			actor.durability=hp
			actor.disabled=hp<=0
			if actor.disabled:actor.global_transform=t
			actor.turret.global_rotation.y=heading
			actor.team=team&1
			actor.sync_wreck(tank_snapshot_received)
		elif world.arcade_mode=="air": actor.health=hp; actor.defeated=hp<=0; actor.visual.global_transform=t
		else:
			if actor.team!=team: actor.team=team; colour_peer(actor)
			actor.avatar.rotation.y=heading; actor.avatar.animate(.065,speed,false)
			actor.body_armor=armor
			if weapon_slot<9 and actor.weapon_slot!=weapon_slot:actor.weapon_slot=weapon_slot;actor.equip(world.weapons.copy_equipment(weapon_slot),world.weapons.shot_sound.stream,i)
			if hp>0:
				actor.avatar.hold_weapon(0,false,0);actor.sidearm.global_position=actor.avatar.right_hand.global_position;actor.sidearm.global_basis=Basis(Vector3.UP,heading+PI);actor.sidearm.show()
			if hp<=0 and not actor.defeated: actor.receive_weapon_hit(999,Vector3.ZERO)
			actor.health=hp
	if world.arcade_mode=="tank":
		tank_snapshot_received=true
		world.tanks=actors
		world.tank_match.alive=[world.tank_match.team_size-world.score[1],world.tank_match.team_size-world.score[0]]
	if s.get_available_bytes()<1: return
	var rockets=s.get_u8()
	if world.arcade_mode=="tank" and rockets==0 and s.get_available_bytes()>=4:
		var broken_mask=s.get_u32()
		if broken_mask!=world.destroyed_cover:
			for item in world.breakables:
				if broken_mask&(1<<item.index):item.break_cover()
	if rockets>5 or s.get_available_bytes()<rockets*28: return
	for i in rockets:
		var pose=read_pose(s)
		if not missile_models.has(i):
			var model=preload("res://game_air_missile.gd").new(); world.add_child(model); model.launch(pose.origin,-pose.basis.z); missile_models[i]=model
		missile_models[i].global_transform=pose
	for i in missile_models.keys():
		if i>=rockets: missile_models[i].queue_free(); missile_models.erase(i)
	if world.arcade_mode=="tank":
		fleet.append_array(actors)
		if s.get_available_bytes()==preload("res://game_tank_kit.gd").STATE_BYTES*fleet.size()+3:
			for unit in fleet:
				unit.kit.read_state(s,fleet,world)
			world.tank_match.winner=s.get_u8()-1
			for i in 2:
				var cap=s.get_u8()
				world.tank_match.progress[i]=(cap&127)*.01
				world.tank_match.contested[i]=bool(cap&128)
			var local=world.active_car
			if local.kit.immobile():local.global_transform=local.get_meta("kit_pose",local.global_transform)
	if world.arcade_mode=="shooter":world.utilities.read(s)
	if done and not world.finished:
		if world.arcade_mode=="shooter":world.finish_shooter_match()
		elif world.arcade_mode=="tank" and world.tank_match.winner>=0:world.tank_match.finish_capture()
		else:world.finish("Матч окончен","Бой завершён")
	world.refresh_ui()
