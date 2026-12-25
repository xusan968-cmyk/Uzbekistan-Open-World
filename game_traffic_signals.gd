extends Node3D

const Motion = preload("res://game_motion.gd")
const Roads = preload("res://city_road_layout.gd")
enum { RED, AMBER, GREEN }
const PHASE = 18.0
const APPROACH_CELL = 32.0
const NO_APPROACHES: Array = []
const HEADINGS = [Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT,Vector3.LEFT]
const LENSES = [Color("ff383f"),Color("ffba38"),Color("37f593")]
var elapsed = 0.0
var junctions: Dictionary
var phases: Dictionary = {}
var approaches: Array[Array] = [[],[],[],[]]
var approach_cells: Array[Dictionary] = [{},{},{},{}]
var bulbs: Array[MultiMeshInstance3D] = []
var offsets: Dictionary[int,float] = {}
var lamp_positions: Dictionary[int,Array] = {}
var phase_remaining := 0.0
var checked_elapsed := 0.0

func install(streets) -> void:
	junctions = streets.junctions
	var poles: Array[Transform3D] = []
	var housings: Array[Transform3D] = []
	var dark_lenses: Array[Transform3D] = []
	var markings: Array[Transform3D] = []
	for junction in junctions:
		var center: Vector3 = junctions[junction]
		offsets[junction] = roundf(center.x/84.0)*2.6+roundf(center.z/80.0)*1.7
		center.y = 0
		var active_lenses: Array[Transform3D] = []
		for i in range(HEADINGS.size()):
			var heading: Vector3 = HEADINGS[i]
			var pole = pole_position(center,i)
			var facing = Basis.looking_at(heading)
			if i>=2:
				poles.append(Transform3D(Basis.IDENTITY,pole+Vector3.UP*2.47))
			housings.append(Transform3D(facing,pole+Vector3.UP*4.94-heading*.24))
			for lamp in range(3):
				dark_lenses.append(Transform3D(facing,pole+Vector3.UP*(5.35-lamp*.43)-heading*.341))
				active_lenses.append(Transform3D(facing,pole+Vector3.UP*(5.35-lamp*.43)-heading*.369))
		lamp_positions[junction] = active_lenses
	for lane in streets.lanes:
		var junction: int = lane["edge"].y
		if not junctions.has(junction): continue
		var points: PackedVector3Array = lane["points"]
		var heading = ((points[-1]-points[0])*Vector3(1,0,1)).normalized()
		var at = points[-1]-heading*1.1
		var axis = HEADINGS.find(heading)
		if axis<0: continue
		var wide = Roads.is_boulevard(at,heading)
		var across = Roads.BOULEVARD_WIDTH*.5-Roads.MEDIAN_HALF_WIDTH-.55 if wide else Roads.WIDTH*.5-.5
		var entry = {"point":at,"junction":junction,"half_width":across*.5}
		approaches[axis].append(entry)
		var cell = approach_cell(at)
		if not approach_cells[axis].has(cell):
			approach_cells[axis][cell] = []
		approach_cells[axis][cell].append(entry)
		at.y = .103 if wide else .097
		var shape = Basis.looking_at(heading)*Basis.from_scale(Vector3(across,1,1))
		markings.append(Transform3D(shape,at))
	var pole_mesh = CylinderMesh.new()
	pole_mesh.top_radius = .078
	pole_mesh.bottom_radius = .096
	pole_mesh.height = 4.96
	pole_mesh.radial_segments = 8
	batch(pole_mesh,paint(Color("263538")),poles)
	var bases = StaticBody3D.new()
	bases.collision_layer = Motion.WORLD
	bases.collision_mask = 0
	var post = CylinderShape3D.new()
	post.height = 4.90
	post.radius = .10
	for transform in poles:
		var collider = CollisionShape3D.new()
		collider.shape = post
		collider.transform = transform
		bases.add_child(collider)
	add_child(bases)
	batch(box(Vector3(.58,1.40,.20)),paint(Color("202c2d")),housings)
	batch(lens(.145),paint(Color("354343")),dark_lenses)
	batch(box(Vector3(1,.012,.34)),paint(Color("edead8")),markings)
	for color in LENSES:
		var coating = paint(color)
		coating.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		coating.emission_enabled = true
		coating.emission = color
		bulbs.append(batch(lens(.117),coating,[]))
	refresh()

func state(junction: int, heading: Vector3) -> int:
	return phase_aspect(phases[junction],absf(heading.x)>.5)

func phase_aspect(phase: int, x_axis: bool) -> int:
	if (phase>=3)==x_axis:
		match phase%3:
			0: return GREEN
			1: return AMBER
	return RED

func advance(delta: float) -> void:
	var clock_reset = elapsed != checked_elapsed
	elapsed = fposmod(elapsed+delta,PHASE*2)
	checked_elapsed = elapsed
	phase_remaining -= delta
	# All logical and visible states are constant until the next phase boundary.
	if clock_reset or delta < 0.0 or phase_remaining <= .00001:
		refresh()

func refresh() -> void:
	var changed = false
	checked_elapsed = elapsed
	phase_remaining = PHASE
	for junction in junctions:
		var t = fposmod(elapsed+offsets[junction],PHASE*2)
		var within = fposmod(t,PHASE)
		var section = int(within>=15.0)+int(within>=17.0)
		var phase = (3 if t>=PHASE else 0)+section
		var boundary = 15.0 if section==0 else (17.0 if section==1 else PHASE)
		phase_remaining = minf(phase_remaining,boundary-within)
		if phases.get(junction,-1)!=phase:
			phases[junction] = phase
			changed = true
	if not changed: return
	var placements: Array[Array] = [[],[],[]]
	for junction in junctions:
		var phase: int = phases[junction]
		var lenses: Array = lamp_positions[junction]
		var north_south := phase_aspect(phase,false)
		var east_west := phase_aspect(phase,true)
		placements[north_south].append(lenses[north_south])
		placements[north_south].append(lenses[3+north_south])
		placements[east_west].append(lenses[6+east_west])
		placements[east_west].append(lenses[9+east_west])
	for lamp in range(bulbs.size()):
		var multi = bulbs[lamp].multimesh
		multi.instance_count = placements[lamp].size()
		for i in range(placements[lamp].size()): multi.set_instance_transform(i,placements[lamp][i])

func distance_to_red(position: Vector3, heading: Vector3, half_length: float, speed: float) -> float:
	var cardinal = Vector3(signf(heading.x),0,0) if absf(heading.x)>.5 else Vector3(0,0,signf(heading.z))
	if heading.dot(cardinal)<.88: return INF
	var side = cardinal.cross(Vector3.UP)
	var start = position+cardinal*(half_length-.45)
	var end = position+cardinal*(half_length+29.0)
	var margin = side.abs()*5.75+Vector3.ONE*.0001
	var first = approach_cell(start.min(end)-margin)
	var last = approach_cell(start.max(end)+margin)
	var cells: Dictionary = approach_cells[HEADINGS.find(cardinal)]
	var best = INF
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			for approach in cells.get(Vector2i(x,z),NO_APPROACHES):
				var offset: Vector3 = approach["point"]-position
				var ahead = offset.dot(cardinal)-half_length
				if ahead<-.45 or ahead>29 or absf(offset.dot(side))>5.75: continue
				var aspect = state(approach["junction"],cardinal)
				if aspect==RED or (aspect==AMBER and (speed<1.0 or speed*speed<ahead*7.5)): best = minf(best,ahead)
	return best

func approach_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x/APPROACH_CELL),floori(at.z/APPROACH_CELL))

func pole_position(center: Vector3,index: int) -> Vector3:
	return center+Roads.pole_offset(index,center.z)

func batch(mesh: Mesh,material: Material,transforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var multi = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in range(transforms.size()): multi.set_instance_transform(i,transforms[i])
	var batch_node = MultiMeshInstance3D.new()
	batch_node.multimesh = multi
	batch_node.material_override = material
	batch_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch_node)
	return batch_node

func paint(color: Color) -> StandardMaterial3D:
	var coating = StandardMaterial3D.new()
	coating.albedo_color = color
	coating.roughness = .65
	return coating

func box(dimensions: Vector3) -> BoxMesh:
	var mesh = BoxMesh.new()
	mesh.size = dimensions
	return mesh

func lens(radius: float) -> ArrayMesh:
	var source = CylinderMesh.new()
	source.top_radius = radius
	source.bottom_radius = radius
	source.height = .034
	source.radial_segments = 12
	var surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.append_from(source,0,Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3.ZERO))
	return surface.commit()
