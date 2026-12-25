extends Node3D

const Session = preload("res://game_session.gd")
const Motion = preload("res://game_motion.gd")
const Data = preload("res://game_story_data.gd")
const Sites = preload("res://game_story_sites.gd")
const Actor = preload("res://game_story_actor.gd")
const Enemy = preload("res://game_story_enemy.gd")
const Vehicle = preload("res://game_story_car.gd")
const Movie = preload("res://game_story_scene.gd")
const Journal = preload("res://game_story_journal.gd")
const Overlook = preload("res://game_story_overlook.gd")
var world: Node3D
var city = "fergana"
var archive=0
var publication=-1
var outcome=-1
var chapter = -1
var completed = 0
var paid_bits = 0
var stage = ""
var chapter_city = ""
var suspended = true
var failed = false
var failure_reason = ""
var prepared = false
var enabled = true
var remaining = 0.0
var sniper_hits = 0
var checkpoint = 0
var sites: Dictionary = {}
var actors: Dictionary = {}
var enemies: Array[CharacterBody3D] = []
var cars: Array[CharacterBody3D] = []
var overlook: Node3D
var cinema: Node3D
var journal: CanvasLayer
var marker: Node3D
var marker_label: Label3D
var goal = Vector3.INF
var route = PackedVector3Array()
var route_from = Vector3.INF
var route_goal = Vector3.INF
var checkpoints = PackedVector3Array()
var passenger_car: CharacterBody3D
var boarding_car: CharacterBody3D
var boarding_time = 0.0
var boarding_start = Vector3.ZERO
var door: Node3D
var door_yaw = 0.0
var scan_in = 0.0
var ui_in = 0.0
var save_in = 18.0
var path = ""
var charts: Array[Control] = []
var boarding_walk = 0.0
var pursuit_retry = 0.0

func install(game: Node3D,local_city: String) -> void:
	world = game
	city = local_city
	path = Session.progress_path()
	enabled = bool(world.get("persistence_enabled"))
	var save = ConfigFile.new()
	if enabled: save.load(path)
	completed = clampi(int(save.get_value("story","completed",0)),0,Data.CHAPTERS.size())
	paid_bits = int(save.get_value("story","paid_bits",0)) & 15
	chapter = clampi(int(save.get_value("story","chapter",-1)),-1,Data.CHAPTERS.size()-1)
	stage = str(save.get_value("story","stage","brief"))
	chapter_city = str(save.get_value("story","city",city))
	checkpoint = maxi(0,int(save.get_value("story","checkpoint",0)))
	remaining = maxf(0,float(save.get_value("story","remaining",0.0)))
	failed = bool(save.get_value("story","failed",false))
	failure_reason = str(save.get_value("story","failure_reason",""))
	archive=clampi(int(save.get_value("story","archive",0)),0,1)
	outcome=clampi(int(save.get_value("story","outcome",-1)),-1,3)
	cinema = Movie.new()
	cinema.chosen.connect(on_decision)
	add_child(cinema)
	cinema.install(world)
	journal = Journal.new()
	add_child(journal)
	journal.install(self)
	world.hud.phone.pages.story.visibility_changed.connect(journal.refresh)
	build_marker()
	prepare.call_deferred()

func prepare() -> void:
	if not is_inside_tree(): return
	var tree = get_tree()
	await tree.physics_frame
	if not is_inside_tree(): return
	await tree.physics_frame
	if not is_inside_tree(): return
	sites = Sites.build(world,city)
	for node in world.find_children("*","Control",true,false):
		if node.get("story_goal")!=null: charts.append(node)
	prepared = true
	journal.refresh()

func owned() -> Array[int]:
	return world.mechanics.owns if world.get("mechanics")!=null else world.owns

func local_chapter() -> bool:
	return chapter<0 or chapter_city==city

func is_busy() -> bool:
	return cinema.running or boarding_car!=null or (chapter>=0 and not suspended and not failed)

func close_phone() -> void:
	if world.get("mechanics")!=null: world.mechanics.set_phone(false)
	else: world.set_phone_open(false)

func ui_blocked() -> bool:
	if world.get("mechanics")!=null: return world.mechanics.blocked()
	if world.get("outcome")!=null and world.outcome.visible: return true
	return world.phone_open or world.settings.visible or world.map_panel.visible or world.armory_panel.visible or world.get("flight_panel")!=null and world.flight_panel.visible or world.get("departures")!=null and world.departures.visible or world.get("shop_panel")!=null and world.shop_panel.visible

func start(index: int=-1) -> void:
	if not prepared or not enabled: return
	var jobs=world.get("professions")
	if jobs!=null and not jobs.role.is_empty(): world.show_notice("Сначала завершите рабочую смену"); return
	if not local_chapter():
		world.show_notice("Вернись в город, где начата миссия, или прерви её в телефоне")
		return
	if chapter>=0:
		if failed: retry()
		else: resume()
		return
	if world.vehicle_access.active or world.law.level>0:
		world.show_notice("Сначала заверши действие и уйди от полиции")
		return
	chapter = mini(completed,Data.CHAPTERS.size()-1) if index<0 else index
	if chapter<0 or chapter>completed or chapter>=Data.CHAPTERS.size():
		chapter = -1
		return
	chapter_city = city
	stage = "brief"
	checkpoint = 0
	remaining = 0
	sniper_hits = 0
	failed = false
	failure_reason = ""
	suspended = false
	close_phone()
	setup_stage()
	persist()
	world.show_notice(tr(Data.TITLE)+" · "+tr(Data.CHAPTERS[chapter].name))

func resume() -> void:
	if not enabled or not prepared or chapter<0 or not local_chapter(): return
	if not suspended and not failed:
		close_phone()
		return
	if world.vehicle_access.active or world.law.level>0:
		world.show_notice("Сначала заверши действие и уйди от полиции")
		return
	suspended = false
	failed = false
	if stage=="protect": stage = "climb"
	if stage=="escape": stage = "board"
	close_phone()
	setup_stage()
	journal.refresh()

func retry() -> void:
	if chapter<0 or not local_chapter(): return
	if world.player.health<=0: return
	failed = false
	failure_reason = ""
	suspended = true
	if stage=="protect": stage = "climb"
	if stage=="escape": stage = "board"
	resume()
	persist()

func pause_mission() -> void:
	if chapter<0 or cinema.running: return
	suspended = true
	if stage=="escape": stage = "board"
	if stage=="protect": stage = "climb"
	cleanup_encounter()
	goal = Vector3.INF
	route.clear()
	persist()
	journal.refresh()
	world.show_notice("Миссия отложена. Продолжить: Телефон → Сюжет")
	update_maps()

func abandon() -> void:
	cinema.cancel()
	cleanup_encounter()
	chapter = -1
	failed = false
	suspended = true
	goal = Vector3.INF
	route.clear()
	persist()
	journal.refresh()
	update_maps()

func set_stage(next: String) -> void:
	stage = next
	setup_stage()
	persist()
	journal.refresh()

func setup_stage() -> void:
	cleanup_encounter()
	goal = Vector3.INF
	route.clear()
	route_from = Vector3.INF
	route_goal = Vector3.INF
	if suspended or failed or chapter<0 or not local_chapter(): return
	match chapter:
		0:
			if stage=="brief":
				goal = sites.hub
				make_actor("rustam",goal+Vector3(1.6,0,0))
			else:
				goal = sites.workshop
				make_actor("family",goal+Vector3(1.6,0,0))
		1:
			match stage:
				"brief": goal = world.controlled_position()
				"find","fight","rescue","board":
					goal = sites.park
					var witness = make_actor("rustam",goal)
					witness.pose_mode = "injured" if stage in ["find","fight","rescue"] else "talk"
					if stage in ["find","fight"]:
						world.weapons.lend_for_mission(1,owned(),36)
						make_enemies(goal,2,false)
				"escape","handoff":
					stage = "board"
					goal = sites.park
					make_actor("rustam",goal)
		2:
			if stage=="brief": goal = world.controlled_position()
			else:
				if not is_instance_valid(overlook):
					overlook = Overlook.new()
					overlook.name = "StorySniperOverlook"
					add_child(overlook)
					overlook.install(world,sites.warehouse)
				goal = overlook.entry if stage=="climb" else overlook.top
				if overlook.get_node_or_null("RiflePickup")!=null: overlook.get_node("RiflePickup").show()
		3:
			if stage=="brief":
				goal = sites.workshop
				make_actor("family",goal+Vector3(1.6,0,0))
			else:
				build_drive_checkpoints()
				goal = checkpoints[mini(checkpoint,checkpoints.size()-1)] if checkpoint<checkpoints.size() else sites.finish
				make_actor("nadira",sites.finish+Vector3(1.6,0,0))
				if remaining<=0: remaining = maxf(150.0,world.controlled_position().distance_to(sites.finish)/9.0+75.0)
	refresh_marker()

func make_actor(id: String,at: Vector3) -> CharacterBody3D:
	var actor = Actor.new()
	var female = id=="nadira" or id=="family" and world.family.other_id()=="mukhlisa"
	var title = "Рустам" if id=="rustam" else ("Надира" if id=="nadira" else world.family.other_name())
	actor.set_meta("family_cast",id=="family")
	actor.create(title,female)
	if id=="family":
		var worn: Array[int] = []
		worn.assign(world.family.profiles[world.family.other_id()].outfit)
		actor.avatar.dress(worn)
		actor.avatar.set_clothing_colours(world.family.profiles[world.family.other_id()].get("colours",{}))
		actor.avatar.scale = Vector3.ONE
	actor.position = Sites.foot(world,at)
	actor.set_meta("story_witness",id=="rustam")
	add_child(actor)
	actors[id] = actor
	actor.knocked_out.connect(func(_unit): fail.call_deferred("Персонаж истории пострадал"))
	for part in actor.avatar.find_children("*","MeshInstance3D",true,false): part.visibility_range_end = 190
	return actor

func make_enemies(at: Vector3,count: int,snipers: bool) -> void:
	var axis = overlook.axis if snipers else Vector3.FORWARD
	var side = axis.cross(Vector3.UP)
	for index in count:
		var enemy = Enemy.new()
		enemy.create(world,index,snipers)
		var offset = side*([-7.0,7.0,-10.5][index] if snipers else (-7.0 if index%2==0 else 7.0))+axis*(5.0-index*5.5)
		if snipers:
			var occupied: Array[Vector3] = []
			for guard in enemies: occupied.append(guard.position)
			enemy.position = Sites.visible_foot(world,at+offset,overlook.top+Vector3.UP*1.6,occupied)
		else: enemy.position = Sites.foot(world,at+offset)
		add_child(enemy)
		enemies.append(enemy)
		enemy.knocked_out.connect(func(unit):
			if unit.last_hit_sniper: sniper_hits += 1)

func build_drive_checkpoints() -> void:
	checkpoints.clear()
	var route_points: PackedVector3Array = world.law.route_from(world.controlled_position(),Vector3.ZERO,sites.finish)
	if route_points.size()>5:
		for fraction in [.33,.66]: checkpoints.append(route_points[clampi(roundi(route_points.size()*fraction),0,route_points.size()-1)])
	# The reporter stands on the pavement. Stop the vehicle on the approach road.
	var arrival=Sites.road(world,sites.finish,6.)
	checkpoints.append(arrival.get("at",sites.finish))
	checkpoint = clampi(checkpoint,0,checkpoints.size())

func play_scene(kind: String,cast: Array,after: Callable) -> void:
	close_phone()
	marker.hide()
	cinema.archive=archive
	cinema.decision=""
	if chapter==2 and kind=="intro":cinema.decision="file"
	if chapter==3 and kind=="end":
		publication=-1
		cinema.decision="press"
	cinema.start(Data.CHAPTERS[chapter].name,Data.lines(chapter,kind,archive),cast,after)
	journal.refresh()

func on_decision(option:int):
	if chapter==2:
		archive=option
	elif chapter==3:
		publication=option

func interact() -> bool:
	if cinema.running:
		cinema.next_line()
		return true
	if failed:
		retry()
		return true
	if chapter<0 or suspended or not prepared or not local_chapter(): return false
	var near = world.controlled_position().distance_to(goal)<4.7
	if chapter in [1,2] and stage=="brief": near = true
	if not near: return false
	if world.get("active_car")!=null or not world.player.active:
		world.show_notice("Остановись и выйди из машины")
		return true
	if world.vehicle_access.active or ui_blocked(): return false
	if world.law.level>0 and stage not in ["fight","rescue","take_rifle"]:
		world.show_notice("Сначала уйди от погони")
		return true
	match chapter:
		0:
			if stage=="brief": play_scene("intro",[actors.rustam],func(): set_stage("deliver"))
			else: play_scene("end",[actors.family],finish_chapter)
		1:
			match stage:
				"brief": play_scene("intro",[],func(): set_stage("find"))
				"find","fight": world.show_notice("Сначала останови нападающих · осталось %d" % living_enemies())
				"rescue": play_scene("rescue",[actors.rustam],func(): set_stage("board"))
				"board": world.show_notice("Подгони машину к Рустаму и остановись")
				"escape":
					if world.player.position.distance_to(sites.workshop)<5:
						if is_instance_valid(passenger_car): actors.rustam.leave_at(Sites.foot(world,world.player.position+Vector3(1.5,0,0)))
						clear_cars()
						var partner = make_actor("family",sites.workshop+Vector3(-1.6,0,0))
						play_scene("end",[partner,actors.rustam],finish_chapter)
		2:
			if stage=="brief": play_scene("intro",[],func(): set_stage("climb"))
			elif stage=="take_rifle": begin_sniping()
		3:
			if stage=="brief": play_scene("intro",[actors.family],func(): set_stage("drive"))
			elif checkpoint>=checkpoints.size():
				clear_cars()
				play_scene("end",[actors.nadira],finish_chapter)
	return true

func begin_sniping() -> void:
	if not world.weapons.lend_for_mission(world.weapons.SNIPER_SLOT,owned(),15):
		world.show_notice("Не удалось подготовить винтовку")
		return
	world.weapons.select_slot(world.weapons.SNIPER_SLOT)
	if is_instance_valid(overlook) and overlook.get_node_or_null("RiflePickup")!=null: overlook.get_node("RiflePickup").hide()
	stage = "protect"
	sniper_hits = 0
	remaining = 95
	var wing=overlook.axis.cross(Vector3.UP)*(-4. if archive==0 else 4.)
	var target=Sites.visible_foot(world,overlook.target-overlook.axis*7+wing,overlook.top+Vector3.UP*1.6,[])
	var witness = make_actor("rustam",target)
	witness.health = 180
	witness.pose_mode = "talk"
	make_enemies(overlook.target,3,true)
	world.show_notice("ПКМ / кнопка прицела — оптика. Прикрой Рустама с позиции")
	persist()
	journal.refresh()

func advance(delta: float) -> bool:
	if not can_process(): return false
	if not prepared: return false
	if cinema.running:
		cinema.advance(delta)
		return true
	if boarding_car!=null:
		advance_boarding(delta)
		return true
	if chapter<0 and not (world.hud.phone.visible and world.hud.phone.pages.story.visible): return false
	ui_in -= delta
	if chapter>=0 and not suspended and not failed and local_chapter():
		if world.player.health<=0: fail("Герой пострадал")
		elif not ui_blocked(): tick_mission(delta)
	if ui_in<=0:
		ui_in = .20
		refresh_marker()
		journal.refresh()
		update_maps()
	return false

func tick_mission(delta: float) -> void:
	var at: Vector3 = world.controlled_position()
	pursuit_retry = maxf(0,pursuit_retry-delta)
	for actor in actors.values():
		if actor==actors.get("rustam") and passenger_car!=null: actor.board(passenger_car,delta)
		elif not actor.defeated:
			actor.visible = actor.position.distance_squared_to(at)<190.0*190.0
			if actor.visible: actor.act(delta)
	if chapter==1:
		if stage in ["find","fight"] and at.distance_to(sites.park)<65:
			stage = "fight"
			for enemy in enemies: enemy.combat(delta,world.active_car if world.active_car!=null else world.player)
			if living_enemies()==0: set_stage("rescue")
		elif stage=="board":
			if world.active_car!=null and not world.player.active and not world.vehicle_access.active and absf(world.active_car.speed)<.7 and world.active_car.position.distance_to(actors.rustam.position)<14:
				start_boarding(world.active_car)
		elif stage=="escape":
			if passenger_car==null or passenger_car.disabled: fail("Машина с Рустамом выведена из строя")
			else:
				goal = sites.workshop
				if cars.is_empty() and at.distance_to(sites.park)>24: spawn_pursuers(1)
	elif chapter==2:
		if stage=="climb" and world.player.active and world.player.position.y>=overlook.top.y-.3 and world.player.position.distance_to(overlook.top)<3:
			stage = "take_rifle"
			goal = overlook.top
			persist()
		elif stage=="protect":
			remaining -= delta
			if not is_instance_valid(actors.get("rustam")):
				fail("Прикрытие прервано. Повтори с контрольной точки")
				return
			var witness: CharacterBody3D = actors.rustam
			if witness.health<=0:
				fail("Рустам не смог выбраться")
				return
			for enemy in enemies: enemy.combat(delta,witness)
			if remaining<=0: fail("Рустам не успел забрать документы")
			elif living_enemies()==0:
				if sniper_hits<1: fail("Прикрой Рустама снайперской винтовкой с дальней позиции")
				else:
					witness.pose_mode = "receive"
					play_scene("photo",[],finish_chapter)
	elif chapter==3 and stage=="drive":
		remaining -= delta
		if remaining<=0:
			fail("Надира не успела получить доказательства до вылета")
			return
		if world.active_car!=null and world.active_car.disabled and checkpoint<checkpoints.size():
			fail("Машина выведена из строя")
			return
		if checkpoint<checkpoints.size() and world.active_car!=null and at.distance_to(checkpoints[checkpoint])<13:
			checkpoint += 1
			goal = checkpoints[checkpoint] if checkpoint<checkpoints.size() else sites.finish
			world.show_notice("Маршрут · %d / %d" % [checkpoint,checkpoints.size()])
			persist()
		if checkpoint>=checkpoints.size():
			if not cars.is_empty():clear_cars()
		elif cars.size()<2 and world.active_car!=null and at.distance_to(sites.workshop)>26: spawn_pursuers(2)
	for car in cars:
		car.tick(delta,world,at)
		if world.active_car!=null and car.position.distance_to(at)<17: car.try_ram(world.active_car)
	save_in -= delta
	if save_in<=0:
		save_in = 18
		persist()

func start_boarding(car: CharacterBody3D) -> void:
	boarding_car = car
	boarding_time = 0
	boarding_walk = 0
	boarding_start = actors.rustam.position
	var landing = Sites.foot(world,car.to_global(Vector3(car.half_extent.x+.65,0,-.15)))
	actors.rustam.follow(PackedVector3Array([landing]))
	door = car.front_doors.get(1)
	door_yaw = door.rotation.y if door!=null else 0.0
	world.show_notice("Рустам садится в машину")

func advance_boarding(delta: float) -> void:
	if not is_instance_valid(boarding_car):
		boarding_car = null
		return
	var actor: CharacterBody3D = actors.rustam
	boarding_walk += delta
	if boarding_walk>12:
		fail("Рядом с пассажирской дверью нет места. Повтори с контрольной точки")
		return
	var standing: Vector3 = boarding_car.to_global(Vector3(boarding_car.half_extent.x+.65,0,-.15))
	if boarding_time==0 and actor.position.distance_to(standing)>1.0:
		actor.follow_route(delta)
		return
	boarding_time += delta
	boarding_car.drive(delta,0,0,true,world.time_index==2)
	var t = clampf(boarding_time/1.3,0,1)
	if door!=null: door.rotation.y = door_yaw+sin(t*PI)*1.02
	actor.collision_layer = 0
	actor.collision_mask = 0
	actor.position = standing.lerp(boarding_car.to_global(Vector3(.34,.24,-.03)),smoothstep(.1,.92,t))
	actor.avatar.global_rotation.y = boarding_car.rotation.y+PI
	actor.avatar.pose_car_access(delta,smoothstep(.1,.92,t),sin(t*PI),false)
	if t>=1:
		if door!=null: door.rotation.y = door_yaw
		passenger_car = boarding_car
		boarding_car = null
		stage = "escape"
		goal = sites.workshop
		persist()

func spawn_pursuers(count: int) -> void:
	if pursuit_retry>0: return
	pursuit_retry = 1.8
	var starts: Array = world.law.dispatch_starts(world.controlled_position(),0)
	starts.append_array(world.law.dispatch_starts(world.controlled_position(),1))
	for start in starts:
		if cars.size()>=count: break
		var curve: Curve3D = world.traffic.lanes[start.lane].curve
		var at = curve.sample_baked(start.progress)
		if at.distance_to(world.controlled_position())<32: continue
		if cars.any(func(car): return car.position.distance_to(at)<19): continue
		var direction = curve.sample_baked(minf(curve.get_baked_length(),start.progress+1))-curve.sample_baked(maxf(0,start.progress-1))
		var approach: PackedVector3Array = world.law.route_from(at,direction.normalized(),world.controlled_position())
		if approach.is_empty() or not pursuit_road_clear(at,approach): continue
		var shape = BoxShape3D.new()
		shape.size = Vector3(2.28,1.9,5.6)
		var query = PhysicsShapeQueryParameters3D.new()
		query.shape = shape
		query.collision_mask = Motion.WORLD|Motion.CAR|Motion.PLAYER|Motion.RESIDENT
		query.transform = Transform3D(Basis.looking_at(direction.normalized()),at+Vector3.UP*1.05)
		if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): continue
		var car = Vehicle.new()
		car.setup("sedan")
		car.position = at
		car.rotation.y = atan2(-direction.x,-direction.z)
		car.top_speed = 18
		add_child(car)
		cars.append(car)

func pursuit_road_clear(start: Vector3,path_points: PackedVector3Array) -> bool:
	var previous = start
	var distance = 0.0
	for point in path_points:
		var gap = previous.distance_to(point)
		if gap<.1: continue
		var end = previous.move_toward(point,minf(gap,75.0-distance))
		var side = (end-previous).normalized().cross(Vector3.UP)*.78
		for height in [.75,1.72]:
			for offset in [Vector3.ZERO,side,-side]:
				if not world.ray(previous+offset+Vector3.UP*height,end+offset+Vector3.UP*height).is_empty(): return false
		distance += gap
		if distance>=75.0: return true
		previous = point
	return true

func living_enemies() -> int:
	return enemies.filter(func(enemy): return not enemy.defeated).size()

func fail(reason: String) -> void:
	if chapter<0 or failed or suspended: return
	failure_reason = reason
	failed = true
	cinema.cancel()
	cleanup_encounter()
	goal = Vector3.INF
	route.clear()
	persist()
	journal.refresh()
	world.show_notice("Миссия прервана · "+reason)

func finish_chapter() -> void:
	if chapter<0: return
	var done = chapter
	var save = ConfigFile.new()
	var error = save.load(path)
	if error!=OK and error!=ERR_FILE_NOT_FOUND:
		world.show_notice("Не удалось открыть сохранение. Повтори передачу")
		return
	var paid = int(save.get_value("story","paid_bits",paid_bits))
	var reward = int(Data.CHAPTERS[done].reward)*reward_scale() if (paid & (1<<done))==0 else 0
	if done==3 and publication<0:return
	if done==3:save.set_value("story","outcome",archive*2+publication)
	save.set_value("story","archive",archive)
	save.set_value("story","paid_bits",paid|(1<<done))
	save.set_value("story","completed",maxi(completed,done+1))
	save.set_value("story","chapter",-1)
	save.set_value("story","failed",false)
	var amount = balance()+reward
	save.set_value("courier" if city=="fergana" else city,"wallet" if city=="fergana" else ("rubles" if city=="moscow" else "yuan"),amount)
	if not write(save):
		world.show_notice("Не удалось сохранить награду. Повтори передачу")
		return
	if done==3:outcome=archive*2+publication
	completed = maxi(completed,done+1)
	paid_bits = paid|(1<<done)
	get_node("/root/FfcAwards").chapter(done,Data.CHAPTERS.size(),reward)
	if city=="fergana": world.courier.read_state(save)
	elif city=="moscow": world.rubles = amount
	else: world.yuan = amount
	cleanup_encounter()
	chapter = -1
	suspended = true
	failed = false
	goal = Vector3.INF
	route.clear()
	journal.refresh()
	world.show_notice(("История завершена" if completed==Data.CHAPTERS.size() else "Миссия пройдена")+(" · +"+format_money(reward) if reward>0 else " · повторное прохождение"))
	update_maps()

func balance() -> int:
	return world.courier.wallet if city=="fergana" else (world.rubles if city=="moscow" else world.yuan)

func reward_scale() -> int:
	return 5 if city=="moscow" else (4 if city=="shanghai" else 1)

func format_money(value: int) -> String:
	return "$%d" % value if city=="fergana" else "%d %s" % [value,"₽" if city=="moscow" else "¥"]

func persist() -> void:
	if not enabled or path.is_empty(): return
	var save = ConfigFile.new()
	var error = save.load(path)
	if error!=OK and error!=ERR_FILE_NOT_FOUND: return
	save.set_value("story","archive",archive)
	save.set_value("story","completed",completed)
	save.set_value("story","paid_bits",paid_bits)
	save.set_value("story","chapter",chapter)
	save.set_value("story","city",chapter_city)
	save.set_value("story","stage","board" if stage=="escape" else ("climb" if stage=="protect" else stage))
	save.set_value("story","checkpoint",checkpoint)
	save.set_value("story","remaining",remaining)
	save.set_value("story","failed",failed)
	save.set_value("story","failure_reason",failure_reason)
	write(save)

func write(save: ConfigFile) -> bool:
	var pending = "%s.story-%d.tmp" % [path,OS.get_process_id()]
	if save.save(pending)!=OK: return false
	if DirAccess.rename_absolute(pending,path)==OK: return true
	DirAccess.remove_absolute(pending)
	return false

func clear_cars() -> void:
	pursuit_retry = 0.0
	for car in cars:
		if is_instance_valid(car): car.queue_free()
	cars.clear()

func cleanup_encounter() -> void:
	if door!=null and is_instance_valid(door): door.rotation.y = door_yaw
	door = null
	boarding_car = null
	passenger_car = null
	for actor in actors.values():
		if is_instance_valid(actor): actor.queue_free()
	actors.clear()
	for enemy in enemies:
		if is_instance_valid(enemy):
			if enemy.defeated: get_tree().create_timer(5.0).timeout.connect(enemy.queue_free)
			else: enemy.queue_free()
	enemies.clear()
	clear_cars()
	if is_instance_valid(world) and is_instance_valid(world.weapons): world.weapons.return_mission_equipment(owned())

func consume_input(event: InputEvent) -> bool:
	if not cinema.running: return false
	if event is InputEventKey and event.pressed and not event.echo:
		cinema.handle_key(Session.command(event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode))
		get_viewport().set_input_as_handled()
	return true

func handle_key(code: Key) -> bool:
	if cinema.running: return cinema.handle_key(code)
	if failed and code==KEY_F and not ui_blocked():
		retry()
		return true
	return false

func build_marker() -> void:
	marker = Node3D.new()
	add_child(marker)
	var circle = MeshInstance3D.new()
	var ring = TorusMesh.new()
	ring.inner_radius = .85
	ring.outer_radius = 1.04
	ring.rings = 20
	ring.ring_segments = 5
	circle.mesh = ring
	var finish = StandardMaterial3D.new()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.albedo_color = Color("f8cb73")
	circle.material_override = finish
	circle.position.y = .045
	circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(circle)
	marker_label = Label3D.new()
	marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker_label.position.y = 2.5
	marker_label.font_size = 38
	marker_label.pixel_size = .007
	marker_label.modulate = Color("ffdda0")
	marker_label.visibility_range_end = 130
	marker.add_child(marker_label)
	marker.hide()

func refresh_marker() -> void:
	marker.visible = goal.is_finite() and chapter>=0 and not suspended and not failed and not cinema.running
	if marker.visible:
		marker.position = goal
		marker_label.text = "СЮЖЕТ · "+objective_text()

func update_maps() -> void:
	var active = chapter>=0 and not suspended and not failed and goal.is_finite()
	var at: Vector3 = world.controlled_position()
	if active and (not route_from.is_finite() or at.distance_to(route_from)>30 or goal.distance_to(route_goal)>24):
		route = world.law.route_from(at,Vector3.ZERO,goal)
		route_from = at
		route_goal = goal
	for chart in charts:
		if is_instance_valid(chart) and chart.get("story_goal")!=null:
			var transit_map = chart.get("transport_filter")!=null and chart.get("transport_filter")!=""
			chart.story_goal = goal if active and not transit_map else Vector3.INF
			chart.story_route = route if active and not transit_map else PackedVector3Array()
			chart.queue_redraw()

func objective_text() -> String:
	if chapter<0: return ""
	if stage=="brief": return "Поговори с Рустамом" if chapter==0 else ("Забери документы у семьи" if chapter==3 else "F · ответить на звонок")
	match chapter:
		0: return "Передай конверт в мастерской · F"
		1:
			match stage:
				"find","fight": return "Останови нападающих и помоги Рустаму"
				"rescue": return "F · помочь Рустаму"
				"board": return "Подгони машину к Рустаму и остановись"
				_: return "Довези Рустама в мастерскую и выйди · F"
		2:
			match stage:
				"climb": return "Поднимись по лестнице на площадку"
				"take_rifle": return "F · взять сюжетную винтовку"
				_: return "Прикрой Рустама с дальней позиции"
		3: return "Довези доказательства · %d / %d" % [checkpoint,checkpoints.size()] if checkpoint<checkpoints.size() else "Выйди и передай документы Надире · F"
	return ""

func status_text() -> String:
	if chapter==2 and stage=="protect" and is_instance_valid(actors.get("rustam")): return "Рустам: %d / 180 · Стрелки: %d · %02d:%02d" % [actors.rustam.health,living_enemies(),int(remaining)/60,int(remaining)%60]
	if chapter==1 and stage in ["find","fight"]: return "Нападающие: %d" % living_enemies()
	if chapter==3 and stage=="drive": return "%02d:%02d · Погоня: %d машины" % [int(remaining)/60,int(remaining)%60,cars.size()]
	var distance="%d м" % roundi(world.controlled_position().distance_to(goal)) if goal.is_finite() else ""
	if chapter>=2 and not (chapter==2 and stage=="brief"):return tr("Журнал охраны" if archive==0 else "Табель смены")+"  ·  "+distance
	return distance

func journal_status() -> String:
	if not enabled: return "Сюжет доступен в одиночной карьере"
	if not local_chapter(): return "Миссия начата в другом городе"
	return "Контрольная точка: "+objective_text()+(" · отложено" if suspended else "")

func _exit_tree() -> void:
	if cinema!=null and is_instance_valid(cinema): cinema.cancel()
	if prepared: persist()
	if is_instance_valid(world) and is_instance_valid(world.weapons): world.weapons.return_mission_equipment(owned())
