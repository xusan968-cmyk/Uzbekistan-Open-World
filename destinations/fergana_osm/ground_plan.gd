extends RefCounted

const CELL := 48.0
var streets: Dictionary = {}
var buildings: Dictionary = {}

static func sidewalk_width(road_width: float) -> float:
	return 1.9 if road_width<8.0 else 2.4

func install(data: Dictionary) -> void:
	var bounds := Rect2(Vector2(data.bounds[0],data.bounds[1]),Vector2(data.bounds[2]-data.bounds[0],data.bounds[3]-data.bounds[1])).grow(24)
	for road in data.roads:
		var nodes: Array = road[5]
		for i in range(1,nodes.size()):
			var a := Vector2(nodes[i-1][1],nodes[i-1][2])
			var b := Vector2(nodes[i][1],nodes[i][2])
			var rect := Rect2(a,Vector2.ZERO).expand(b).grow(float(road[3])*.5+6.0).intersection(bounds)
			if not rect.has_area(): continue
			var item := {"a":a,"b":b,"half":float(road[3])*.5,"walk":bool(road[6])}
			add(streets,rect,item)
	for building in data.buildings:
		var ring := PackedVector2Array()
		for raw in building[4]: ring.append(Vector2(raw[0],raw[1]))
		var rect := Rect2(ring[0],Vector2.ZERO)
		for at in ring: rect = rect.expand(at)
		add(buildings,rect.grow(4.5).intersection(bounds),ring)
	for building in data.get("satellite_buildings",[]):
		var footprint := PackedVector2Array()
		for raw in building[4]: footprint.append(Vector2(raw[0],raw[1]))
		exclude_trees(footprint)
	for model in data.get("landmark_models",[]):
		for polygon in model.get("clearance",[]):
			var ring := PackedVector2Array()
			for raw in polygon: ring.append(Vector2(raw[0],raw[1]))
			var rect := Rect2(ring[0],Vector2.ZERO)
			for at in ring: rect = rect.expand(at)
			add(buildings,rect.grow(4.5).intersection(bounds),ring)
	if data.has("airport"):
		for polygon in data.get("service_clearance",[]):
			var reserved := PackedVector2Array()
			for raw in polygon: reserved.append(Vector2(raw[0],raw[1]))
			var extent := Rect2(reserved[0],Vector2.ZERO)
			for point in reserved: extent = extent.expand(point)
			add(buildings,extent.grow(4.5).intersection(bounds),reserved)
		var ring := PackedVector2Array()
		for raw in data.airport.boundary: ring.append(Vector2(raw[0],raw[1]))
		var rect := Rect2(ring[0],Vector2.ZERO)
		for at in ring: rect = rect.expand(at)
		add(buildings,rect.grow(5).intersection(bounds),ring)

func add(grid: Dictionary, rect: Rect2, item: Variant) -> void:
	if not rect.has_area(): return
	var first := cell_at(rect.position)
	var last := cell_at(rect.end)
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			var cell := Vector2i(x,z)
			if not grid.has(cell): grid[cell] = []
			grid[cell].append(item)

func cell_at(at: Vector2) -> Vector2i:
	return Vector2i((at/CELL).floor())

func exclude_trees(ring: PackedVector2Array) -> void:
	if ring.size()<3: return
	var rect := Rect2(ring[0],Vector2.ZERO)
	for at in ring: rect = rect.expand(at)
	add(buildings,rect.grow(4.5),ring)

func road_clearance(at: Vector2) -> float:
	var clearance := INF
	for street in streets.get(cell_at(at),[]):
		if street.walk: continue
		var near := Geometry2D.get_closest_point_to_segment(at,street.a,street.b)
		clearance = minf(clearance,near.distance_to(at)-float(street.half))
	return clearance

func is_road(at: Vector2, margin: float = .38) -> bool:
	return road_clearance(at)<margin

func clear_street_crossings(a: Vector2,b: Vector2) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = [PackedVector2Array([a,b])]
	var extent := Rect2(a,Vector2.ZERO).expand(b).grow(.1)
	var first := cell_at(extent.position)
	var last := cell_at(extent.end)
	var seen := {}
	for x in range(first.x,last.x+1):
		for z in range(first.y,last.y+1):
			for street in streets.get(Vector2i(x,z),[]):
				var line := Vector4(street.a.x,street.a.y,street.b.x,street.b.y)
				if seen.has(line): continue
				seen[line] = true
				var tangent: Vector2 = (street.b-street.a).normalized()
				if tangent.is_zero_approx(): continue
				var clearance: float = street.half+(.65 if street.walk else 1.8)
				var offset := Vector2(-tangent.y,tangent.x)*clearance
				var start: Vector2 = street.a-tangent
				var finish: Vector2 = street.b+tangent
				var path := PackedVector2Array([start+offset,start-offset,finish-offset,finish+offset])
				var remaining: Array[PackedVector2Array] = []
				for piece in pieces:
					remaining.append_array(Geometry2D.clip_polyline_with_polygon(piece,path))
				pieces = remaining
				if pieces.is_empty(): return pieces
	return pieces

func tree_space(at: Vector2,verge := false) -> bool:
	for street in streets.get(cell_at(at),[]):
		var extra: float = 2.3 if street.walk else sidewalk_width(street.half*2.0)+2.2
		if verge: extra = .76 if street.walk else 1.14
		var near := Geometry2D.get_closest_point_to_segment(at,street.a,street.b)
		if near.distance_squared_to(at)<pow(street.half+extra,2): return false
	var clearance_squared := 2.56 if verge else 12.25
	for ring in buildings.get(cell_at(at),[]):
		if Geometry2D.is_point_in_polygon(at,ring): return false
		for i in ring.size():
			if Geometry2D.get_closest_point_to_segment(at,ring[i],ring[(i+1)%ring.size()]).distance_squared_to(at)<clearance_squared: return false
	return true
