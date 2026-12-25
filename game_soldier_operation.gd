extends Node3D
const Motion=preload("res://game_motion.gd")
var jobs: Node3D
var world: Node3D
var kind=""
var phase=""
var wave=0
var kills=0
var asset: CharacterBody3D
var actors: Array[Node3D]=[]
var air_enemy: CharacterBody3D
var missiles: Array[Dictionary]=[]
var return_at=Vector3.ZERO
var base_at=Vector3.ZERO
var player_at=Vector3.ZERO
var wave_delay=0.0
var lock=0.0
var line_clear=false
var line_in=0.0
var notice_in=0.0
var failure=""
var reticle: Control
var marker: Label3D

static func safe_ground(game: Node3D,center: Vector3,offset: Vector3,size: Vector3) -> Vector3:
	var hull=BoxShape3D.new(); hull.size=size
	for i in 64:
		var angle=TAU*(i%16)/16
		var at=center+offset.rotated(Vector3.UP,angle)*(1+floori(i/16.0)*.35)
		var hit=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*20,at-Vector3.UP*20,Motion.WORLD))
		if hit.is_empty() or hit.normal.y<.95 or absf(hit.position.y-center.y)>2: continue
		at=hit.position+Vector3.UP*.04
		var query=PhysicsShapeQueryParameters3D.new(); query.shape=hull; query.collision_mask=Motion.WORLD|Motion.CAR
		query.transform.origin=at+Vector3.UP*(size.y*.5+.12)
		if game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return at
	return Vector3.INF

func install(controller: Node3D,state: Dictionary={}) -> bool:
	jobs=controller; world=jobs.world; kind=jobs.role
	return_at=jobs.plane.parking.origin if kind=="soldier_fighter" else jobs.job_car.global_position
	phase="takeoff" if kind=="soldier_fighter" else "defend"
	if kind=="soldier_tank":
		base_at=state.get("base_at",safe_ground(world,jobs.job_car.global_position,Vector3(32,0,28),Vector3(4,3,7)))
		if not base_at.is_finite(): failure="Нет свободной зоны для обороны аэродрома"; phase="failed"; return false
		asset=preload("res://game_car.gd").new(); add_child(asset)
		asset.assemble(load("res://assets/cars/pickup.glb").instantiate(),"pickup"); asset.global_position=base_at
		asset.set_meta("soldier_protected",true); asset.set_meta("model_id","pickup")
		var label=Label3D.new(); label.text="МАШИНА СВЯЗИ · ЗАЩИТИТЬ"; label.position.y=3.1
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED; label.modulate=Color("9ce2c0"); label.font_size=32; label.pixel_size=.01; label.visibility_range_end=200; asset.add_child(label)
		spawn_wave()
	else:
		reticle=Control.new(); reticle.mouse_filter=Control.MOUSE_FILTER_IGNORE
		jobs.ui.add_child(reticle); reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var cross=Label.new(); cross.text="⊕"; cross.add_theme_font_size_override("font_size",36)
		reticle.add_child(cross); cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER); cross.offset_left=-18; cross.offset_top=-25; cross.offset_right=18; cross.offset_bottom=25
	marker=Label3D.new(); marker.font_size=34; marker.pixel_size=.013; marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	marker.modulate=Color("edaf91"); marker.visibility_range_end=1300; add_child(marker)
	if not state.is_empty(): restore(state)
	return true

func spawn_wave() -> void:
	for actor in actors:
		if is_instance_valid(actor): actor.queue_free()
	actors.clear(); wave+=1
	var at=safe_ground(world,base_at,Vector3(95 if wave==1 else -95,0,32),Vector3(4,3,7))
	if not at.is_finite(): failure="Подъезд к аэродрому заблокирован"; phase="failed"; return
	var tank=preload("res://game_tank_patrol.gd").new(); add_child(tank); tank.assemble_tank((wave-1)%2)
	tank.global_position=at; tank.look_at(base_at); tank.fire_delay=7
	tank.set_meta("soldier_enemy",true); actors.append(tank)
	for i in 2:
		var stand=safe_ground(world,at,Vector3(-6 if i==0 else 6,0,-5),Vector3(.8,2,.8))
		if not stand.is_finite(): continue
		var actor=preload("res://game_story_enemy.gd").new(); actor.set_meta("npc_visual_role","soldier"); add_child(actor); actor.create(world,i,true)
		actor.global_position=stand; actor.health=70; actor.patrol_label.text="НАПАДАЮЩИЙ"; actor.set_meta("soldier_enemy",true)
		actors.append(actor)
	world.show_notice("Атака на аэродром · волна %d / 2. Защитите машину связи"%wave)

func spawn_air_enemy(state: Dictionary={}) -> void:
	if is_instance_valid(air_enemy): air_enemy.queue_free()
	air_enemy=preload("res://game_soldier_air_enemy.gd").new(); add_child(air_enemy); air_enemy.build(world)
	var plane=jobs.plane
	var altitude=clampf(maxf(plane.global_position.y+45,130 if jobs.city=="fergana" else 210),110,270)
	var at=plane.global_position+plane.forward()*470; at.y=altitude
	air_enemy.place(at,-plane.forward()); air_enemy.set_meta("soldier_enemy",true)
	if state.get("transform") is Transform3D:
		air_enemy.global_transform=state.transform; air_enemy.visual.global_transform=air_enemy.global_transform
		air_enemy.health=clampi(int(state.get("health",120)),1,120)
	lock=0; world.show_notice("Вражеский борт %d / 2 · перехватите его. R — ракета после захвата"%[kills+1])

func alive(actor: Node3D) -> bool:
	if not is_instance_valid(actor): return false
	return not actor.disabled if actor.get("disabled")!=null else not actor.defeated

func advance(delta: float) -> void:
	notice_in=maxf(0,notice_in-delta)
	if phase in ["failed","complete"]: return
	if kind=="soldier_tank": ground_advance(delta)
	else: air_advance(delta)
	update_marker()

func ground_advance(delta: float) -> void:
	if not is_instance_valid(jobs.job_car) or jobs.job_car.disabled: fail("Танк выведен из строя"); return
	if asset.disabled: fail("Машина связи уничтожена"); return
	if phase=="return":
		if world.active_car==jobs.job_car and jobs.job_car.global_position.distance_to(return_at)<18 and absf(jobs.job_car.speed)<1.5: phase="complete"
		return
	var player_target=world.active_car if world.active_car!=null else world.player
	var enemies=0
	for actor in actors:
		if not alive(actor): continue
		enemies+=1
		if actor.get("turret")!=null:
			var target=player_target if actor.global_position.distance_to(player_target.global_position)<55 else asset
			actor.engage(delta,target.global_position,true,world,target)
			actor.follow_terrain(delta,target.global_position,jobs.night())
		else:
			actor.combat(delta,player_target)
	if enemies==0:
		wave_delay+=delta
		if wave_delay>=3:
			wave_delay=0
			if wave<2: spawn_wave()
			else: phase="return"; world.show_notice("Аэродром защищён · верните танк к точке выдачи и остановитесь")

func air_advance(delta: float) -> void:
	var plane=jobs.plane
	if not is_instance_valid(plane) or world.aviation.piloted!=plane:
		fail("Борт покинут · боевой вылет прерван"); return
	if phase=="takeoff":
		if not plane.grounded and plane.global_position.y-plane.parking.origin.y>30:
			phase="intercept"; spawn_air_enemy()
	elif phase=="intercept":
		if not is_instance_valid(air_enemy): spawn_air_enemy()
		if air_enemy.defeated:
			kills+=1
			if kills>=2:
				phase="return"; air_enemy.queue_free(); air_enemy=null
				world.show_notice("Воздушная зона свободна · вернитесь на аэродром и посадите истребитель")
			else: spawn_air_enemy()
		else:
			world.aviation.hull-=air_enemy.advance(delta,plane)
			if world.aviation.hull<=0: world.aviation.eject(true); fail("Истребитель сбит · катапультирование"); return
			line_in-=delta
			if line_in<=0:
				line_in=.2
				var query=PhysicsRayQueryParameters3D.create(plane.global_position+Vector3.UP*1.7,air_enemy.global_position,Motion.WORLD|Motion.CAR,[plane.get_rid()])
				var hit=world.get_world_3d().direct_space_state.intersect_ray(query)
				line_clear=hit.is_empty() or hit.get("collider")==air_enemy
			var offset=air_enemy.global_position-plane.global_position
			var heading=plane.forward().rotated(plane.global_basis.x,plane.nose_pitch)
			var targeted=offset.length()<1100 and heading.dot(offset.normalized())>.94 and line_clear
			lock=move_toward(lock,1.0 if targeted else 0.0,delta*(.8 if targeted else 1.4))
	elif phase=="return" and plane.grounded and absf(plane.speed)<2 and plane.global_position.distance_to(return_at)<280:
		phase="complete"
	for i in range(missiles.size()-1,-1,-1):
		var record=missiles[i]; var missile=record.node
		if not is_instance_valid(record.target) or record.target.defeated:
			missile.queue_free(); missiles.remove_at(i); continue
		if missile.advance(delta,record.target,world.weapons)>0: record.target.receive_typed_hit(95,Vector3.ZERO,&"explosion")
		if missile.finished: missile.queue_free(); missiles.remove_at(i)

func fire_rocket() -> bool:
	if phase!="intercept" or not is_instance_valid(air_enemy) or lock<.99:
		if notice_in<=0: world.show_notice("Для ракеты удерживайте вражеский борт в прицеле до захвата"); notice_in=1.5
		return false
	if missiles.size()>=2: return false
	var missile=preload("res://game_air_missile.gd").new(); add_child(missile)
	var plane=jobs.plane; var heading=plane.forward().rotated(plane.global_basis.x,plane.nose_pitch)
	missile.launch(plane.global_position+Vector3.UP*1.2+heading*8,heading,plane.get_rid())
	missile.guiding=4.5; missile.remaining=7; missile.flight_speed=245; missile.turn_rate=1.05
	missiles.append({"node":missile,"target":air_enemy})
	lock=.4; return true

func goal() -> Vector3:
	if phase=="return" or phase=="complete": return return_at
	if kind=="soldier_tank":
		for actor in actors:
			if alive(actor): return actor.global_position
		return base_at
	if phase=="takeoff": return return_at+Vector3.UP*100
	return air_enemy.global_position if is_instance_valid(air_enemy) else return_at+Vector3.UP*160

func caption() -> String:
	if phase=="failed": return failure
	if phase=="return": return "Возвращение на аэродром · остановитесь у метки"
	if kind=="soldier_tank": return "Оборона аэродрома · волна %d / 2 · связь %d%%"%[wave,roundi(asset.durability*100.0/asset.MAX_DURABILITY) if asset!=null else 0]
	if phase=="takeoff": return "Взлёт · W тяга, Пробел — нос вверх после 135 км/ч"
	return "Перехвачено %d / 2 · %s"%[kills,"ЗАХВАТ · R ракета" if lock>=.99 else "Захват %d%%"%roundi(lock*100)]

func update_marker() -> void:
	marker.global_position=goal()+Vector3.UP*4
	marker.text="ВЕРНУТЬСЯ НА БАЗУ" if phase=="return" else ("ЗАЩИТИТЬ АЭРОДРОМ" if kind=="soldier_tank" else ("ЗАХВАТ" if lock>=.99 else "ПЕРЕХВАТ"))
	marker.visible=phase not in ["complete","failed"]
	if reticle!=null: reticle.visible=world.aviation.piloted==jobs.plane and phase not in ["complete","failed"]

func fail(message: String) -> void:
	failure=message; phase="failed"

func targets() -> Array[Node3D]:
	var list: Array[Node3D]=actors.duplicate()
	if is_instance_valid(air_enemy): list.append(air_enemy)
	return list

func capture() -> Dictionary:
	var state={"phase":phase,"wave":wave,"kills":kills,"base_at":base_at,"return_at":return_at,"wave_delay":wave_delay,"actors":[]}
	if asset!=null: state["asset"]=preload("res://game_resume.gd").car_state(asset)
	for actor in actors:
		state.actors.append({"transform":actor.global_transform,"health":actor.get("health"),"durability":actor.get("durability"),"down":not alive(actor)})
	if is_instance_valid(air_enemy) and not air_enemy.defeated: state["air_enemy"]={"transform":air_enemy.global_transform,"health":air_enemy.health}
	return state

func restore(state: Dictionary) -> void:
	phase=str(state.get("phase",phase)); wave=clampi(int(state.get("wave",wave)),1,2); kills=clampi(int(state.get("kills",0)),0,2)
	return_at=state.get("return_at",return_at); wave_delay=clampf(float(state.get("wave_delay",0)),0,3)
	if kind=="soldier_tank":
		if state.get("asset") is Dictionary: preload("res://game_resume.gd").restore_car(asset,state.asset)
		var saved: Array=state.get("actors",[])
		for i in mini(actors.size(),saved.size()):
			actors[i].global_transform=saved[i].transform
			if actors[i].get("durability")!=null:
				actors[i].durability=clampi(int(saved[i].get("durability",82)),0,actors[i].durability_limit())
				actors[i].disabled=bool(saved[i].down)
				if actors[i].has_method("sync_wreck"):actors[i].sync_wreck(false)
				if actors[i].disabled: actors[i].collision_layer=0
			else:
				actors[i].health=clampi(int(saved[i].get("health",70)),0,100)
				if saved[i].down: actors[i].receive_weapon_hit(100,Vector3.ZERO)
	elif phase=="intercept": spawn_air_enemy(state.get("air_enemy",{}))

func _exit_tree() -> void:
	if is_instance_valid(reticle): reticle.queue_free()
