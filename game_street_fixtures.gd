extends Node3D

const Motion = preload("res://game_motion.gd")
const Roads = preload("res://city_road_layout.gd")
const Signals = preload("res://game_traffic_signals.gd")
const PLANAR = Vector3(1,0,1)
const CAMERA_RANGE = 55.0
const CAMERA_CONE = .67
const SPEED_LIMIT_KMH = 60
const SPEED_TOLERANCE_KMH = 7
const BUMP_HEIGHT = .105
const BUMP_HALF_LENGTH = .86
const BUMP_FLAT = .18
const BUMP_CELL = 32.0
const BUMP_QUERY_REACH = 21.0
const NO_BUMPS: Array = []
const CAMERA_SITES = [
	[Vector3(-207,0,-47),Vector3(-178,.9,-66)],
	[Vector3(-269,0,-38),Vector3(-234,.9,-55)],
	[Vector3(-205.2,0,45.8),Vector3(-164,.9,45)],
	[Vector3(-122.3,0,65.7),Vector3(-96,.9,43)],
	[Vector3(-120,0,-114.2),Vector3(-100,.9,-146)],
	[Vector3(-58,0,-196),Vector3(-24,.9,-181)],
	[Vector3(44,0,-194.5),Vector3(78,.9,-213)],
	[Vector3(128,0,-116),Vector3(86,.9,-130)],
	[Vector3(-38,0,-10.5),Vector3(-8,.9,6)],
	[Vector3(45,0,66),Vector3(89,.9,45)],
	[Vector3(-109,0,145),Vector3(-89,.9,122)],
	[Vector3(-230,0,126.3),Vector3(-257,.9,131)],
	[Vector3(167,0,67),Vector3(181,.9,92)],
	[Vector3(129,0,231),Vector3(91,.9,234)]
]
const BUMP_SITES = [
	[Vector3(-192,.085,56),Vector3.RIGHT],
	[Vector3(-150,.085,56),Vector3.RIGHT],
	[Vector3(-216,.062,173),Vector3.BACK],
	[Vector3(-132,.062,101),Vector3.BACK],
	[Vector3(72,.085,56),Vector3.RIGHT],
	[Vector3(-256,.085,216),Vector3.RIGHT],
	[Vector3(-48,.062,-65),Vector3.BACK]
]
static var bump_cells := index_bumps()
var cameras: Array[Dictionary] = []
var game: Node3D
var road_signals: Node3D
var signal_cameras: Dictionary = {}

func install(world: Node3D) -> void:
	game = world
	road_signals = game.traffic.signals
	var iron = finish(Color("35464c"))
	var brackets: Array[Transform3D] = []
	var shells: Array[Transform3D] = []
	var faces: Array[Transform3D] = []
	var lenses: Array[Transform3D] = []
	var diodes: Array[Transform3D] = []
	var signs: Array[Transform3D] = []
	var camera_poses: Array[Transform3D] = []
	for item in CAMERA_SITES:
		var foot: Vector3 = item[0]
		var pole = BoxMesh.new()
		pole.size = Vector3(.14,5.28,.14)
		var mast = piece(pole,iron,foot+Vector3.UP*2.70)
		mast.visibility_range_end = 150
		var base = StaticBody3D.new()
		base.position = mast.position
		var bounds = CollisionShape3D.new()
		var shape = BoxShape3D.new()
		shape.size = pole.size
		bounds.shape = shape
		base.add_child(bounds)
		add_child(base)
		camera_poses.append(camera_mount(foot+Vector3.UP*5.38,item[1],brackets))

	for junction in road_signals.junctions:
		var center: Vector3 = road_signals.junctions[junction]
		center.y = 0.0
		for axis in range(Signals.HEADINGS.size()):
			var heading: Vector3 = Signals.HEADINGS[axis]
			var pole: Vector3 = road_signals.pole_position(center,axis)
			var lane_offset = Roads.BOULEVARD_OFFSET if Roads.is_boulevard(center,heading) else Roads.BASE_OFFSET
			var aim = center - heading*18.0 + heading.cross(Vector3.UP)*lane_offset + Vector3.UP
			var mount = pole+Vector3.UP*5.77
			brackets.append(Transform3D(Basis.from_scale(Vector3(.78,5.5,.78)),pole+Vector3.UP*5.32))
			var pose = camera_mount(mount,aim,brackets)
			camera_poses.append(pose)
			signal_cameras[Vector2i(junction,axis)] = camera_view(pose)
			signs.append(Transform3D(Basis.looking_at(heading),pole+Vector3.UP*3.51-heading*.16))

	for pose in camera_poses:
		shells.append(pose)
		faces.append(pose.translated_local(Vector3(0,0,-.422)))
		lenses.append(pose.translated_local(Vector3(.055,0,-.483)))
		diodes.append(pose.translated_local(Vector3(-.245,.01,-.478)))
		cameras.append(camera_view(pose))

	var indicator = finish(Color("ffc766"))
	indicator.emission_enabled = true
	indicator.emission = Color("ffc766")
	indicator.emission_energy_multiplier = 1.25
	road_signals.batch(road_signals.box(Vector3(.15,.20,1.08)),iron,brackets)
	road_signals.batch(road_signals.box(Vector3(.80,.48,.88)),finish(Color("f1b639")),shells)
	road_signals.batch(road_signals.box(Vector3(.66,.35,.065)),finish(Color("18252b")),faces)
	road_signals.batch(road_signals.lens(.153),finish(Color("426a83")),lenses)
	road_signals.batch(road_signals.lens(.047),indicator,diodes)
	var sign_mesh = QuadMesh.new()
	sign_mesh.size = Vector2(.72,.72)
	road_signals.batch(sign_mesh,speed_sign(),signs)
	for item in BUMP_SITES:
		build_bump(item[0],item[1])

func camera_mount(anchor: Vector3, aim: Vector3, brackets: Array[Transform3D]) -> Transform3D:
	var facing = Basis.looking_at(aim-anchor)
	brackets.append(Transform3D(facing,anchor-facing.z*.45))
	return Transform3D(facing,anchor-facing.z*.96)

func camera_view(pose: Transform3D) -> Dictionary:
	return {"origin":pose.origin-pose.basis.z*.52,"direction":-pose.basis.z}

func speed_sign() -> StandardMaterial3D:
	var image = Image.new()
	image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96">'
		+ '<circle cx="48" cy="48" r="46" fill="#fff3da" stroke="#cf302b" stroke-width="8"/>'
		+ '<g fill="none" stroke="#1b2526" stroke-width="6" stroke-linecap="round" stroke-linejoin="round">'
		+ '<path d="M43 30 C31 27 25 38 25 51 C25 70 46 70 46 55 C46 41 31 41 25 49"/>'
		+ '<path d="M65 30 C53 30 53 64 65 64 C77 64 77 30 65 30 Z"/></g></svg>')
	var material = finish(Color.WHITE)
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = .45
	return material

func traffic_violation(car: CharacterBody3D, before: Transform3D, delta: float) -> String:
	var after = car.global_transform
	var travel = (after.origin-before.origin)*PLANAR
	if travel.length_squared()<.000004 or absf(after.origin.y-before.origin.y)>1.0: return ""
	var heading = Vector3(signf(travel.x),0,0) if absf(travel.x)>absf(travel.z) else Vector3(0,0,signf(travel.z))
	var axis = Signals.HEADINGS.find(heading)
	var across = heading.cross(Vector3.UP)
	var footprint: Vector2 = car.footprint()
	var front_before = before.origin.dot(heading)+bumper_reach(before.basis,heading,footprint)
	var front_after = after.origin.dot(heading)+bumper_reach(after.basis,heading,footprint)
	for approach in road_signals.approaches[axis]:
		var line: Vector3 = approach["point"]
		var crossing = line.dot(heading)
		if front_before>=crossing or front_after<crossing: continue
		var fraction = (crossing-front_before)/(front_after-front_before)
		var at = before.origin.lerp(after.origin,fraction)
		if absf((at-line).dot(across))>float(approach["half_width"]) or absf(at.y-line.y)>1.2: continue
		var junction: int = approach["junction"]
		var red = road_signals.state(junction,heading)==Signals.RED
		var speeding = travel.length() * 3.6 > (SPEED_LIMIT_KMH+SPEED_TOLERANCE_KMH) * delta
		if not red and not speeding: continue
		var camera: Dictionary = signal_cameras[Vector2i(junction,axis)]
		if not sees(camera["origin"],camera["direction"],at+Vector3.UP,CAMERA_RANGE,CAMERA_CONE): continue
		return "Камера: проезд на красный" if red else "Камера: превышение скорости (%d км/ч)" % SPEED_LIMIT_KMH
	return ""

func bumper_reach(orientation: Basis, heading: Vector3, footprint: Vector2) -> float:
	return absf(orientation.z.dot(heading))*footprint.y+absf(orientation.x.dot(heading))*footprint.x

func witness(target: Vector3) -> String:
	for camera in cameras:
		if sees(camera["origin"],camera["direction"],target,CAMERA_RANGE,CAMERA_CONE): return "Нарушение заметила камера"
	for car in game.traffic.observers:
		if car.durability==0: continue
		if sees(car.global_position+Vector3.UP*1.23,-car.global_basis.z,target,40.0,.36): return "Нарушение заметил патруль"
	for unit in game.officers:
		if unit.defeated or unit.riding_car!=null: continue
		if sees(unit.global_position+Vector3.UP*1.55,unit.avatar.global_basis.z,target,38.0,.29):
			return "Нарушение заметил полицейский"
	for car in game.patrols:
		if car.has_priority_siren() and sees(car.global_position+Vector3.UP*1.25,-car.global_basis.z,target,42.0,.28):
			return "Нарушение заметил патруль"
	return ""

func sees(origin: Vector3,heading: Vector3,target: Vector3,radius: float,cone: float) -> bool:
	var offset = target-origin
	var distance = offset.length_squared()
	if distance>radius*radius or distance<.05 or heading.dot(offset.normalized())<cone: return false
	var query = PhysicsRayQueryParameters3D.create(origin,target,Motion.WORLD)
	var hit = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.position.distance_squared_to(target)<.12

static func bump_height(point: Vector3) -> float:
	for item in bump_cells.get(bump_cell(point),NO_BUMPS):
		var offset: Vector3 = (point-item[0])*PLANAR
		var heading: Vector3 = item[1]
		var along = absf(offset.dot(heading))
		if along<BUMP_HALF_LENGTH and absf(offset.dot(heading.cross(Vector3.UP)))<Roads.WIDTH*.5-.26:
			return BUMP_HEIGHT*(1.0-clampf((along-BUMP_FLAT)/(BUMP_HALF_LENGTH-BUMP_FLAT),0,1))
	return 0.0

static func bump_speed_limit(point: Vector3, heading: Vector3) -> float:
	for item in bump_cells.get(bump_cell(point),NO_BUMPS):
		var offset: Vector3 = (item[0]-point)*PLANAR
		var along = offset.dot(heading)
		if along>=-1.0 and along<16.0 and absf(heading.dot(item[1]))>.88 and absf(offset.dot(heading.cross(Vector3.UP)))<7.4:
			return sqrt(25.0+maxf(0,along-2.4)*7.5)
	return INF

static func index_bumps() -> Dictionary:
	var cells: Dictionary = {}
	var padding := Vector3.ONE * BUMP_QUERY_REACH
	for item in BUMP_SITES:
		var first := bump_cell(item[0]-padding)
		var last := bump_cell(item[0]+padding)
		for x in range(first.x,last.x+1):
			for z in range(first.y,last.y+1):
				var cell := Vector2i(x,z)
				if not cells.has(cell):
					cells[cell] = []
				cells[cell].append(item)
	return cells

static func bump_cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x/BUMP_CELL),floori(point.z/BUMP_CELL))

func build_bump(at: Vector3,heading: Vector3) -> void:
	var half_width = Roads.WIDTH*.5-.27
	var hull = PackedVector3Array()
	var profile = [Vector2(-BUMP_HALF_LENGTH,.005),Vector2(-BUMP_FLAT,BUMP_HEIGHT),Vector2(BUMP_FLAT,BUMP_HEIGHT),Vector2(BUMP_HALF_LENGTH,.005)]
	for x in [-half_width,half_width]:
		for top in profile: hull.append(Vector3(x,top.y,top.x))
		for z in [-BUMP_HALF_LENGTH,BUMP_HALF_LENGTH]: hull.append(Vector3(x,-.018,z))
	var body = StaticBody3D.new()
	body.name = "SpeedBump"
	body.position = at
	body.basis = Basis.looking_at(heading)
	var collider = CollisionShape3D.new()
	var ramp = ConvexPolygonShape3D.new()
	ramp.points = hull
	collider.shape = ramp
	body.add_child(collider)
	add_child(body)
	var pixels = SurfaceTool.new()
	pixels.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stripe in range(14):
		var lo = lerpf(-half_width,half_width,stripe/14.0)
		var hi = lerpf(-half_width,half_width,(stripe+1)/14.0)
		var tint = Color("ebba42") if stripe%2==0 else Color("2d3438")
		for index in range(profile.size()-1):
			var a: Vector2 = profile[index]
			var b: Vector2 = profile[index+1]
			for vertex in [Vector3(lo,a.y,a.x),Vector3(lo,b.y,b.x),Vector3(hi,a.y,a.x),Vector3(hi,a.y,a.x),Vector3(lo,b.y,b.x),Vector3(hi,b.y,b.x)]:
				pixels.set_color(tint)
				pixels.add_vertex(vertex+Vector3.UP*.006)
	pixels.generate_normals()
	var markings = finish(Color.WHITE)
	markings.vertex_color_use_as_albedo = true
	markings.cull_mode = BaseMaterial3D.CULL_DISABLED
	piece(pixels.commit(),markings,Vector3.ZERO,body)

func piece(mesh: Mesh,material: Material,at: Vector3,parent: Node3D = null) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	if parent==null: add_child(node)
	else: parent.add_child(node)
	return node

func finish(color: Color) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .74
	return material
