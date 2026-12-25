extends Node3D

const Resident = preload("res://game_npc.gd")
const Wardrobe = preload("res://game_wardrobe.gd")
const Motion = preload("res://game_motion.gd")
const MAX_PEDESTRIANS = 16
const WALK_SEGMENT = 64.0
const SPAWN_RANGE = 126.0
const RETIRE_RANGE = 186.0
const SKIN = ["e4b18c","dca17b","c58a6a","a87053","925b48","e7bd9e"]

# Two lanes on each walk let people pass each other without stepping into the street.
const WALKS = [
	["Внуково",2,Vector2(-560,403.1),Vector2(-543,403.1)],
	["Внуково",2,Vector2(-522,403.1),Vector2(-502,403.1)],
	["Внуково",4,Vector2(-552,407.2),Vector2(-508,407.2)],
	["Внуково",3,Vector2(-552,419.5),Vector2(-504,419.5)],
	["Внуково",2,Vector2(-531.5,410.5),Vector2(-531.5,421.5)],
	["Москва-Сити",4,Vector2(-434,-109.3),Vector2(-315,-109.3)],
	["Москва-Сити",3,Vector2(-429,-80.6),Vector2(-315,-80.6)],
	["Старый Арбат",3,Vector2(-240,39.8),Vector2(-185,39.8)],
	["Старый Арбат",4,Vector2(-144,38.9),Vector2(12,38.9)],
	["Красная площадь",4,Vector2(258,-17),Vector2(258,108)],
	["Красная площадь",4,Vector2(296,-18),Vector2(296,101)],
	["ГУМ",3,Vector2(335,-17),Vector2(335,88)],
	["Александровский сад",2,Vector2(138,-20),Vector2(138,8)],
	["Александровский сад",3,Vector2(138,29),Vector2(138,98)],
	["Большой театр",3,Vector2(309,-32),Vector2(378,-32)],
	["Парк Горького",3,Vector2(48,349),Vector2(92,349)],
	["Парк Горького",3,Vector2(48,391),Vector2(94,391)],
	["Сквер у набережной",2,Vector2(-316,236),Vector2(-269,236)],
	["Западный сквер",2,Vector2(-444,344),Vector2(-400,344)],
	["Северные кварталы",2,Vector2(-48,-240),Vector2(17,-240)],
	["Восточный сквер",2,Vector2(505,-220),Vector2(549,-220)],
]

const POLICE_WALKS = [
	["Внуково",1,Vector2(-531.0,412.0),Vector2(-531.0,422.0)],
	["Москва-Сити",1,Vector2(-411,-108.0),Vector2(-382,-108.0)],
	["Старый Арбат",1,Vector2(-126,38.2),Vector2(-95,38.2)],
	["Красная площадь",1,Vector2(283,13),Vector2(283,65)],
	["Большой театр",1,Vector2(327,-35),Vector2(369,-35)],
	["Парк Горького",1,Vector2(52,346),Vector2(95,346)]
]

class Walkway:
	var district: String
	var capacity: int
	var lanes: Array[PackedVector3Array] = []
	var start: Vector2
	var finish: Vector2
	var population = 0
	var police = false

class Trip:
	var route: Walkway
	var direction: int
	var phase: int
	var delay = 0.0
	var activity = "walk"
	var activity_in = 0.0
	var next_activity = 12.0
	var plan_in = 0.0
	var threat = Vector3.ZERO
	var escape_from = Vector3.INF
	var visit_path = PackedVector3Array()
	var visit_probe: Dictionary = {}

var sidewalk_candidates: Array[PackedVector2Array] = []
var sampled_sidewalks: Dictionary = {}
var pedestrians: Array[CharacterBody3D] = []
var walkways: Array[Walkway] = []
var trips: Dictionary[CharacterBody3D,Trip] = {}
var city: Node3D
var rng = RandomNumberGenerator.new()
var capsule = CapsuleShape3D.new()
var ready_for_walks = false
var refresh_in = 0.0
var style_index = 0
var life = preload("res://game_civilian_life.gd").new()
var last_alarm_ms = -1000
var last_alarm_at = Vector3.INF

func _enter_tree() -> void:
	add_to_group("ffc_civilian_crowds")

func frighten(at: Vector3,radius: float = 65.0) -> void:
	var now = Time.get_ticks_msec()
	if now-last_alarm_ms<350 and at.distance_squared_to(last_alarm_at)<36: return
	last_alarm_ms = now; last_alarm_at = at
	life.alarm(at,radius)

func install(world: Node3D) -> void:
	city = world
	name = "MoscowPedestrians"
	rng.seed = 105024
	capsule.radius = .34
	capsule.height = 1.77
	for street in world.layout.sidewalks:
		var pieces = maxi(1,ceili(street[0].distance_to(street[1])/WALK_SEGMENT))
		for piece in pieces:
			var start: Vector2 = street[0].lerp(street[1],float(piece)/pieces)
			var finish: Vector2 = street[0].lerp(street[1],float(piece+1)/pieces)
			if start.distance_squared_to(finish)>=100.0:
				sidewalk_candidates.append(PackedVector2Array([start,finish]))

func tick(delta: float, player: CharacterBody3D) -> void:
	if not can_process(): return
	if not ready_for_walks:
		prepare_walkways()
		life.install(self)
		ready_for_walks = true
	if player.global_position.y < -3.0: return
	var focus: Vector3 = city.controlled_position()
	if city.overview: focus = city.camera.global_position
	refresh_in -= delta
	if refresh_in<=0:
		prepare_local_sidewalks(flat(focus))
		populate(focus,city.controlled_position())
		refresh_in = .85
	var center = flat(focus)
	for person in pedestrians:
		var trip: Trip = trips[person]
		var step: float = person.crowd_step(delta,flat(person.global_position).distance_squared_to(center),trip.phase)
		if step<=0.0: continue
		person.refresh_in = maxf(0,person.refresh_in-step)
		if life.advance(person,trip,step,delta): continue
		if person.route_complete() and trip.delay<=0.0:
			trip.direction = 1-trip.direction
			trip.delay = rng.randf_range(.20,.77)
			send_on_walk(person,trip)
		if trip.delay>0.0:
			trip.delay = maxf(0,trip.delay-step)
			person.walk(step,Vector3.ZERO,delta)
		else:
			if person.stalled_for>.36 and person.refresh_in<=0 and Resident.AIBudget.permit(&"pedestrian_detours", 2):
				step_around_walker(person)
			person.follow_route(step,delta)

func prepare_walkways() -> void:
	for item in POLICE_WALKS:
		add_walkway(item[0],item[1],item[2],item[3],true)
	for item in WALKS:
		add_walkway(item[0],item[1],item[2],item[3])

func prepare_local_sidewalks(focus: Vector2) -> void:
	for i in sidewalk_candidates.size():
		if sampled_sidewalks.has(i): continue
		var street = sidewalk_candidates[i]
		var near = Geometry2D.get_closest_point_to_segment(focus,street[0],street[1])
		if near.distance_squared_to(focus)>SPAWN_RANGE*SPAWN_RANGE: continue
		sampled_sidewalks[i] = true
		var midpoint = (street[0]+street[1])*.5
		var overlaps = walkways.any(func(walk): return Geometry2D.get_closest_point_to_segment(midpoint,walk.start,walk.finish).distance_squared_to(midpoint)<36.0)
		if not overlaps: add_walkway("",2,street[0],street[1])

func add_walkway(district: String,capacity: int,start: Vector2,finish: Vector2,police: bool = false) -> void:
	var parallel = (finish-start).normalized().orthogonal()*.86
	var left = clear_walk(start+parallel,finish+parallel)
	var right = clear_walk(start-parallel,finish-parallel)
	if left.size()<5 or right.size()<5: return
	var walk = Walkway.new()
	walk.district = district
	walk.capacity = capacity if police else maxi(1,ceili(capacity*.5))
	walk.police = police
	walk.lanes.assign([left,right])
	walk.start = start
	walk.finish = finish
	walkways.append(walk)

func clear_walk(start: Vector2, finish: Vector2) -> PackedVector3Array:
	var best = PackedVector3Array()
	var run = PackedVector3Array()
	var steps = ceili(start.distance_to(finish)/1.65)
	for step in range(steps+1):
		var sample = walkable_point(start.lerp(finish,float(step)/steps))
		if sample.is_finite() and (run.is_empty() or absf(run[-1].y-sample.y)<.34):
			run.append(sample)
		else:
			if run.size()>best.size(): best = run
			run = PackedVector3Array()
	if run.size()>best.size(): best = run
	return best

func walkable_point(point: Vector2) -> Vector3:
	var pos = Vector3(point.x,0,point.y)
	var space = get_world_3d().direct_space_state
	var floor_query = PhysicsRayQueryParameters3D.create(pos+Vector3.UP*3.0,pos-Vector3.UP*.42,Motion.WORLD)
	var floor_hit = space.intersect_ray(floor_query)
	if floor_hit.is_empty() or floor_hit.normal.y<.77 or floor_hit.position.y>.50: return Vector3.INF
	pos.y = floor_hit.position.y+.036
	var standing_space = PhysicsShapeQueryParameters3D.new()
	standing_space.shape = capsule
	standing_space.collision_mask = Motion.WORLD
	standing_space.transform.origin = pos+Vector3.UP*.90
	return pos if space.intersect_shape(standing_space,1).is_empty() else Vector3.INF

func populate(focus: Vector3, hero: Vector3) -> void:
	var center = flat(focus)
	for i in range(pedestrians.size()-1,-1,-1):
		var person = pedestrians[i]
		if is_instance_valid(person) and not person.defeated and person.global_position.y>-.9 and flat(person.global_position).distance_squared_to(center)<RETIRE_RANGE*RETIRE_RANGE:
			continue
		var trip: Trip = trips[person]
		trip.route.population -= 1
		trips.erase(person)
		pedestrians.remove_at(i)
		if is_instance_valid(person):
			person.collision_layer = 0
			person.queue_free()

	var nearby: Array[Walkway] = []
	for walk in walkways:
		if walkway_distance(center,walk)<=SPAWN_RANGE: nearby.append(walk)
	nearby.sort_custom(func(a,b):
		if a.police!=b.police: return a.police
		return walkway_distance(center,a)<walkway_distance(center,b))
	for walk in nearby:
		if walk.police and not preload("res://game_session.gd").world_rules().police: continue
		var distance = walkway_distance(center,walk)
		var wanted = walk.capacity if distance<82.0 else mini(1,walk.capacity)
		while walk.population<wanted and pedestrians.size()<int(preload("res://game_session.gd").world_rules().npc_limit):
			if not spawn_walker(walk,hero): break

func walkway_distance(center: Vector2,walk: Walkway) -> float:
	return center.distance_to(Geometry2D.get_closest_point_to_segment(center,walk.start,walk.finish))

func spawn_walker(walk: Walkway, hero: Vector3) -> bool:
	var direction = walk.population%2
	var lane = walk.lanes[direction]
	var offset = rng.randi_range(0,lane.size()-1)
	for attempt in lane.size():
		var at = lane[posmod(offset+attempt,lane.size())]
		var near_hero = flat(at).distance_squared_to(flat(hero))
		if near_hero<27.04 or near_hero>SPAWN_RANGE*SPAWN_RANGE: continue
		if pedestrians.any(func(npc): return npc.global_position.distance_squared_to(at)<3.0): continue
		var occupied = PhysicsShapeQueryParameters3D.new()
		occupied.shape = capsule
		occupied.transform.origin = at+Vector3.UP*.90
		occupied.collision_mask = Motion.CAR | Motion.PLAYER | Motion.RESIDENT
		if not get_world_3d().direct_space_state.intersect_shape(occupied,1).is_empty(): continue
		var resident = make_resident()
		var feminine = style_index%2==0
		var style = rng.randi_range(0,23)
		resident.name = ("MoscowOfficer%03d" if walk.police else "MoscowWalker%03d") % style_index
		resident.position = at
		resident.patrol_origin = at
		var shirt = Color("263951") if walk.police else Color("557c90")
		resident.assemble(shirt,Color(SKIN[style%SKIN.size()]),walk.police,style,feminine)
		if walk.police:
			resident.pace = 1.58
			resident.patrol_label.text = "ПОЛИЦИЯ"
			resident.patrol_label.visibility_range_end = 25.0
		else:
			resident.avatar.dress(outfit(walk.district,feminine))
		add_child(resident)
		var trip = Trip.new()
		trip.route = walk
		trip.direction = direction
		trip.phase = style_index & 3
		trip.next_activity = 4.0+fmod(style_index*7.618,23.0)
		pedestrians.append(resident)
		trips[resident] = trip
		style_index += 1
		walk.population += 1
		send_on_walk(resident,trip)
		return true
	return false

func outfit(district: String, feminine: bool) -> Array[int]:
	var top = rng.randi_range(1,7)
	var bottom = rng.randi_range(0,5)
	var hat = rng.randi_range(1,2) if rng.randf()<.20 else 0
	var shoes = rng.randi_range(0,Wardrobe.ITEMS[Wardrobe.SHOES].size()-1)
	var dress = rng.randi_range(1,2) if feminine and rng.randf()<.16 else 0
	if district=="Москва-Сити" and rng.randf()<.51:
		top = 5
		bottom = 4
	elif top==6:
		bottom = 5
	return [top,bottom,hat,shoes,dress]

func send_on_walk(person: CharacterBody3D,trip: Trip) -> void:
	var lane = trip.route.lanes[trip.direction]
	var step = 1 if trip.direction==0 else -1
	var closest = 0
	var best = INF
	for i in lane.size():
		var distance = flat(lane[i]).distance_squared_to(flat(person.global_position))
		if distance<best:
			best = distance
			closest = i
	var destination = PackedVector3Array()
	for i in range(closest,lane.size() if step==1 else -1,step):
		destination.append(lane[i])
	person.follow(destination)

func step_around_walker(person: CharacterBody3D) -> void:
	person.refresh_in = .67
	if not person.detour.is_empty() or person.path_index>=person.path.size(): return
	var next = person.path[person.path_index]
	var heading = next-person.global_position
	heading.y = 0.0
	if heading.length_squared()<.04: return
	heading = heading.normalized()
	var side = heading.cross(Vector3.UP)
	for sign in [1.0,-1.0]:
		var point = person.global_position+heading*.50+side*sign*.68
		if person.detour_segment_clear(person.global_position,point) and person.detour_segment_clear(point,next):
			person.detour.append(point)
			return

func flat(point: Vector3) -> Vector2:
	return Vector2(point.x,point.z)

func make_resident():
	return Resident.new()

