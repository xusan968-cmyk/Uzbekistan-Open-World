extends "res://game_traffic_signals.gd"

var groups: Dictionary = {}
var controlled: Dictionary = {}
var lanes: Dictionary = {}
var entries: Array[Dictionary] = []
var cells: Dictionary = {}
var poles: Array[Transform3D] = []
var housings: Array[Transform3D] = []
var cameras: Array[Transform3D] = []
var dark_bulbs: Array[Transform3D] = []
var signs: Dictionary = {}
var previous_car := 0
var previous_at := Vector3.INF
var reported: Dictionary = {}
var rules: Dictionary
var world: Node3D
var speed_sign_count := 0
var priority_entries: Dictionary = {}
var ground_plan = preload("res://destinations/fergana_osm/ground_plan.gd").new()
var road_segments: Dictionary = {}
var placement_cache: Dictionary = {}
var placement_cache_hits = 0

func _init() -> void:
	junctions = {}

func install_traffic(traffic: Node3D,city: Node3D,data: Dictionary) -> void:
	world = city
	ground_plan.install(city.data)
	var one_way := {}
	for road in city.data.roads:
		if road[6]: continue
		if int(road[4])!=0: one_way[int(road[0])] = true
		var segments: Array = []
		for index in range(1,road[5].size()):
			segments.append({"a":Vector2(road[5][index-1][1],road[5][index-1][2]),"b":Vector2(road[5][index][1],road[5][index][2]),"half":float(road[3])*.5})
		road_segments[int(road[0])] = segments
	lanes = traffic.lanes
	rules = data
	if rules.get("road_layout_md5","")==JSON.stringify(city.data.roads).md5_text(): placement_cache = rules.get("visual_placements",{}).duplicate()
	for group in rules.signals:
		var at := Vector3(group.at[0],0,group.at[1])
		groups[int(group.id)] = {"at":at,"axis":Vector3.FORWARD,"offset":fposmod(float(group.id)*3.7,36.0)}
		for id in junctions:
			if junctions[id].distance_squared_to(at)>29.0*29.0: continue
			if controlled.has(id) and junctions[id].distance_squared_to(groups[controlled[id]].at)<junctions[id].distance_squared_to(at): continue
			controlled[id] = int(group.id)
	var widest: Dictionary = {}
	for id in lanes:
		var lane: Dictionary = lanes[id]
		if not controlled.has(lane.junction): continue
		var group: int = controlled[lane.junction]
		if lane.width>float(widest.get(group,0)):
			widest[group] = lane.width
			groups[group].axis = lane.direction
	var represented: Dictionary = {}
	for id in lanes:
		var lane: Dictionary = lanes[id]
		var curve: Curve3D = lane.curve
		var end := curve.sample_baked(curve.get_baked_length())
		var heading: Vector3 = lane.direction
		if controlled.has(lane.junction):
			var group: int = controlled[lane.junction]
			var point := end-heading*.8
			var item := {"at":point,"heading":heading,"junction":lane.junction,"group":group,"width":lane.width,"lane":id}
			entries.append(item)
			var cell := approach_cell(point)
			if not cells.has(cell): cells[cell] = []
			cells[cell].append(item)
			var key := Vector3i(group,roundi(heading.x*3),roundi(heading.z*3))
			if not represented.has(key):
				represented[key] = true
				add_signal(point,heading,float(lane.width),group,int(lane.way))
		# One speed plate per mapped way and direction; short alleys remain uncluttered.
		var key := Vector2i(int(lane.way),roundi(atan2(heading.x,heading.z)*2.0))
		if not represented.has(key) and curve.get_baked_length()>65.0 and speed_sign_count<90:
			represented[key] = true
			var at := curve.sample_baked(minf(22.0,curve.get_baked_length()*.3))
			add_sign("speed",at,heading,lane.width,int(rules.limits.get(str(lane.way),50)),int(lane.way))
			if one_way.has(lane.way): add_sign("oneway",at+heading*14.0,heading,lane.width,0,int(lane.way))
	for raw in city.data.crossings:
		var match_lane := closest_lane(Vector3(raw[0],0,raw[1]))
		if match_lane.is_empty(): continue
		var lane: Dictionary = lanes[match_lane.id]
		var curve: Curve3D = lane.curve
		var at := curve.sample_baked(maxf(0,match_lane.distance-6.0))
		add_sign("crossing",at,lane.direction,lane.width,0,int(lane.way))
	var school := Vector3(rules.school.at[0],0,rules.school.at[1])
	var school_lanes: Array[int] = []
	for heading in [Vector3.FORWARD,Vector3.BACK]:
		var match_lane := closest_lane(school,heading)
		if match_lane.is_empty() or int(match_lane.id) in school_lanes: continue
		school_lanes.append(match_lane.id)
		var lane: Dictionary = lanes[match_lane.id]
		var curve: Curve3D = lane.curve
		var at := curve.sample_baked(maxf(3.0,match_lane.distance-38.0))
		add_sign("school",at,lane.direction,lane.width,0,int(lane.way))
		add_sign("speed",at-lane.direction*3.0,lane.direction,lane.width,30,int(lane.way))
	install_priority_signs()
	build_visuals()
	refresh()
	set_meta("mapped_signal_sites",groups.size())
	set_meta("signal_approaches",entries.size())

func closest_lane(point: Vector3,preferred: Vector3 = Vector3.ZERO) -> Dictionary:
	var best := INF
	var found: Dictionary = {}
	var ground := Vector2(point.x,point.z)
	for id in lanes:
		var lane: Dictionary = lanes[id]
		var extent: Rect2 = lane.extent
		if ground.distance_squared_to(ground.clamp(extent.position,extent.end))>=best: continue
		var curve: Curve3D = lane.curve
		var distance := curve.get_closest_offset(point)
		var score := curve.sample_baked(distance).distance_squared_to(point)
		if lane.direction.dot(preferred)<-.1: score += 200
		if score<best:
			best = score
			found = {"id":id,"distance":distance}
	return found

func install_priority_signs() -> void:
	var incoming: Dictionary = {}
	for id in lanes:
		var lane: Dictionary = lanes[id]
		if controlled.has(lane.junction): continue
		if not incoming.has(lane.junction): incoming[lane.junction] = []
		incoming[lane.junction].append(id)
	var count := 0
	for junction in incoming:
		if incoming[junction].size()<3: continue
		var high := 0
		var low := 9
		for id in incoming[junction]:
			var rank := int(rules.priorities.get(str(lanes[id].way),1))
			high = maxi(high,rank)
			low = mini(low,rank)
		if high==low or high<2: continue
		priority_entries[junction] = incoming[junction]
		for id in incoming[junction]:
			var lane: Dictionary = lanes[id]
			var curve: Curve3D = lane.curve
			var rank := int(rules.priorities.get(str(lane.way),1))
			add_sign("priority" if rank==high else "yield",curve.sample_baked(maxf(1,curve.get_baked_length()-8)),lane.direction,lane.width,0,int(lane.way))
			count += 1
		if count>=100: break

func roadside(at: Vector3,heading: Vector3,width: float,way: int=-1) -> Vector3:
	var cache_key = "%d:%.2f:%.2f:%.3f:%.3f:%.2f" % [way,at.x,at.z,heading.x,heading.z,width]
	if placement_cache.has(cache_key):
		placement_cache_hits += 1
		var stored: Array = placement_cache[cache_key]
		return Vector3(stored[0],0,stored[1])
	var segments: Array = road_segments.get(way,[])
	if segments.is_empty():
		var cell = ground_plan.cell_at(Vector2(at.x,at.z))
		for x in range(-1,2):
			for y in range(-1,2):
				for street in ground_plan.streets.get(cell+Vector2i(x,y),[]):
					if not street.walk: segments.append(street)
	var result = Vector3(at.x,0,at.z)+heading.cross(Vector3.UP)*(width*.5+ .75)
	var best = INF
	for retreat in range(0,29,2):
		var target = Vector2(at.x-heading.x*retreat,at.z-heading.z*retreat)
		var closest: Dictionary = {}
		var gap = INF
		for segment in segments:
			var center = Geometry2D.get_closest_point_to_segment(target,segment.a,segment.b)
			var distance = center.distance_squared_to(target)
			if distance<gap:
				gap = distance
				closest = {"center":center,"direction":(segment.b-segment.a).normalized(),"half":segment.half}
		if closest.is_empty(): continue
		var direction: Vector2 = closest.direction
		if direction.dot(Vector2(heading.x,heading.z))<0: direction = -direction
		var side = Vector2(-direction.y,direction.x)
		for edge in [1.0,-1.0]:
			var point: Vector2 = closest.center+side*(closest.half+.65)*edge
			var clearance = ground_plan.road_clearance(point)
			var pushed = 0.0
			while clearance<.55 and pushed<16:
				point += side*.5*edge
				pushed += .5
				clearance = ground_plan.road_clearance(point)
			var occupied = false
			for ring in ground_plan.buildings.get(ground_plan.cell_at(point),[]):
				if Geometry2D.is_point_in_polygon(point,ring): occupied = true
			var score = retreat+absf(clearance-.75)*4+sqrt(gap)*2+pushed*.5+(12 if edge<0 else 0)
			if occupied: score += 1000
			if clearance<.3 or clearance>1.6: score += 10000
			if score<best:
				best = score
				result = Vector3(point.x,0,point.y)
	if best>=1000:
		# At split carriageways, find the nearest free curb around the approach.
		for radius in range(3,49,2):
			var found = false
			for angle in 32:
				var point = Vector2(at.x,at.z)+Vector2.from_angle(angle*TAU/32.0)*radius
				var clearance = ground_plan.road_clearance(point)
				if clearance<.35 or clearance>1.4: continue
				var occupied = false
				for ring in ground_plan.buildings.get(ground_plan.cell_at(point),[]):
					if Geometry2D.is_point_in_polygon(point,ring): occupied = true
				if occupied: continue
				var score = radius+absf(clearance-.75)*3
				if score<best:
					best = score
					result = Vector3(point.x,0,point.y)
					found = true
			if found: break
	placement_cache[cache_key] = [result.x,result.z]
	return result

func add_signal(at: Vector3,heading: Vector3,width: float,group: int,way: int) -> void:
	var pole := roadside(at,heading,width,way)
	var face := Basis.looking_at(heading)
	poles.append(Transform3D(Basis.IDENTITY,pole+Vector3.UP*2.45))
	housings.append(Transform3D(face,pole+Vector3.UP*4.55))
	cameras.append(Transform3D(face,pole+Vector3.UP*3.5+face.z*.26))
	for lamp in 3: dark_bulbs.append(Transform3D(face,pole+Vector3.UP*(4.96-lamp*.41)+face.z*.14))
	if not lamp_positions.has(group): lamp_positions[group] = []
	lamp_positions[group].append({"pole":pole,"face":face,"heading":heading})

func add_sign(kind: String,at: Vector3,heading: Vector3,width: float,value: int = 0,way: int = -1) -> void:
	var key := ("speed_%d" % value) if kind=="speed" else kind
	if not signs.has(key): signs[key] = []
	var point := roadside(at,heading,width,way)
	if signs[key].any(func(pose): return pose.origin.distance_squared_to(point+Vector3.UP*2.35)<16.0): return
	signs[key].append(Transform3D(Basis.looking_at(heading),point+Vector3.UP*2.35))
	if kind=="speed": speed_sign_count += 1

func build_visuals() -> void:
	var post := CylinderMesh.new()
	post.top_radius = .075
	post.bottom_radius = .09
	post.height = 4.9
	post.radial_segments = 6
	batch(post,paint(Color("334044")),poles)
	batch(box(Vector3(.58,1.38,.22)),paint(Color("1a2528")),housings)
	batch(lens(.145),paint(Color("354343")),dark_bulbs)
	batch(box(Vector3(.50,.30,.62)),paint(Color("dddcd3")),cameras)
	for color in LENSES:
		var material := paint(color)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.emission_enabled = true
		material.emission = color
		bulbs.append(batch(lens(.125),material,[]))
	var sign_posts: Array[Transform3D] = []
	var face_material := paint(Color.WHITE)
	face_material.vertex_color_use_as_albedo = true
	face_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var factory = load("res://destinations/fergana_osm/sign_mesh.gd").new()
	for key in signs:
		var poses: Array[Transform3D] = []
		for pose in signs[key]:
			poses.append(pose)
			sign_posts.append(Transform3D(Basis.IDENTITY,pose.origin-Vector3.UP*1.05-pose.basis.z*.14))
		batch(factory.make(key),face_material,poses)
		if key.begins_with("speed_"):
			var text := TextMesh.new()
			text.text = key.trim_prefix("speed_")
			text.font = ThemeDB.fallback_font
			text.font_size = 64
			text.pixel_size = .0065
			text.depth = .002
			var numbers: Array[Transform3D] = []
			for pose in poses: numbers.append(pose.translated_local(Vector3(0,.01,.027)))
			batch(text,paint(Color("172026")),numbers)
	post = post.duplicate()
	post.height = 2.6
	batch(post,paint(Color("758185")),sign_posts)
	var physical := StaticBody3D.new()
	physical.name = "SignalPoleCollisions"
	add_child(physical)
	var shape := CylinderShape3D.new()
	shape.height = 4.9
	shape.radius = .1
	for pose in poles:
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = pose.origin
		physical.add_child(collider)
	set_meta("road_sign_count",sign_posts.size())

func state(junction: int,heading: Vector3) -> int:
	if not controlled.has(junction): return GREEN
	var group: int = controlled[junction]
	return phase_aspect(int(phases.get(group,0)),absf(heading.dot(groups[group].axis))<.68)

func refresh() -> void:
	var placements: Array[Array] = [[],[],[]]
	phase_remaining = PHASE
	checked_elapsed = elapsed
	for group in groups:
		var t := fposmod(elapsed+float(groups[group].offset),36.0)
		var within := fposmod(t,PHASE)
		var section := int(within>=15.0)+int(within>=17.0)
		phases[group] = (3 if t>=PHASE else 0)+section
		phase_remaining = minf(phase_remaining,(15.0 if section==0 else (17.0 if section==1 else 18.0))-within)
		for head in lamp_positions.get(group,[]):
			var aspect := phase_aspect(phases[group],absf(head.heading.dot(groups[group].axis))<.68)
			var at: Vector3 = head.pole+Vector3.UP*(4.96-aspect*.41)+head.face.z*.17
			placements[aspect].append(Transform3D(head.face,at))
	for lamp in bulbs.size():
		bulbs[lamp].multimesh.instance_count = placements[lamp].size()
		for i in placements[lamp].size(): bulbs[lamp].multimesh.set_instance_transform(i,placements[lamp][i])

func nearby_entries(at: Vector3) -> Array:
	var result: Array = []
	var center := approach_cell(at)
	for x in range(-1,2):
		for z in range(-1,2): result.append_array(cells.get(center+Vector2i(x,z),[]))
	return result

func distance_to_red(at: Vector3,heading: Vector3,half_length: float,speed: float) -> float:
	var result := INF
	for item in nearby_entries(at):
		if heading.dot(item.heading)<.78: continue
		var ahead: float = (item.at-at).dot(item.heading)-half_length
		if ahead<-.6 or ahead>30 or absf((item.at-at).dot(item.heading.cross(Vector3.UP)))>3.8: continue
		var aspect := state(item.junction,item.heading)
		if aspect==RED or (aspect==AMBER and speed*speed<maxf(0,ahead)*7.5): result = minf(result,ahead)
	return result

func check_player(car: CharacterBody3D,law: Node3D) -> void:
	if car==null:
		previous_car = 0
		return
	var at := car.global_position
	if previous_car!=car.get_instance_id() or not previous_at.is_finite() or previous_at.distance_squared_to(at)>900:
		previous_car = car.get_instance_id()
		previous_at = at
		return
	for item in nearby_entries(at):
		if (-car.global_basis.z).dot(item.heading)<.78: continue
		var side: float = absf((item.at-at).dot(item.heading.cross(Vector3.UP)))
		if side>maxf(3.3,item.width*.5): continue
		var before: float = (item.at-previous_at).dot(item.heading)-car.half_extent.y
		var after: float = (item.at-at).dot(item.heading)-car.half_extent.y
		var now: float = world.traffic.time
		if before>=0 and after<0 and state(item.junction,item.heading)==RED and now-float(reported.get(item.group,-100))>8.0:
			reported[item.group] = now
			law.report(false,false,true)
			world.show_notice("Камера: проезд на красный свет")
	previous_at = at

func yield_clear(car: AnimatableBody3D,junction: int) -> bool:
	if not priority_entries.has(junction): return true
	var rank := int(rules.priorities.get(str(lanes[car.lane].way),1))
	for other in world.traffic.cars:
		if other==car or other.joining or world.traffic.inactive.has(other): continue
		var lane: Dictionary = lanes[other.lane]
		if lane.junction!=junction or int(rules.priorities.get(str(lane.way),1))<=rank: continue
		if lane.curve.get_baked_length()-other.progress<maxf(14,other.speed*2.5): return false
	return true
