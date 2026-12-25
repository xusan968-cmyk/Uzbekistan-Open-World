extends "res://game_city_traffic.gd"

const Geo = preload("res://game_moscow_geography.gd")
const Streets = preload("res://game_streets.gd")
const LANE_OFFSET = 3.8
const JUNCTION_MARGIN = 8.8
const ROAD_HEIGHT = .108
const BRIDGE_X = 490.0
const NORTH_ROWS = [-292.0,-198.0,-94.0]
const SOUTH_ROWS = [325.0,425.0]
const NORTH_STREETS = [-548.0,-455.0,-300.0,-165.0,35.0,105.0,490.0,565.0]
const SOUTH_STREETS = [-455.0,-300.0,-165.0,35.0,105.0,490.0,565.0]
const SPAWN_ZONES = [
	Vector2(-515,425),Vector2(-408,425),Vector2(-279,415),Vector2(-135,425),
	Vector2(79,425),Vector2(333,425),Vector2(506,428),Vector2(563,364),
	Vector2(485,316),Vector2(499,240),Vector2(487,130),Vector2(499,12),
	Vector2(532,-89),Vector2(328,-99),Vector2(165,-89),Vector2(62,-100),
	Vector2(-91,-95),Vector2(-232,-89),Vector2(-366,-96),Vector2(-476,-96),
	Vector2(-504,-199),Vector2(-362,-192),Vector2(-222,-200),Vector2(3,-199),
	Vector2(280,-200),Vector2(535,-278),Vector2(-62,-284),Vector2(-438,-286),
	Vector2(-521,430),Vector2(-493,424),Vector2(-483,430),Vector2(-455,391),
	Vector2(-454,347),Vector2(105,-40),Vector2(107,54),Vector2(101,107),
	Vector2(493,-45),Vector2(545,43),Vector2(491,177)
]

const PATROL_ZONES = [
	Vector2(-516,425), Vector2(-389,-94), Vector2(-213,-94),
	Vector2(336,-94), Vector2(105,82), Vector2(491,328)
]

class SignalNetwork extends RefCounted:
	var junctions: Dictionary = {}
	var lanes: Array[Dictionary] = []

# The shared driver reads lighting and looks up the player through the traffic manager.
class DriverContext extends Node3D:
	var city: Node3D
	var patrols: Array = []

	func controlled_position() -> Vector3:
		return city.controlled_position()

var graph := SignalNetwork.new()
var index_at: Dictionary = {}
var links: Dictionary = {}

func install(world: Node3D) -> void:
	var context := DriverContext.new()
	context.city = world
	add_child(context)
	game = context
	rng.seed = 93422
	build_grid(NORTH_STREETS,NORTH_ROWS)
	build_grid(SOUTH_STREETS,SOUTH_ROWS)
	connect_street(Vector2(-532,429),Vector2(-455,425))
	connect_street(Vector2(105,-94),Vector2(105,38))
	connect_street(Vector2(105,38),Vector2(105,105))
	connect_street(Vector2(BRIDGE_X,NORTH_ROWS[-1]),Vector2(BRIDGE_X,38))
	connect_street(Vector2(BRIDGE_X,38),Vector2(BRIDGE_X,SOUTH_ROWS[0]))
	connect_street(Vector2(BRIDGE_X,38),Vector2(565,38))
	connect_street(Vector2(565,-94),Vector2(565,38))
	build_lane_connections()
	signals = Signals.new()
	signals.name = "MoscowSignals"
	add_child(signals)
	signals.install(graph)
	build_signal_posts()
	spawn_patrols()
	var extra_zones: Array = []
	for i in SPAWN_ZONES.size():
		var side := -1.0 if i%2==0 else 1.0
		extra_zones.append(SPAWN_ZONES[i]+Vector2(side*31.0,side*24.0))
	spawn_road_cars(SPAWN_ZONES+extra_zones,"MoscowTraffic")

func build_grid(columns: Array, rows: Array) -> void:
	for z in rows:
		for col in range(columns.size()-1):
			connect_street(Vector2(columns[col],z),Vector2(columns[col+1],z))
	for x in columns:
		for row in range(rows.size()-1):
			connect_street(Vector2(x,rows[row]),Vector2(x,rows[row+1]))

func connect_street(start: Vector2,finish: Vector2) -> void:
	connect_lane(start,finish)
	connect_lane(finish,start)

func junction_id(at: Vector2) -> int:
	if not index_at.has(at):
		var id := index_at.size()
		index_at[at] = id
		graph.junctions[id] = Vector3(at.x,0,at.y)
		links[id] = PackedInt64Array()
	return index_at[at]

func connect_lane(start: Vector2,finish: Vector2) -> void:
	var from := junction_id(start)
	var to := junction_id(finish)
	var forward := (finish-start).normalized()
	var side := Vector2(-forward.y,forward.x)*LANE_OFFSET
	var entry := start+forward*JUNCTION_MARGIN+side
	var exit := finish-forward*JUNCTION_MARGIN+side
	var points := PackedVector3Array([Vector3(entry.x,ROAD_HEIGHT,entry.y)])
	if start.x==BRIDGE_X and finish.x==BRIDGE_X and minf(start.y,finish.y)<100.0 and maxf(start.y,finish.y)>=325.0:
		var banks := Geo.banks(BRIDGE_X)
		var span := PackedFloat32Array([banks.x-14.0,banks.x-9.0,banks.y+9.0,banks.y+14.0])
		for i in span.size():
			var step := i if forward.y>0.0 else span.size()-i-1
			var height := .224 if step==1 or step==2 else ROAD_HEIGHT
			points.append(Vector3(entry.x,height,span[step]))
	points.append(Vector3(exit.x,ROAD_HEIGHT,exit.y))
	var id := lanes.size()
	var heading := Vector3(forward.x,0,forward.y)
	var cruise := 9.45 if start.y==NORTH_ROWS[-1] and finish.y==NORTH_ROWS[-1] else 8.65
	lanes[id] = {"points":points,"curve":make_curve(points),"junction":to,
		"direction":heading,"speed":cruise,"exit_ids":PackedInt64Array()}
	graph.lanes.append({"points":points,"edge":Vector2i(from,to)})
	var outgoing: PackedInt64Array = links[from]
	outgoing.append(id)
	links[from] = outgoing

func build_lane_connections() -> void:
	var streets := Streets.new()
	for id in lanes:
		var data: Dictionary = lanes[id]
		var options := PackedInt64Array()
		var first: PackedVector3Array = data["points"]
		var outgoing: PackedInt64Array = links[data["junction"]]
		for neighbor in outgoing:
			var next: Dictionary = lanes[neighbor]
			if outgoing.size()>1 and data["direction"].dot(next["direction"])<-.9: continue
			var second: PackedVector3Array = next["points"]
			var connector := streets.join_lanes(PackedVector3Array([first[-2],first[-1]]),
				PackedVector3Array([second[0]]),next["direction"])
			turns[Vector2i(id,neighbor)] = make_curve(connector.slice(1))
			options.append(neighbor)
		data["exit_ids"] = options

func build_signal_posts() -> void:
	# The shared signal renderer supplies two poles; the other two are built into Fergana's streets.
	var transforms: Array[Transform3D] = []
	for center in graph.junctions.values():
		for i in range(2):
			var pole: Vector3 = signals.pole_position(center,i)
			transforms.append(Transform3D(Basis.IDENTITY,pole+Vector3.UP*2.47))
	var mesh := CylinderMesh.new()
	mesh.top_radius = .078
	mesh.bottom_radius = .096
	mesh.height = 4.96
	mesh.radial_segments = 8
	signals.batch(mesh,signals.paint(Color("263538")),transforms)

func spawn_road_cars(zones: Array,prefix: String) -> void:
	var prototypes: Dictionary = {}
	for model in MODELS:
		var prototype = load_moscow_car(model)
		if prototype!=null: prototypes[model] = prototype
	var limit: int = Session.world_rules().traffic_limit
	for i in (mini(zones.size(),limit) if limit>0 else zones.size()):
		var model: String = MODELS[i%MODELS.size()]
		if not prototypes.has(model): continue
		var area: Vector2 = zones[i]
		var start := spawn_near(Vector3(area.x,0,area.y))
		if start.is_empty(): continue
		var car := Driver.new()
		car.name = "%s%02d" % [prefix,i+1]
		car.set_up(prototypes[model].duplicate(),model,self)
		car.cruise_factor = rng.randf_range(.81,1.10)
		add_child(car)
		car.place(start["lane"],start["progress"])
		car.speed = rng.randf_range(3.8,6.5)
		car.sensor_timer = fposmod(i*.017,.10)
		cars.append(car)
	for template in prototypes.values(): template.free()

func spawn_patrols(zones: Array = PATROL_ZONES,prefix: String = "MoscowPoliceCar") -> void:
	if not Session.world_rules().police: return
	var prototype = load_moscow_car("police")
	if prototype==null: return
	for i in zones.size():
		var at: Vector2 = zones[i]
		var start := spawn_near(Vector3(at.x,0,at.y))
		if start.is_empty(): continue
		var cruiser = Driver.new()
		cruiser.name = "%s%02d" % [prefix,i+1]
		var visual = prototype.duplicate() as Node3D
		mark_patrol(visual)
		cruiser.set_up(visual,"police",self)
		cruiser.cruise_factor = .88
		add_child(cruiser)
		cruiser.place(start["lane"],start["progress"])
		cruiser.speed = 4.1
		observers.append(cruiser)
	prototype.free()

func mark_patrol(visual: Node3D) -> void:
	for side in [-1.0,1.0]:
		var title = Label3D.new()
		title.text = "ПОЛИЦИЯ"
		title.font_size = 26
		title.pixel_size = .0034
		title.outline_size = 2
		title.outline_modulate = Color("d6e8f5")
		title.modulate = Color("133c76")
		title.double_sided = false
		title.position = Vector3(side*1.035,.94,-.32)
		title.rotation.y = side*PI*.5
		visual.add_child(title)

func load_moscow_car(model: String) -> Node3D:
	var path = "res://assets/cars/"+model+".glb"
	if ResourceLoader.exists(path,"PackedScene"):
		var model_scene = load(path) as PackedScene
		if model_scene!=null: return model_scene.instantiate() as Node3D
	if not FileAccess.file_exists(path): return null
	var document = GLTFDocument.new()
	var imported = GLTFState.new()
	if document.append_from_file(ProjectSettings.globalize_path(path),imported)!=OK: return null
	return document.generate_scene(imported) as Node3D

func spawn_near(anchor: Vector3,ignored: AnimatableBody3D = null,minimum: float = 0.0) -> Dictionary:
	if ignored!=null:
		return super.spawn_near(anchor,ignored,minimum)
	var best := INF
	var result := {}
	for id in lanes:
		var curve: Curve3D = lanes[id]["curve"]
		var route_length := curve.get_baked_length()
		var progress := clampf(curve.get_closest_offset(anchor),8.0,route_length-9.5)
		var point := curve.sample_baked(progress)
		var gap := point.distance_squared_to(anchor)
		if gap>=best or not spawn_space(point,null): continue
		best = gap
		result = {"lane":id,"progress":progress}
	return result


func spawn_space(point: Vector3,ignored: AnimatableBody3D) -> bool:
	for fleet in [cars,observers]:
		for car in fleet:
			if car!=ignored and point.distance_squared_to(car.global_position)<18.0*18.0:
				return false
	var transport = game.city.get("buses")
	if transport!=null:
		for bus in transport.buses:
			if is_instance_valid(bus) and point.distance_squared_to(bus.global_position)<16.0*16.0:
				return false
	return true

