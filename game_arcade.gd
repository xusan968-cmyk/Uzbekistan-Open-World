extends Node3D
## Standalone arenas: no city, career, crowd, traffic, weather or police managers.
const Session=preload("res://game_session.gd")
const Motion=preload("res://game_motion.gd")
const Catalog=preload("res://game_arcade_catalog.gd")
const SHOOTER_WIN_SCORE=5
@export_enum("football","tank","air","shooter") var arcade_mode="football"

class LocalFamily extends RefCounted:
	var outfit=[1,0,0,0,0]
	var active="bakhtiyor"
	func close_phone() -> void: pass
class LocalState extends Node:
	var active=false
	var level=0
	var local_slot=-1
	func is_busy() -> bool: return false
	func advance(_delta: float) -> void: pass
class PauseKeys extends Node:
	var world: Node3D
	func _input(event: InputEvent) -> void:
		if world.mode_controls_menu!=null and world.mode_controls_menu.is_open():return
		if get_tree().paused and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
			world.pause_game(false); get_viewport().set_input_as_handled()
class ArenaHud extends CanvasLayer:
	var phone=Control.new()
	var scope: Control
	var sight=Control.new()
	var controls=Label.new()

var persistence_enabled=false
var player: CharacterBody3D
var weapons: Node3D
var camera: Camera3D
var active_car: CharacterBody3D
var personal_car: CharacterBody3D
var plane: CharacterBody3D
var initial_hull=100
var air_hull: int:
	get: return plane.hull if is_instance_valid(plane) else initial_hull
	set(value):
		initial_hull=value
		if is_instance_valid(plane): plane.hull=value
var hud: CanvasLayer
var football: Node
var law: Node
var story: Node
var vehicle_access: Node
var family=LocalFamily.new()
var weather=LocalState.new()
var first_person: Node
var professions: Node
var mechanics: Node
var scope_active=false
var tank_controls: Node
var breakables:Array=[]
var destroyed_cover=0
var tank_match: Node
var touch_controls: Control
var yaw=0.0
var pitch=-.12
var clock=600.0
var bots: Array=[]
var tanks: Array=[]
var enemy: CharacterBody3D
var missiles: Array=[]
var gun_in=0.0
var rocket_in=0.0
var lock=0.0
var lock_clear=false
var think_in=0.0
var shooter_aim=false
var fire_held=false
var air_yaw=0.0
var air_pitch=.18
var air_aim=Basis.IDENTITY
var rocket_held=false
var mouse_capture_frame=-10
var flight_marker: Label
var radar: Control
var combat_hud: Control
var air_camera_basis=Basis.IDENTITY
var score=[0,0]
var kills=0
var spawned=0
var round_number=0
var time_left=240.0
var round_wait=0.0
var finished=false
var ready_for_play=false
var status: Label
var hint: Label
var notice: Label
var reticle: Label
var target_marker: Label
var overlay: CanvasLayer
var panel: PanelContainer
var panel_title: Label
var panel_detail: Label
var restart_button: Button
var return_button: Button
var resume_button: Button
var pause_button: Button
var ui_in=0.0
var notice_left=0.0
var materials: Dictionary={}
var armory: CanvasLayer
var shooter_hud: Control
var match_cash=0
var match_owned: Array[int]=[1]
var shooter_tactics = preload("res://game_shooter_tactics.gd").new()
var shooter_difficulty = 1
var equipped_slot=1
var utilities: Node3D
var bot_economy: Dictionary={}
var buy_left=0.0
var arcade_network: Node
var local_team=0
var map_id=""
var crashed=false
var mode_controls=preload("res://game_mode_controls.gd").new()
var mode_controls_menu: CanvasLayer
var controls_button: Button

func _ready() -> void:
	Session.load_preferences()
	shooter_difficulty = Session.shooter_difficulty
	mode_controls.install(arcade_mode)
	map_id=preload("res://game_arcade_maps.gd").selected(get_tree(),arcade_mode)
	get_node("/root/FfcAwards").begin_arcade()
	Session.arcade_world_options=Session.WORLD_DEFAULTS.duplicate()
	Session.arcade_world_options.merge({"police":false,"npc_limit":0,"traffic_limit":0,"invincible_player":false,"invincible_car":false,"infinite_fuel":true},true)
	player=preload("res://game_arcade_peer.gd").new() if arcade_mode=="shooter" else preload("res://game_player.gd").new(); player.name="Player"; add_child(player)
	if arcade_mode=="shooter": player.setup(Session.nickname); player.label.hide()
	player.avatar.dress(family.outfit); player.avatar.set_character_identity("bakhtiyor")
	weapons=preload("res://game_weapons.gd").new(); weapons.name="ArenaWeapons"; add_child(weapons); weapons.assemble(player)
	camera=Camera3D.new(); camera.current=true; camera.far=1500 if arcade_mode=="air" else (540 if arcade_mode=="tank" else 240); camera.near=.5 if arcade_mode=="air" else .08; add_child(camera)
	law=LocalState.new(); story=LocalState.new(); vehicle_access=LocalState.new(); football=LocalState.new()
	for node in [law,story,vehicle_access,football,weather]: add_child(node)
	hud=ArenaHud.new(); hud.layer=10; add_child(hud)
	hud.scope=preload("res://game_scope.gd").new()
	for widget in [hud.phone,hud.scope,hud.sight,hud.controls]: hud.add_child(widget); widget.hide()
	hud.scope.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	setup_light(); build_arena(); build_ui()
	touch_controls=preload("res://game_arcade_touch.gd").new(); overlay.add_child(touch_controls); touch_controls.install(self)
	if touch_controls.mobile:
		hint.text="Стик — направление · ↑/↓ — тангаж · ➤ — ракета · ⊕ — пулемёт · ◎ — приближение" if arcade_mode=="air" else "Стик — движение · ⇈ — бег · ↑ — прыжок · ⊕ — огонь · ◎ — прицел · ↻ — перезарядка"
	if arcade_mode=="football":
		football.queue_free(); football=preload("res://game_arcade_football.gd").new(); add_child(football)
		player.stand_at(Vector3(0,.04,0))
		football.install(self,{"name":"FFC Arena","at":Vector3.ZERO,"gate":Vector3(0,0,30),"yaw":0.0,"length":84.0,"width":52.0})
		mode_controls_menu=football.controls_menu
		football.open_lobby(); hint.hide(); reticle.hide(); touch_controls.hide()
		camera.position=Vector3(0,25,48); camera.look_at(Vector3.ZERO)
	elif arcade_mode=="tank":
		active_car=preload("res://game_arcade_tank_enemy.gd").new(); add_child(active_car); active_car.assemble_tank(preload("res://game_armor.gd").selected(get_tree()));active_car.team=0
		active_car.position=Vector3(0,.05,50);  active_car.fire_delay=0
		player.set_seated(true); tank_controls=preload("res://game_player_tank.gd").mount(self)
		tank_match=preload("res://game_arcade_tank_match.gd").new();add_child(tank_match);tank_match.install(self);pitch=-.031;reticle.hide();hint.hide();touch_controls.layout();notice.offset_top=87;status.hide()
	elif arcade_mode=="air":
		plane=preload("res://game_arcade_aircraft.gd").new(); add_child(plane); plane.install_job(true)
		plane.park(Vector3(0,.05,0),0); plane.position=Vector3(0,170,220); plane.grounded=false; plane.speed=85; plane.throttle=.72
		plane.gear_fraction=0; plane.visual.landing_gear.hide()
		player.set_seated(true); spawn_air_enemy()
		air_aim=plane.global_basis
		air_camera_basis=plane.global_basis
	else:
		first_person=preload("res://game_arcade_view.gd").new(); first_person.world=self; first_person.enabled=true; add_child(first_person)
		shooter_hud=preload("res://game_arcade_shooter_hud.gd").new(); overlay.add_child(shooter_hud); shooter_hud.install(self)
		armory=preload("res://game_arcade_armory.gd").new(); add_child(armory); armory.install(self)
		utilities=preload("res://game_arcade_utilities.gd").new();add_child(utilities);utilities.install(self)
		status.hide(); weapons.used_weapon.connect(shooter_hit)
		start_round()
	if arcade_mode!="football":
		radar=preload("res://game_arcade_radar.gd").new(); overlay.add_child(radar); radar.install(self)
	if arcade_mode in ["tank","air"]:
		combat_hud=preload("res://game_arcade_combat_hud.gd").new(); overlay.add_child(combat_hud); combat_hud.install(self)
	if arcade_mode!="football":
		mode_controls_menu=preload("res://game_mode_controls_menu.gd").new();add_child(mode_controls_menu);mode_controls_menu.install(self,mode_controls)
	touch_controls.layout();refresh_control_hints()
	ready_for_play=true; refresh_ui(); sync_mouse()
	var lan=get_node("/root/FfcLan")
	if lan.is_arcade():
		arcade_network=preload("res://game_arcade_network.gd").new(); add_child(arcade_network); arcade_network.install(self,lan)

func setup_light() -> void:
	var environment=WorldEnvironment.new(); var settings=Environment.new(); environment.environment=settings; add_child(environment)
	settings.background_mode=Environment.BG_COLOR; settings.background_color=Color("8db3c8")
	if arcade_mode in ["shooter","tank"]:
		var sky=Sky.new(); var sky_material=ProceduralSkyMaterial.new()
		sky_material.sky_top_color=Color("5487ac"); sky_material.sky_horizon_color=Color("c0d4d8")
		sky_material.ground_horizon_color=Color("c0d4d8"); sky_material.ground_bottom_color=Color("657363")
		sky.sky_material=sky_material; settings.sky=sky; settings.background_mode=Environment.BG_SKY
	settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; settings.ambient_light_color=Color("bcd4e0"); settings.ambient_light_energy=.28
	settings.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	if arcade_mode=="tank":
		settings.ambient_light_color=Color("b5c5d6")
		settings.ambient_light_energy=.48
		settings.fog_enabled=true
		settings.fog_density=.00135
		settings.fog_light_color=Color("b3c5cf")
		settings.fog_sky_affect=.12
	var sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-48,-32,0); sun.light_color=Color("ffefd5"); sun.light_energy=.82
	if arcade_mode=="tank":
		sun.light_color=Color("fff1d9")
		sun.light_energy=.78
		sun.rotation_degrees=Vector3(-36,-42,0)
	sun.shadow_enabled=Session.performance!=Session.HIGH_FPS; sun.directional_shadow_max_distance=65
	add_child(sun)

func box(at: Vector3,size: Vector3,color: String,solid=true) -> MeshInstance3D:
	var mesh=MeshInstance3D.new(); var shape=BoxMesh.new(); shape.size=size; mesh.mesh=shape; mesh.position=at
	if not materials.has(color):
		var material=StandardMaterial3D.new(); material.albedo_color=Color(color); material.roughness=.86; materials[color]=material
	mesh.material_override=materials[color]; add_child(mesh)
	if solid:
		var body=StaticBody3D.new(); body.collision_layer=Motion.WORLD; body.collision_mask=0; mesh.add_child(body)
		var collision=CollisionShape3D.new(); var hull=BoxShape3D.new(); hull.size=size; collision.shape=hull; body.add_child(collision)
	return mesh

func sign_at(text: String,at: Vector3,size: int=55) -> void:
	var label=Label3D.new(); label.text=text; label.position=at; label.font_size=size; label.pixel_size=.018; label.outline_size=0; add_child(label)

func build_arena() -> void:
	if arcade_mode=="tank":
		preload("res://game_battlefield.gd").build(self,map_id)
		return
	var span=2400 if arcade_mode=="air" else 156
	box(Vector3(0,-.35,0),Vector3(span,.7,span),"526c52" if arcade_mode in ["football","air"] else "847e6d")
	if arcade_mode in ["tank","shooter"]:
		preload("res://game_arcade_maps.gd").build(self,map_id); return
	if arcade_mode=="air":
		# Paint and asphalt share one surface, eliminating distant coplanar flicker.
		var runway=MeshInstance3D.new(); var surface=PlaneMesh.new(); surface.size=Vector2(32,700)
		runway.mesh=surface; runway.position.y=.25
		var paint=ShaderMaterial.new(); paint.shader=preload("res://game_arcade_runway.gdshader"); runway.material_override=paint; add_child(runway)
		for side in [-1,1]:
			for i in 4:
				box(Vector3(side*85,8,i*80-150),Vector3(42,16,42),"748899")
				box(Vector3(side*85,7,i*80-128.9),Vector3(32,13,.15),"26343f",false)
		sign_at("FFC AIR COMBAT",Vector3(0,8,-340)); return
	if arcade_mode=="football":
		for side in [-1,1]:
			for row in 4:
				box(Vector3(0,.45+row*.65,side*(31+row*1.2)),Vector3(80,.9+row*1.3,1.15),"446e76")
			box(Vector3(0,5.0,side*37),Vector3(84,.2,11),"d9e5df",false)
		sign_at("FFC  ·  FOOTBALL ARENA",Vector3(0,6,-38)); return
	for side in [-1,1]:
		box(Vector3(side*77,3,0),Vector3(2,6,156),"53616a")
		box(Vector3(0,3,side*77),Vector3(156,6,2),"53616a")
	if arcade_mode=="tank":
		for at in [Vector3(-28,2,-12),Vector3(28,2,12),Vector3(-29,2,36),Vector3(30,2,-38)]:
			box(at,Vector3(22,4,8),"6e785e"); box(at+Vector3.UP*2.3,Vector3(23,.6,9),"b5af92")
		for x in [-60,60]:
			box(Vector3(x,5,-58),Vector3(14,10,16),"77898d"); box(Vector3(x,11,-58),Vector3(17,2,19),"d1d2be")
		sign_at("FFC  ·  ARMOUR ARENA",Vector3(0,8,-76))
	else:
		box(Vector3(0,.01,0),Vector3(65,.02,54),"69747b",false)
		for x in [-10,10]:
			for z in [-9,9]:
				box(Vector3(x,1.7,z),Vector3(6,3.4,7),"628a92" if x<0 else "977b65")
				for i in 5: box(Vector3(x-2.5+i*1.25,1.7,z+3.52),Vector3(.06,3.2,.06),"c5c8b3",false)
		for x in [-28,28]:
			box(Vector3(x,2.3,0),Vector3(2,4.6,12),"455b6b"); box(Vector3(x,5,0),Vector3(3,1,14),"a8bbc1")
		sign_at("FFC  ·  TEAM ARENA",Vector3(0,7,-32))

func build_ui() -> void:
	overlay=CanvasLayer.new(); overlay.layer=40; overlay.process_mode=Node.PROCESS_MODE_ALWAYS; add_child(overlay)
	var keys=PauseKeys.new(); keys.world=self; overlay.add_child(keys)
	var root=Control.new();root.theme=preload("res://game_ui_theme.gd").theme(); root.mouse_filter=Control.MOUSE_FILTER_IGNORE; overlay.add_child(root); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	status=Label.new(); root.add_child(status); status.position=Vector2(24,18); status.add_theme_font_size_override("font_size",23); status.add_theme_constant_override("outline_size",6)
	hint=Label.new(); root.add_child(hint); hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); hint.offset_top=-44; hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.text=Catalog.MODES[arcade_mode].hint; hint.add_theme_constant_override("outline_size",5)
	notice=Label.new(); root.add_child(notice); notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); notice.offset_left=-400; notice.offset_right=400; notice.offset_top=65; notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; notice.add_theme_font_size_override("font_size",22)
	if arcade_mode=="shooter": notice.offset_top=120
	elif arcade_mode=="air": notice.offset_top=205
	reticle=Label.new(); reticle.text="+"; reticle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; reticle.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; reticle.add_theme_font_size_override("font_size",32)
	root.add_child(reticle); reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER); reticle.offset_left=-40; reticle.offset_right=40; reticle.offset_top=-25; reticle.offset_bottom=25
	target_marker=Label.new(); target_marker.add_theme_font_size_override("font_size",24); target_marker.add_theme_constant_override("outline_size",5); root.add_child(target_marker); target_marker.hide()
	flight_marker=Label.new(); flight_marker.text="◯"; flight_marker.add_theme_font_size_override("font_size",28); flight_marker.modulate=Color("81e5bb"); root.add_child(flight_marker); flight_marker.hide()
	pause_button=Button.new(); pause_button.text="Ⅱ"; pause_button.name="ArenaPause"; root.add_child(pause_button)
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); pause_button.offset_left=-76; pause_button.offset_right=-20; pause_button.offset_top=20; pause_button.offset_bottom=68
	pause_button.pressed.connect(func(): pause_game(true))
	pause_button.visible=arcade_mode!="football" # Football owns the top-right teams/menu button.
	panel=PanelContainer.new(); panel.name="ArenaPausePanel"; root.add_child(panel); panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left=-265; panel.offset_right=265; panel.offset_top=-185; panel.offset_bottom=185
	panel.add_theme_stylebox_override("panel",preload("res://game_settings.gd").panel()); var stack=VBoxContainer.new(); stack.add_theme_constant_override("separation",18); panel.add_child(stack)
	panel_title=preload("res://game_settings.gd").title(stack,"Пауза",28,Color("8adacc"))
	panel_detail=preload("res://game_settings.gd").title(stack,"",18,Color("d3e0e6")); panel_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	resume_button=preload("res://game_settings.gd").button(stack,"Продолжить"); resume_button.pressed.connect(func(): pause_game(false))
	controls_button=preload("res://game_settings.gd").button(stack,"Управление");controls_button.name="ArenaControls";controls_button.pressed.connect(open_controls)
	restart_button=preload("res://game_settings.gd").button(stack,"Играть заново"); restart_button.pressed.connect(restart)
	return_button=preload("res://game_settings.gd").button(stack,"К мини-играм"); return_button.pressed.connect(leave)
	panel.hide()

func spawn_tank(team: int=1,slot: int=0) -> Node3D:
	var tank=preload("res://game_arcade_tank_enemy.gd").new(); add_child(tank); tank.assemble_tank((slot+active_car.model_index)%preload("res://game_armor.gd").MODELS.size())
	tank.position=Vector3(-52 if spawned%2==0 else 52,.05,-32); tank.rotation.y=PI
	tank.team=team;tank.set_meta("tank_team",team);tank.terrain_probe_in=float(slot)*.031
	tank.fire_delay=1.8+fmod(slot*.6,2.4);tanks.append(tank);spawned+=1;return tank

func spawn_air_enemy() -> void:
	enemy=preload("res://game_arcade_air_enemy.gd").new(); add_child(enemy); enemy.build(self)
	enemy.place(plane.global_position+plane.forward()*420+Vector3(35,20,0),-plane.forward())
	show_notice("Вражеский истребитель на встречном курсе")
	spawned+=1; lock=0; lock_clear=false

func start_round() -> void:
	time_left=180
	set_shooter_aim(false)
	if utilities!=null:utilities.reset()
	if player.health<=0:match_owned.assign([1]);equipped_slot=1;player.body_armor=0;player.set_meta("arena_grenades",[0,0,0])
	player.set_meta("blind_left",0.0)
	for bot in bots: bot.queue_free()
	bots.clear(); round_number+=1; round_wait=0; weapons.release_trigger(); weapons.aimed=false
	player.heal(); player.set_meta("arena_reward",false); player.stand_at(Vector3(-25,.05,0)); yaw=-PI/2; pitch=-.08
	player.heading=yaw+PI; player.avatar.rotation.y=player.heading
	for top in player.avatar.tops: top.material_override=player.avatar.finish_for(Color("387aaf"),true)
	buy_left=10
	for slot in match_owned:
		weapons.rounds[slot]=weapons.ITEMS[slot].clip; weapons.reserves[slot]=240 if slot!=6 else 30
	weapons.select_slot(equipped_slot)
	var counts=[0,0]
	for human in shooter_players(): counts[actor_team(human)]+=1
	for team in 2:
		for i in maxi(0,3-counts[team]):
			var bot=preload("res://game_arcade_bot.gd").new(); add_child(bot); bot.setup(self,bots.size(),team,i)
			bot.position=Vector3(-24 if team==0 else 25,.05,(-12 if i==0 else 12) if team==0 else (i-1)*12); bots.append(bot)
	show_notice("Раунд %d · синие против красных"%round_number)
	if armory!=null: armory.refresh()

func buy_weapon(slot: int) -> bool:
	if arcade_network!=null and not arcade_network.authority(): arcade_network.request("buy",slot); return true
	if slot not in preload("res://game_arcade_armory.gd").STOCK or player.health<=0: return false
	if slot not in match_owned:
		var price=preload("res://game_arcade_armory.gd").STOCK[slot]
		if buy_left<=0 or match_cash<price: show_notice("Покупка доступна в начале раунда при достаточном балансе"); return false
		match_cash-=price; match_owned.append(slot); weapons.rounds[slot]=weapons.ITEMS[slot].clip; weapons.reserves[slot]=30 if slot==6 else 180
	equipped_slot=slot; weapons.select_slot(slot); return true

func buy_utility(id: int) -> bool:
	if arcade_network!=null and not arcade_network.authority():arcade_network.request("utility_buy",id);return true
	return utilities.buy(player,id)

func end_shooter_round(winner: int) -> void:
	if finished or round_wait>0 or winner not in [0,1]:return
	score[winner]+=1;match_cash+=1200 if local_team==winner else 800
	for bot in bots:
		bot.cash+=1200 if bot.team==winner else 800
		bot_economy[bot.economy_key]={"cash":bot.cash,"owned":bot.owned.duplicate() if not bot.defeated else [1],"equipped":bot.weapon_slot if not bot.defeated else 1,"armor":bot.body_armor if not bot.defeated else 0,"grenades":utilities.inventory(bot).duplicate() if not bot.defeated else [0,0,0]}
	round_wait=3;weapons.release_trigger();show_notice("Раунд окончен · %d : %d"%score)

func finish_shooter_match() -> void:
	finish("Победа синих!" if score[0]>score[1] else "Победа красных!","До %d побед · итоговый счёт %d : %d"%[SHOOTER_WIN_SCORE,score[0],score[1]])

func shooter_hit(_bat: bool,_hit: bool) -> void:
	for actor in weapons.affected_victims:
		if (actor in bots or actor in shooter_players()) and actor_team(actor)!=local_team and actor.get("health")==0 and not actor.get_meta("arena_reward",false):
			actor.set_meta("arena_reward",true); match_cash+=200

func controlled_position() -> Vector3:
	if plane!=null: return plane.global_position
	return active_car.global_position if active_car!=null else player.global_position

func ray(a: Vector3,b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,Motion.WORLD))

func _physics_process(delta: float) -> void:
	if not ready_for_play or finished: return
	if arcade_network!=null and not arcade_network.authority() and arcade_network.server_paused: return
	if arcade_mode=="football":
		football.advance(delta)
		if football.match_state.phase=="full_time": finish("Матч окончен","Зелёные %d : %d Синие"%football.match_state.score)
		return
	time_left=maxf(0,time_left-delta); gun_in=maxf(0,gun_in-delta); rocket_in=maxf(0,rocket_in-delta)
	var axis=touch_controls.axis if touch_controls.mobile else mode_controls.movement()
	if arcade_mode=="tank": tank_step(delta,axis)
	elif arcade_mode=="air": air_step(delta,axis)
	else: shooter_step(delta,axis)
	if time_left<=0 and not finished and (arcade_network==null or arcade_network.authority()):
		if arcade_mode=="tank":tank_match.timeout()
		elif arcade_mode=="shooter":
			if round_wait<=0:end_shooter_round(0 if shooter_players().any(func(p):return actor_team(p)==0 and p.health>0) else 1)
		else:finish("Время вышло","Уничтожено целей: %d"%kills if arcade_mode!="shooter" else "Синие %d : %d Красные"%score)
	ui_in-=delta; notice_left=maxf(0,notice_left-delta)
	if ui_in<=0: ui_in=.15; refresh_ui()

func tank_step(delta: float,axis: Vector2) -> void:
	active_car.drive(delta,-axis.y,axis.x,mode_controls.held("brake") or touch_controls.held("brake"),false)
	if arcade_network!=null and not arcade_network.authority():
		if not tank_controls.apply_view():
			preload("res://game_tank_fx.gd").follow(self,active_car)
		return
	tank_match.step(delta)
	weapons.tick(delta,camera,false,false)
	if not tank_controls.apply_view():
		preload("res://game_tank_fx.gd").follow(self,tank_match.spectator())

func shooter_step(delta: float,axis: Vector2) -> void:
	var authority=arcade_network==null or arcade_network.authority()
	var was_buying=buy_left>0
	buy_left=maxf(0,buy_left-delta)
	if was_buying and buy_left<=0 and armory.panel.visible: armory.close()
	if round_wait>0:
		round_wait-=delta
		if round_wait<=0 and authority:
			if maxi(score[0],score[1])>=SHOOTER_WIN_SCORE:finish_shooter_match()
			elif authority: start_round()
		return
	if player.health<=0 or armory.panel.visible: axis=Vector2.ZERO
	utilities.advance(delta)
	player.move_player(delta,Basis(Vector3.UP,yaw)*Vector3(axis.x,0,axis.y).limit_length(),player.health>0 and (mode_controls.held("sprint") or touch_controls.run or (touch_controls.mobile and mode_controls.values.auto_sprint and axis.length()>.85)),player.health>0 and (mode_controls.held("jump") or touch_controls.held("jump")))
	var aimed=shooter_aim and player.health>0 and not armory.panel.visible
	if shooter_aim and player.health<=0:
		set_shooter_aim(false)
	if aimed or fire_held or touch_controls.held("fire"):
		player.heading=lerp_angle(player.heading,yaw+PI,1-exp(-delta*12)); player.avatar.rotation.y=player.heading
	var view=Basis.from_euler(Vector3(pitch,yaw,0)); var head=player.global_position+Vector3.UP*1.5
	var ideal=head+view.z*(2.25 if aimed else 4.6)+view.x*(.68 if aimed else .4)
	var hit=ray(head,ideal); if not hit.is_empty(): ideal=hit.position+view.z*.15
	camera.global_transform=Transform3D(view,ideal); camera.fov=lerpf(camera.fov,50 if aimed else 70,1-exp(-delta*12))
	first_person.view(Vector3(pitch,yaw,0))
	var was_scoped=scope_active
	scope_active=aimed and weapons.selected==weapons.SNIPER_SLOT
	if was_scoped and not scope_active and not first_person.enabled: player.avatar.show()
	hud.scope.visible=scope_active
	if scope_active:
		camera.global_transform=Transform3D(view,head); camera.fov=18; player.avatar.hide()
	weapons.set_trigger(authority and (fire_held or touch_controls.held("fire")) and buy_left<=0 and not armory.panel.visible)
	weapons.tick(delta,camera,player.health>0,aimed)
	if scope_active:
		weapons.mount.hide()
		if first_person.arms!=null:first_person.arms.hide()
	if not authority: return
	if buy_left>0: return
	for bot in bots: bot.advance(delta)
	var blue_alive=shooter_players().any(func(p):return actor_team(p)==0 and p.health>0) or bots.any(func(b): return b.team==0 and not b.defeated)
	var red_alive=shooter_players().any(func(p):return actor_team(p)==1 and p.health>0) or bots.any(func(b): return b.team==1 and not b.defeated)
	if not red_alive or not blue_alive:
		end_shooter_round(0 if not red_alive else 1)

func air_step(delta: float,axis: Vector2) -> void:
	var authority=arcade_network==null or arcade_network.authority()
	var elevator=float(mode_controls.held("pitch_up") or touch_controls.held("action"))-float(mode_controls.held("pitch_down") or touch_controls.held("down"))
	# Mouse/finger turns the destination heading, not an independent orbit camera.
	if touch_controls.mobile:
		if absf(axis.x)>.08: air_aim=air_aim.rotated(air_aim.y,-axis.x*delta*1.1).orthonormalized()
	if absf(elevator)>.01: air_aim=air_aim.rotated(air_aim.x,elevator*delta*1.1).orthonormalized()
	if air_hull>0 and not plane.fly_toward(delta,air_aim,-axis.y):
		crashed=true
		if not authority: return
		air_hull=0
		if arcade_network==null: finish("Самолёт потерян","Уничтожено: %d / 3"%kills); return
	if Vector2(plane.position.x,plane.position.z).length()>1000: show_notice("Вернитесь в воздушную зону (радиус 1000 м)")
	if Vector2(plane.position.x,plane.position.z).length()>1350:
		crashed=true; air_hull=0
		if authority and arcade_network==null: finish("За пределами зоны","Вернитесь в воздушную зону в следующем вылете"); return
	if is_instance_valid(enemy) and not enemy.defeated:
		if authority:
			var target=arcade_network.air_target(enemy) if arcade_network!=null else plane
			var damage=enemy.advance(delta,target); target.hull=maxi(0,target.hull-damage)
		var to_enemy=enemy.global_position-(plane.global_position+Vector3.UP*1.52)
		var direction=plane.forward().rotated(plane.global_basis.x,plane.nose_pitch)
		think_in-=delta
		if think_in<=0: think_in=.2; lock_clear=ray(plane.global_position+Vector3.UP*2,enemy.global_position).is_empty()
		var aligned=direction.dot(to_enemy.normalized())>.94 and to_enemy.length()<1100 and lock_clear
		lock=clampf(lock+delta*(.8 if aligned else -1.4),0,1)
		if fire_held or touch_controls.held("fire"): air_fire(false)
		if (rocket_held or touch_controls.held("rocket")) and lock>=.99 and rocket_in<=0: air_fire(true)
	elif authority:
		if is_instance_valid(enemy): enemy.queue_free(); enemy=null; kills+=1
		if kills>=3: finish("Воздушная победа!","Три вражеских истребителя сбиты")
		else: spawn_air_enemy()
	for missile in missiles.duplicate():
		if not authority: break
		if is_instance_valid(enemy) and missile.advance(delta,enemy,weapons)>0: enemy.receive_weapon_hit(95,Vector3.ZERO)
		if missile.finished: missiles.erase(missile); missile.queue_free()
	weapons.tick(delta,camera,false,false)
	air_camera_basis=air_camera_basis.slerp(plane.global_basis,1-exp(-delta*5)).orthonormalized()
	var basis=air_camera_basis
	var focus=plane.global_position+Vector3.UP*3
	camera.global_transform=Transform3D(basis,focus+basis.z*24); camera.fov=lerpf(camera.fov,48 if mode_controls.held("zoom") or touch_controls.held("aim") else 72,1-exp(-delta*10))
	if authority and air_hull<=0 and (arcade_network==null or arcade_network.planes().all(func(p):return p.hull<=0)): finish("Самолёт подбит","Уничтожено: %d / 3"%kills)

func air_fire(rocket: bool) -> void:
	if arcade_network!=null and not arcade_network.authority():
		if rocket and rocket_in<=0: arcade_network.request("rocket"); rocket_in=.3
		return
	if finished or not is_instance_valid(enemy) or enemy.defeated: return
	var direction=plane.forward().rotated(plane.global_basis.x,plane.nose_pitch)
	var start=plane.global_position+Vector3.UP*1.52+direction*8
	if rocket:
		if rocket_in>0: return
		if lock<.99: show_notice("Наведите нос самолёта на цель для захвата"); return
		if missiles.size()>=2: return
		var missile=preload("res://game_air_missile.gd").new(); add_child(missile)
		missile.flight_speed=245; missile.turn_rate=1.05; missile.guiding=4.5; missile.remaining=7
		missile.launch(start,direction,plane.get_rid()); missiles.append(missile); rocket_in=2.5; lock=.4
	elif gun_in<=0:
		var end=start+direction*800
		var hit=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,Motion.WORLD|Motion.CAR,[plane.get_rid()]))
		weapons.trail(start,hit.get("position",end)); weapons.make_pulse(start,Color("ffe0a0"),.15,.35,.10)
		weapons.shot_sound.global_position=start; weapons.shot_sound.play(); weapons.affect(hit,18,direction,&"bullet"); gun_in=.13

func air_effect(from: Vector3,to: Vector3) -> void:
	# The interceptor already draws its local beam; guests need the same shot.
	if arcade_network!=null and arcade_network.authority(): arcade_network.lan.arcade_effect.rpc(from,to)

func look(relative: Vector2) -> void:
	relative=mode_controls.look(relative,touch_controls.mobile)
	var scale=1.0
	if arcade_mode=="air":
		air_yaw-=relative.x*.003*scale; air_pitch+=relative.y*.003*scale
		air_aim=air_aim.rotated(air_aim.y,-relative.x*.003*scale)
		air_aim=air_aim.rotated(air_aim.x,-relative.y*.003*scale).orthonormalized()
		# A pointer warp must never queue a whole circle of unwanted steering.
		var current=plane.global_basis.get_rotation_quaternion().normalized()
		var target=air_aim.get_rotation_quaternion().normalized()
		var gap=current.angle_to(target)
		if gap>1.15: air_aim=Basis(current.slerp(target,1.15/gap)).orthonormalized()
	else:
		if tank_controls!=null: scale*=tank_controls.look_scale()
		yaw-=relative.x*.003*scale; pitch=clampf(pitch-relative.y*.003*scale,-1.1,.75)

func _input(event: InputEvent) -> void:
	if not ready_for_play: return
	var loading=get_node_or_null("/root/FfcLoading")
	if loading!=null and loading.busy: return
	if mode_controls_menu!=null and mode_controls_menu.is_open():return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_F1:
		open_controls();get_viewport().set_input_as_handled();return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode==KEY_ESCAPE:
		if arcade_mode=="football" and not panel.visible: football.consume_input(event)
		else: pause_game(not panel.visible)
		get_viewport().set_input_as_handled(); return
	if panel.visible or get_tree().paused: return
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and ((pause_button.visible and pause_button.get_global_rect().has_point(event.position)) or (armory!=null and armory.open_button.visible and armory.open_button.get_global_rect().has_point(event.position))):return
	if armory!=null and armory.panel.visible and event is InputEventMouseButton:return
	var button_event=(event is InputEventKey and not event.echo) or (event is InputEventMouseButton and not touch_controls.mobile and event.device>=0)
	if arcade_mode=="shooter" and button_event and event.pressed:
		if mode_controls.matches(event,"shop"):
			if armory.panel.visible:armory.close()
			else:armory.open()
			return
		if armory.panel.visible:return
		if mode_controls.matches(event,"aim"):
			set_shooter_aim(not shooter_aim)
			get_viewport().set_input_as_handled()
			return
		if mode_controls.matches(event,"unarmed"):
			weapons.select_slot(-1)
			if arcade_network!=null and not arcade_network.authority():arcade_network.request("unarmed")
			return
		if mode_controls.matches(event,"grenade"):utilities.throw_local();return
		if mode_controls.matches(event,"grenade_type"):utilities.cycle();return
		if mode_controls.matches(event,"view"):first_person.toggle();return
		if mode_controls.matches(event,"reload"):
			if arcade_network!=null and not arcade_network.authority():arcade_network.request("reload")
			weapons.begin_reload();return
		for slot in range(1,7):
			if not mode_controls.matches(event,"slot"+str(slot)):continue
			if slot in match_owned:buy_weapon(slot)
			return
	if armory!=null and armory.panel.visible: return
	if pause_button.visible and (event is InputEventMouseButton or event is InputEventScreenTouch) and pause_button.get_global_rect().has_point(event.position): return
	if armory!=null and (event is InputEventMouseButton or event is InputEventScreenTouch) and armory.open_button.get_global_rect().has_point(event.position): return
	if arcade_mode=="football": football.consume_input(event); return
	if first_person!=null and first_person.consume_input(event): return
	if tank_controls!=null and tank_controls.consume_input(event): return
	if touch_controls.handle(event): get_viewport().set_input_as_handled(); return
	if event is InputEventMouseMotion:
		if touch_controls.mobile or event.device<0 or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED or Engine.get_process_frames()<=mouse_capture_frame+2: return
		look(event.screen_relative if event.screen_relative.length_squared()>0 else event.relative)
	elif button_event:
		if mode_controls.matches(event,"fire"):fire_held=event.pressed
		if arcade_mode=="air" and mode_controls.matches(event,"rocket"):
			rocket_held=event.pressed
			if event.pressed:air_fire(true)

func set_shooter_aim(enabled: bool) -> void:
	shooter_aim=enabled and player.health>0 and round_wait<=0
	if touch_controls!=null and touch_controls.buttons.has("aim"):
		touch_controls.buttons.aim.modulate=Color("a3f3d9") if shooter_aim else Color.WHITE

func open_controls() -> void:
	if mode_controls_menu!=null:mode_controls_menu.open()

func refresh_control_hints() -> void:
	if hint==null or touch_controls==null:return
	var c=mode_controls
	if touch_controls.mobile:
		hint.text=Catalog.MOBILE_HINTS[arcade_mode]
		if tank_controls!=null:tank_controls.sight.controls_hint=hint.text+" · Пауза → Управление"
		return
	if arcade_mode=="air":hint.text="Мышь — полёт · %s/%s — тяга · %s — пулемёт · %s — ракета · F1 — управление"%[c.key_label("throttle_up"),c.key_label("throttle_down"),c.key_label("fire"),c.key_label("rocket")]
	elif arcade_mode=="tank":
		hint.text="%s/%s/%s/%s — движение · %s — огонь · %s — оптика · F1 — управление"%[c.key_label("forward"),c.key_label("back"),c.key_label("left"),c.key_label("right"),c.key_label("fire"),c.key_label("aim")]
		if tank_controls!=null:tank_controls.sight.controls_hint=hint.text
	elif arcade_mode=="shooter":
		hint.text="%s/%s/%s/%s — движение · %s — огонь · %s — вкл./выкл. прицел · %s — перезарядка · %s — вид · F1 — управление"%[c.key_label("forward"),c.key_label("back"),c.key_label("left"),c.key_label("right"),c.key_label("fire"),c.key_label("aim"),c.key_label("reload"),c.key_label("view")]
		if armory!=null:armory.open_button.text=c.key_label("shop")+" · СНАРЯЖЕНИЕ"

func refresh_ui() -> void:
	var name=Catalog.MODES[arcade_mode].title
	var minutes=maxi(0,ceili(time_left))/60; var seconds=maxi(0,ceili(time_left))%60
	if arcade_mode=="football": status.text="Мини-игры · "+name; return
	if arcade_mode=="tank": status.hide()
	elif arcade_mode=="air":
		status.text="%s · %d / 3 · Корпус %d%% · %.0f км/ч · Тяга %d%% · %d:%02d"%[name,kills,air_hull,plane.speed*3.6,roundi(plane.throttle*100),minutes,seconds]
		var wanted=plane.global_position-air_aim.z*600
		flight_marker.visible=not camera.is_position_behind(wanted)
		if flight_marker.visible: flight_marker.position=camera.unproject_position(wanted)-Vector2(14,14)
		var gun_point=plane.global_position+plane.forward().rotated(plane.global_basis.x,plane.nose_pitch)*600
		reticle.position=camera.unproject_position(gun_point)-reticle.size*.5
		target_marker.visible=is_instance_valid(enemy) and not camera.is_position_behind(enemy.global_position)
		if target_marker.visible:
			target_marker.text="◇ %d%%"%roundi(lock*100); target_marker.modulate=Color("82ffb4") if lock>=.99 else Color.WHITE
			target_marker.position=camera.unproject_position(enemy.global_position)-Vector2(25,16)
	else: status.text="%s · %d : %d · ОЗ %d · %d / %d · %d:%02d"%[name,score[0],score[1],player.health,weapons.rounds[5],weapons.reserves[5],minutes,seconds]
	notice.visible=notice_left>0
	if armory!=null: armory.refresh()

func show_notice(text: String) -> void:
	if notice==null: return
	notice.text=text; notice_left=3; notice.show()

func finish(title: String,detail: String) -> void:
	if finished: return
	get_node("/root/FfcAwards").match_result(self)
	if arcade_mode=="tank":
		show_standings()
		detail+="\n"+str(tr("Ваш урон %d  ·  Уничтожено %d"))%[active_car.match_damage,active_car.match_destroyed]
	finished=true; panel_title.text=title; panel_detail.text=detail; resume_button.hide(); pause_game(true)

func pause_game(value: bool) -> void:
	if finished and not value: return
	get_tree().paused=value; panel.visible=value
	if not finished: panel_title.text="Пауза · "+Catalog.MODES[arcade_mode].title; panel_detail.text="Прогресс карьеры не меняется."
	weapons.release_trigger(); fire_held=false; set_shooter_aim(false); rocket_held=false; touch_controls.clear()
	if tank_controls!=null: tank_controls.held_fire=false; tank_controls.held_zoom=false; tank_controls.touch_zoom=false
	sync_mouse()

func sync_mouse() -> void:
	var lobby=arcade_mode=="football" and football.get("ui")!=null and football.ui.panel.visible
	var shopping=armory!=null and armory.panel.visible
	var desired_mode=Input.MOUSE_MODE_VISIBLE if panel.visible or lobby or shopping or (touch_controls!=null and touch_controls.mobile) else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode!=desired_mode:
		Input.mouse_mode=desired_mode; mouse_capture_frame=Engine.get_process_frames()

func restart() -> void:
	if arcade_network!=null:
		if not arcade_network.authority(): show_notice("Новый матч запускает хост"); return
		arcade_network.lan.arcade_restart.rpc(); arcade_network.lan.arcade_restart(); return
	get_tree().paused=false; Catalog.start(get_tree(),arcade_mode)

func leave() -> void:
	get_tree().paused=false; get_tree().set_meta(&"ffc_return_arcade",true)
	if arcade_network!=null: arcade_network.lan.close()
	get_node("/root/FfcLoading").open(Session.MENU)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		fire_held=false; set_shooter_aim(false); rocket_held=false
		if weapons!=null: weapons.release_trigger()

func _exit_tree() -> void:
	Session.arcade_world_options.clear()

func shooter_players() -> Array:
	return arcade_network.humans() if arcade_network!=null else [player]
func actor_team(actor: Node3D) -> int:
	return local_team if actor==player else (actor.team if actor.get("team")!=null else 0)

func show_standings():
	tank_controls.layer.hide()
	var overlay=CanvasLayer.new()
	overlay.layer=70
	overlay.process_mode=Node.PROCESS_MODE_ALWAYS
	add_child(overlay)
	var shade=ColorRect.new()
	shade.color=Color("091120bd")
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.reparent(overlay,false)
	panel.process_mode=Node.PROCESS_MODE_ALWAYS
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var stack=panel_detail.get_parent()
	stack.add_theme_constant_override("separation",6)
	panel.offset_left=-390
	panel.offset_right=390
	panel.offset_top=-286
	panel.offset_bottom=286
	var table=VBoxContainer.new()
	table.name="Standings"
	table.add_theme_constant_override("separation",1)
	stack.add_child(table)
	stack.move_child(table,2)
	score_row(table,[tr("Экипаж"),tr("Танк"),tr("Урон"),tr("Уничтожено"),tr("Блок"),tr("Захват"),tr("Защита")],Color("9db2c1"),Color("10212e"))
	var units=tank_match.roster()
	units.sort_custom(func(a,b):return a.match_damage>b.match_damage)
	for side in 2:
		var num=0
		for unit in units:
			if not is_instance_valid(unit) or tank_match.team_of(unit)!=side:continue
			var driver=""
			if unit==active_car:driver=tr("Вы")
			elif arcade_network!=null:
				for peer in arcade_network.lan.remote.values():
					if peer.vehicle==unit:
						driver=peer.label.text if is_instance_valid(peer.label) else tr("Игрок")
			if driver.is_empty():
				num+=1
				driver=str(tr("Бот"))+" "+str(num)
			var bg=Color("153448") if side==0 else Color("45292c")
			if unit==active_car:bg=bg.lightened(.16)
			score_row(table,[driver,preload("res://game_armor.gd").SHORT[unit.model_index],unit.match_damage,unit.match_destroyed,unit.blocked_hp,roundi(unit.cap_points),roundi(unit.def_points)],Color("95d9ff") if side==0 else Color("ffae98"),bg)

func score_row(table,values,ink,bg):
	var strip=ColorRect.new()
	strip.color=bg
	strip.custom_minimum_size.y=25
	table.add_child(strip)
	var x=10
	for i in values.size():
		var cell=Label.new()
		cell.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
		cell.text=str(values[i])
		cell.add_theme_color_override("font_color",ink if i<2 or table.get_child_count()==1 else Color.WHITE)
		cell.add_theme_font_size_override("font_size",14)
		cell.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT if i<2 else HORIZONTAL_ALIGNMENT_CENTER
		cell.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		cell.position=Vector2(x,0)
		var width=[138,106,78,114,84,92,92][i]
		cell.size=Vector2(width,25)
		strip.add_child(cell)
		x+=width
