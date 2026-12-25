extends "res://game_moscow_traffic.gd"

const Fixtures = preload("res://game_street_fixtures.gd")
const ROWS := [-800.0, -600.0, -400.0, -200.0, 0.0, 200.0, 400.0, 600.0, 800.0]
const WEST := [-800.0, -600.0, -400.0, -200.0]
const EAST := [200.0, 400.0, 600.0, 800.0]
const POLICE_ZONES := [Vector2(214,64),Vector2(800,-735),Vector2(590,-600),Vector2(-405,-109),
	Vector2(-200,454),Vector2(400,388),Vector2(-600,-408),Vector2(600,613)]
const CIVILIAN_ZONES := [
	Vector2(199,20),Vector2(201,124),Vector2(225,201),Vector2(373,204),Vector2(403,108),
	Vector2(491,4),Vector2(593,94),Vector2(600,-155),Vector2(782,-198),Vector2(800,-647),
	Vector2(719,-797),Vector2(598,-705),Vector2(401,-394),Vector2(201,-533),Vector2(289,-598),
	Vector2(605,299),Vector2(769,400),Vector2(403,471),Vector2(210,607),Vector2(590,796),
	Vector2(-204,-27),Vector2(-222,-194),Vector2(-399,-216),Vector2(-460,-400),Vector2(-597,-365),
	Vector2(-695,-590),Vector2(-800,-699),Vector2(-595,100),Vector2(-383,210),Vector2(-220,398),
	Vector2(-391,561),Vector2(-589,720),Vector2(-799,508),Vector2(-699,205),
]
const CAMERAS := [
	[Vector3(206,.14,114),Vector3(213,.14,73)],
	[Vector3(808,.14,-706),Vector3(803,.14,-737)],
	[Vector3(209,.14,-168),Vector3(203,.14,-205)],
	[Vector3(211,.14,180),Vector3(200,.14,218)],
	[Vector3(-209,.14,-175),Vector3(-202,.14,-210)],
	[Vector3(-202,.14,166),Vector3(-208,.14,204)],
	[Vector3(-393,.14,423),Vector3(-402,.14,391)],
]
const LANE_SHIFT := 2.27
const CORNER := 5.3
const SURFACE := .15
var surveillance: Array[Dictionary] = []

class ShanghaiJunctions extends Node3D:
	const RED = 0
	const AMBER = 1
	var junctions: Dictionary

	func state(_junction: int, _heading: Vector3) -> int:
		return 2

	func advance(_delta: float) -> void:
		pass

func install(world: Node3D) -> void:
	var context := DriverContext.new()
	context.city = world
	add_child(context)
	game = context
	rng.seed = 310022
	build_grid(WEST, ROWS)
	build_grid(EAST, ROWS)
	for z in [-200.0, 200.0]:
		connect_street(Vector2(-200, z), Vector2(200, z))
	build_lane_connections()
	signals = ShanghaiJunctions.new()
	signals.junctions = graph.junctions
	add_child(signals)
	spawn_patrols(POLICE_ZONES,"ShanghaiPolice")
	spawn_road_cars(CIVILIAN_ZONES,"ShanghaiTraffic")
	install_surveillance()

func install_surveillance() -> void:
	var fixtures := Fixtures.new()
	fixtures.name = "ShanghaiStreetCameras"
	add_child(fixtures)
	var mast := BoxMesh.new()
	mast.size = Vector3(.15,5.08,.15)
	var shell := BoxMesh.new()
	shell.size = Vector3(.55,.37,.81)
	var lens := BoxMesh.new()
	lens.size = Vector3(.26,.21,.085)
	var steel := fixtures.finish(Color("43545a"))
	var white := fixtures.finish(Color("e5e4d5"))
	var glass := fixtures.finish(Color("263742"))
	for site in CAMERAS:
		var foot: Vector3 = site[0]
		var head := foot+Vector3.UP*5.08
		var aim: Vector3 = site[1]+Vector3.UP*.95
		var basis := Basis.looking_at(aim-head)
		fixtures.piece(mast,steel,foot+Vector3.UP*2.54)
		var housing: MeshInstance3D = fixtures.piece(shell,white,head)
		housing.basis = basis
		fixtures.piece(lens,glass,Vector3(0,0,-.43),housing)
		surveillance.append({"origin":head-basis.z*.46,"direction":-basis.z})

func witness_incident(point: Vector3) -> bool:
	for camera in surveillance:
		var from: Vector3 = camera["origin"]
		var offset := point-from
		var direction: Vector3 = camera["direction"]
		if offset.length_squared()<88.0*88.0 and direction.dot(offset.normalized())>.61 and game.city.ray(from,point).is_empty():
			return true
	for car in cars:
		var from := car.global_position+Vector3.UP*1.22
		if car.durability>0 and from.distance_squared_to(point)<71.0*71.0 and game.city.ray(from,point).is_empty():
			return true
	return false

func connect_lane(start: Vector2, finish: Vector2) -> void:
	var from := junction_id(start)
	var to := junction_id(finish)
	var forward := (finish - start).normalized()
	var side := Vector2(-forward.y, forward.x) * LANE_SHIFT
	var entry := start + forward * CORNER + side
	var exit := finish - forward * CORNER + side
	var bridge := absf(start.x - finish.x) == 400.0 and start.y == finish.y
	var points := PackedVector3Array([Vector3(entry.x, bridge_height(entry.x) if bridge else SURFACE, entry.y)])
	if bridge:
		points.append(Vector3(-149.0 * forward.x, 6.0, entry.y))
		points.append(Vector3(149.0 * forward.x, 6.0, entry.y))
	points.append(Vector3(exit.x, bridge_height(exit.x) if bridge else SURFACE, exit.y))
	var id := lanes.size()
	lanes[id] = {"points": points, "curve": make_curve(points), "junction": to,
		"direction": Vector3(forward.x, 0, forward.y), "speed": 8.5, "exit_ids": PackedInt64Array()}
	var outgoing: PackedInt64Array = links[from]
	outgoing.append(id)
	links[from] = outgoing

static func bridge_height(x: float) -> float:
	return clampf(3.06 + (181.0 - absf(x)) * .0945, SURFACE, 6.0)

func spawn_space(point: Vector3, ignored: AnimatableBody3D) -> bool:
	if not super.spawn_space(point,ignored): return false
	for bus in game.city.city_layout.public_transport.buses:
		if bus.global_position.distance_squared_to(point) < 16.0 * 16.0:
			return false
	return true

func mark_patrol(visual: Node3D) -> void:
	for side in [-1.0, 1.0]:
		var plate := Label3D.new()
		plate.text = "POLICE"
		plate.font_size = 31
		plate.pixel_size = .004
		plate.outline_size = 2
		plate.outline_modulate = Color("eef4f3")
		plate.modulate = Color("132d4d")
		plate.position = Vector3(side * 1.035,.94,-.32)
		plate.rotation.y = side * PI * .5
		plate.double_sided = false
		visual.add_child(plate)
