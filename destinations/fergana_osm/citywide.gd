extends Node3D

const Session = preload("res://game_session.gd")

const AREA := "res://destinations/fergana_osm/"
const GRAPH := AREA+"citywide_runtime.json"
const MANIFEST := AREA+"citywide_tiles/index.json"
const REQUEST_LIMIT := 3
const WARM_RADIUS := 170.0
const RETAIN_MARGIN := 330.0
const SIZE_NAMES := ["compact","medium","runtime"]
const STREAM_RADIUS := [680.0,1050.0,1600.0]

var city: Node3D
var tiles: Array[Dictionary] = []
var loaded: Dictionary = {}
var pending: Dictionary = {}
var failed: Dictionary = {}
var poll := 0.0
var focus := Vector2.ZERO
var observer := Vector2.ZERO
var radius := 880.0
var area := Rect2()
var size := 2
var tree_profile := -1

static func read_core() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(AREA+"fergana_data.json"))

static func read_map(allow_unbaked := false) -> Dictionary:
	return read_variant(2,allow_unbaked)

static func read_variant(index: int,allow_unbaked := false) -> Dictionary:
	var base := read_core()
	var tag: String = SIZE_NAMES[clampi(index,0,2)]
	var file := AREA+"citywide_"+tag+".json"
	if not FileAccess.file_exists(file) or (not allow_unbaked and not FileAccess.file_exists(MANIFEST)): return base
	var extension: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if extension is Dictionary and extension.citywide.origin==base.origin:
		base.merge(extension,true)
		base["region_size"] = index
		base["map_texture"] = AREA+("citywide_map.svg" if index==2 else "citywide_"+tag+"_map.svg")
	return base

func install(world: Node3D) -> void:
	city = world
	name = "FerganaDistrictStream"
	size = int(city.data.get("region_size",2))
	area = rectangle(city.data.bounds)
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if not index is Dictionary: return
	for row: Dictionary in index.tiles:
		var bounds := rectangle(row.bounds)
		if rectangle(row.get("grid",row.bounds)).intersects(area.grow(35.0)):
			tiles.append({"file":row.file,"bounds":bounds})
	if size<2: create_limits()
	focus = plane(city.controlled_position())
	observer = plane(city.camera.global_position)
	prime(focus)

static func rectangle(points: Array) -> Rect2:
	var start := Vector2(points[0],points[1])
	return Rect2(start,Vector2(points[2],points[3])-start)

func create_limits() -> void:
	var barrier := StaticBody3D.new()
	barrier.name = "RegionLimits"
	add_child(barrier)
	for axis in 2:
		for side in [-1,1]:
			var wall := CollisionShape3D.new()
			var box := BoxShape3D.new()
			var span := Vector3(area.size.x+12,40,area.size.y+12)
			span[axis*2] = 1.2
			box.size = span
			wall.shape = box
			var center := area.get_center()
			center[axis] += side*(area.size[axis]*.5+3.0)
			wall.position = Vector3(center.x,18.0,center.y)
			barrier.add_child(wall)

static func plane(at: Vector3) -> Vector2:
	return Vector2(at.x,at.z)

static func distance_squared(at: Vector2, bounds: Rect2) -> float:
	var nearest := at.clamp(bounds.position,bounds.end)
	return at.distance_squared_to(nearest)

func interest(bounds: Rect2) -> float:
	return minf(distance_squared(focus,bounds),distance_squared(observer,bounds))

func prime(at: Vector2) -> void:
	for tile in tiles:
		if distance_squared(at,tile.bounds)>WARM_RADIUS*WARM_RADIUS: continue
		var path: String = tile.file
		if loaded.has(path) or failed.has(path): continue
		if pending.has(path):
			pending.erase(path)
			attach(path,ResourceLoader.load_threaded_get(path) as PackedScene)
		else:
			attach(path,load(path) as PackedScene)

func attach(path: String, scene: PackedScene) -> void:
	if scene==null:
		failed[path] = true
		return
	var chunk := scene.instantiate()
	set_shadows(chunk)
	add_child(chunk)
	loaded[path] = chunk

func set_shadows(chunk: Node) -> void:
	for child in chunk.get_children():
		if child is MultiMeshInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Session.performance==Session.HIGH_DETAIL and child.get_meta("core_shadow",false) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _process(delta: float) -> void:
	if tiles.is_empty(): return
	var at := plane(city.controlled_position())
	if at.distance_squared_to(focus)>500.0*500.0:
		prime(at)
		poll = 0.0
	focus = at
	observer = plane(city.camera.global_position)
	radius = clampf(city.camera.far*.83+160.0,510.0,STREAM_RADIUS[clampi(size,0,2)])
	for path: String in pending.keys():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: continue
		var bounds: Rect2 = pending[path]
		pending.erase(path)
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			var scene := ResourceLoader.load_threaded_get(path) as PackedScene
			if interest(bounds)<pow(radius+RETAIN_MARGIN,2): attach(path,scene)
		else:
			failed[path] = true
		break
	poll -= delta
	if poll>0.0: return
	poll = .20
	if tree_profile!=Session.performance:
		tree_profile = Session.performance
		for chunk in loaded.values(): set_shadows(chunk)
	var nearby: Array[Dictionary] = []
	for tile in tiles:
		var path: String = tile.file
		var gap := interest(tile.bounds)
		if loaded.has(path):
			if gap>pow(radius+RETAIN_MARGIN,2):
				loaded[path].queue_free()
				loaded.erase(path)
		elif gap<radius*radius and not pending.has(path) and not failed.has(path):
			nearby.append({"file":path,"bounds":tile.bounds,"distance":gap})
	nearby.sort_custom(func(a,b): return a.distance<b.distance)
	for tile in nearby:
		if pending.size()>=REQUEST_LIMIT: break
		var path: String = tile.file
		if ResourceLoader.load_threaded_request(path,"PackedScene")==OK:
			pending[path] = tile.bounds
		else:
			failed[path] = true

func _exit_tree() -> void:
	for path: String in pending:
		ResourceLoader.load_threaded_get(path)
	pending.clear()
