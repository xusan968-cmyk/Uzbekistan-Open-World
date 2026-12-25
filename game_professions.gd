extends Node3D
const Session = preload("res://game_session.gd")
const Resume = preload("res://game_resume.gd")
const Travel = preload("res://game_intercity.gd")
const Motion = preload("res://game_motion.gd")
const TITLES = {"soldier_tank":"Солдат · танкист","soldier_fighter":"Солдат · истребитель","police":"Полицейский","pilot":"Пилот","taxi":"Таксист","train":"Машинист","office":"Офисный сотрудник"}
var world: Node3D
var city = "fergana"
var role = ""
var stage = ""
var destination = ""
var goal = Vector3.INF
var progress = 0
var serial = 0
var completed = 0
var earned = 0
var elapsed = 0.0
var poll = 0.0
var ready_for_jobs = false
var rng = RandomNumberGenerator.new()
var job_car: CharacterBody3D
var plane: CharacterBody3D
var passenger: CharacterBody3D
var criminal: CharacterBody3D
var targets: Array[Node3D] = []
var office: Node3D
var rail: Node3D
var previous_car: CharacterBody3D
var flight_origin = Vector3.ZERO
var flight_time = 0.0
var airborne = false
var arrival_pending = false
var fire_in = 0.0
var control_power = 0.0
var held: Dictionary = {}
var fingers: Dictionary = {}
var hold_buttons: Dictionary = {}
var ui: CanvasLayer
var bar: Label
var action: Button
var controls: HBoxContainer
var work_page: VBoxContainer
var info: Label
var pc_panel: PanelContainer
var pc_question: Label
var pc_answer: LineEdit
var pc_expected = 0
var pc_saved_pose = Transform3D.IDENTITY
var route_marker: MeshInstance3D
var mounted_snapshot: Dictionary = {}
var lift_panel: PanelContainer
var rocket_button: Button
var loaned = false
var military: Node3D

static func mount(game: Node3D) -> Node3D:
	var jobs = load("res://game_professions.gd").new()
	jobs.name = "Professions"; jobs.world = game
	game.add_child(jobs); jobs.city = "moscow" if "moscow" in game.scene_file_path else ("shanghai" if "shanghai" in game.scene_file_path else "fergana")
	jobs.setup.call_deferred()
	return jobs

func setup() -> void:
	if not is_inside_tree() or world.get("hud")==null: return
	rng.randomize()
	ui = CanvasLayer.new(); ui.layer = 18; add_child(ui)
	var root = Control.new(); root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(root)
	bar = Label.new(); bar.add_theme_font_size_override("font_size",17)
	bar.add_theme_color_override("font_outline_color",Color.BLACK); bar.add_theme_constant_override("outline_size",5)
	root.add_child(bar); bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bar.offset_left=-350; bar.offset_right=350; bar.offset_top=-200; bar.offset_bottom=-165; bar.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	action = button(root,"",interact); action.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	action.offset_left=-170; action.offset_right=170; action.offset_top=-156; action.offset_bottom=-108; action.hide()
	controls = HBoxContainer.new(); root.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	controls.offset_left=-420; controls.offset_right=-20; controls.offset_top=-100; controls.offset_bottom=-40; controls.hide()
	for item in [["power","▲"],["brake","■"],["fire","◎"]]:
		var b = button(controls,item[1],func(): pass); hold_buttons[item[0]]=b
		b.button_down.connect(func(): held[item[0]]=true)
		b.button_up.connect(func(): held.erase(item[0]))
	rocket_button=button(controls,"Ракета",fire_job.bind(true))
	install_phone()
	build_pc(root)
	var mesh = SphereMesh.new(); mesh.radius=.8; mesh.height=1.6
	route_marker = MeshInstance3D.new(); route_marker.mesh=mesh
	var mat=StandardMaterial3D.new(); mat.albedo_color=Color("f6d17b"); mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	route_marker.material_override=mat; route_marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	route_marker.visibility_range_end=220; add_child(route_marker); route_marker.hide()
	await get_tree().process_frame
	if not is_inside_tree():return
	await get_tree().physics_frame
	if not is_inside_tree() or not is_instance_valid(world): return
	var counters=ConfigFile.new()
	if counters.load(Session.progress_path())==OK:
		completed=maxi(0,int(counters.get_value("professions","completed",0)))
		earned=maxi(0,int(counters.get_value("professions","earned_"+city,0)))
		serial=maxi(0,int(counters.get_value("professions","serial",0)))
	ensure_rail()
	if mounted_snapshot.get("office_at") is Vector3:
		office=preload("res://game_profession_office.gd").new(); add_child(office); office.build(mounted_snapshot.office_at)
	else: ensure_office()
	install_rail_app()
	ready_for_jobs=true
	if not mounted_snapshot.is_empty(): restore(mounted_snapshot); mounted_snapshot.clear()
	var transfer = get_tree().get_meta("ffc_profession_flight",{})
	if transfer is Dictionary and transfer.get("to","")==city:
		get_tree().remove_meta("ffc_profession_flight")
		role="pilot"; destination=city; stage="landing"; arrival_pending=true
		spawn_plane(false,true)
	refresh()

func button(parent: Node,text: String,callback: Callable) -> Button:
	var b=Button.new(); b.text=text; b.custom_minimum_size=Vector2(90,46); b.focus_mode=Control.FOCUS_NONE
	parent.add_child(b); b.pressed.connect(callback); return b

func install_phone() -> void:
	work_page = world.hud.phone.pages.jobs
	var phone=world.hud.phone
	phone.driver_info.hide(); phone.driver_button.hide()
	var title_index=phone.driver_info.get_index()-1
	if title_index>=0: work_page.get_child(title_index).hide()
	var heading=Label.new(); heading.text="ПРОФЕССИИ"; heading.add_theme_font_size_override("font_size",22); work_page.add_child(heading)
	info=Label.new(); info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; work_page.add_child(info)
	for id in TITLES:
		if id=="pilot":
			for target in ["fergana","moscow","shanghai"]:
				if target!=city: button(work_page,"Пилот → "+{"fergana":"Фергана","moscow":"Москва","shanghai":"Шанхай"}[target],begin.bind(id,target))
		else: button(work_page,TITLES[id],begin.bind(id,""))
	button(work_page,"Показать место работы",mark_goal)
	button(work_page,"Завершить смену",cancel)

func build_pc(parent: Control) -> void:
	pc_panel=PanelContainer.new(); parent.add_child(pc_panel)
	pc_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pc_panel.offset_left=-230; pc_panel.offset_right=230; pc_panel.offset_top=-130; pc_panel.offset_bottom=130
	var box=VBoxContainer.new(); pc_panel.add_child(box)
	var title=Label.new(); title.text="FFC OFFICE · Рабочий компьютер"; box.add_child(title)
	pc_question=Label.new(); pc_question.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; box.add_child(pc_question)
	pc_answer=LineEdit.new(); pc_answer.placeholder_text="Введите сумму"; pc_answer.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER; box.add_child(pc_answer)
	pc_answer.text_submitted.connect(func(_text): submit_pc())
	button(box,"Проверить документ",submit_pc); button(box,"Отойти от компьютера",leave_pc)
	pc_panel.hide()

func allowed() -> bool:
	return world.player.health>0 and world.law.level==0 and not world.story.is_busy() and world.football.local_slot<0 and not world.vehicle_access.active

func begin(id: String,target: String) -> void:
	if not allowed() or world.aviation.active(): world.show_notice("Закончите текущее действие и уйдите от погони"); return
	if id!="taxi" and world.active_car!=null: world.show_notice("Выйдите из машины перед началом этой работы"); return
	if not role.is_empty(): world.show_notice("Сначала завершите текущую смену"); return
	role=id; destination=target; stage="report"; progress=0; elapsed=0; serial+=1
	if role=="office":
		ensure_office()
		if office==null:
			role=""; stage=""; world.show_notice("Офис временно недоступен: не найден свободный участок"); return
		goal=office.tower.to_global(Vector3(0,.1,11))
	elif role=="train":
		ensure_rail(); rail.served=0; rail.direction=1; rail.next_stop=1; rail.distance=45; rail.speed=0; rail.doors=false; rail.place_train()
		goal=rail.stops[0].at
	elif role=="taxi":
		if world.active_car!=world.personal_car or world.active_car==null:
			role=""; stage=""; world.show_notice("Для работы таксистом сядьте в личную машину"); return
		start_taxi(); close_phone(); refresh(); return
	elif role=="police":
		goal=world.aviation.kiosk
		for walk in world.crowd.walkways:
			if walk.police: goal=walk.lanes[0][0]; break
	else: goal=world.aviation.kiosk
	close_phone(); world.show_notice("Профессия: "+TITLES[role]+" · направляйтесь к метке")
	mark_goal(); persist(); refresh()

func close_phone() -> void:
	if world.hud.phone.visible: world.hud.phone.close_requested.emit()

func mark_goal() -> void:
	if not goal.is_finite(): return
	if world.has_method("set_destination"): world.set_destination(goal)
	var chart=world.hud.phone.chart
	if chart!=null and chart.get("story_goal")!=null:
		chart.story_goal=goal; chart.queue_redraw()
	world.show_notice("Место работы · "+str(roundi(world.controlled_position().distance_to(goal)))+" м")

func interact() -> void:
	if not ready_for_jobs: return
	if office!=null and office.tower.nearest_landing(world.player.global_position)>=0 and world.active_car==null:
		open_lift(); return
	var at_station=role=="train" and stage=="drive" and rail!=null and absf(rail.distance-rail.stops[rail.next_stop].distance)<12
	if role.is_empty() or not goal.is_finite() or (world.controlled_position().distance_to(goal)>13 and not at_station): return
	if stage=="report":
		if role in ["soldier_tank","soldier_fighter"]: start_military()
		elif role=="police": start_police()
		elif role=="pilot": spawn_plane(false,false); stage="takeoff"
		elif role=="office": goal=office.desk.chair; stage="desk"; world.show_notice("Лифт → 2 этаж · найдите рабочий компьютер")
		elif role=="train":
			rail.active=true; stage="drive"; world.player.set_seated(true); goal=rail.stops[1].at; control_power=0
	elif role=="office" and stage=="desk" and world.player.global_position.distance_to(office.desk.chair)<2.0: use_pc()
	elif role=="taxi": taxi_interact()
	elif role=="police" and stage=="pursue" and is_instance_valid(criminal) and world.player.global_position.distance_to(criminal.global_position)<3.6:
		if criminal.health>35 and not criminal.defeated: world.show_notice("Подозреваемый вооружён · заставьте его сдаться"); return
		criminal.set_meta("arrested",true); reward(180,"Подозреваемый задержан")
	elif role=="train" and stage=="drive":
		if rail.doors:
			if rail.close_doors():
				if rail.served>=2: rail.active=false; world.player.stand_at(rail.stops[0].at); reward(160,"Рейс поезда завершён")
				else: goal=rail.stops[rail.next_stop].at
		else: rail.open_doors()
	refresh()

func start_taxi() -> void:
	var at=road_stop(world.controlled_position(),90)
	var drop=road_stop(at,140)
	if not at.is_finite() or not drop.is_finite(): cancel(); world.show_notice("Нет доступного дорожного заказа"); return
	goal=at; flight_origin=drop; stage="pickup"; job_car=world.active_car
	preload("res://game_taxi_livery.gd").apply(job_car)
	passenger=preload("res://game_npc.gd").new(); passenger.assemble(Color("638378"),Color("bc8b68"),false,serial%20,serial%2==0)
	add_child(passenger); passenger.global_position=at+Vector3.UP*.04
	mark_goal(); persist()

func taxi_interact() -> void:
	if world.active_car!=job_car or absf(job_car.speed)>1.4: return
	if stage=="pickup":
		stage="dropoff"; passenger.hide(); passenger.collision_layer=0; passenger.collision_mask=0
		passenger.head_target.collision_layer=0; goal=flight_origin; mark_goal()
	elif stage=="dropoff":
		reward(80,"Пассажир доставлен")

func start_police() -> void:
	var at=walk_stop(world.controlled_position(),140)
	if not at.is_finite(): world.show_notice("Нет свободного места для вызова"); return
	criminal=preload("res://game_story_enemy.gd").new(); add_child(criminal); criminal.create(world,1,false)
	criminal.global_position=at; criminal.pace=3.7; criminal.set_meta("profession_criminal",true)
	criminal.patrol_label.text="ПОДОЗРЕВАЕМЫЙ"; criminal.health=85
	var owned: Array[int]=world.mechanics.owns if world.get("mechanics")!=null else world.owns
	loaned=world.weapons.lend_for_mission(1,owned,48)
	if loaned: world.weapons.select_slot(1)
	goal=at; stage="pursue"; elapsed=0; mark_goal()
	world.show_notice("Ограбление · преследуйте вооружённого подозреваемого. F — задержать сдавшегося")

func start_military(state: Dictionary={}) -> void:
	if role=="soldier_fighter": spawn_plane(true,false)
	else:
		var at=preload("res://game_soldier_operation.gd").safe_ground(world,world.aviation.orbit,Vector3(35,0,28),Vector3(4,3,7))
		if not at.is_finite(): cancel(); world.show_notice("Нет свободной площадки для выдачи танка"); return
		job_car=preload("res://game_tank_patrol.gd").new(); world.add_child(job_car); job_car.assemble_tank(preload("res://game_armor.gd").selected(get_tree()))
		job_car.set_meta("profession_vehicle","tank"); job_car.set_meta("model_id","tank")
		job_car.global_position=at; job_car.fire_delay=0
		previous_car=world.get("car"); world.active_car=job_car; world.player.set_seated(true)
		if world.get("driving")!=null: world.car=job_car; world.driving=true
		var parked=world.get("parked_cars")
		if parked is Array: parked.append(job_car)
		else: world.driving_system.parked.append(job_car)
		if city=="moscow": world.terminal.light_airfield.security.cleared=true
	stage="military"; install_operation(state)
	if military!=null and military.phase!="failed":
		world.show_notice("Боевая смена · защитите аэродром. ПКМ — оптика, Shift — точное наведение" if role=="soldier_tank" else "Боевой вылет · взлетите и перехватите два вражеских борта")

func install_operation(state: Dictionary={}) -> void:
	military=preload("res://game_soldier_operation.gd").new(); add_child(military)
	if not military.install(self,state):
		var reason=military.failure; cancel(); world.show_notice(reason); return
	targets=military.targets(); goal=military.goal()

func night() -> bool:
	return (float(world.mechanics.clock) if world.get("mechanics")!=null else float(world.clock))>=900

func spawn_plane(military: bool,incoming: bool) -> void:
	plane=preload("res://game_profession_aircraft.gd").new(); world.aviation.add_child(plane); plane.install_job(military)
	var reference=world.aviation.aircraft[0]
	var direction=-reference.global_basis.z
	var runway=world.aviation.orbit-direction*100
	if city=="moscow":
		# Start from the clear western threshold, away from the parked light planes.
		direction=Vector3.RIGHT; runway=world.aviation.orbit-Vector3.RIGHT*105
	elif city=="shanghai":
		direction=Vector3.RIGHT; runway=world.aviation.orbit-Vector3.RIGHT*165
	elif city=="fergana":
		var path: Array=world.data.airport.runway
		var start=Vector3(path[-1][0],.18,path[-1][1]); var end=Vector3(path[0][0],.18,path[0][1])
		direction=(end-start).normalized(); runway=start+direction*65
	var floor_hit=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(runway+Vector3.UP*8,runway-Vector3.UP*5,Motion.WORLD))
	if not floor_hit.is_empty(): runway.y=floor_hit.position.y+.035
	plane.park(runway,Basis.looking_at(direction).get_euler().y)
	plane.set_meta("profession_aircraft",true)
	world.aviation.aircraft.append(plane); world.aviation.chosen=world.aviation.aircraft.size()-1
	world.aviation.board(false); world.aviation.orbit_pitch=.18
	flight_origin=plane.global_position; airborne=false; flight_time=0
	if incoming:
		var end=world.aviation.orbit
		plane.global_position=end-direction*900+Vector3.UP*100
		plane.rotation.y=Basis.looking_at(direction).get_euler().y; plane.grounded=false; plane.speed=48; plane.throttle=.65
		world.player.global_position=plane.global_position+Vector3.UP; airborne=true
		goal=end; world.show_notice("Подход к аэропорту · посадите самолёт и остановитесь")
	else: goal=world.aviation.orbit+Vector3.UP*110

func ensure_rail() -> void:
	if rail!=null: return
	rail=preload("res://game_profession_rail.gd").new(); add_child(rail); rail.install(city)

func ensure_office() -> void:
	if office!=null: return
	var at=find_office_site()
	if not at.is_finite(): return
	office=preload("res://game_profession_office.gd").new(); add_child(office); office.build(at)

func find_office_site() -> Vector3:
	var center=Vector3(970,0,530) if city=="fergana" else (Vector3(-400,0,-350) if city=="moscow" else Vector3(-330,0,-330))
	var box=BoxShape3D.new(); box.size=Vector3(28,18,26)
	for i in 400:
		var at=center+Vector3((i%20-10)*32,0,(i/20-10)*32)
		var hit=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*3,at-Vector3.UP*2,Motion.WORLD))
		if hit.is_empty() or hit.normal.y<.9: continue
		at.y=hit.position.y+.04
		if city=="fergana":
			if world.crowd.ground_plan.is_road(Vector2(at.x,at.z),16): continue
			var in_park=false
			for area in world.data.parks:
				var ring=PackedVector2Array()
				for point in area[3]: ring.append(Vector2(point[0],point[1]))
				for corner in [Vector2.ZERO,Vector2(-14,-13),Vector2(14,13),Vector2(-14,13),Vector2(14,-13)]:
					if Geometry2D.is_point_in_polygon(Vector2(at.x,at.z)+corner,ring): in_park=true; break
				if in_park: break
			if in_park: continue
		else:
			var lane=world.law.nearest_lane(at,Vector3.ZERO)
			if not lane.is_empty() and world.traffic.lanes[lane.id].curve.get_closest_point(at).distance_to(at)<18: continue
		var query=PhysicsShapeQueryParameters3D.new(); query.shape=box; query.collision_mask=Motion.WORLD
		query.transform.origin=at+Vector3.UP*9.2
		if world.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return at
	return Vector3.INF # Never put a fallback office through an existing building.

func open_lift() -> void:
	var level=office.tower.nearest_landing(world.player.global_position)
	var panel=PanelContainer.new(); ui.add_child(panel); panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	lift_panel=panel
	var list=VBoxContainer.new(); panel.add_child(list)
	for floor_index in range(office.tower.roof_index()+1):
		var b=button(list,office.tower.floor_name(floor_index),func(): pass)
		b.pressed.connect(func(): office.start_lift(world.player,floor_index); panel.queue_free())
	button(list,"Закрыть",func(): panel.queue_free())
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func use_pc() -> void:
	pc_saved_pose=world.player.global_transform
	world.player.set_seated(true); world.player.global_position=office.desk.chair
	world.player.avatar.rotation.y=office.desk.heading; world.weapons.mount.hide()
	pc_panel.show(); stage="computer"; new_document(); Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func new_document() -> void:
	var amount=rng.randi_range(12,80); var count=rng.randi_range(2,9); pc_expected=amount*count
	pc_question.text="Документ %d / 3\n%d единиц товара × %d. Введите итоговую сумму."%[progress+1,count,amount]
	pc_answer.clear(); pc_answer.grab_focus()

func submit_pc() -> void:
	if stage!="computer": return
	if pc_answer.text.to_int()!=pc_expected: pc_question.text+="\nСумма не совпадает, проверьте документ."; return
	progress+=1
	if progress>=3: leave_pc(); reward(120,"Документы обработаны")
	else: new_document()

func leave_pc() -> void:
	if not pc_panel.visible: return
	pc_panel.hide(); world.player.stand_at(pc_saved_pose.origin); world.weapons.mount.show()
	if role=="office": stage="desk"
	sync_mouse()

func road_stop(from: Vector3,minimum: float) -> Vector3:
	var lanes=world.traffic.lanes
	var candidates: Array=[]
	for lane in lanes.values():
		var curve: Curve3D=lane.curve; var at=curve.sample_baked(curve.get_baked_length()*.5)
		var d=from.distance_to(at)
		if d>minimum and d<minimum+450: candidates.append(at+lane.direction.cross(Vector3.UP)*5.2)
	if candidates.is_empty(): return Vector3.INF
	for candidate in candidates.slice(0,30):
		var point: Vector3=world.crowd.walkable_point(Vector2(candidate.x,candidate.z))
		if point.is_finite(): return point
	return Vector3.INF

func walk_stop(from: Vector3,minimum: float) -> Vector3:
	for walk in world.crowd.walkways:
		if walk.police: continue
		var lane: PackedVector3Array=walk.lanes[0]
		var at=lane[lane.size()/2]
		if at.distance_to(from)>minimum and at.distance_to(from)<minimum+300: return at
	return road_stop(from,minimum)

func advance(delta: float) -> bool:
	if not ready_for_jobs or not can_process(): return false
	fire_in=maxf(0,fire_in-delta); elapsed+=delta
	if world.football.local_slot>=0:
		if not role.is_empty(): cancel()
		return false
	if world.player.health<=0 and not role.is_empty(): cancel(); return false
	if is_instance_valid(lift_panel): background(delta); return true
	if office!=null and office.advance_lift(delta,world):
		if office.lift_time<0: sync_mouse()
		background(delta); return true
	if stage=="computer" and pc_panel.visible:
		world.player.avatar.animate(delta,0)
		for elbow in world.player.avatar.elbows: elbow.rotation.x=-1.15
		for arm in [0,2]: world.player.avatar.limbs[arm].rotation.x=-.75
		world.player.avatar.update_clothing_pose()
		world.camera.global_position=office.desk.chair+Vector3(1.8,1.7,2.0)
		world.camera.look_at(office.desk.chair+Vector3(0,1,-.8))
		background(delta); return true
	if role=="train" and stage=="drive":
		var gas=Session.held(KEY_W) or held.get("power",false)
		var brake=Session.held(KEY_SPACE) or Session.held(KEY_S) or held.get("brake",false)
		control_power=clampf(control_power+(float(gas)-float(brake))*delta*.45,0,1)
		rail.advance(delta,control_power,brake)
		world.player.global_position=rail.cab()
		world.camera.global_position=world.player.global_position-rail.tangent(rail.distance)*rail.direction*28+Vector3.UP*10
		world.camera.look_at(world.player.global_position)
		background(delta); poll-=delta
		if poll<=0: poll=.2; refresh()
		return true
	if stage=="military" and military!=null:
		military.advance(delta); targets=military.targets(); goal=military.goal()
		if military.phase=="failed":
			var reason=military.failure; cancel(); world.show_notice(reason)
		elif military.phase=="complete": reward(650 if role=="soldier_tank" else 900,"Боевая смена завершена")
	if role=="soldier_fighter" and stage=="military" and held.get("fire",false): fire_job(false)
	if world.aviation.active(): world.weapons.advance_launches(delta)
	if role=="pilot" and is_instance_valid(plane):
		if world.aviation.piloted!=plane:
			if stage not in ["report","finished"]: cancel(); world.show_notice("Рейс отменён: самолёт покинут")
		else:
			flight_time+=delta
			if not plane.grounded and plane.global_position.y>30: airborne=true
			if stage=="takeoff" and airborne: stage="cruise"; world.show_notice("Наберите 100 м и выйдите на маршрут. Самолётом управляете вы")
			if stage=="cruise" and plane.global_position.y>90 and plane.global_position.distance_to(flight_origin)>950 and flight_time>35:
				transfer_flight()
			if stage=="landing" and airborne and plane.grounded and absf(plane.speed)<2 and plane.global_position.y<3 and plane.global_position.distance_to(goal)<280:
				world.aviation.finish_at(world.aviation.kiosk,false); reward(320,"Междугородний рейс выполнен")
	if role=="police" and stage=="pursue" and is_instance_valid(criminal):
		goal=criminal.global_position
		if criminal.defeated: reward(100,"Вооружённый преступник обезврежен")
		elif criminal.health>35 and goal.distance_to(world.player.global_position)<100:
			var away=(criminal.global_position-world.player.global_position)*Vector3(1,0,1)
			if away.length()<24: criminal.combat(delta,world.player)
			else: criminal.walk(delta,-away.normalized())
		else: criminal.walk(delta,Vector3.ZERO)
		if is_instance_valid(criminal) and criminal.health<=35 and not criminal.defeated:
			for arm in [0,2]: criminal.avatar.limbs[arm].rotation.x=-2.4
			criminal.avatar.update_clothing_pose()
	if role=="taxi" and stage in ["pickup","dropoff"]:
		if not is_instance_valid(job_car) or job_car.disabled or world.active_car!=job_car or world.law.level>0 or (is_instance_valid(passenger) and passenger.defeated): cancel(); world.show_notice("Заказ такси отменён")
		elif stage=="pickup" and is_instance_valid(passenger): passenger.walk(delta,Vector3.ZERO)
	poll-=delta
	if poll<=0: poll=.2; refresh()
	return false

func background(delta: float) -> void:
	# Exclusive controls still let the city live; no second update on normal ticks.
	world.traffic.tick(delta); world.crowd.tick(delta,world.player); world.law.tick(delta)
	var weather=world.mechanics.weather if world.get("mechanics")!=null else world.weather
	weather.advance(delta)

func fire_job(rocket: bool) -> void:
	if fire_in>0 or not role.begins_with("soldier") or stage!="military": return
	if role=="soldier_tank":
		world.tank_controls.fire()
	elif is_instance_valid(plane) and world.aviation.piloted==plane:
		if plane.grounded: return
		var heading=plane.forward().rotated(plane.global_basis.x,plane.nose_pitch)
		var start=plane.global_position+Vector3.UP*1.52+heading*8
		if rocket:
			if military!=null and military.fire_rocket(): fire_in=2.5
		else:
			world.weapons.affected_victims.clear()
			var end=start+heading*600
			var hit=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,Motion.WORLD|Motion.RESIDENT|Motion.CAR,[plane.get_rid()]))
			world.weapons.trail(start,hit.get("position",end)); world.weapons.make_pulse(start,Color("ffe2a1"),.15,.45,.10)
			world.weapons.shot_sound.global_position=start; world.weapons.shot_sound.play()
			var struck=world.weapons.affect(hit,18,heading,&"bullet"); fire_in=.13
			world.weapons.used_weapon.emit(false,struck)

func authorized_hit(actor: Object) -> bool:
	if not is_instance_valid(actor): return false
	return (role=="police" and actor==criminal) or (role.begins_with("soldier") and actor in targets)

func authorized_miss() -> bool:
	return stage=="military" and military!=null and military.phase in ["defend","intercept"] and (world.active_car==job_car if role=="soldier_tank" else world.aviation.piloted==plane)

func authorized_hits(victims: Array[Object]) -> bool:
	return not victims.is_empty() and victims.all(authorized_hit)

func transfer_flight() -> void:
	var path={"fergana":Travel.FERGANA,"moscow":Travel.MOSCOW,"shanghai":Travel.SHANGHAI}.get(destination,"")
	if path.is_empty(): return
	stage="transfer"
	if Resume.save(world)!=OK: stage="cruise"; world.show_notice("Не удалось сохранить рейс"); return
	get_tree().set_meta("ffc_profession_flight",{"to":destination,"serial":serial})
	var clock=float(world.mechanics.clock if world.get("mechanics")!=null else world.clock)
	if Travel.travel(get_tree(),path,destination,true,clock)!=OK:
		get_tree().remove_meta("ffc_profession_flight"); stage="cruise"

func consume_input(event: InputEvent) -> bool:
	if not ready_for_jobs: return false
	if is_instance_valid(lift_panel):
		if event is InputEventKey and event.pressed and event.physical_keycode==KEY_ESCAPE: lift_panel.queue_free(); sync_mouse()
		return true
	if pc_panel.visible and (event is InputEventMouseButton or event is InputEventScreenTouch): return true
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and action.visible and action.get_global_rect().has_point(event.position): return true
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and rocket_button.visible and rocket_button.get_global_rect().has_point(event.position): return true
	if event is InputEventScreenTouch and controls.visible:
		if event.pressed:
			for id in hold_buttons:
				var b: Button=hold_buttons[id]
				if b.visible and b.get_global_rect().has_point(event.position):
					fingers[event.index]=id; held[id]=true; get_viewport().set_input_as_handled(); return true
		elif fingers.has(event.index):
			held.erase(fingers[event.index]); fingers.erase(event.index); get_viewport().set_input_as_handled(); return true
	if event is InputEventMouseButton and role=="soldier_fighter" and stage=="military" and event.button_index==MOUSE_BUTTON_LEFT and not world.hud.phone.visible:
		held["fire"]=event.pressed
		if event.pressed: fire_job(false)
		return true
	if not event is InputEventKey or not event.pressed or event.echo: return false
	var key=Session.command(event.physical_keycode if event.physical_keycode else event.keycode)
	if pc_panel.visible:
		if key==KEY_ESCAPE: leave_pc(); return true
		return true # Return from city input, without marking the GUI event handled.
	if world.hud.phone.visible: return false
	if key==KEY_R and role=="soldier_fighter": fire_job(true); return true
	if key==KEY_TAB and (stage=="computer" or (role=="train" and stage=="drive")): return true
	if key==KEY_F and action.visible: interact(); return true
	if role=="train" and stage=="drive" and key==KEY_E and rail.speed<.3:
		world.player.stand_at(rail.curve.sample_baked(rail.distance)+rail.tangent(rail.distance).cross(Vector3.UP)*9)
		rail.active=false; cancel(); return true
	return false

func refresh() -> void:
	if not ready_for_jobs: return
	var label=TITLES.get(role,"")
	var distance=roundi(world.controlled_position().distance_to(goal)) if goal.is_finite() else 0
	var detail={"report":"Явитесь на работу","training":"Учебные цели: %d / 3"%progress,"pursue":"Преследуйте подозреваемого","desk":"Рабочий ПК · 2 этаж","computer":"Документы: %d / 3"%progress,"pickup":"Забрать пассажира","dropoff":"Доставить пассажира","takeoff":"Взлёт","cruise":"Набор 100 м и выход на маршрут","landing":"Посадка и остановка","drive":"Поезд · %.0f км/ч · станции %d / 2"%[rail.speed*3.6 if rail!=null else 0,rail.served if rail!=null else 0]}.get(stage,"")
	if stage=="military" and military!=null: detail=military.caption()
	bar.text="" if role.is_empty() else "%s · %s · %d м"%[label,detail,distance]
	info.text="Завершено смен: %d · заработано: %s\n%s"%[completed,money_text(earned),bar.text]
	route_marker.visible=goal.is_finite() and not role.is_empty(); route_marker.global_position=goal+Vector3.UP*4 if goal.is_finite() else Vector3.ZERO
	var at_station=role=="train" and stage=="drive" and rail!=null and absf(rail.distance-rail.stops[rail.next_stop].distance)<12
	action.visible=not world.hud.phone.visible and not role.is_empty() and (distance<13 or at_station) and stage not in ["military","training","takeoff","cruise","landing","computer"]
	action.text="F · "+("Закрыть двери / отправиться" if role=="train" and rail!=null and rail.doors else ("Открыть двери на станции" if role=="train" and stage=="drive" else "Действие по работе"))
	if office!=null and world.player.active and office.tower.nearest_landing(world.player.global_position)>=0:
		action.visible=not world.hud.phone.visible; action.text="F · Лифт · выбрать этаж"
	controls.visible=(role=="train" and stage=="drive") or (role=="soldier_fighter" and stage=="military" and is_instance_valid(plane) and world.aviation.piloted==plane)
	hold_buttons.power.visible=role=="train"; hold_buttons.brake.visible=role=="train"; hold_buttons.fire.visible=role.begins_with("soldier")
	rocket_button.visible=role=="soldier_fighter"
	controls.offset_top=-240 if role=="soldier_fighter" else -100
	controls.offset_bottom=-180 if role=="soldier_fighter" else -40

func money_text(amount: int) -> String:
	return "$%d"%amount if city=="fergana" else "%d %s"%[amount,"₽" if city=="moscow" else "¥"]

func reward(base: int,message: String) -> void:
	if role.is_empty() or stage=="finished": return
	var amount=base*(10 if city=="moscow" else 1)
	var before=Resume.money(world); var old_role=role; var old_stage=stage
	completed+=1; earned+=amount; role=""; stage="finished"
	Resume.set_money(world,before+amount)
	if Resume.save(world)!=OK:
		Resume.set_money(world,before); completed-=1; earned-=amount; role=old_role; stage=old_stage
		world.show_notice("Оплата не сохранена · повторите после освобождения места"); return
	get_node("/root/FfcAwards").shift(old_role,amount)
	cleanup(); world.show_notice(message+" · +"+money_text(amount)); refresh()

func cancel() -> void:
	if role=="taxi" and is_instance_valid(job_car):preload("res://game_taxi_livery.gd").restore(job_car)
	if not ready_for_jobs: return
	leave_pc()
	if rail!=null and rail.active: world.player.stand_at(rail.curve.sample_baked(rail.distance)+rail.tangent(rail.distance).cross(Vector3.UP)*9); rail.active=false
	if plane!=null and world.aviation.piloted==plane: world.aviation.finish_at(world.aviation.kiosk)
	role=""; stage=""; goal=Vector3.INF; cleanup(); persist(); refresh()

func cleanup() -> void:
	if is_instance_valid(job_car) and job_car.has_meta("yellow_taxi"):preload("res://game_taxi_livery.gd").restore(job_car)
	held.clear(); fingers.clear()
	if loaned:
		var owned: Array[int]=world.mechanics.owns if world.get("mechanics")!=null else world.owns
		world.weapons.return_mission_equipment(owned); loaned=false
	if military!=null: military.queue_free(); military=null
	targets.clear()
	if is_instance_valid(passenger): passenger.queue_free()
	passenger=null
	if is_instance_valid(criminal): criminal.queue_free()
	criminal=null
	if is_instance_valid(job_car) and job_car.get_meta("profession_vehicle","")=="tank":
		if world.active_car==job_car:
			world.active_car=null; world.player.stand_at(job_car.global_position+job_car.global_basis.x*3)
			if world.get("driving")!=null: world.driving=false; world.car=world.personal_car
		var parked=world.get("parked_cars")
		if parked is Array: parked.erase(job_car)
		else: world.driving_system.parked.erase(job_car)
		job_car.queue_free()
	job_car=null
	if is_instance_valid(plane):
		if world.aviation.abandoned==plane and world.aviation.parachuting: world.aviation.abandoned=null
		elif world.aviation.piloted==plane or world.aviation.abandoned==plane: world.aviation.finish_at(world.aviation.kiosk)
		world.aviation.aircraft.erase(plane); plane.queue_free()
		world.aviation.chosen=0
	plane=null; goal=Vector3.INF; sync_mouse()

func sync_mouse() -> void:
	if world.has_method("update_mouse"): world.update_mouse()
	elif world.has_method("sync_mouse"): world.sync_mouse()

func persist() -> void:
	if ready_for_jobs and world.get("persistence_enabled")!=false: Resume.save(world)

func capture() -> Dictionary:
	var state={"scene":world.scene_file_path,"role":role,"stage":stage,"destination":destination,"goal":goal,"progress":progress,"serial":serial,"completed":completed,"earned":earned,"flight_origin":flight_origin,"flight_time":flight_time,"airborne":airborne}
	if office!=null: state["office_at"]=office.tower.global_position
	if role=="train" and rail!=null: state["rail"]={"distance":rail.distance,"speed":rail.speed,"direction":rail.direction,"served":rail.served,"next_stop":rail.next_stop,"doors":rail.doors,"dwell":rail.dwell}
	if is_instance_valid(job_car) and role=="soldier_tank": state["tank"]=Resume.car_state(job_car)
	if military!=null: state["military"]=military.capture()
	if is_instance_valid(job_car) and role=="soldier_tank": state["tank_gun"]=job_car.capture_gun()
	if is_instance_valid(criminal): state["criminal"]={"at":criminal.global_position,"health":criminal.health}
	if loaned: state["service_ammo"]=[world.weapons.rounds[1],world.weapons.reserves[1]]
	if is_instance_valid(passenger): state["passenger_at"]=passenger.global_position
	return state

func restore(state: Dictionary) -> void:
	if not ready_for_jobs: mounted_snapshot=state.duplicate(true); return
	if state.get("scene","")!=world.scene_file_path: return
	role=str(state.get("role","")); stage=str(state.get("stage",""))
	if not role.is_empty() and not TITLES.has(role): role=""; return
	destination=str(state.get("destination","")); progress=clampi(int(state.get("progress",0)),0,3)
	serial=maxi(0,int(state.get("serial",0))); completed=maxi(0,int(state.get("completed",0))); earned=maxi(0,int(state.get("earned",0)))
	var point=state.get("goal",Vector3.INF); goal=point if point is Vector3 else Vector3.INF
	flight_origin=state.get("flight_origin",Vector3.ZERO); flight_time=maxf(0,float(state.get("flight_time",0))); airborne=bool(state.get("airborne",false))
	var saved_progress=progress; var saved_stage="military" if stage=="training" else stage; var saved_goal=goal
	if role=="office":
		ensure_office()
		if office==null: role=""; stage=""; refresh(); return
		if stage=="computer": stage="desk"; world.player.stand_at(office.desk.chair+Vector3(1,0,0))
	elif role=="train":
		ensure_rail()
		if state.get("rail") is Dictionary:
			for key in ["distance","speed","direction","served","next_stop","doors","dwell"]: rail.set(key,state.rail.get(key,rail.get(key)))
			rail.active=stage=="drive"; rail.place_train()
			if rail.active: world.player.set_seated(true); world.player.global_position=rail.cab()
	elif role=="soldier_tank" and stage in ["military","training"]:
		start_military(state.get("military",{}))
		if state.get("tank_gun") is Dictionary: job_car.configure(int(state.tank_gun.get("model",0)))
		if state.get("tank") is Dictionary: Resume.restore_car(job_car,state.tank)
		if state.get("tank_gun") is Dictionary:
			job_car.restore_gun(state.tank_gun)
	elif role in ["pilot","soldier_fighter"] and stage!="report":
		spawn_plane(role=="soldier_fighter",false)
		var save=ConfigFile.new()
		if save.load(Session.progress_path())==OK:
			var snapshot=save.get_value(Resume.SECTION,"state",{})
			var activity=snapshot.get("activity",{})
			if activity.get("aviation") is Dictionary:
				var flight: Dictionary=activity.aviation.duplicate(); flight.index=world.aviation.aircraft.find(plane); world.aviation.restore(flight)
		if role=="soldier_fighter": stage="military"; install_operation(state.get("military",{}))
	elif role=="police" and stage=="pursue":
		start_police()
		if state.get("criminal") is Dictionary:
			criminal.global_position=state.criminal.at; criminal.health=clampi(state.criminal.health,1,100)
		if state.get("service_ammo") is Array and state.service_ammo.size()==2:
			world.weapons.rounds[1]=clampi(state.service_ammo[0],0,12); world.weapons.reserves[1]=clampi(state.service_ammo[1],0,48)
	elif role=="taxi" and stage in ["pickup","dropoff"]:
		preload("res://game_taxi_livery.gd").apply(world.personal_car)
		job_car=world.active_car
		passenger=preload("res://game_npc.gd").new(); passenger.assemble(Color("638378"),Color("bc8b68"),false,serial%20,false); add_child(passenger)
		passenger.global_position=state.get("passenger_at",goal)
		if stage=="dropoff": passenger.hide(); passenger.collision_layer=0; passenger.head_target.collision_layer=0
	progress=saved_progress
	flight_origin=state.get("flight_origin",flight_origin); flight_time=maxf(0,float(state.get("flight_time",0))); airborne=bool(state.get("airborne",false))
	if role!="office": stage=saved_stage
	goal=military.goal() if military!=null else saved_goal; refresh()

func install_rail_app() -> void:
	var phone=world.hud.phone
	phone.add_app(phone.app_grid,"rail","▤\nПоезда",Color("856342"))
	var page=phone.add_page(phone.pages.home.get_parent(),"rail")
	var chart=preload("res://game_profession_rail_map.gd").new(); page.add_child(chart); chart.install(rail,world.player)
	var text=Label.new(); text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.text="Фергана: линия по данным OpenStreetMap. В других городах — учебные маршруты для игрового масштаба."; page.add_child(text)
	button(page,"Работать машинистом",begin.bind("train",""))

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]: held.clear(); fingers.clear()
