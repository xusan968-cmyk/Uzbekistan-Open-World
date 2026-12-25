extends Node3D

const Escalation = preload("res://game_escalation.gd")
const Patrol = preload("res://game_patrol.gd")
const Tank = preload("res://game_tank_patrol.gd")
const Officer = preload("res://game_officer.gd")
const PoliceAudio = preload("res://game_police_audio.gd")
const Motion = preload("res://game_motion.gd")
const PATROLS = [0,1,2,3,3,4,6]
const PLANAR = Vector3(1,0,1)
const ARREST_TIME = 1.55
enum Contact { HIDDEN, SEEN, ARRESTING }

var game: Node3D
var traffic: Node3D
var city_crowd: Node3D
var escalation = Escalation.new()
var dispatch_audio = PoliceAudio.new()
var navigation = AStar3D.new()
var patrols: Array[CharacterBody3D] = []
var officers: Array[CharacterBody3D] = []
var level = 0
var wave_checked=false
var check_in=0.0
var hidden_for = 0.0
var incident_in = 0.0
var dispatch_in = 0.0
var next_shot = 0.0
var arrest_for = 0.0
var last_seen = Vector3.ZERO
var extra_witness: Callable
var response_range := 120.0
var foot_approach_range := 38.0
var approach_incoming: Dictionary = {}
var contact_response=preload("res://game_police_contact.gd").new()

func install(world: Node3D, witnesses: Node3D = null) -> void:
	game = world
	city_crowd = witnesses
	traffic = world.traffic
	traffic.game.patrols = patrols
	add_child(dispatch_audio)
	for id in traffic.lanes:
		var data: Dictionary = traffic.lanes[id]
		var curve: Curve3D = data["curve"]
		navigation.add_point(id,curve.sample_baked(curve.get_baked_length()*.5))
	for id in traffic.lanes:
		for outgoing in traffic.lanes[id]["exit_ids"]:
			navigation.connect_points(id,outgoing,false)

func report(is_bat: bool,hit: bool,recorded_by_camera: bool = false) -> void:
	# Fear is a civilian response even when police are disabled in this career.
	if (not is_bat or hit) and not recorded_by_camera:
		get_tree().call_group("ffc_civilian_crowds","frighten",game.controlled_position(),45.0 if is_bat else 72.0)
	var jobs=game.get("professions")
	if not recorded_by_camera and not is_bat and jobs!=null:
		if (hit and jobs.authorized_hits(game.weapons.affected_victims)) or (not hit and jobs.authorized_miss()): return
	if not preload("res://game_session.gd").world_rules().police: return
	if (is_bat and not hit) or incident_in>0 or game.player.global_position.y<-4: return
	var target: Vector3 = game.controlled_position()
	if not recorded_by_camera and not witnessed(target): return
	var previous = level
	level = escalation.report(level,hit)
	if level>1: arrest_for = 0.0
	incident_in = 3.3
	hidden_for = 0
	last_seen = target
	if level==Escalation.FINAL_LEVEL and previous<level:
		get_node("/root/FfcAwards").award("wanted")
		game.show_notice("Шестой уровень розыска · выдвигаются танки")
	elif previous==0:
		game.show_notice("Очевидец сообщил о происшествии")
	if level>previous:
		for officer in officers:
			if officer.defeated: continue
			var slot: int = officer.weapon_slot
			var new_slot: int = officer.set_rank(mini(level,5),officer.seat_index)
			if slot!=new_slot: officer.equip(game.weapons.copy_equipment(new_slot),game.weapons.shot_sound.stream,0)
		dispatch_in = 0.0

func witnessed(target: Vector3) -> bool:
	var point = target+Vector3.UP*.9
	if extra_witness.is_valid() and extra_witness.call(point): return true
	if hidden_for<2.0 and level>0 and patrols.any(func(unit): return not unit.disabled and can_see(unit.global_position+Vector3.UP*1.4,point,59.0)):
		return true
	if city_crowd!=null:
		for walker in city_crowd.pedestrians:
			if not walker.defeated and can_see(walker.global_position+Vector3.UP*1.48,point,48.0): return true
	for unit in traffic.observers:
		if unit.durability>0 and can_see(unit.global_position+Vector3.UP*1.44,point,68.0): return true
	for unit in officers:
		if not unit.defeated and unit.riding_car==null and can_see(unit.global_position+Vector3.UP*1.45,point,57.0): return true
	return false

func can_see(from: Vector3,target: Vector3,reach: float) -> bool:
	return from.distance_squared_to(target)<reach*reach and game.ray(from,target).is_empty()

func tick(delta: float) -> void:
	if not preload("res://game_session.gd").world_rules().police:
		if level>0 or not patrols.is_empty(): clear()
		return
	if not can_process(): return
	incident_in = maxf(0,incident_in-delta)
	dispatch_audio.update(level,hidden_for,delta)
	if level==0: return
	var target: Vector3 = game.controlled_position()
	if target.y<-3.5:
		arrest_for = 0.0
		hidden_for += delta
		if hidden_for>=18.0: escape()
		return
	next_shot = maxf(0,next_shot-delta)
	if patrols.size()<PATROLS[level]:
		dispatch_in -= delta
		if dispatch_in<=0:
			dispatch_in = .65 if dispatch(target) else 1.20
	var seen = false
	var attempting_arrest = false
	for unit in patrols:
		if follow_patrol(unit,delta,target): seen = true
	for officer in officers:
		if officer.defeated or officer.riding_car!=null: continue
		var contact := follow_officer(officer,delta,target)
		seen = seen or contact!=Contact.HIDDEN
		attempting_arrest = attempting_arrest or contact==Contact.ARRESTING
	arrest_for = arrest_for+delta if attempting_arrest else 0.0
	if game.player.health<=0: return
	if level==1 and arrest_for>=ARREST_TIME:
		game.arrest_player()
		return
	if level==Escalation.FINAL_LEVEL and not wave_checked:
		check_in-=delta
		if check_in<=0:
			check_in=.25
			check_wave()
	escalation.tick(level,delta,seen)
	if level==Escalation.FINAL_LEVEL-1 and hidden_for<4.0 and escalation.ready():
		level = Escalation.FINAL_LEVEL
		get_node("/root/FfcAwards").award("wanted")
		dispatch_in = 0.0
		game.show_notice("Шестой уровень розыска · выдвигаются два танка")
	hidden_for = 0.0 if seen else hidden_for+delta
	if hidden_for>=18.0: escape()

func check_wave():
	if wave_checked or level!=Escalation.FINAL_LEVEL or patrols.size()<PATROLS[level]:return
	if officers.is_empty() or not officers.all(func(person):return person.defeated):return
	var tanks=0
	for unit in patrols:
		if unit is Tank:
			if not unit.disabled:return
			tanks+=1
	if tanks>=2:
		wave_checked=true
		get_node("/root/FfcAwards").award("siege")

func escape() -> void:
	if level>0 and game.player.health>0:
		get_node("/root/FfcAwards").award("escape_one")
		if level==Escalation.FINAL_LEVEL:
			check_wave()
			get_node("/root/FfcAwards").award("escape")
	clear()
	game.show_notice("Ты скрылся от полиции")

func clear() -> void:
	contact_response.reset()
	wave_checked=false
	check_in=0.0
	level = 0
	hidden_for = 0.0
	incident_in = 0.0
	dispatch_in = 0.0
	next_shot = 0.0
	arrest_for = 0.0
	escalation.reset()
	for officer in officers: officer.queue_free()
	officers.clear()
	for unit in patrols:
		unit.stop_sirens()
		unit.queue_free()
	patrols.clear()

func dispatch(target: Vector3) -> bool:
	var squad = patrols.size()
	var preferred := dispatch_starts(target,squad)
	var heavy = level==Escalation.FINAL_LEVEL and patrols.filter(func(unit): return unit is Tank and not unit.disabled).size()<2
	var size = Tank.HULL_SIZE if heavy else Vector3(2.14,1.66,5.15)
	var shape = BoxShape3D.new()
	shape.size = size-Vector3.UP*.20
	var space = get_world_3d().direct_space_state
	var distances := [46.0,68.0,91.0]
	if response_range>120.0: distances.append_array([128.0,166.0,201.0])
	for distance in distances:
		for angle in range(8):
			var heading = (angle+squad*2)*TAU/8.0
			var center = target+Vector3(cos(heading),0,sin(heading))*distance
			var start: Dictionary = preferred.pop_front() if not preferred.is_empty() else traffic.spawn_near(center)
			if start.is_empty(): continue
			var data: Dictionary = traffic.lanes[start["lane"]]
			var curve: Curve3D = data["curve"]
			var point = curve.sample_baked(start["progress"])
			var gap = ((point-target)*PLANAR).length_squared()
			if gap<30.0*30.0 or gap>response_range*response_range: continue
			if patrols.any(func(unit): return not unit.disabled and unit.global_position.distance_squared_to(point)<17.0*17.0): continue
			var progress: float = start["progress"]
			var direction := (curve.sample_baked(minf(curve.get_baked_length(),progress+1.0))-curve.sample_baked(maxf(0,progress-1.0))).normalized()
			var basis = Basis.looking_at(direction)
			var query = PhysicsShapeQueryParameters3D.new()
			query.shape = shape
			query.collision_mask = Motion.WORLD | Motion.RESIDENT | Motion.CAR | Motion.PLAYER
			query.transform = Transform3D(basis,point+Vector3.UP*(size.y*.5+.12))
			if not space.intersect_shape(query,1).is_empty(): continue
			var path = route_from(point,direction,target)
			if path.is_empty(): continue
			var unit: CharacterBody3D
			if heavy:
				unit = Tank.new()
				unit.assemble_tank(patrols.filter(func(t):return t is Tank and not t.disabled).size()%2)
			else:
				var model: Node3D = traffic.load_moscow_car("police")
				if model==null: return false
				traffic.mark_patrol(model)
				unit = Patrol.new()
				unit.prepare(model)
			unit.name = ("HeavyPatrol" if heavy else "PursuitPatrol")+str(squad+1)
			unit.squad_index = squad
			unit.transform = Transform3D(basis,point+Vector3.UP*.03)
			unit.steer_along(path,target)
			add_child(unit)
			if heavy and start.has("approach"): unit.set_meta("approach_lane",start.approach)
			patrols.append(unit)
			if not heavy:
				for seat in range(2):
					add_officer(unit,seat,squad)
			return true
	return false

func dispatch_starts(target: Vector3,squad: int) -> Array[Dictionary]:
	if approach_incoming.is_empty():
		for id in traffic.lanes:
			for next in traffic.lanes[id].exit_ids:
				if not approach_incoming.has(next): approach_incoming[next] = []
				approach_incoming[next].append(id)
	var arrival := nearest_lane(target,Vector3.ZERO)
	var result: Array[Dictionary] = []
	if arrival.is_empty(): return result
	var heavy: bool = level==Escalation.FINAL_LEVEL and patrols.filter(func(unit): return unit is Tank and not unit.disabled).size()<2
	var number: int = patrols.filter(func(unit): return unit is Tank and not unit.disabled).size() if heavy else squad
	var arrivals: Array[Dictionary] = [arrival]
	if heavy:
		var curve: Curve3D = traffic.lanes[arrival.id].curve
		var heading := (curve.sample_baked(minf(curve.get_baked_length(),arrival.distance+1.0))-curve.sample_baked(maxf(0,arrival.distance-1.0))).normalized()
		var opposite := nearest_lane(target,-heading)
		if not opposite.is_empty() and opposite.id!=arrival.id: arrivals.push_front(opposite)
		arrivals = heavy_approaches(target,arrivals)
	for goal in arrivals:
		for gap in [44.0+number*24.0,61.0+number*24.0,79.0+number*24.0]:
			var queue: Array = [{"id":goal.id,"remaining":gap-float(goal.distance),"depth":0}]
			var visited: Dictionary = {}
			while not queue.is_empty() and result.size()<27:
				var step: Dictionary = queue.pop_front()
				if visited.has(step.id): continue
				visited[step.id] = true
				if step.remaining<=0:
					result.append({"lane":step.id,"progress":-float(step.remaining),"approach":goal.id})
				elif step.depth<3:
					for previous in approach_incoming.get(step.id,[]):
						var before: Curve3D = traffic.lanes[previous].curve
						queue.append({"id":previous,"remaining":step.remaining-before.get_baked_length(),"depth":step.depth+1})
	return result

func heavy_approaches(target: Vector3,fallback: Array[Dictionary]) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for id in traffic.lanes:
		var lane: Dictionary = traffic.lanes[id]
		if lane.get("width",8.0)<5.8: continue
		var curve: Curve3D = lane.curve
		var distance := curve.get_closest_offset(target)
		var at := curve.sample_baked(distance)
		var gap := ((at-target)*PLANAR).length()
		if gap>56.0: continue
		var score := gap
		for unit in patrols:
			var nearest := curve.get_closest_point(unit.global_position)
			if nearest.distance_squared_to(unit.global_position)>20.0: continue
			if unit.global_position.distance_squared_to(at)<60.0*60.0: score += 55
		candidates.append({"id":id,"distance":distance,"score":score,"at":at})
	candidates.sort_custom(func(a,b): return a.score<b.score)
	var result: Array[Dictionary] = []
	for candidate in candidates.slice(0,8):
		if not game.ray(candidate.at+Vector3.UP*2.0,target+Vector3.UP).is_empty(): continue
		result.append(candidate)
		if result.size()==3: break
	return result if not result.is_empty() else fallback

func approach_destination(start: Dictionary,target: Vector3) -> Dictionary:
	var curve: Curve3D = traffic.lanes[start.id].curve
	var distance := curve.get_closest_offset(target)
	var near := curve.sample_baked(distance)
	if ((near-target)*PLANAR).length_squared()<14.0*14.0 and distance>start.distance+2.0:
		return {"id":start.id,"distance":distance}
	return nearest_lane(target,Vector3.ZERO)

func add_officer(unit: CharacterBody3D,seat: int,squad: int) -> void:
	var officer = Officer.new()
	officer.position = unit.position
	officer.assemble(Color("273f60"),Color("c89f82") if seat==0 else Color("ac7963"),true,squad*2+seat,seat==1)
	var slot = officer.set_rank(mini(level,5),seat)
	add_child(officer)
	officer.equip(game.weapons.copy_equipment(slot),game.weapons.shot_sound.stream,squad+seat)
	officer.shot_fired.connect(on_shot)
	officer.board(unit)
	unit.crew.append(officer)
	officers.append(officer)

func nearest_lane(point: Vector3,direction: Vector3) -> Dictionary:
	var best = INF
	var found = {}
	for id in traffic.lanes:
		var data: Dictionary = traffic.lanes[id]
		var curve: Curve3D = data["curve"]
		var distance = curve.get_closest_offset(point)
		var at = curve.sample_baked(distance)
		var score = ((at-point)*PLANAR).length_squared()
		if data["direction"].dot(direction)<-.2: score += 12.0*12.0
		if score<best:
			best = score
			found = {"id":id,"distance":distance}
	return found

func route_from(point: Vector3,heading: Vector3,target: Vector3) -> PackedVector3Array:
	var departure = nearest_lane(point,heading)
	if departure.is_empty(): return PackedVector3Array()
	var arrival = approach_destination(departure,target)
	if arrival.is_empty(): return PackedVector3Array()
	var first: Curve3D = traffic.lanes[departure["id"]]["curve"]
	var from: int = departure["id"]
	var to: int = arrival["id"]
	if from==to and arrival["distance"]<departure["distance"]+2.0:
		var opposite = nearest_lane(target,-heading)
		if opposite["id"]!=from:
			arrival = opposite
			to = arrival["id"]
	if from==to:
		if arrival["distance"]<=departure["distance"]: return PackedVector3Array()
		return PackedVector3Array([first.sample_baked(arrival["distance"])])
	var ids = navigation.get_id_path(from,to)
	if ids.is_empty(): return PackedVector3Array()
	var path = PackedVector3Array()
	for i in range(ids.size()-1):
		var lane = ids[i]
		var upcoming = ids[i+1]
		var curve: Curve3D = traffic.lanes[lane]["curve"]
		path.append(curve.sample_baked(curve.get_baked_length()))
		var turn: Curve3D = traffic.turns[Vector2i(lane,upcoming)]
		var length = turn.get_baked_length()
		for step in range(1,4): path.append(turn.sample_baked(length*step/3.0))
	var end: Curve3D = traffic.lanes[to]["curve"]
	path.append(end.sample_baked(arrival["distance"]))
	return path

func follow_patrol(unit: CharacterBody3D,delta: float,target: Vector3) -> bool:
	var seen = not unit.disabled and not unit.driver_out and can_see(unit.global_position+Vector3.UP*(2.1 if unit is Tank else 1.45),target+Vector3.UP,130.0 if unit is Tank else 65.0)
	if seen: last_seen = target
	if unit is Tank and not unit.disabled:
		unit.terrain_check_in -= delta
		if unit.terrain_check_in<=0:
			unit.terrain_check_in = .65
			var near_target = nearest_lane(last_seen,Vector3.ZERO)
			var near_tank = nearest_lane(unit.global_position,Vector3.ZERO)
			var target_gap = traffic.lanes[near_target.id].curve.get_closest_point(last_seen).distance_to(last_seen) if not near_target.is_empty() else INF
			var tank_gap = traffic.lanes[near_tank.id].curve.get_closest_point(unit.global_position).distance_to(unit.global_position) if not near_tank.is_empty() else INF
			unit.terrain_pursuit = unit.global_position.distance_to(last_seen)<140 and (target_gap>8 or tank_gap>7)
		if unit.terrain_pursuit:
			unit.needs_route = true; unit.check_route_in = 0
			unit.follow_terrain(delta,last_seen,game.time_index==2)
			unit.engage(delta,target if seen else last_seen,seen,game)
			return seen
	if not unit.disabled and not unit.driver_out and not unit.unloading and unit.check_route_in<=0 and unit.backing_for==0:
		if unit.needs_route or unit.planned_target.distance_squared_to(last_seen)>100.0:
			var goal: Vector3 = last_seen
			if unit is Tank and unit.has_meta("approach_lane"):
				var curve: Curve3D = traffic.lanes[unit.get_meta("approach_lane")].curve
				var at := curve.get_closest_point(last_seen)
				if ((at-last_seen)*PLANAR).length_squared()<56.0*56.0: goal = at
			var path = route_from(unit.global_position,unit.forward_on_road(),goal)
			unit.steer_along(path,last_seen)
		unit.check_route_in = .85
	unit.follow_streets(delta,game.time_index==2)
	if unit is Tank:
		unit.engage(delta,target,seen,game)
		return seen
	if unit.driver_out: return seen
	var distance = unit.global_position.distance_squared_to(last_seen)
	var near_scene: bool = distance<foot_approach_range*foot_approach_range and unit.has_arrived()
	var stopped_nearby: bool = distance<38.0*38.0 and unit.clearance<4.9
	if unit.disabled or unit.unloading or (absf(unit.speed)<2.2 and (near_scene or stopped_nearby)):
		unit.unloading = true
		for officer in unit.crew:
			if officer.riding_car!=unit: continue
			var side: Vector3 = unit.global_basis.x*(-1 if officer.seat_index==0 else 1)
			for offset in [side*2.15,side*2.3+unit.global_basis.z*1.24,-side*2.15]:
				var point: Vector3 = unit.global_position+offset
				var ground: Dictionary = game.ray(point+Vector3.UP*1.1,point-Vector3.UP*1.1)
				if ground.is_empty() or not game.exit_space_is_clear(ground.position+Vector3.UP*.04): continue
				officer.leave_vehicle(ground.position+Vector3.UP*.04)
				break
		unit.driver_out = not unit.crew.any(func(officer): return officer.riding_car==unit)
	elif seen and game.get("active_car")!=null and unit.crew.size()==2:
		var passenger: CharacterBody3D = unit.crew[1]
		passenger.aim_and_fire(delta,target+Vector3.UP*.94,(level>1 or contact_response.armed) and distance<pow(passenger.attack_range,2),next_shot<=0)
	return seen

func follow_officer(officer: CharacterBody3D,delta: float,target: Vector3) -> Contact:
	var offset = (target-officer.global_position)*PLANAR
	var seen = can_see(officer.global_position+Vector3.UP*1.28,target+Vector3.UP,59.0)
	if seen:
		last_seen = target
		var response=contact_response.update(self,officer,delta,target,true)
		if response>=0:return response as Contact
	var contact := Contact.SEEN if seen else Contact.HIDDEN
	if officer.aim_and_fire(delta,target+Vector3.UP*.97,seen and offset.length_squared()<pow(officer.attack_range,2),next_shot<=0): return contact
	var forward = ((last_seen-officer.global_position)*PLANAR).normalized()
	var start = officer.global_position+Vector3.UP*.74
	if not game.ray(start,start+forward*1.35).is_empty():
		forward = forward.rotated(Vector3.UP,.86 if officer.seat_index==0 else -.86)
	officer.walk(delta,forward)
	return contact

func on_shot(officer: CharacterBody3D,origin: Vector3,aim: Vector3) -> void:
	next_shot = .47 if level<4 else .36
	var direction = (aim-origin).normalized()
	var end = aim+direction*.55
	var exclude: Array[RID] = [officer.get_rid()]
	if officer.riding_car!=null: exclude.append(officer.riding_car.get_rid())
	var axes=Basis.looking_at(direction,Vector3.UP)
	for pellet in (6 if officer.weapon_slot==4 else 1):
		var line=direction
		if pellet>0:
			var angle=TAU*(pellet-1)/5
			line=(direction+axes.x*cos(angle)*.040+axes.y*sin(angle)*.028).normalized()
		var finish=origin+line*game.weapons.ITEMS[4].reach if officer.weapon_slot==4 else end
		var query=PhysicsRayQueryParameters3D.create(origin,finish,Motion.WORLD|Motion.PLAYER|Motion.RESIDENT|Motion.CAR,exclude)
		var hit=get_world_3d().direct_space_state.intersect_ray(query)
		if pellet<3:game.weapons.trail(origin,hit.get("position",finish))
		if hit.is_empty():continue
		if hit.collider==game.player:
			var points=roundi(officer.damage*lerpf(1,.28,smoothstep(8,32,origin.distance_to(hit.position)))) if officer.weapon_slot==4 else officer.damage
			game.player.receive_weapon_hit(points,line)
		elif hit.collider==game.get("active_car"):hit.collider.apply_car_damage(officer.vehicle_damage)
